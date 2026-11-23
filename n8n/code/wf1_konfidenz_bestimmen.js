// Workflow 1, Knoten "Konfidenz bestimmen" (Mode: Run Once for Each Item)
// Wertet die Antwort von Claude aus und bestimmt je Feld die Konfidenz (N6):
//   A) Selbsteinschätzung des Modells: hoch 1,0 / mittel 0,7 / niedrig 0,3
//   B) Formkontrolle: Datum, Betrag (max. 2 Nachkommastellen), IBAN, Währung
//   C) Fundstellen-Kontrolle: Wert kommt im Text der PDF vor (nur PDF mit Textebene)
// Alle anwendbaren Kontrollen bestanden -> Konfidenz = A, sonst min(A, 0,5).
// Die Konfidenz misst nur die Lesesicherheit, nicht die inhaltliche Richtigkeit.
const vorher = $('Anfrage Auslesen').item.json;
const antwort = $json;
const SKALA = { hoch: 1.0, mittel: 0.7, niedrig: 0.3 };
const DATUM = ['rechnungsdatum', 'leistungsdatum', 'faellig_am'];
const BETRAG = ['netto', 'steuer', 'brutto', 'einzelpreis'];
const ZAHL = ['menge', 'steuersatz'];
const WAEHRUNGEN = new Set(Intl.supportedValuesOf('currency'));

// --- B) Formkontrolle ---
function ibanGueltig(iban) {
  if (!/^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$/.test(iban)) return false;
  if (iban.startsWith('DE') && iban.length !== 22) return false;
  const umgestellt = (iban.slice(4) + iban.slice(0, 4)).replace(/[A-Z]/g, (c) => c.charCodeAt(0) - 55);
  let rest = 0;
  for (const ziffer of umgestellt) rest = (rest * 10 + Number(ziffer)) % 97;
  return rest === 1;
}
function datumGueltig(t) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(t)) return false;
  const d = new Date(`${t}T00:00:00Z`);
  return !isNaN(d) && d.toISOString().slice(0, 10) === t;
}
function formkontrolle(feld, wert) {
  if (DATUM.includes(feld)) return datumGueltig(wert) ? null : 'kein gültiges Datum';
  if (BETRAG.includes(feld)) return /^-?\d+(\.\d{1,2})?$/.test(wert) ? null : 'kein Betrag mit höchstens 2 Nachkommastellen';
  if (ZAHL.includes(feld)) return /^-?\d+(\.\d+)?$/.test(wert) ? null : 'keine Zahl';
  if (feld === 'lieferant_iban') return ibanGueltig(wert) ? null : 'IBAN ungültig (Länderkennung, Länge oder Prüfziffer)';
  if (feld === 'waehrung') return WAEHRUNGEN.has(wert) ? null : 'kein ISO-4217-Code';
  return null;   // USt-IdNr.-Prüfziffer ist eine eigene Prüfregel
}

// --- C) Fundstellen-Kontrolle ---
const roh = vorher.format === 'pdf' && vorher.text ? String(vorher.text) : null;
const norm = (s) => s.toLowerCase().replace(/\s+/g, '');
const textNorm = roh ? norm(roh) : null;
function schreibweisen(feld, wert) {
  if (DATUM.includes(feld) && datumGueltig(wert)) {
    const [j, m, t] = wert.split('-');
    return [wert, `${t}.${m}.${j}`, `${+t}.${+m}.${j}`, `${t}.${m}.${j.slice(2)}`, `${t}/${m}/${j}`];
  }
  if ([...BETRAG, ...ZAHL].includes(feld) && /^-?\d+(\.\d+)?$/.test(wert)) {
    const zahl = Number(wert);
    const varianten = new Set([wert, wert.replace('.', ',')]);
    for (const stellen of [0, 1, 2, 3]) {
      if (Math.abs(zahl * 10 ** stellen - Math.round(zahl * 10 ** stellen)) > 1e-9) continue;
      const de = zahl.toLocaleString('de-DE', { minimumFractionDigits: stellen, maximumFractionDigits: stellen });
      const en = zahl.toLocaleString('en-US', { minimumFractionDigits: stellen, maximumFractionDigits: stellen });
      [de, en, de.replace(/\./g, ''), en.replace(/,/g, '')].forEach((v) => varianten.add(v));
    }
    return [...varianten];
  }
  if (feld === 'waehrung' && WAEHRUNGEN.has(wert)) {
    // Auf Rechnungen steht meist das Zeichen (€) statt des Codes (EUR)
    const zeichen = (sprache, anzeige) => new Intl.NumberFormat(sprache, { style: 'currency', currency: wert, currencyDisplay: anzeige })
      .formatToParts(1).find((t) => t.type === 'currency')?.value;
    return [wert, zeichen('de-DE', 'symbol'), zeichen('de-DE', 'narrowSymbol'), zeichen('de-DE', 'name')].filter(Boolean);
  }
  return [wert];
}
function fundstelleGefunden(feld, wert) {
  return schreibweisen(feld, wert).some((v) => textNorm.includes(norm(v)));
}

