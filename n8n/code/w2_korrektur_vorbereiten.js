// Workflow 2, Knoten "Korrektur vorbereiten" (Mode: Run Once for Each Item)
// Baut Seite "Korrektur": bis zu drei Felder mit dem richtigen Wert.
// Zur Auswahl stehen alle gelesenen Angaben mit ihrem aktuellen Wert.
const l = $('Link prüfen').item.json;
const NAMEN = {
  rechnungsnummer: 'Rechnungsnummer', rechnungsdatum: 'Rechnungsdatum', leistungsdatum: 'Leistungsdatum',
  bestell_nr: 'Bestellnummer', waehrung: 'Währung', lieferant_name: 'Name des Lieferanten',
  lieferant_strasse: 'Straße des Lieferanten', lieferant_plz: 'PLZ des Lieferanten', lieferant_ort: 'Ort des Lieferanten',
  lieferant_ust_idnr: 'USt-IdNr. des Lieferanten', lieferant_iban: 'IBAN', lieferant_bic: 'BIC',
  empfaenger_name: 'Name des Rechnungsempfängers', netto: 'Nettobetrag', steuer: 'Steuerbetrag', brutto: 'Bruttobetrag',
  faellig_am: 'Fälligkeit', artikel_nr: 'Artikelnummer', bezeichnung: 'Bezeichnung', menge: 'Menge', einheit: 'Einheit',
  einzelpreis: 'Einzelpreis', steuersatz: 'Steuersatz',
};
const auswahl = (l.felder ?? []).map((f) => ({
  id: f.id,
  feld: f.feld,
  label: `${f.pos_nr ? `Position ${f.pos_nr}: ` : ''}${NAMEN[f.feld] ?? f.feld} (bisher: ${f.wert === null || f.wert === '' ? 'leer' : String(f.wert).slice(0, 60)})`,
}));
const KEINE = '– keine weitere Korrektur –';
const felder = [{ fieldType: 'html', elementName: 'hinweis',
  html: '<p>Korrigieren Sie nur Werte, die falsch gelesen wurden. Inhaltliche Fehler der Rechnung bitte ablehnen.<br>Beträge mit Komma oder Punkt (z. B. 1.234,56), Datum als TT.MM.JJJJ.</p>' }];
for (let i = 1; i <= 3; i++) {
  felder.push({ fieldLabel: `Feld ${i}`, fieldName: `feld_${i}`, fieldType: 'dropdown', requiredField: i === 1,
    fieldOptions: { values: [...(i > 1 ? [KEINE] : []), ...auswahl.map((a) => a.label)].map((o) => ({ option: o })) } });
  felder.push({ fieldLabel: `Richtiger Wert ${i}`, fieldName: `wert_${i}`, fieldType: 'text', requiredField: i === 1 });
}
return { json: { ...$json, auswahl, formular: felder } };
