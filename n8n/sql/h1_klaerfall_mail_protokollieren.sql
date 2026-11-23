-- H1, Knoten "Klärfall-Mail protokollieren" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Hält fest, wer die Klärfall-Mail mit welchen Befunden erhalten hat.
-- Vom Token wird nur der Anfang gespeichert, damit der Link aus dem Protokoll nicht nutzbar ist.
-- Parameter 1 rechnung_id, Parameter 2 Details (JSON)
INSERT INTO app.audit_log (rechnung_id, schritt, akteur, ergebnis, details, version, dokument_hash)
SELECT r.id, 'klaerfall_mail', 'system', 'Mail versendet', $2::jsonb, 'h1-v1', r.dokument_hash
FROM app.rechnungen r
WHERE r.id = $1::uuid
RETURNING rechnung_id;
