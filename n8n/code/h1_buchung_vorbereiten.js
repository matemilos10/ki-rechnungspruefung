// H1, Knoten "Buchung vorbereiten" (Mode: Run Once for Each Item)
// Stellt die Daten für POST /rpc/rechnung_buchen zusammen. Wird erreicht,
// wenn die Prüfung keinen Befund ergeben hat oder eine Person die Rechnung
// im Formular (Workflow 2) freigegeben hat.
const r = $('Konfidenz bewerten').item.json;
let freigabe = false;
try { freigabe = $('When Executed by Another Workflow').first().json.freigabe === true; } catch (e) { /* Aufruf ohne Freigabe */ }
const w = (f) => r.kopf?.[f]?.wert ?? null;
const zahl = (x) => (x === null || x === undefined || x === '' ? null : Number(x));
const rund2 = (x) => Math.round((x + Number.EPSILON) * 100) / 100;

const brutto = zahl(w('brutto'));
// Kleinbetragsrechnung ohne Nettobetrag: Netto aus den Positionen (geprüft in "rechnerisch")
const nettoPositionen = rund2((r.positionen ?? []).reduce((a, p) => a + (zahl(p.netto?.wert) ?? 0), 0));
const netto = zahl(w('netto')) ?? nettoPositionen;
const steuer = zahl(w('steuer')) ?? rund2(brutto - netto);   // ohne Gesamtsteuer: Brutto − Netto (geprüft in "rechnerisch")
const korrigiert = [...Object.values(r.kopf ?? {}), ...(r.positionen ?? []).flatMap((p) => Object.values(p))]
  .some((f) => f && typeof f === 'object' && f.korrigiert);

return {
  json: {
    rechnung_id: r.rechnung_id,
    durchlauf_id: r.durchlauf_id,
    verarbeitung: korrigiert || freigabe ? 'manuell' : 'automatisch',   // nach Korrektur oder Freigabe war ein Mensch beteiligt
    freigabe,
    buchung: {
      lieferanten_nr: r.lieferant?.lieferanten_nr ?? '',   // unbekannter Lieferant: ERP lehnt die Buchung ab
      bestell_nr: w('bestell_nr'),
      rechnungsnummer: w('rechnungsnummer'),
      rechnungsdatum: w('rechnungsdatum'),
      netto, steuer, brutto,
      faellig_am: w('faellig_am'),
      waehrung: w('waehrung') ?? 'EUR',
      archiv_id: r.archiv_pfad,
      positionen: (r.positionen ?? []).map((p) => ({
        pos_nr: p.pos_nr,
        bestellposition_id: (r.zuordnungen ?? []).find((z) => z.pos_nr === p.pos_nr)?.bestellposition_id ?? null,
        menge: zahl(p.menge?.wert),
        einzelpreis: zahl(p.einzelpreis?.wert),
        steuersatz: zahl(p.steuersatz?.wert),
      })),
    },
  },
};
