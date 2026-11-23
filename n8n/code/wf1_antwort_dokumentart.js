// Workflow 1, Knoten "Antwort Dokumentart" (Mode: Run Once for Each Item)
// Wertet die Antwort von Claude aus. Ist sie unbrauchbar, wird das Dokument
// als "sonstiges" behandelt und geht damit an einen Menschen.
const vorher = $('Anfrage Dokumentart').item.json;
const antwort = $json;
let daten = null;
let fehler = null;
try {
  const text = (antwort.content ?? []).find((b) => b.type === 'text')?.text;
  daten = JSON.parse(text);
} catch (e) {
  fehler = 'Antwort nicht lesbar';
}
const erlaubt = ['rechnung', 'rechnungskorrektur', 'mahnung', 'sonstiges'];
const art = String(daten?.dokumentart ?? '').toLowerCase();
if (!fehler && !erlaubt.includes(art)) fehler = 'unbekannte Dokumentart';

const { anfrage, ...rest } = vorher;   // die Anfrage mit der Datei nicht weitertragen
return {
  json: {
    ...rest,
    dokumentart: fehler ? 'sonstiges' : art,
    akteur: `sprachmodell:${antwort.model ?? vorher.modell}`,
    begruendung: fehler ? `${fehler}, zur manuellen Prüfung` : daten.begruendung,
    details: {
      versteckte_anweisung: daten?.versteckte_anweisung ?? null,
      stop_reason: antwort.stop_reason ?? null,
      tokens_ein: antwort.usage?.input_tokens ?? null,
      tokens_aus: antwort.usage?.output_tokens ?? null,
      effort: 'low',
      fehler,
    },
  },
};
