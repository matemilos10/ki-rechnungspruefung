-- H2, Knoten "Klärfälle laden" (Postgres, DB wissen_pflege, Settings: Always Output Data an)
-- Liest abgeschlossene Klärfälle (Rechnung gebucht oder abgelehnt, letzte Entscheidung)
-- als Abschnitte für kb_klaerung. Ohne Namen der entscheidenden Person (G17):
-- wissen_pflege darf die Spalte entschieden_von gar nicht lesen.
-- Befunde: die des letzten Prüfdurchlaufs vor der Entscheidung.
SELECT jsonb_build_object(
  'text',
    'Abgeschlossener Klärfall: Rechnung ' || coalesce(r.rechnungsnummer, r.dateiname)
    || coalesce(' von Lieferant ' || r.lieferanten_nr, '')
    || coalesce(' mit Bestellung ' || r.bestell_nr, ' ohne Bestellbezug') || '. '
    || 'Befunde: ' || coalesce(b.befunde, 'keine gespeichert') || '. '
    || 'Entscheidung: ' || e.art || ' am ' || to_char(e.entschieden_am, 'DD.MM.YYYY') || '. '
    || 'Begründung: ' || coalesce(e.begruendung, 'keine') || '. '
    || 'Ergebnis: Rechnung ' || r.status || '.',
  'metadata', jsonb_build_object(
    'chunk_id', 'klaerfall-' || e.id,
    'fundstelle', 'Abgeschlossener Klärfall vom ' || to_char(e.entschieden_am, 'DD.MM.YYYY')
                  || ' (Rechnung ' || coalesce(r.rechnungsnummer, r.dateiname) || ')',
    'quelle', 'Abgeschlossene Klärfälle',
    'stand', to_char(now(), 'DD.MM.YYYY'))
) AS abschnitt
FROM app.entscheidungen e
JOIN app.rechnungen r ON r.id = e.rechnung_id
LEFT JOIN LATERAL (
  SELECT string_agg(p.pruefung || coalesce(' (' || (p.details->>'befund') || ')', ''), '; ' ORDER BY p.id) AS befunde
  FROM app.pruefergebnisse p
  WHERE p.rechnung_id = r.id AND p.status <> 'OK'
    AND p.details->>'durchlauf_id' = (SELECT q.details->>'durchlauf_id' FROM app.pruefergebnisse q
                                       WHERE q.rechnung_id = r.id AND q.geprueft_am <= e.entschieden_am
                                       ORDER BY q.id DESC LIMIT 1)
) b ON true
WHERE r.status IN ('gebucht', 'abgelehnt')
  AND e.id = (SELECT max(x.id) FROM app.entscheidungen x WHERE x.rechnung_id = e.rechnung_id)
ORDER BY e.id;
