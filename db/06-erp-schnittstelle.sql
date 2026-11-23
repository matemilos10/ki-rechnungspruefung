-- =====================================================================
-- db/06-erp-schnittstelle.sql
-- Lesefunktion der ERP-Schnittstelle für die Rechnungsprüfung.
-- Läuft nach 01 bis 05 und kann mehrfach ausgeführt werden.
--
-- PostgREST stellt die Funktion als POST /rpc/rechnungskontext bereit.
-- Ein Aufruf liefert alle ERP-Daten, die H1 für eine Rechnung braucht,
-- als ein JSON-Objekt (entspricht einem Lese-Endpunkt einer ERP-API).
-- Die Funktion entscheidet nichts; Zuordnung und Prüfung erfolgen in n8n.
--
-- POST /rpc/rechnung_buchen bucht eine geprüfte Rechnung mit ihren
-- Positionen in einem Schritt (entspricht dem Anlegen einer
-- Lieferantenrechnung über eine ERP-API) und gibt die Belegnummer zurück.
-- Keine bestehende Tabelle oder Spalte wird geändert.
-- =====================================================================

CREATE OR REPLACE FUNCTION erp.rechnungskontext(
  ust_idnr   TEXT DEFAULT NULL,
  iban       TEXT DEFAULT NULL,
  bestell_nr TEXT DEFAULT NULL
)
RETURNS jsonb
LANGUAGE sql
STABLE
AS $$
  WITH kandidaten AS (
    -- Lieferanten, deren USt-IdNr. oder IBAN zur Rechnung passt
    SELECT DISTINCT l.*
    FROM erp.lieferanten l
    WHERE (rechnungskontext.ust_idnr IS NOT NULL
           AND upper(replace(l.ust_idnr, ' ', '')) = upper(replace(rechnungskontext.ust_idnr, ' ', '')))
       OR (rechnungskontext.iban IS NOT NULL
           AND EXISTS (SELECT 1 FROM erp.bankverbindungen b
                       WHERE b.lieferant_id = l.id
                         AND upper(replace(b.iban, ' ', '')) = upper(replace(rechnungskontext.iban, ' ', ''))))
  ),
  best AS (
    SELECT b.*, l.lieferanten_nr
    FROM erp.bestellungen b
    JOIN erp.lieferanten l ON l.id = b.lieferant_id
    WHERE rechnungskontext.bestell_nr IS NOT NULL
      AND upper(b.bestell_nr) = upper(trim(rechnungskontext.bestell_nr))
  )
  SELECT jsonb_build_object(
    'lieferanten', coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'lieferanten_nr', k.lieferanten_nr,
        'name', k.name,
        'ust_idnr', k.ust_idnr,
        'gesperrt', k.gesperrt,
        'email_rechnungen', k.email_rechnungen,
        'treffer_ust_idnr', upper(replace(coalesce(k.ust_idnr, ''), ' ', ''))
                            = upper(replace(coalesce(rechnungskontext.ust_idnr, '#'), ' ', '')),
        'bankverbindungen', coalesce((
          SELECT jsonb_agg(jsonb_build_object('iban', b.iban, 'gueltig_ab', b.gueltig_ab, 'gueltig_bis', b.gueltig_bis)
                           ORDER BY b.gueltig_ab)
          FROM erp.bankverbindungen b WHERE b.lieferant_id = k.id), '[]'::jsonb),
        'gebuchte_rechnungen', coalesce((
          SELECT jsonb_agg(jsonb_build_object('erp_beleg_nr', e.erp_beleg_nr, 'rechnungsnummer', e.rechnungsnummer,
                                              'rechnungsdatum', e.rechnungsdatum, 'brutto', e.brutto,
                                              'zahlstatus', e.zahlstatus))
          FROM erp.eingangsrechnungen e WHERE e.lieferant_id = k.id), '[]'::jsonb)
      ) ORDER BY k.lieferanten_nr)
      FROM kandidaten k), '[]'::jsonb),
    'bestellung', (
      SELECT jsonb_build_object(
        'bestell_nr', b.bestell_nr,
        'lieferanten_nr', b.lieferanten_nr,
        'bestelldatum', b.bestelldatum,
        'status', b.status,
        'waehrung', b.waehrung,
        'positionen', coalesce((
          SELECT jsonb_agg(jsonb_build_object(
            'bestellposition_id', p.id, 'pos_nr', p.pos_nr, 'artikel_nr', p.artikel_nr,
            'bezeichnung', p.bezeichnung, 'menge', p.menge, 'einheit', p.einheit,
            'einzelpreis', p.einzelpreis, 'steuersatz', p.steuersatz,
            'geliefert', coalesce(m.geliefert, 0), 'abgerechnet', coalesce(m.abgerechnet, 0)
          ) ORDER BY p.pos_nr)
          FROM erp.bestellpositionen p
          LEFT JOIN erp.abgerechnete_mengen m ON m.bestellposition_id = p.id
          WHERE p.bestellung_id = b.id), '[]'::jsonb)
      )
      FROM best b
      LIMIT 1
    )
  );
