-- H1, Knoten "Link anlegen" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Legt den persönlichen Formular-Link für den Klärfall an (einmal verwendbar, 14 Tage gültig).
-- Ohne Bestellbezug: zuständige Person laut app.zustaendigkeiten (ersatzweise
-- Kreditorenbuchhaltung) mit Zweck Bestätigung, sonst Kreditorenbuchhaltung mit Zweck Entscheidung.
-- Parameter 1 rechnung_id, Parameter 2 lieferanten_nr, Parameter 3 ohne_bestellbezug (true/false), Parameter 4 Kreditorenbuchhaltung
WITH ziel AS (
  SELECT
    CASE WHEN $3::boolean
         THEN COALESCE((SELECT z.ansprechpartner_email FROM app.zustaendigkeiten z
                        WHERE z.lieferanten_nr = NULLIF($2, '')), $4)
         ELSE $4 END AS empfaenger,
    CASE WHEN $3::boolean THEN 'bestaetigung_ohne_bestellung' ELSE 'entscheidung' END AS zweck
),
link AS (
  INSERT INTO app.klaerfall_links (rechnung_id, empfaenger, zweck)
  SELECT $1::uuid, empfaenger, zweck FROM ziel
  RETURNING token, rechnung_id, empfaenger, zweck, gueltig_bis
)
SELECT token, rechnung_id, empfaenger, zweck, gueltig_bis FROM link;
