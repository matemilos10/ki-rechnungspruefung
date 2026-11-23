-- H1, Knoten "Rechnung laden" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Setzt den Status auf in_pruefung und lädt alles, was die Prüfregeln aus dem
-- Prüfsystem brauchen. Je Feld gilt der aktuelle Wert (korrigierter_wert vor wert).
WITH r AS (
  UPDATE app.rechnungen SET status = 'in_pruefung', aktualisiert_am = now()
  WHERE id = $1::uuid
  RETURNING *
)
SELECT
  r.id AS rechnung_id,
  gen_random_uuid() AS durchlauf_id,
  r.dateiname, r.format, r.dokumentart, r.dokument_hash, r.archiv_pfad, r.eingang_am,
  coalesce((
    SELECT jsonb_agg(f ORDER BY f.pos_nr, f.feld) FROM (
      SELECT DISTINCT ON (e.pos_nr, e.feld)
             e.id, e.pos_nr, e.feld,
             coalesce(e.korrigierter_wert, e.wert) AS wert,
             e.korrigierter_wert IS NOT NULL AS korrigiert,
             e.konfidenz, e.quelle, e.fundstelle, e.begruendung
      FROM app.extraktionsfelder e
      WHERE e.rechnung_id = r.id
      ORDER BY e.pos_nr, e.feld, e.id DESC
    ) f), '[]'::jsonb) AS felder,
  coalesce((
    SELECT jsonb_agg(jsonb_build_object(
      'id', a.id, 'dateiname', a.dateiname, 'dokument_hash', a.dokument_hash,
      'lieferanten_nr', a.lieferanten_nr, 'rechnungsnummer', a.rechnungsnummer, 'status', a.status))
    FROM app.rechnungen a
    -- nur früher eingegangene Rechnungen: die zuerst eingegangene ist das Original,
    -- jede spätere mit gleicher Datei oder Rechnungsnummer die Dublette
    WHERE a.id <> r.id AND a.status <> 'abgelehnt'
      AND (a.eingang_am, a.id) < (r.eingang_am, r.id)), '[]'::jsonb) AS andere_rechnungen,
  (SELECT p.status FROM app.pruefergebnisse p
    WHERE p.rechnung_id = r.id AND p.pruefung = 'e_rechnung_validierung'
    ORDER BY p.id DESC LIMIT 1) AS validierung_status,
  (SELECT p.details FROM app.pruefergebnisse p
    WHERE p.rechnung_id = r.id AND p.pruefung = 'e_rechnung_validierung'
    ORDER BY p.id DESC LIMIT 1) AS validierung_details,
  (SELECT jsonb_object_agg(name, wert) FROM app.aktuelle_pruefparameter) AS parameter
FROM r;
