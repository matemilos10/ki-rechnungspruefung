// Workflow 2, Knoten "Korrektur lesen" (Mode: Run Once for Each Item)
// Ordnet die Auswahl den Zeilen in app.extraktionsfelder zu und bringt die
// Werte in die gespeicherte Schreibweise (Beträge mit Punkt, Datum JJJJ-MM-TT).
const v = $('Korrektur vorbereiten').item.json;
const BETRAG = ['netto', 'steuer', 'brutto', 'einzelpreis', 'menge', 'steuersatz'];
const DATUM = ['rechnungsdatum', 'leistungsdatum', 'faellig_am'];
function normal(feld, w) {
  let s = String(w ?? '').trim();
  if (BETRAG.includes(feld)) {
    s = s.replace(/[€%\s]/g, '').replace(/EUR/i, '');
    if (/,\d{1,3}$/.test(s)) s = s.replace(/\./g, '').replace(',', '.');   // 1.234,56 -> 1234.56
    else s = s.replace(/,/g, '');                                           // 1,234.56 -> 1234.56
    if (isNaN(Number(s))) throw new Error(`Kein gültiger Zahlenwert für ${feld}: ${w}`);
  }
  if (DATUM.includes(feld)) {
    const m = s.match(/^(\d{1,2})\.(\d{1,2})\.(\d{2,4})$/);
    if (m) s = `${m[3].length === 2 ? '20' + m[3] : m[3]}-${m[2].padStart(2, '0')}-${m[1].padStart(2, '0')}`;
    if (!/^\d{4}-\d{2}-\d{2}$/.test(s)) throw new Error(`Kein gültiges Datum für ${feld}: ${w}`);
  }
  if (['lieferant_iban', 'lieferant_ust_idnr', 'lieferant_bic'].includes(feld)) s = s.replace(/\s/g, '').toUpperCase();
  return s;
}
const korrekturen = [];
for (let i = 1; i <= 3; i++) {
  const label = $json[`feld_${i}`] ?? $json[`Feld ${i}`];
  const a = v.auswahl.find((x) => x.label === label);
  if (!a) continue;   // "keine weitere Korrektur" oder leer
  korrekturen.push({ id: a.id, feld: a.feld, wert: normal(a.feld, $json[`wert_${i}`] ?? $json[`Richtiger Wert ${i}`]) });
}
if (!korrekturen.length) throw new Error('Keine Korrektur angegeben');
return { json: { token: v.token, rechnung_id: v.rechnung_id, art: 'korrektur', begruendung: v.begruendung, korrekturen } };
