-- Workflow 3, Werkzeug "rechnung_und_pruefergebnisse" (Postgres Tool, DB klaerungsagent)
-- Parameter 1: Rechnungsnummer, wie sie die Person nennt (Schreibweise egal).
-- Liefert je passender Rechnung Stammdaten, Status, die Prüfergebnisse des letzten
-- Durchlaufs, die Befunde früherer Durchläufe (z. B. vor einer Korrektur) und die
-- Entscheidungen ohne Person (G17). Bankdaten werden nicht ausgegeben.
WITH r AS (
  SELECT * FROM app.rechnungen
  WHERE trim($1) <> ''
    AND ltrim(regexp_replace(upper(coalesce(rechnungsnummer, '')), '[^0-9A-Z]', '', 'g'), '0')
      = ltrim(regexp_replace(upper($1), '[^0-9A-Z]', '', 'g'), '0')
  ORDER BY eingang_am DESC
  LIMIT 10
)
SELECT
  r.rechnungsnummer, r.dateiname, r.format, r.dokumentart, r.eingang_am, r.status, r.verarbeitung,
  r.lieferanten_nr, l.name AS lieferant, l.gesperrt AS lieferant_gesperrt,
  r.bestell_nr, r.erp_beleg_nr, r.waehrung,
  (SELECT jsonb_agg(jsonb_build_object(
            'pruefung', p.pruefung, 'status', p.status, 'geprueft_am', p.geprueft_am,
            'details', CASE WHEN p.pruefung = 'iban' THEN jsonb_build_object('befund', p.details->>'befund')
                            ELSE p.details - 'durchlauf_id' END) ORDER BY p.id)
     FROM app.pruefergebnisse p
    WHERE p.rechnung_id = r.id
      AND p.details->>'durchlauf_id' = (SELECT q.details->>'durchlauf_id' FROM app.pruefergebnisse q
                                         WHERE q.rechnung_id = r.id ORDER BY q.id DESC LIMIT 1)) AS pruefergebnisse_letzter_durchlauf,
  (SELECT jsonb_agg(jsonb_build_object(
            'pruefung', p.pruefung, 'status', p.status, 'geprueft_am', p.geprueft_am,
            'befund', p.details->>'befund') ORDER BY p.id)
     FROM app.pruefergebnisse p
    WHERE p.rechnung_id = r.id AND p.status <> 'OK'
      AND p.details->>'durchlauf_id' IS DISTINCT FROM (SELECT q.details->>'durchlauf_id' FROM app.pruefergebnisse q
                                                        WHERE q.rechnung_id = r.id ORDER BY q.id DESC LIMIT 1)) AS befunde_fruehere_durchlaeufe,
  (SELECT jsonb_agg(jsonb_build_object('art', e.art, 'begruendung', e.begruendung, 'entschieden_am', e.entschieden_am) ORDER BY e.id)
     FROM app.entscheidungen e WHERE e.rechnung_id = r.id) AS entscheidungen
FROM r
LEFT JOIN erp.lieferanten l ON l.lieferanten_nr = r.lieferanten_nr;
