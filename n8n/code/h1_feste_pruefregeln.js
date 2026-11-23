// H1, Knoten "Feste Prüfregeln" (Mode: Run Once for Each Item)
// Alle Prüfungen ohne Sprachmodell. Jede Prüfung liefert genau ein Ergebnis
// mit Status OK, WARNUNG (nicht sicher entscheidbar / nicht durchführbar)
// oder FEHLER (Regel verletzt), dazu Soll, Ist und Fundstelle in details.
// Außerdem: Positionen per Regel der Bestellung zuordnen und vermerken,
// welche Felder durch eine unabhängige Quelle bestätigt sind.
const r = $json;
const p = r.parameter ?? {};
const TOL_RUNDUNG = Number(p.rundungstoleranz ?? 0.02);
const TOL_PREIS_PROZENT = Number(p.preistoleranz_prozent ?? 5);
const TOL_PREIS_BETRAG = Number(p.preistoleranz_betrag ?? 10);
const TOL_MENGE_PROZENT = Number(p.mengentoleranz_prozent ?? 0);
const KLEINBETRAG = Number(p.kleinbetragsgrenze ?? 250);
const EPS = 1e-9;

const lf = r.lieferant;                    // null, wenn nicht zugeordnet
const best = r.bestellung;
const kopfWert = (f) => { const w = r.kopf?.[f]?.wert; return w === undefined || w === null || String(w).trim() === '' ? null : String(w).trim(); };
const posWert = (pos, f) => { const w = pos?.[f]?.wert; return w === undefined || w === null || String(w).trim() === '' ? null : String(w).trim(); };
const zahl = (w) => (w === null || w === undefined || isNaN(Number(w)) ? null : Number(w));
const rund2 = (x) => Math.round((x + Number.EPSILON) * 100) / 100;
const normNr = (n) => String(n ?? '').toUpperCase().replace(/[^0-9A-Z]/g, '').replace(/^0+/, '');
const normText = (t) => String(t ?? '').toLowerCase().replace(/\s+/g, ' ').trim();
const ohneLeer = (t) => String(t ?? '').replace(/\s/g, '').toUpperCase();

const ergebnisse = [...(r.ergebnisse ?? [])];
const neu = (pruefung, status, details) => ergebnisse.push({ pruefung, status, details });
const bestaetigt = {};   // Schlüssel "pos_nr|feld" -> Quelle der Bestätigung

// ---------------------------------------------------- e_rechnung_validierung
// Ergebnis des KoSIT-Validators aus Workflow 1 fließt in die Entscheidung ein
// (ungültige E-Rechnung -> Befund -> Klärfall).
if (r.validierung_status) {
  neu('e_rechnung_validierung', r.validierung_status, {
    ...(r.validierung_status !== 'OK' ? { befund: 'E-Rechnung nicht gültig' } : {}),
    ...(r.validierung_details ?? {}),
  });
}

// ---------------------------------------------------------------- dublette
{
  const funde = [];
  for (const a of r.andere_rechnungen ?? []) {
    if (a.dokument_hash === r.dokument_hash) funde.push({ art: 'gleiche Datei', dateiname: a.dateiname, status: a.status });
  }
  const nr = normNr(kopfWert('rechnungsnummer'));
  if (nr && lf) {
    for (const g of lf.gebuchte_rechnungen ?? []) {
      if (normNr(g.rechnungsnummer) === nr) funde.push({ art: 'im ERP gebucht', erp_beleg_nr: g.erp_beleg_nr, rechnungsnummer: g.rechnungsnummer, zahlstatus: g.zahlstatus });
    }
    for (const a of r.andere_rechnungen ?? []) {
      if (a.lieferanten_nr === lf.lieferanten_nr && normNr(a.rechnungsnummer) === nr) {
        funde.push({ art: 'im Prüfsystem vorhanden', dateiname: a.dateiname, rechnungsnummer: a.rechnungsnummer, status: a.status });
      }
    }
  }
  if (funde.length) neu('dublette', 'FEHLER', { befund: 'Rechnung bereits vorhanden', ist: kopfWert('rechnungsnummer'), funde });
  else if (!lf || !nr) neu('dublette', 'WARNUNG', { befund: 'nicht durchführbar', grund: !lf ? 'Lieferant nicht zugeordnet, nur Dateivergleich möglich' : 'keine Rechnungsnummer' });
  else neu('dublette', 'OK', { ist: kopfWert('rechnungsnummer'), verglichen_mit: (lf.gebuchte_rechnungen ?? []).length });
}

