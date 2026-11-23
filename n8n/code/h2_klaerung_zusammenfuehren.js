// H2, Knoten "Klärung zusammenführen" (Mode: Run Once for All Items)
// Führt die Abschnitte aus der hochgeladenen Datei (Prüfrichtlinien, Anleitung)
// und die abgeschlossenen Klärfälle aus der Datenbank zusammen und prüft,
// dass jeder Abschnitt Text, chunk_id und Fundstelle hat.
const datei = $('JSON auslesen').first().json.data ?? [];
const faelle = $('Klärfälle laden').all().map((i) => i.json.abschnitt).filter(Boolean);
const alle = [...datei, ...faelle];
if (!datei.length) throw new Error('Die Datei enthält keine Abschnitte (kb_klaerung_dokumente.json hochladen)');
const ids = new Set();
for (const a of alle) {
  const m = a.metadata ?? {};
  if (!a.text || !m.chunk_id || !m.fundstelle) throw new Error(`Abschnitt unvollständig: ${JSON.stringify(a).slice(0, 200)}`);
  if (ids.has(m.chunk_id)) throw new Error(`chunk_id doppelt: ${m.chunk_id}`);
  ids.add(m.chunk_id);
}
return alle.map((a) => ({ json: { text: a.text, metadata: a.metadata } }));
