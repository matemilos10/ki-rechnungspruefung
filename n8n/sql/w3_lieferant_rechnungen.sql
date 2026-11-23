-- Workflow 3, Werkzeug "bisherige_rechnungen_lieferant" (Postgres Tool, DB klaerungsagent)
-- Parameter 1: Lieferantennummer (z. B. K-10013). Liefert den Lieferanten (ohne Bankdaten),
-- die im ERP gebuchten Rechnungen und die im Prüfsystem eingegangenen Rechnungen (je höchstens 20).
SELECT l.lieferanten_nr, l.name, l.ort, l.gesperrt, l.zahlungsziel_tage, l.skonto_prozent, l.skonto_tage,
  (SELECT jsonb_agg(x ORDER BY x.rechnungsdatum DESC) FROM (
     SELECT e.erp_beleg_nr, e.rechnungsnummer, e.rechnungsdatum, e.brutto, e.waehrung, e.zahlstatus, e.bezahlt_am
     FROM erp.eingangsrechnungen e WHERE e.lieferant_id = l.id
     ORDER BY e.rechnungsdatum DESC LIMIT 20) x) AS gebuchte_rechnungen,
  (SELECT jsonb_agg(y ORDER BY y.eingang_am DESC) FROM (
     SELECT r.rechnungsnummer, r.dateiname, r.eingang_am, r.status, r.verarbeitung, r.erp_beleg_nr
     FROM app.rechnungen r WHERE r.lieferanten_nr = l.lieferanten_nr
     ORDER BY r.eingang_am DESC LIMIT 20) y) AS rechnungen_im_pruefsystem
FROM erp.lieferanten l
WHERE upper(l.lieferanten_nr) = upper(trim($1));
