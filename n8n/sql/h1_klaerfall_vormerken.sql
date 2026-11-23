-- H1, Knoten "Klärfall vormerken" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Rechnung mit Befund (oder fehlgeschlagener Buchung) geht in die Klärung.
-- Sie wird nie automatisch gebucht, solange niemand entschieden hat.
WITH re AS (
  UPDATE app.rechnungen
  SET status = 'in_klaerung', verarbeitung = 'manuell', aktualisiert_am = now()
  WHERE id = $1::uuid
  RETURNING id, dokument_hash
)
INSERT INTO app.audit_log (rechnung_id, schritt, akteur, ergebnis, details, version, dokument_hash)
SELECT id, 'klaerfall', 'system', 'in Klärung', $2::jsonb, 'h1-v1', dokument_hash FROM re
RETURNING rechnung_id;
