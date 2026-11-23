// H1, Knoten "Angaben ordnen" (Mode: Run Once for Each Item)
// Ordnet die gespeicherten Felder in Kopf und Positionen.
const felder = $json.felder ?? [];
const kopf = {};
const positionen = {};
for (const f of felder) {
  const eintrag = { wert: f.wert, konfidenz: Number(f.konfidenz), quelle: f.quelle, korrigiert: f.korrigiert, id: f.id, fundstelle: f.fundstelle ?? null };
  if (f.pos_nr === 0) kopf[f.feld] = eintrag;
  else (positionen[f.pos_nr] ??= { pos_nr: f.pos_nr })[f.feld] = eintrag;
}
const wert = (feld) => kopf[feld]?.wert ?? null;
return {
  json: {
    ...$json,
    felder: undefined,
    kopf,
    positionen: Object.values(positionen).sort((a, b) => a.pos_nr - b.pos_nr),
    // für den Aufruf der ERP-Schnittstelle
    anfrage_erp: {
      ust_idnr: wert('lieferant_ust_idnr'),
      iban: wert('lieferant_iban'),
      bestell_nr: wert('bestell_nr'),
    },
  },
};
