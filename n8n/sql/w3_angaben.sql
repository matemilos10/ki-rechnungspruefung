-- Workflow 3, Werkzeug "ausgelesene_angaben" (Postgres Tool, DB klaerungsagent)
-- Parameter 1: Rechnungsnummer. Liefert die ausgelesenen Angaben mit aktuellem Wert,
-- Quelle, Konfidenz, Fundstelle und ob sie korrigiert wurden; bei Korrekturen auch den
-- ursprünglich gelesenen Wert (ohne Person).
-- IBAN und BIC werden nicht ausgegeben.
SELECT r.dateiname, e.pos_nr, e.feld,
       coalesce(e.korrigierter_wert, e.wert) AS wert,
       e.korrigierter_wert IS NOT NULL AS korrigiert,
       CASE WHEN e.korrigierter_wert IS NOT NULL THEN e.wert END AS urspruenglich_gelesen,
       e.quelle, e.konfidenz, e.fundstelle, e.begruendung
FROM app.rechnungen r
JOIN LATERAL (
  SELECT DISTINCT ON (x.pos_nr, x.feld) x.*
  FROM app.extraktionsfelder x
  WHERE x.rechnung_id = r.id
  ORDER BY x.pos_nr, x.feld, x.id DESC
) e ON true
WHERE trim($1) <> ''
  AND ltrim(regexp_replace(upper(coalesce(r.rechnungsnummer, '')), '[^0-9A-Z]', '', 'g'), '0')
    = ltrim(regexp_replace(upper($1), '[^0-9A-Z]', '', 'g'), '0')
  AND e.feld NOT IN ('lieferant_iban', 'lieferant_bic')
ORDER BY r.eingang_am DESC, e.pos_nr, e.feld
LIMIT 200;
