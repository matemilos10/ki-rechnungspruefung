-- H1, Knoten "Ergebnisse speichern" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Speichert in einem Schritt: alle Prüfergebnisse, die Positionszuordnungen,
-- den Vermerk "bestätigt" je Feld (in begruendung), die Kopfangaben der
-- Rechnung und einen Eintrag im Audit-Log.
WITH erg AS (
  INSERT INTO app.pruefergebnisse (rechnung_id, pruefung, status, details, regelversion)
  SELECT $1::uuid, x.pruefung, x.status, x.details || jsonb_build_object('durchlauf_id', $2::text), $3
  FROM jsonb_to_recordset($4::jsonb) AS x(pruefung text, status text, details jsonb)
  RETURNING 1
), zu AS (
  INSERT INTO app.positionszuordnungen (rechnung_id, pos_nr, bestellposition_id, methode, konfidenz, begruendung)
  SELECT $1::uuid, z.pos_nr, z.bestellposition_id, z.methode, z.konfidenz, z.begruendung
  FROM jsonb_to_recordset($5::jsonb) AS z(pos_nr int, bestellposition_id int, methode text, konfidenz numeric, begruendung text)
  RETURNING 1
), bf AS (
  UPDATE app.extraktionsfelder e
  SET begruendung = concat_ws('; ',
        nullif(regexp_replace(coalesce(e.begruendung, ''), '(; )?bestätigt: [^;]*', '', 'g'), ''),
        'bestätigt: ' || b.quelle)
  FROM jsonb_to_recordset($6::jsonb) AS b(pos_nr int, feld text, quelle text)
  WHERE e.rechnung_id = $1::uuid AND e.pos_nr = b.pos_nr AND e.feld = b.feld
  RETURNING 1
), re AS (
  UPDATE app.rechnungen
  SET lieferanten_nr  = NULLIF($7, ''),
      rechnungsnummer = NULLIF($8, ''),
      bestell_nr      = NULLIF($9, ''),
      waehrung        = COALESCE(NULLIF(upper($10), '')::char(3), waehrung),
      aktualisiert_am = now()
  WHERE id = $1::uuid
  RETURNING id, dokument_hash
)
INSERT INTO app.audit_log (rechnung_id, schritt, akteur, ergebnis, details, version, dokument_hash)
SELECT re.id, 'pruefung', 'regel', $11,
       jsonb_build_object('durchlauf_id', $2::text, 'befunde', $12::jsonb,
                          'ergebnisse', (SELECT count(*) FROM erg),
                          'zuordnungen', (SELECT count(*) FROM zu),
                          'bestaetigt', (SELECT count(*) FROM bf)),
       $3, re.dokument_hash
FROM re
RETURNING rechnung_id;
