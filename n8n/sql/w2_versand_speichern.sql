-- Workflow 2, Knoten "Versand speichern" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Speichert Endfassung und Freigabe des Schreibens und, wenn eine Adresse
-- hinterlegt war, den Versand. Ohne Freigabe kann nichts als versendet gelten
-- (CHECK in app.lieferantennachrichten).
-- Parameter 1 nachricht_id, Parameter 2 Endfassung, Parameter 3 freigegeben von, Parameter 4 versendet (true/false)
WITH n AS (
  UPDATE app.lieferantennachrichten
  SET endfassung = $2, freigegeben_von = $3, freigegeben_am = now(),
      versendet_am = CASE WHEN $4::boolean THEN now() END,
      status = CASE WHEN $4::boolean THEN 'versendet' ELSE 'freigegeben' END
  WHERE id = $1::bigint AND status = 'entwurf'
  RETURNING id, entscheidung_id, empfaenger, status, entwurf IS DISTINCT FROM endfassung AS geaendert
), au AS (
  INSERT INTO app.audit_log (rechnung_id, schritt, akteur, ergebnis, details, version, dokument_hash)
  SELECT r.id, 'lieferantennachricht', $3, n.status,
         jsonb_build_object('nachricht_id', n.id, 'empfaenger', n.empfaenger, 'entwurf_geaendert', n.geaendert),
         'w2-v1', r.dokument_hash
  FROM n JOIN app.entscheidungen e ON e.id = n.entscheidung_id JOIN app.rechnungen r ON r.id = e.rechnung_id
  RETURNING 1
)
SELECT n.status,
  CASE WHEN n.status = 'versendet'
       THEN 'Die Rechnung wurde abgelehnt und das Schreiben an ' || n.empfaenger || ' versendet. Vielen Dank.'
       ELSE 'Die Rechnung wurde abgelehnt und das Schreiben freigegeben. Für diesen Lieferanten ist keine Rechnungsadresse hinterlegt. Bitte versenden Sie das Schreiben selbst.'
  END AS meldung,
  (SELECT count(*) FROM au) AS protokolliert
FROM n;
