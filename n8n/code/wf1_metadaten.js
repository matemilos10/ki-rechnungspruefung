// Workflow 1, Knoten "Metadaten" (Mode: Run Once for All Items)
// Führt beide Wege (mit und ohne Textprüfung) zusammen und gibt Daten und
// Datei unverändert weiter. Die folgenden Knoten beziehen sich auf diesen Knoten.
return $input.all().map((eintrag, i) => ({
  json: eintrag.json,
  binary: eintrag.binary,
  pairedItem: { item: i },
}));
