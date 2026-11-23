// H1, Knoten "Zuordnung übernehmen" (Mode: Run Once for Each Item)
// Prüft den Vorschlag von Claude und übernimmt nur sichere, widerspruchsfreie
// Zuordnungen (Sicherheit hoch, Bestellposition frei und nur einmal vergeben).
// Alles andere bleibt offen und führt im Abgleich zum Befund
// "Positionen nicht zugeordnet" (Klärfall). Das Modell entscheidet nichts:
// es schlägt nur vor, der Abgleich mit Menge und Preis folgt danach per Regel.
const r = $('Feste Prüfregeln').item.json;
const anfrage = $('Anfrage Zuordnung').item.json;
const antwort = $json;
const SCHWELLE = Number(r.parameter?.konfidenzschwelle ?? 0.9);
const SKALA = { hoch: 0.95, mittel: 0.7, niedrig: 0.3 };

let vorschlaege = [];
let fehler = null;
try {
  const text = (antwort.content ?? []).find((b) => b.type === 'text')?.text;
  // 0 bedeutet: keine passende Bestellposition
  vorschlaege = (JSON.parse(text).zuordnungen ?? []).map((v) => ({ ...v, bestellposition_id: v.bestellposition_id || null }));
} catch (e) {
  fehler = 'Antwort nicht lesbar';
}

const offen = new Set(anfrage.eingabe.offene_rechnungspositionen.map((p) => p.pos_nr));
const frei = new Set(anfrage.eingabe.freie_bestellpositionen.map((b) => b.bestellposition_id));
const anzahl = {};
for (const v of vorschlaege) if (v.bestellposition_id) anzahl[v.bestellposition_id] = (anzahl[v.bestellposition_id] ?? 0) + 1;

const zuordnungen = r.zuordnungen.map((z) => {
  if (z.bestellposition_id) return z;
  const v = vorschlaege.find((x) => x.pos_nr === z.pos_nr && offen.has(x.pos_nr));
  if (!v || !v.bestellposition_id) return { ...z, begruendung: `per Regel nicht zuordenbar; Sprachmodell: ${v?.begruendung ?? fehler ?? 'kein Vorschlag'}` };
  const konfidenz = SKALA[v.sicherheit] ?? 0.3;
  let grund = null;
  if (!frei.has(v.bestellposition_id)) grund = 'vorgeschlagene Bestellposition nicht frei oder unbekannt';
  else if (anzahl[v.bestellposition_id] > 1) grund = 'Bestellposition mehrfach vorgeschlagen';
  else if (konfidenz < SCHWELLE) grund = `Sicherheit ${v.sicherheit}`;
  if (grund) {
    return { ...z, vorschlag: { bestellposition_id: v.bestellposition_id, sicherheit: v.sicherheit },
      begruendung: `per Regel nicht zuordenbar; Vorschlag des Sprachmodells nicht übernommen (${grund}): ${v.begruendung}` };
  }
  return { pos_nr: z.pos_nr, bestellposition_id: v.bestellposition_id, methode: 'sprachmodell', konfidenz, begruendung: v.begruendung };
});

return {
  json: {
    ...r,
    zuordnungen,
    zuordnung_sprachmodell: {
      akteur: `sprachmodell:${antwort.model ?? anfrage.modell}`,
      version: anfrage.version,
      uebernommen: zuordnungen.filter((z) => z.methode === 'sprachmodell').map((z) => z.pos_nr),
      nicht_uebernommen: zuordnungen.filter((z) => !z.bestellposition_id).map((z) => z.pos_nr),
      vorschlaege,
      fehler,
      stop_reason: antwort.stop_reason ?? null,
      tokens_ein: antwort.usage?.input_tokens ?? null,
      tokens_aus: antwort.usage?.output_tokens ?? null,
      effort: 'low',
    },
  },
};
