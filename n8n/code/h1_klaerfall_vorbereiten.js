// H1, Knoten "Klärfall vorbereiten" (Mode: Run Once for Each Item)
// Bestimmt Empfänger und Zweck des Formular-Links und stellt die Befunde
// für die Klärfall-Mail zusammen. Rechnungen ohne Bestellbezug gehen an die
// zuständige Person aus app.zustaendigkeiten (ersatzweise an die
// Kreditorenbuchhaltung) und dienen dann der Bestätigung des Inhalts.
const KREDITORENBUCHHALTUNG = 'kreditorenbuchhaltung@beispiel-handels.de';

const r = $('Konfidenz bewerten').item.json;
let buchungsfehler = null;
try { buchungsfehler = $('Buchung auswerten').item.json.fehler ?? null; } catch (e) { /* Weg ohne Buchungsversuch */ }

const ergebnisse = [...r.ergebnisse];
if (buchungsfehler) ergebnisse.push({ pruefung: 'buchung', status: 'FEHLER', details: { befund: 'Buchung im ERP fehlgeschlagen', ...buchungsfehler } });
const befunde = ergebnisse.filter((e) => e.status !== 'OK');
// Bestätigung durch den Fachbereich nur, wenn der Lieferant bekannt ist; bei unbekanntem
// Lieferanten entscheidet die Kreditorenbuchhaltung (Lieferant zuerst anlegen oder ablehnen)
const ohneBestellbezug = !!r.lieferant?.lieferanten_nr
  && befunde.some((e) => e.pruefung === 'bestellbezug' && e.details?.ohne_bestellbezug);

return {
  json: {
    rechnung_id: r.rechnung_id,
    durchlauf_id: r.durchlauf_id,
    archiv_pfad: r.archiv_pfad,
    dateiname: r.dateiname,
    lieferanten_nr: r.lieferant?.lieferanten_nr ?? '',
    ohne_bestellbezug: ohneBestellbezug,
    ersatz_empfaenger: KREDITORENBUCHHALTUNG,
    befunde,
    rechnung: {
      lieferant: r.lieferant?.name ?? r.kopf?.lieferant_name?.wert ?? 'unbekannt',
      lieferanten_nr: r.lieferant?.lieferanten_nr ?? null,
      rechnungsnummer: r.kopf?.rechnungsnummer?.wert ?? null,
      rechnungsdatum: r.kopf?.rechnungsdatum?.wert ?? null,
      brutto: r.kopf?.brutto?.wert ?? null,
      waehrung: r.kopf?.waehrung?.wert ?? 'EUR',
      bestell_nr: r.kopf?.bestell_nr?.wert ?? null,
      format: r.format,
    },
  },
};
