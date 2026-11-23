-- Workflow 2, Knoten "Entscheidung speichern" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Speichert in einem Schritt: Link als verwendet markieren (nur wenn noch
-- unbenutzt und gültig), Entscheidung mit Token und Person (= Empfänger des
-- Links), bei Korrektur die korrigierten Werte, bei Ablehnung den Entwurf des
-- Schreibens und den Status "abgelehnt", dazu ein Eintrag im Audit-Log.
-- Ist der Link schon verwendet, wird nichts gespeichert (gespeichert = false).
-- Parameter 1 token, Parameter 2 art, Parameter 3 begruendung, Parameter 4 korrekturen (JSON-Liste), Parameter 5 nachricht (JSON oder null)
WITH link AS (
  UPDATE app.klaerfall_links SET verwendet_am = now()
  WHERE token = $1 AND verwendet_am IS NULL AND gueltig_bis > now()
    AND NOT EXISTS (SELECT 1 FROM app.klaerfall_links n
                     WHERE n.rechnung_id = klaerfall_links.rechnung_id AND n.erstellt_am > klaerfall_links.erstellt_am)
  RETURNING token, rechnung_id, empfaenger
), ent AS (
  INSERT INTO app.entscheidungen (rechnung_id, art, begruendung, entschieden_von, token)
  SELECT rechnung_id, $2, NULLIF(trim($3), ''), empfaenger, token FROM link
  RETURNING id, rechnung_id, entschieden_von
), kor AS (
  UPDATE app.extraktionsfelder e
  SET korrigierter_wert = k.wert, korrigiert_von = ent.entschieden_von, korrigiert_am = now()
  FROM ent, jsonb_to_recordset($4::jsonb) AS k(id bigint, feld text, wert text)
  WHERE e.id = k.id AND e.rechnung_id = ent.rechnung_id
  RETURNING e.id, e.pos_nr, e.feld, e.wert AS gelesen, k.wert AS korrigiert
), nach AS (
  INSERT INTO app.lieferantennachrichten (entscheidung_id, empfaenger, betreff, entwurf, modellversion)
  SELECT ent.id, coalesce(n.empfaenger, ''), n.betreff, n.entwurf, n.modellversion
  FROM ent, jsonb_to_record(CASE WHEN jsonb_typeof($5::jsonb) = 'object' THEN $5::jsonb ELSE '{}'::jsonb END)
       AS n(empfaenger text, betreff text, entwurf text, modellversion text)
  WHERE jsonb_typeof($5::jsonb) = 'object'
  RETURNING id, empfaenger, betreff, entwurf
), re AS (
  UPDATE app.rechnungen
  SET status = CASE WHEN $2 = 'ablehnung' THEN 'abgelehnt' ELSE status END,
      verarbeitung = 'manuell', aktualisiert_am = now()
  WHERE id = (SELECT rechnung_id FROM ent)
  RETURNING id, dokument_hash
), au AS (
  INSERT INTO app.audit_log (rechnung_id, schritt, akteur, ergebnis, details, version, dokument_hash)
  SELECT re.id, 'entscheidung', ent.entschieden_von, $2,
         jsonb_build_object('entscheidung_id', ent.id, 'begruendung', NULLIF(trim($3), ''),
                            'token_kurz', left($1, 8),
                            'korrekturen', (SELECT coalesce(jsonb_agg(to_jsonb(kor)), '[]'::jsonb) FROM kor),
                            'nachricht_id', (SELECT id FROM nach)),
         'w2-v1', re.dokument_hash
  FROM re, ent
  RETURNING 1
)
SELECT
  (SELECT count(*) FROM link) = 1         AS gespeichert,
  $2                                      AS art,
  (SELECT rechnung_id FROM ent)           AS rechnung_id,
  (SELECT id FROM ent)                    AS entscheidung_id,
  (SELECT entschieden_von FROM ent)       AS entschieden_von,
  (SELECT count(*) FROM kor)              AS korrigiert,
  (SELECT id FROM nach)                   AS nachricht_id,
  (SELECT empfaenger FROM nach)           AS empfaenger,
  (SELECT betreff FROM nach)              AS betreff,
  (SELECT entwurf FROM nach)              AS entwurf,
  (SELECT count(*) FROM au)               AS protokolliert,
  CASE WHEN (SELECT count(*) FROM link) = 1 THEN NULL
       ELSE 'Die Entscheidung wurde nicht gespeichert, weil der Link bereits verwendet wurde oder abgelaufen ist.' END AS meldung;
