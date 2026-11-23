-- Workflow 2, Knoten "Link prüfen" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Prüft den Token aus dem Link (existiert, gültig, unbenutzt, Rechnung noch in Klärung)
-- Nur der neueste Link einer Rechnung gilt (nach einer Korrektur entsteht ein neuer).
-- und lädt alles, was das Formular anzeigt. Liefert immer genau eine Zeile.
-- Der Link wird hier noch NICHT als verwendet markiert, sondern erst beim Speichern
-- der Entscheidung (so bleibt er nutzbar, wenn jemand das Formular abbricht).
-- Parameter 1 token
SELECT
  y.*,
  CASE y.link_status
    WHEN 'gueltig'    THEN NULL
    WHEN 'unbekannt'  THEN 'Dieser Link ist ungültig. Bitte verwenden Sie den Link aus der Klärfall-Mail.'
    WHEN 'verwendet'  THEN 'Zu dieser Rechnung wurde über diesen Link bereits entschieden. Jeder Link kann nur einmal verwendet werden.'
    WHEN 'abgelaufen' THEN 'Dieser Link ist abgelaufen. Bitte wenden Sie sich an die Kreditorenbuchhaltung.'
    WHEN 'ersetzt'    THEN 'Zu dieser Rechnung gibt es eine neuere Klärfall-Mail. Bitte verwenden Sie den Link aus der neuesten Mail.'
    ELSE 'Diese Rechnung ist nicht mehr in Klärung (Status ' || y.rechnung_status || ').'
  END AS meldung
FROM (
  SELECT
    x.t AS token,
    CASE
      WHEN l.token IS NULL            THEN 'unbekannt'
      WHEN l.verwendet_am IS NOT NULL THEN 'verwendet'
      WHEN l.gueltig_bis < now()      THEN 'abgelaufen'
      WHEN EXISTS (SELECT 1 FROM app.klaerfall_links n
                    WHERE n.rechnung_id = l.rechnung_id AND n.erstellt_am > l.erstellt_am) THEN 'ersetzt'
      WHEN r.status <> 'in_klaerung'  THEN 'erledigt'
      ELSE 'gueltig'
    END AS link_status,
    l.rechnung_id, l.empfaenger, l.zweck, l.gueltig_bis,
    r.status AS rechnung_status, r.dateiname, r.format, r.archiv_pfad, r.lieferanten_nr,
    -- Befunde so, wie sie in der Klärfall-Mail standen
    (SELECT a.details->>'befundtext' FROM app.audit_log a
      WHERE a.rechnung_id = r.id AND a.schritt = 'klaerfall_mail'
      ORDER BY a.id DESC LIMIT 1) AS befundtext,
    -- Ersatz, falls die Mail keinen befundtext enthält: Befunde des letzten Prüfdurchlaufs
    (SELECT jsonb_agg(jsonb_build_object('pruefung', p.pruefung, 'status', p.status, 'befund', p.details->>'befund') ORDER BY p.id)
       FROM app.pruefergebnisse p
      WHERE p.rechnung_id = r.id AND p.status <> 'OK'
        AND p.details->>'durchlauf_id' = (SELECT q.details->>'durchlauf_id' FROM app.pruefergebnisse q
                                           WHERE q.rechnung_id = r.id ORDER BY q.id DESC LIMIT 1)) AS befunde,
    -- aktuelle Werte je Feld (korrigierter Wert vor gelesenem Wert)
    (SELECT jsonb_agg(f ORDER BY f.pos_nr, f.feld) FROM (
       SELECT DISTINCT ON (e.pos_nr, e.feld) e.id, e.pos_nr, e.feld,
              coalesce(e.korrigierter_wert, e.wert) AS wert, e.konfidenz
         FROM app.extraktionsfelder e
        WHERE e.rechnung_id = r.id
        ORDER BY e.pos_nr, e.feld, e.id DESC) f) AS felder
  FROM (SELECT $1::text AS t) x
  LEFT JOIN app.klaerfall_links l ON l.token = x.t
  LEFT JOIN app.rechnungen r ON r.id = l.rechnung_id
) y;