// ---------------------------------------------------------- pflichtangaben
{
  const brutto = zahl(kopfWert('brutto'));
  const kleinbetrag = brutto !== null && brutto <= KLEINBETRAG + EPS;
  const fehlt = [];
  const kopfPflicht = kleinbetrag
    ? ['lieferant_name', 'lieferant_strasse', 'lieferant_plz', 'lieferant_ort', 'rechnungsdatum', 'brutto']
    : ['rechnungsnummer', 'rechnungsdatum', 'leistungsdatum', 'lieferant_name', 'lieferant_strasse', 'lieferant_plz',
       'lieferant_ort', 'lieferant_ust_idnr', 'empfaenger_name', 'netto', 'brutto'];
  for (const f of kopfPflicht) if (!kopfWert(f)) fehlt.push(f);
  const saetze = new Set((r.positionen ?? []).map((pos) => posWert(pos, 'steuersatz')).filter(Boolean));
  if (!kleinbetrag && !kopfWert('steuer') && saetze.size <= 1) fehlt.push('steuer');
  if (!(r.positionen ?? []).length) fehlt.push('positionen');
  for (const pos of r.positionen ?? []) {
    for (const f of ['bezeichnung', 'menge', 'steuersatz']) if (!posWert(pos, f)) fehlt.push(`position ${pos.pos_nr}: ${f}`);
  }
  neu('pflichtangaben', fehlt.length ? 'FEHLER' : 'OK', {
    katalog: kleinbetrag ? 'Kleinbetragsrechnung (§ 33 UStDV)' : 'vollständig (§ 14 Abs. 4 UStG)',
    ...(fehlt.length ? { befund: 'Pflichtangaben fehlen', fehlt } : {}),
  });
}

