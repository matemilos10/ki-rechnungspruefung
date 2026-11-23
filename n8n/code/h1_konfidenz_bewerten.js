// H1, Knoten "Konfidenz bewerten" (Mode: Run Once for Each Item)
// N6: Befund für jedes benötigte Feld, das weder aus der E-Rechnung stammt,
// noch korrigiert, noch durch eine unabhängige Quelle bestätigt ist und
// eine Konfidenz unter der Schwelle (0,90) hat. Benötigt sind nur Felder,
// deren Wert eine Prüfung oder die Buchung beeinflusst (Abweichung 17).
const r = $json;
const SCHWELLE = Number(r.parameter?.konfidenzschwelle ?? 0.9);
const KOPF = ['rechnungsnummer', 'rechnungsdatum', 'leistungsdatum', 'bestell_nr', 'waehrung',
  'lieferant_ust_idnr', 'lieferant_iban', 'netto', 'steuer', 'brutto'];
const POSITION = ['bezeichnung', 'menge', 'einzelpreis', 'steuersatz', 'netto'];

const unsicher = [];
const pruefe = (pos_nr, feld, eintrag) => {
  if (!eintrag || eintrag.wert === null || String(eintrag.wert).trim() === '') return;  // fehlt: Pflichtangaben
  if (eintrag.quelle === 'e-rechnung' || eintrag.korrigiert) return;                  // 1,0 bzw. gesichert
  if (r.bestaetigt?.[`${pos_nr}|${feld}`]) return;                                     // bestätigt
  if (Number(eintrag.konfidenz) < SCHWELLE) {
    unsicher.push({ pos_nr, feld, wert: eintrag.wert, konfidenz: Number(eintrag.konfidenz), fundstelle: eintrag.fundstelle ?? null });
  }
};
KOPF.forEach((f) => pruefe(0, f, r.kopf?.[f]));
(r.positionen ?? []).forEach((pos) => POSITION.forEach((f) => pruefe(pos.pos_nr, f, pos[f])));

const ergebnisse = [...r.ergebnisse,
  unsicher.length
    ? { pruefung: 'konfidenz', status: 'WARNUNG', details: { befund: 'Angaben unsicher gelesen', schwelle: SCHWELLE, felder: unsicher } }
    : { pruefung: 'konfidenz', status: 'OK', details: { schwelle: SCHWELLE, bestaetigt: Object.keys(r.bestaetigt ?? {}).length } }];

const befunde = ergebnisse.filter((e) => e.status !== 'OK').map((e) => e.pruefung);
const wert = (f) => r.kopf?.[f]?.wert ?? null;

return {
  json: {
    ...r,
    ergebnisse,
    befunde,
    speichern: {
      rechnung_id: r.rechnung_id,
      durchlauf_id: r.durchlauf_id,
      regelversion: 'h1-v1',
      ergebnisse: JSON.stringify(ergebnisse),
      zuordnungen: JSON.stringify((r.zuordnungen ?? []).filter((z) => z.bestellposition_id)),
      bestaetigt: JSON.stringify(Object.entries(r.bestaetigt ?? {}).map(([k, quelle]) => {
        const [pos_nr, feld] = k.split('|');
        return { pos_nr: Number(pos_nr), feld, quelle };
      })),
      lieferanten_nr: r.lieferant?.lieferanten_nr ?? '',
      rechnungsnummer: wert('rechnungsnummer') ?? '',
      bestell_nr: wert('bestell_nr') ?? '',
      waehrung: wert('waehrung') ?? '',
      ergebnis: befunde.length ? `Prüfung abgeschlossen: ${befunde.length} Befund(e)` : 'Prüfung abgeschlossen: keine Befunde',
      befunde: JSON.stringify(befunde),
    },
  },
};
