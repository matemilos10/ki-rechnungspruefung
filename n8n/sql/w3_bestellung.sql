-- Workflow 3, Werkzeug "bestellung_und_wareneingang" (Postgres Tool, DB klaerungsagent)
-- Parameter 1: Bestellnummer. Liefert Bestellkopf, Lieferant und je Position bestellte,
-- gelieferte und bereits abgerechnete Menge, Preis, Steuersatz und die Wareneingänge.
SELECT b.bestell_nr, b.bestelldatum, b.status, b.waehrung, l.lieferanten_nr, l.name AS lieferant,
  (SELECT jsonb_agg(jsonb_build_object(
            'pos_nr', p.pos_nr, 'artikel_nr', p.artikel_nr, 'bezeichnung', p.bezeichnung,
            'menge', p.menge, 'einheit', p.einheit, 'einzelpreis', p.einzelpreis, 'steuersatz', p.steuersatz,
            'geliefert', coalesce(m.geliefert, 0), 'abgerechnet', coalesce(m.abgerechnet, 0),
            'wareneingaenge', (SELECT coalesce(jsonb_agg(jsonb_build_object('datum', w.eingangsdatum, 'menge', w.menge) ORDER BY w.eingangsdatum), '[]'::jsonb)
                                 FROM erp.wareneingaenge w WHERE w.bestellposition_id = p.id)
          ) ORDER BY p.pos_nr)
     FROM erp.bestellpositionen p
     LEFT JOIN erp.abgerechnete_mengen m ON m.bestellposition_id = p.id
    WHERE p.bestellung_id = b.id) AS positionen
FROM erp.bestellungen b
JOIN erp.lieferanten l ON l.id = b.lieferant_id
WHERE upper(b.bestell_nr) = upper(trim($1));
