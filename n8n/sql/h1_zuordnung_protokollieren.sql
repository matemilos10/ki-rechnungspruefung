-- H1, Knoten "Zuordnung protokollieren" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Hält den Aufruf des Sprachmodells zur Positionszuordnung mit Modell,
-- Prompt-Version, Vorschlägen und Tokens im Audit-Log fest.
-- Parameter 1 rechnung_id, Parameter 2 akteur, Parameter 3 Prompt-Version, Parameter 4 Details (JSON)
INSERT INTO app.audit_log (rechnung_id, schritt, akteur, ergebnis, details, version, dokument_hash)
SELECT r.id, 'positionszuordnung', $2, 'Vorschlag geprüft', $4::jsonb, $3, r.dokument_hash
FROM app.rechnungen r
WHERE r.id = $1::uuid
RETURNING rechnung_id;
