// Workflow 1, Knoten "Textebene prüfen" (Mode: Run Once for Each Item)
// Eine PDF ohne eingebettetes XML gilt als "pdf", wenn sich Text auslesen
// lässt, sonst als "scan" (nur Bild, ohne Textebene).
const MINDESTZEICHEN = 30;
const text = String($json.text ?? '').replace(/\s+/g, ' ').trim();
const vorher = $('Datei analysieren').item;
const hatText = text.length >= MINDESTZEICHEN;
return {
  json: { ...vorher.json, format: hatText ? 'pdf' : 'scan', text: hatText ? text : null },
  binary: vorher.binary,
};
