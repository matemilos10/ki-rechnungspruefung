// Workflow 1, Knoten "Datei für Auslesen" (Mode: Run Once for Each Item)
// Holt die Datei wieder an den Eintrag, weil die Knoten dazwischen sie nicht weitergeben.
return {
  json: $('Dokumentart').item.json,
  binary: $('Datei bereitstellen').item.binary,
};
