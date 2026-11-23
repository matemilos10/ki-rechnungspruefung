// H1, Knoten "Lieferant zuordnen" (Mode: Run Once for Each Item)
// Feste Regel: zuerst über die USt-IdNr., sonst über die IBAN.
// Name oder Anschrift werden nicht verwendet (zu unsicher).
const r = $('Angaben ordnen').item.json;
const kontext = $json;   // Antwort der ERP-Schnittstelle (rpc/rechnungskontext)
const kandidaten = kontext.lieferanten ?? [];
const iban = String(r.anfrage_erp.iban ?? '').replace(/\s/g, '').toUpperCase();

let lieferant = null;
let methode = null;
const perUst = kandidaten.filter((k) => k.treffer_ust_idnr);
if (perUst.length === 1) {
  lieferant = perUst[0];
  methode = 'ust_idnr';
} else if (iban) {
  const perIban = kandidaten.filter((k) =>
    (k.bankverbindungen ?? []).some((b) => String(b.iban).replace(/\s/g, '').toUpperCase() === iban));
  if (perIban.length === 1) {
    lieferant = perIban[0];
    methode = 'iban';
  }
}

let ergebnis;
if (!lieferant) {
  ergebnis = { pruefung: 'lieferant', status: 'FEHLER', details: {
    befund: 'Lieferant unbekannt', grund: 'weder USt-IdNr. noch IBAN passen eindeutig zu einem Lieferanten im Stamm',
    ist: { ust_idnr: r.anfrage_erp.ust_idnr, iban: r.anfrage_erp.iban }, kandidaten: kandidaten.length } };
} else if (lieferant.gesperrt) {
  ergebnis = { pruefung: 'lieferant', status: 'FEHLER', details: {
    befund: 'Lieferant gesperrt', lieferanten_nr: lieferant.lieferanten_nr, name: lieferant.name, methode } };
} else {
  ergebnis = { pruefung: 'lieferant', status: 'OK', details: {
    lieferanten_nr: lieferant.lieferanten_nr, name: lieferant.name, methode } };
}

return {
  json: {
    ...r,
    lieferant,
    zuordnung: methode,
    bestellung: kontext.bestellung ?? null,
    ergebnisse: [ergebnis],
  },
};