// ------------------------------------------------------------- rechnerisch
let summenStimmen = false;
{
  const abw = [];
  let unvollstaendig = false;
  const nettoJeSatz = {};
  for (const pos of r.positionen ?? []) {
    const m = zahl(posWert(pos, 'menge')), e = zahl(posWert(pos, 'einzelpreis')), n = zahl(posWert(pos, 'netto')), s = zahl(posWert(pos, 'steuersatz'));
    if (m === null || e === null || n === null || s === null) { unvollstaendig = true; continue; }
    if (Math.abs(rund2(m * e) - n) > TOL_RUNDUNG + EPS) abw.push({ pruefung: `Position ${pos.pos_nr}: Menge × Preis`, soll: rund2(m * e), ist: n });
    nettoJeSatz[s] = (nettoJeSatz[s] ?? 0) + n;
  }
  const netto = zahl(kopfWert('netto')), steuer = zahl(kopfWert('steuer')), brutto = zahl(kopfWert('brutto'));
  const summeNetto = rund2(Object.values(nettoJeSatz).reduce((a, b) => a + b, 0));
  const steuerBerechnet = rund2(Object.entries(nettoJeSatz).reduce((a, [s, n]) => a + rund2(n * Number(s) / 100), 0));
  // Kleinbetragsrechnung (§ 33 UStDV) ohne Netto und Steuer: Brutto gegen die Positionen nachrechnen
  const nurBrutto = netto === null && steuer === null && brutto !== null && brutto <= KLEINBETRAG + EPS;
  if (nurBrutto && !unvollstaendig && Object.keys(nettoJeSatz).length) {
    if (Math.abs(rund2(summeNetto + steuerBerechnet) - brutto) > TOL_RUNDUNG + EPS) {
      abw.push({ pruefung: 'Positionen + Steuer je Steuersatz = Brutto (Kleinbetragsrechnung)', soll: rund2(summeNetto + steuerBerechnet), ist: brutto });
    }
  } else if (netto === null || brutto === null) unvollstaendig = true;
  else {
    if (Math.abs(summeNetto - netto) > TOL_RUNDUNG + EPS) abw.push({ pruefung: 'Summe der Positionen = Netto', soll: summeNetto, ist: netto });
    if (steuer !== null) {
      if (Math.abs(steuerBerechnet - steuer) > TOL_RUNDUNG + EPS) abw.push({ pruefung: 'Steuer je Steuersatz', soll: steuerBerechnet, ist: steuer });
      if (Math.abs(rund2(netto + steuer) - brutto) > TOL_RUNDUNG + EPS) abw.push({ pruefung: 'Netto + Steuer = Brutto', soll: rund2(netto + steuer), ist: brutto });
    } else if (Math.abs(rund2(brutto - netto) - steuerBerechnet) > TOL_RUNDUNG + EPS) {
      abw.push({ pruefung: 'Brutto − Netto = Steuer je Steuersatz (keine Gesamtsteuer ausgewiesen)', soll: steuerBerechnet, ist: rund2(brutto - netto) });
    }
  }
  if (abw.length) neu('rechnerisch', 'FEHLER', { befund: 'Rechenfehler', toleranz: TOL_RUNDUNG, abweichungen: abw });
  else if (unvollstaendig) neu('rechnerisch', 'WARNUNG', { befund: 'nicht durchführbar', grund: 'Beträge unvollständig' });
  else { neu('rechnerisch', 'OK', { netto: summeNetto, steuer: steuerBerechnet, toleranz: TOL_RUNDUNG }); summenStimmen = true; }
}

// ---------------------------------------------------------------- ust_idnr
{
  const ust = kopfWert('lieferant_ust_idnr') ? ohneLeer(kopfWert('lieferant_ust_idnr')) : null;
  const deGueltig = (u) => {     // ISO 7064 MOD 11,10, wie im Testdatengenerator
    if (!/^DE\d{9}$/.test(u)) return false;
    let produkt = 10;
    for (const z of u.slice(2, 10)) { const summe = (Number(z) + produkt) % 10 || 10; produkt = (2 * summe) % 11; }
    return (11 - produkt) % 10 === Number(u[10]);
  };
  if (!ust) neu('ust_idnr', 'WARNUNG', { befund: 'nicht durchführbar', grund: 'keine USt-IdNr. auf der Rechnung' });
  else {
    const gruende = [];
    const formOk = ust.startsWith('DE') ? deGueltig(ust) : /^[A-Z]{2}[0-9A-Z+*.]{2,12}$/.test(ust);
    if (!formOk) gruende.push(ust.startsWith('DE') ? 'Prüfziffer ungültig' : 'Format ungültig');
    if (lf && ohneLeer(lf.ust_idnr) !== ust) gruende.push('weicht vom Lieferantenstamm ab');
    if (gruende.length) neu('ust_idnr', 'FEHLER', { befund: 'USt-IdNr. fehlerhaft', gruende, ist: ust, soll: lf?.ust_idnr ?? null });
    else if (!lf) neu('ust_idnr', 'WARNUNG', { befund: 'nicht durchführbar', grund: 'Prüfziffer gültig, Abgleich ohne Lieferant nicht möglich', ist: ust });
    else { neu('ust_idnr', 'OK', { ist: ust }); bestaetigt['0|lieferant_ust_idnr'] = 'Lieferantenstamm'; }
  }
  if (lf && normText(kopfWert('lieferant_name')) === normText(lf.name)) bestaetigt['0|lieferant_name'] = 'Lieferantenstamm';
}