// --- Antwort lesen ---
let daten = null;
let fehler = null;
try {
  daten = JSON.parse((antwort.content ?? []).find((b) => b.type === 'text')?.text);
} catch (e) {
  fehler = `Antwort nicht lesbar (stop_reason ${antwort.stop_reason ?? 'unbekannt'})`;
}

const felder = [];
function bewerte(pos_nr, feld, eintrag) {
  if (!eintrag) {
    felder.push({ pos_nr, feld, wert: null, konfidenz: 0, begruendung: 'Feld fehlt in der Antwort', fundstelle: null });
    return;
  }
  const selbst = SKALA[String(eintrag.sicherheit).toLowerCase()] ?? 0.3;
  const wert = String(eintrag.wert ?? '').trim();
  if (!eintrag.vorhanden || wert === '') {
    felder.push({ pos_nr, feld, wert: null, konfidenz: selbst,
      begruendung: `Modell ${selbst.toFixed(1).replace('.', ',')}; nicht im Dokument gefunden`, fundstelle: eintrag.fundstelle || null });
    return;
  }
  const teile = [`Modell ${selbst.toFixed(1).replace('.', ',')}`];
  let bestanden = true;
  const form = formkontrolle(feld, wert);
  if (form) { bestanden = false; teile.push(`Formkontrolle: ${form}`); }
  if (textNorm !== null) {
    if (fundstelleGefunden(feld, wert)) teile.push('Fundstelle im Text gefunden');
    else { bestanden = false; teile.push('Fundstelle nicht im Text gefunden'); }
  } else {
    teile.push('keine Textebene, Fundstellen-Kontrolle entfällt');
  }
  const konfidenz = bestanden ? selbst : Math.min(selbst, 0.5);
  teile.push(`Konfidenz ${konfidenz.toFixed(1).replace('.', ',')}`);
  felder.push({ pos_nr, feld, wert, konfidenz, begruendung: teile.join('; '), fundstelle: eintrag.fundstelle || null });
}

if (daten) {
  const KOPF = ['rechnungsnummer', 'rechnungsdatum', 'leistungsdatum', 'bestell_nr', 'waehrung',
    'lieferant_name', 'lieferant_strasse', 'lieferant_plz', 'lieferant_ort', 'lieferant_ust_idnr',
    'lieferant_iban', 'lieferant_bic', 'empfaenger_name', 'netto', 'steuer', 'brutto', 'faellig_am'];
  const POSITION = ['artikel_nr', 'bezeichnung', 'menge', 'einheit', 'einzelpreis', 'steuersatz', 'netto'];
  // Liste in Kopf und Positionen ordnen; bei doppelten Einträgen zählt der erste
  const angaben = new Map();
  for (const a of daten.angaben ?? []) {
    const schluessel = `${Number(a.pos_nr) || 0}|${a.feld}`;
    if (!angaben.has(schluessel)) angaben.set(schluessel, a);
  }
  KOPF.forEach((f) => bewerte(0, f, angaben.get(`0|${f}`)));
  const positionen = [...new Set([...angaben.keys()].map((k) => Number(k.split('|')[0])).filter((n) => n > 0))]
    .sort((a, b) => a - b);
  positionen.forEach((nr) => POSITION.forEach((f) => bewerte(nr, f, angaben.get(`${nr}|${f}`))));
}

return {
  json: {
    rechnung_id: vorher.rechnung_id,
    akteur: `sprachmodell:${antwort.model ?? vorher.modell}`,
    version: vorher.version,
    fehler,
    felder,
    rohantwort: antwort,   // unveränderte Antwort für app.rechnungen.extrahierte_daten
    details: {
      felder: felder.length,
      unter_090: felder.filter((f) => f.wert !== null && f.konfidenz < 0.9).length,
      textebene: textNorm !== null,
      effort: vorher.effort,
      stop_reason: antwort.stop_reason ?? null,
      tokens_ein: antwort.usage?.input_tokens ?? null,
      tokens_aus: antwort.usage?.output_tokens ?? null,
      fehler,
    },
  },
};
