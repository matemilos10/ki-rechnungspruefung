-- Workflow 2, Knoten "Ergebnis lesen" (Postgres, DB pruefprozess, Query Batching: Independently)
-- Liest nach dem erneuten Durchlauf von H1 den Stand der Rechnung für die Abschlussseite.
-- Parameter 1 rechnung_id, Parameter 2 art
SELECT r.status, r.erp_beleg_nr,
  CASE
    WHEN r.status = 'gebucht' THEN
      'Die Rechnung wurde gebucht (Beleg ' || r.erp_beleg_nr || '). Vielen Dank.'
    WHEN r.status = 'in_klaerung' AND $2 = 'korrektur' THEN
      'Die Korrektur wurde gespeichert und die Rechnung neu geprüft. Es sind weiterhin Punkte offen. Sie erhalten dazu eine neue Klärfall-Mail mit einem neuen Link.'
    WHEN r.status = 'in_klaerung' THEN
      'Die Freigabe wurde gespeichert, die Buchung im ERP ist aber fehlgeschlagen. Sie erhalten dazu eine neue Klärfall-Mail.'
    ELSE 'Die Entscheidung wurde gespeichert. Status der Rechnung: ' || r.status || '.'
  END AS meldung
FROM app.rechnungen r
WHERE r.id = $1::uuid;
