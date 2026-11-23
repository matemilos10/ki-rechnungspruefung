-- H1, Knoten "Steuersatz protokollieren" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Hält die Aufrufe des Steuersatz-Agenten (Antwort, Fundstelle, chunk_ids und
-- tatsächlich abgerufene Abschnitte je Position) im Audit-Log fest.
-- Schreibt nichts, wenn der Agent nicht aufgerufen wurde (Parameter 5 = false).
-- Parameter 1 rechnung_id, Parameter 2 akteur, Parameter 3 Version, Parameter 4 Details (JSON), Parameter 5 Agent gelaufen
INSERT INTO app.audit_log (rechnung_id, schritt, akteur, ergebnis, details, version, dokument_hash)
SELECT r.id, 'steuersatz', $2, 'Antwort geprüft', $4::jsonb, $3, r.dokument_hash
FROM app.rechnungen r
WHERE r.id = $1::uuid AND $5::boolean
RETURNING rechnung_id;