$$;

REVOKE ALL ON FUNCTION erp.rechnungskontext(TEXT, TEXT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION erp.rechnungskontext(TEXT, TEXT, TEXT) TO erp_api;

-- Belegnummern für Rechnungen, die das Prüfsystem bucht (ER-PS-JJJJ-NNNNN)
CREATE SEQUENCE IF NOT EXISTS erp.belegnummer_pruefsystem;

CREATE OR REPLACE FUNCTION erp.rechnung_buchen(rechnung jsonb)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
  v_lieferant_id  INTEGER;
  v_bestellung_id INTEGER;
  v_id            INTEGER;
  v_beleg         TEXT;
  v_pos           jsonb;
BEGIN
  SELECT id INTO v_lieferant_id FROM erp.lieferanten
   WHERE lieferanten_nr = rechnung->>'lieferanten_nr' AND NOT gesperrt;
  IF v_lieferant_id IS NULL THEN
    RAISE EXCEPTION 'Lieferant % unbekannt oder gesperrt', rechnung->>'lieferanten_nr';
  END IF;

  SELECT id INTO v_bestellung_id FROM erp.bestellungen
   WHERE bestell_nr = rechnung->>'bestell_nr' AND lieferant_id = v_lieferant_id;

  v_beleg := format('ER-PS-%s-%s', to_char(current_date, 'YYYY'),
                    lpad(nextval('erp.belegnummer_pruefsystem')::text, 5, '0'));

  INSERT INTO erp.eingangsrechnungen
    (erp_beleg_nr, lieferant_id, bestellung_id, rechnungsnummer, rechnungsdatum,
     netto, steuer, brutto, faellig_am, archiv_id, waehrung)
  VALUES
    (v_beleg, v_lieferant_id, v_bestellung_id, rechnung->>'rechnungsnummer',
     (rechnung->>'rechnungsdatum')::date,
     (rechnung->>'netto')::numeric, (rechnung->>'steuer')::numeric, (rechnung->>'brutto')::numeric,
     NULLIF(rechnung->>'faellig_am', '')::date, rechnung->>'archiv_id',
     COALESCE(NULLIF(rechnung->>'waehrung', ''), 'EUR'))
  RETURNING id INTO v_id;

  FOR v_pos IN SELECT * FROM jsonb_array_elements(COALESCE(rechnung->'positionen', '[]'::jsonb)) LOOP
    INSERT INTO erp.eingangsrechnungspositionen
      (eingangsrechnung_id, pos_nr, bestellposition_id, menge, einzelpreis, steuersatz)
    VALUES
      (v_id, (v_pos->>'pos_nr')::int, NULLIF(v_pos->>'bestellposition_id', '')::int,
       (v_pos->>'menge')::numeric, (v_pos->>'einzelpreis')::numeric, (v_pos->>'steuersatz')::numeric);
  END LOOP;

  RETURN jsonb_build_object('erp_beleg_nr', v_beleg, 'eingangsrechnung_id', v_id);
END;
$$;

REVOKE ALL ON FUNCTION erp.rechnung_buchen(jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION erp.rechnung_buchen(jsonb) TO erp_api;
GRANT USAGE ON SEQUENCE erp.belegnummer_pruefsystem TO erp_api;

-- PostgREST lädt seine Schema-Übersicht neu, damit die Funktion sofort erreichbar ist
NOTIFY pgrst, 'reload schema';