// -------------------------------------------------------------------- iban
{
  const iban = kopfWert('lieferant_iban') ? ohneLeer(kopfWert('lieferant_iban')) : null;
  const datum = kopfWert('rechnungsdatum') ?? new Date().toISOString().slice(0, 10);
  if (!lf) neu('iban', 'WARNUNG', { befund: 'nicht durchführbar', grund: 'Lieferant nicht zugeordnet', ist: iban });
  else if (!iban) neu('iban', 'OK', { hinweis: 'keine IBAN auf der Rechnung, Zahlung an die hinterlegte Bankverbindung' });
  else {
    const bv = (lf.bankverbindungen ?? []).filter((b) => ohneLeer(b.iban) === iban);
    const gueltig = bv.find((b) => b.gueltig_ab <= datum && (!b.gueltig_bis || datum <= b.gueltig_bis));
    const soll = (lf.bankverbindungen ?? []).filter((b) => b.gueltig_ab <= datum && (!b.gueltig_bis || datum <= b.gueltig_bis)).map((b) => b.iban);
    if (gueltig) { neu('iban', 'OK', { ist: iban }); bestaetigt['0|lieferant_iban'] = 'Lieferantenstamm'; }
    else if (bv.length) neu('iban', 'FEHLER', { befund: 'IBAN zum Rechnungsdatum nicht mehr gültig', ist: iban, soll, rechnungsdatum: datum });
    else neu('iban', 'FEHLER', { befund: 'IBAN nicht im Lieferantenstamm', ist: iban, soll });
  }
}

// ------------------------------------------------- bestellbezug + zuordnung
const zuordnungen = [];
let bestellungOk = false;
{
  const nr = kopfWert('bestell_nr');
  if (!nr) neu('bestellbezug', 'WARNUNG', { befund: 'ohne Bestellbezug', ohne_bestellbezug: true });
  else if (!best) neu('bestellbezug', 'FEHLER', { befund: 'Bestellnummer im ERP nicht gefunden', ist: nr });
  else if (lf && best.lieferanten_nr !== lf.lieferanten_nr) neu('bestellbezug', 'FEHLER', { befund: 'Bestellung gehört zu einem anderen Lieferanten', ist: nr, bestellung_lieferant: best.lieferanten_nr, rechnung_lieferant: lf.lieferanten_nr });
  else if (!lf) neu('bestellbezug', 'WARNUNG', { befund: 'nicht durchführbar', grund: 'Lieferant nicht zugeordnet', ist: nr });
  else { neu('bestellbezug', 'OK', { bestell_nr: best.bestell_nr }); bestellungOk = true; bestaetigt['0|bestell_nr'] = 'Bestellung'; }

  if (bestellungOk) {
    const frei = [...best.positionen];
    for (const pos of r.positionen ?? []) {
      const art = ohneLeer(posWert(pos, 'artikel_nr'));
      const bez = normText(posWert(pos, 'bezeichnung'));
      let treffer = null, grund = null;
      if (art) { treffer = frei.find((b) => ohneLeer(b.artikel_nr) === art); grund = 'Artikelnummer stimmt überein'; }
      if (!treffer && bez) { treffer = frei.find((b) => normText(b.bezeichnung) === bez); grund = 'Bezeichnung stimmt überein'; }
      if (treffer) {
        frei.splice(frei.indexOf(treffer), 1);
        zuordnungen.push({ pos_nr: pos.pos_nr, bestellposition_id: treffer.bestellposition_id, methode: 'regel', konfidenz: 1, begruendung: grund });
      } else {
        zuordnungen.push({ pos_nr: pos.pos_nr, bestellposition_id: null, methode: null, konfidenz: null, begruendung: 'per Regel nicht zuordenbar' });
      }
    }
  }
}

return {
  json: {
    ...r,
    ergebnisse,
    zuordnungen,
    bestellung_ok: bestellungOk,
    summen_stimmen: summenStimmen,
    bestaetigt,
    toleranzen: { rundung: TOL_RUNDUNG, preis_prozent: TOL_PREIS_PROZENT, preis_betrag: TOL_PREIS_BETRAG, menge_prozent: TOL_MENGE_PROZENT },
  },
};
