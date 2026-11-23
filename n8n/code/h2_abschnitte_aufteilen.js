// H2, Knoten "Abschnitte aufteilen" (Mode: Run Once for All Items)
// Macht aus der hochgeladenen Datei kb_steuerrecht.json einen Eintrag je Abschnitt.
// Prüft vorab, dass jeder Abschnitt Text, chunk_id und Fundstelle hat (Regel 6).
const abschnitte = $('JSON auslesen').first().json.data;
if (!Array.isArray(abschnitte) || abschnitte.length === 0) throw new Error('Datei enthält keine Abschnitte');

const ids = new Set();
for (const a of abschnitte) {
  const m = a.metadata ?? {};
  if (!a.text || !m.chunk_id || !m.fundstelle) throw new Error(`Abschnitt unvollständig: ${JSON.stringify(a).slice(0, 200)}`);
  if (ids.has(m.chunk_id)) throw new Error(`chunk_id doppelt: ${m.chunk_id}`);
  ids.add(m.chunk_id);
}
return abschnitte.map((a) => ({ json: { text: a.text, metadata: a.metadata } }));
