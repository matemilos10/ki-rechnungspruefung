// Workflow 2, Knoten "Entscheidung lesen" (Mode: Run Once for Each Item)
// Übersetzt die Auswahl aus Seite 1 in die Werte von app.entscheidungen.art.
const l = $('Link prüfen').item.json;
const auswahl = String($json.entscheidung ?? $json.Entscheidung ?? '').trim();
const art = { Freigeben: 'freigabe', 'Bestätigen': 'freigabe', Korrigieren: 'korrektur', Ablehnen: 'ablehnung' }[auswahl];
if (!art) throw new Error(`Unbekannte Entscheidung: ${auswahl}`);
return {
  json: {
    token: l.token,
    rechnung_id: l.rechnung_id,
    art,
    begruendung: String($json.begruendung ?? $json['Begründung'] ?? '').trim(),
  },
};
