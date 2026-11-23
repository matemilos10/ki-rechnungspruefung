// H1, Knoten "Abgleich Bestellung" (Mode: Run Once for Each Item)
// Drei-Wege-Abgleich je zugeordneter Position: Preis mit Toleranz (Klärfall,
// sobald der Mehrpreis 5 % ODER der Mehrbetrag der Position 10 EUR übersteigt;
// niedrigere Preise sind kein Befund), Menge gegen gelieferte und bereits
// abgerechnete Menge, Währung wie in der Bestellung. Vermerkt außerdem,
// welche Angaben durch Bestellung bzw. Wareneingang bestätigt sind.
const r = $json;
const EPS = 1e-9;
const t = r.toleranzen;
const ergebnisse = [...r.ergebnisse];
const bestaetigt = { ...r.bestaetigt };
const posWert = (pos, f) => { const w = pos?.[f]?.wert; return w === undefined || w === null || String(w).trim() === '' ? null : String(w).trim(); };
const zahl = (w) => (w === null || isNaN(Number(w)) ? null : Number(w));
const rund2 = (x) => Math.round((x + Number.EPSILON) * 100) / 100;
const normText = (s) => String(s ?? '').toLowerCase().replace(/\s+/g, ' ').trim();

if (r.bestellung_ok) {
  const abweichungen = [];
  const offen = [];
  const bpNachId = Object.fromEntries(r.bestellung.positionen.map((b) => [b.bestellposition_id, b]));
  let allePositionenBestaetigt = (r.positionen ?? []).length > 0;

  for (const pos of r.positionen ?? []) {
    const z = (r.zuordnungen ?? []).find((x) => x.pos_nr === pos.pos_nr);
    const bp = z?.bestellposition_id ? bpNachId[z.bestellposition_id] : null;
    if (!bp) { offen.push(pos.pos_nr); allePositionenBestaetigt = false; continue; }

    const menge = zahl(posWert(pos, 'menge')), preis = zahl(posWert(pos, 'einzelpreis')), satz = zahl(posWert(pos, 'steuersatz'));
    const stelle = `Position ${pos.pos_nr} (Bestellposition ${bp.pos_nr})`;

    // Preis
    if (preis !== null) {
      const mehr = preis - Number(bp.einzelpreis);
      if (mehr > EPS) {
        const prozent = (mehr / Number(bp.einzelpreis)) * 100;
        const betrag = mehr * (menge ?? 0);
        if (prozent > t.preis_prozent + EPS || betrag > t.preis_betrag + EPS) {
          abweichungen.push({ art: 'Preis', stelle, soll: Number(bp.einzelpreis), ist: preis,
            mehr_prozent: rund2(prozent), mehr_betrag: rund2(betrag) });
        }
      }
    }
    // Menge gegen Wareneingang (Drei-Wege) und Bestellung
    if (menge !== null) {
      const geliefert = Number(bp.geliefert), abgerechnet = Number(bp.abgerechnet), bestellt = Number(bp.menge);
      const grenze = geliefert * (1 + t.menge_prozent / 100);
      if (geliefert <= EPS) abweichungen.push({ art: 'kein Wareneingang', stelle, ist: menge, geliefert });
      else if (menge + abgerechnet > grenze + EPS) {
        abweichungen.push({ art: 'Menge über Wareneingang', stelle, ist: menge, geliefert, bereits_abgerechnet: abgerechnet });
      }
      if (menge + abgerechnet > bestellt + EPS) {
        abweichungen.push({ art: 'Menge über Bestellung', stelle, ist: menge, bestellt, bereits_abgerechnet: abgerechnet });
      }
    }

    // Bestätigung durch unabhängige Quelle (nur exakte Übereinstimmung)
    const offeneMenge = Number(bp.geliefert) - Number(bp.abgerechnet);
    const mengeOk = menge !== null && (Math.abs(menge - Number(bp.menge)) < EPS || Math.abs(menge - offeneMenge) < EPS);
    const preisOk = preis !== null && Math.abs(preis - Number(bp.einzelpreis)) < EPS;
    const satzOk = satz !== null && Math.abs(satz - Number(bp.steuersatz)) < EPS;
    if (mengeOk) bestaetigt[`${pos.pos_nr}|menge`] = Math.abs(menge - Number(bp.menge)) < EPS ? 'Bestellung' : 'Wareneingang';
    if (preisOk) bestaetigt[`${pos.pos_nr}|einzelpreis`] = 'Bestellung';
    if (satzOk) bestaetigt[`${pos.pos_nr}|steuersatz`] = 'Bestellung';
    if (normText(posWert(pos, 'bezeichnung')) === normText(bp.bezeichnung)) bestaetigt[`${pos.pos_nr}|bezeichnung`] = 'Bestellung';
    const netto = zahl(posWert(pos, 'netto'));
    if (mengeOk && preisOk && netto !== null && Math.abs(rund2(menge * preis) - netto) <= t.rundung + EPS) {
      bestaetigt[`${pos.pos_nr}|netto`] = 'Bestellung';
    } else {
      allePositionenBestaetigt = false;
    }
    if (!satzOk) allePositionenBestaetigt = false;
  }

  // Währung
  const waehrung = r.kopf?.waehrung?.wert ? String(r.kopf.waehrung.wert).trim().toUpperCase() : 'EUR';
  if (waehrung !== String(r.bestellung.waehrung).toUpperCase()) {
    abweichungen.push({ art: 'Währung', soll: r.bestellung.waehrung, ist: waehrung, hinweis: 'keine Umrechnung' });
  } else if (r.kopf?.waehrung?.wert) {
    bestaetigt['0|waehrung'] = 'Bestellung';
  }

  // Summen gelten als bestätigt, wenn alle Positionen bestätigt sind und die Rechnung rechnerisch stimmt
  if (allePositionenBestaetigt && r.summen_stimmen) {
    for (const f of ['netto', 'steuer', 'brutto']) bestaetigt[`0|${f}`] = 'Positionen und Summen';
  }

  if (abweichungen.length) {
    ergebnisse.push({ pruefung: 'abgleich_bestellung', status: 'FEHLER',
      details: { befund: 'Abweichung zur Bestellung', abweichungen, nicht_zugeordnet: offen, toleranzen: t } });
  } else if (offen.length) {
    ergebnisse.push({ pruefung: 'abgleich_bestellung', status: 'WARNUNG',
      details: { befund: 'Positionen nicht zugeordnet', nicht_zugeordnet: offen } });
  } else {
    ergebnisse.push({ pruefung: 'abgleich_bestellung', status: 'OK',
      details: { positionen: (r.positionen ?? []).length, bestell_nr: r.bestellung.bestell_nr } });
  }
}

return { json: { ...r, ergebnisse, bestaetigt } };
