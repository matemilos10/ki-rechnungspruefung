-- H1, Knoten "Buchung speichern" (Postgres, DB pruefprozess, Query Batching: Independently)
WITH re AS (
  UPDATE app.rechnungen
  SET status = 'gebucht', verarbeitung = $3, erp_beleg_nr = $2, aktualisiert_am = now()
  WHERE id = $1::uuid
  RETURNING id, dokument_hash
)
INSERT INTO app.audit_log (rechnung_id, schritt, akteur, ergebnis, details, version, dokument_hash)
SELECT id, 'buchung', 'system', 'gebucht', $4::jsonb, 'h1-v1', dokument_hash FROM re
RETURNING rechnung_id;
