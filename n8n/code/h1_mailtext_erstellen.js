// H1, Knoten "Mailtext erstellen" (Mode: Run Once for Each Item)
// Klärfall-Mail aus festen Textbausteinen. Das Sprachmodell formuliert hier
// nichts. Nur bei Befunden aus Aufgaben des Sprachmodells (unsicher gelesene
// Angaben, Steuersatz-Einschätzung, Positionszuordnung) wird dessen Angabe
// gezeigt und ausdrücklich als solche gekennzeichnet.
const FORMULAR_URL = 'http://localhost:5678/form/entscheidung';
// Adresse des Klärungsagenten (Chat Trigger in Workflow 3, Production URL). Leer = ohne Link.
const KLAERUNGSAGENT_URL = 'http://localhost:5678/webhook/b1aa69a3-79a9-4464-ad61-f7ffb14ca76e/chat';
// Anleitung zum Prüfsystem (G16), fester Pfad im Projektordner
const ANLEITUNG_PFAD = 'wissen/klaerung/anleitung.md';
const k = $('Klärfall vorbereiten').item.json;
const link = $json;   // Ergebnis von "Link anlegen": token, empfaenger, zweck, gueltig_bis
const r = k.rechnung;

const FELDNAMEN = {
  rechnungsnummer: 'Rechnungsnummer', rechnungsdatum: 'Rechnungsdatum', leistungsdatum: 'Leistungsdatum',
  bestell_nr: 'Bestellnummer', waehrung: 'Währung', lieferant_ust_idnr: 'USt-IdNr. des Lieferanten',
  lieferant_iban: 'IBAN', netto: 'Nettobetrag', steuer: 'Steuerbetrag', brutto: 'Bruttobetrag',
  bezeichnung: 'Bezeichnung', menge: 'Menge', einzelpreis: 'Einzelpreis', steuersatz: 'Steuersatz',
  lieferant_name: 'Name des Lieferanten', lieferant_strasse: 'Straße des Lieferanten', lieferant_plz: 'PLZ des Lieferanten',
  lieferant_ort: 'Ort des Lieferanten', empfaenger_name: 'Name des Rechnungsempfängers', positionen: 'Rechnungspositionen',
};
const feld = (f) => FELDNAMEN[f] ?? f;
const betrag = (x) => (x === null || x === undefined ? '–' : Number(x).toLocaleString('de-DE', { minimumFractionDigits: 2, maximumFractionDigits: 2 }));
const menge = (x) => (x === null || x === undefined ? '–' : Number(x).toLocaleString('de-DE', { maximumFractionDigits: 3 }));
const datum = (d) => (d && /^\d{4}-\d{2}-\d{2}/.test(d) ? `${d.slice(8, 10)}.${d.slice(5, 7)}.${d.slice(0, 4)}` : d ?? '–');

const PRUEFUNG = {
  e_rechnung_validierung: 'E-Rechnungs-Standard', lieferant: 'Lieferant', dublette: 'doppelte Rechnung',
  pflichtangaben: 'Pflichtangaben', rechnerisch: 'Rechenweg', ust_idnr: 'USt-IdNr.', iban: 'Bankverbindung',
  bestellbezug: 'Bestellnummer', abgleich_bestellung: 'Abgleich mit der Bestellung', steuersatz: 'Steuersatz',
  konfidenz: 'Lesesicherheit', buchung: 'Buchung',
};

// Jeder Befund: Überschrift, was aufgefallen ist, was zu tun ist
function baustein(e) {
  const d = e.details ?? {};
  const z = [];
  let titel, tun;
  if (d.befund === 'nicht durchführbar') {
    titel = `Prüfung nicht möglich: ${PRUEFUNG[e.pruefung] ?? e.pruefung}`;
    z.push(`Grund: ${d.grund ?? 'Angaben fehlen'}.`);
    tun = 'Bitte diesen Punkt selbst anhand der Rechnung prüfen.';
    return { titel, z, tun };
  }
  switch (e.pruefung) {
    case 'lieferant':
      if (d.befund === 'Lieferant gesperrt') {
        titel = 'Lieferant gesperrt';
        z.push(`${d.name} (${d.lieferanten_nr}) ist im Lieferantenstamm gesperrt.`);
        tun = 'Bitte klären, ob die Sperre noch gilt. Solange sie gilt, bitte ablehnen.';
      } else {
        titel = 'Lieferant nicht gefunden';
        z.push('Weder die USt-IdNr. noch die IBAN auf der Rechnung passen zu einem Lieferanten im Lieferantenstamm.');
        tun = 'Bitte prüfen, ob es ein neuer Lieferant ist. Er muss dann zuerst im Lieferantenstamm angelegt werden.';
      }
      break;
    case 'dublette':
      titel = 'Rechnung möglicherweise doppelt';
      {
        // gleiche Funde zusammenfassen, damit jeder nur einmal mit Anzahl erscheint
        const anzahl = new Map();
        for (const f of d.funde ?? []) {
          const zeile = f.art === 'im ERP gebucht' ? `Bereits im ERP gebucht als Beleg ${f.erp_beleg_nr} (Rechnungsnummer ${f.rechnungsnummer})`
            : f.art === 'gleiche Datei' ? `Dieselbe Datei ist schon eingegangen: ${f.dateiname} (Status ${f.status})`
            : `Eine Rechnung mit derselben Nummer ist schon eingegangen: ${f.dateiname}, Rechnungsnummer ${f.rechnungsnummer} (Status ${f.status})`;
          anzahl.set(zeile, (anzahl.get(zeile) ?? 0) + 1);
        }
        for (const [zeile, n] of anzahl) z.push(n > 1 ? `${zeile}, ${n}-mal.` : `${zeile}.`);
      }
      tun = 'Bitte vergleichen. Ist es dieselbe Rechnung, bitte ablehnen.';
      break;
    case 'pflichtangaben': {
      titel = 'Pflichtangaben fehlen';
      const liste = (d.fehlt ?? []).map((f) => {
        const m = String(f).match(/^position (\d+): (.*)$/);
        return m ? `${feld(m[2])} in Position ${m[1]}` : feld(f);
      });
      z.push(`Auf der Rechnung fehlt: ${liste.join(', ')}.`);
      z.push(`Geprüft nach ${String(d.katalog ?? '').match(/\(([^)]+)\)/)?.[1] ?? d.katalog}${/Kleinbetrag/.test(d.katalog) ? ' (Kleinbetragsrechnung)' : ''}.`);
      tun = 'Steht die Angabe doch auf der Rechnung, bitte korrigieren. Fehlt sie wirklich, bitte ablehnen und eine vollständige Rechnung anfordern.';
      break;
    }
    case 'rechnerisch':
      titel = 'Rechenfehler auf der Rechnung';
      for (const a of d.abweichungen ?? []) {
        const diff = betrag(Math.abs(a.ist - a.soll));
        const pos = String(a.pruefung).match(/^Position (\d+)/);
        if (pos) z.push(`Position ${pos[1]}: Auf der Rechnung steht als Gesamtbetrag ${betrag(a.ist)}, Menge × Einzelpreis ergibt ${betrag(a.soll)} (Differenz ${diff}).`);
        else if (/^Summe der Positionen/.test(a.pruefung)) z.push(`Auf der Rechnung steht als Nettobetrag ${betrag(a.ist)}, die Summe der Positionen ergibt ${betrag(a.soll)} (Differenz ${diff}).`);
        else if (/^Steuer je Steuersatz/.test(a.pruefung)) z.push(`Auf der Rechnung steht als Steuerbetrag ${betrag(a.ist)}, aus den Steuersätzen der Positionen ergibt sich ${betrag(a.soll)} (Differenz ${diff}).`);
        else if (/^Netto \+ Steuer = Brutto/.test(a.pruefung)) z.push(`Auf der Rechnung steht als Bruttobetrag ${betrag(a.ist)}, Netto plus Steuer ergibt ${betrag(a.soll)} (Differenz ${diff}).`);
        else if (/^Brutto − Netto/.test(a.pruefung)) z.push(`Auf der Rechnung ist kein Steuerbetrag ausgewiesen. Bruttobetrag minus Nettobetrag ergibt ${betrag(a.ist)}, aus den Steuersätzen der Positionen ergibt sich aber eine Steuer von ${betrag(a.soll)} (Differenz ${diff}). Brutto- oder Nettobetrag stimmen also nicht.`);
        else z.push(`${a.pruefung}: Auf der Rechnung ${betrag(a.ist)}, richtig wäre ${betrag(a.soll)} (Differenz ${diff}).`);
      }
      tun = 'Wurde ein Betrag falsch gelesen, bitte korrigieren. Ist die Rechnung selbst falsch, bitte ablehnen.';
      break;
    case 'ust_idnr':
      titel = 'USt-IdNr. fehlerhaft';
      z.push(`Auf der Rechnung: ${d.ist ?? '–'}. Im Lieferantenstamm: ${d.soll ?? '–'}.`);
      z.push(`Grund: ${(d.gruende ?? []).join(', ')}.`);
      tun = 'Wurde die Nummer falsch gelesen, bitte korrigieren. Sonst bitte ablehnen.';
      break;
    case 'iban':
      titel = 'Bankverbindung weicht ab';
      z.push(`Auf der Rechnung: ${d.ist ?? '–'}.`);
      z.push(`Im Lieferantenstamm hinterlegt: ${(d.soll ?? []).join(', ') || '–'}.`);
      z.push('Achtung: Eine geänderte Bankverbindung kann auf einen Betrugsversuch hinweisen.');
      tun = 'Bitte die Änderung nur über einen bekannten Kontakt beim Lieferanten bestätigen lassen, nie über Telefonnummern oder Adressen aus der Rechnung oder dieser Mail.';
      break;
    case 'bestellbezug':
      if (d.ohne_bestellbezug) {
        titel = 'Keine Bestellnummer';
        z.push('Die Rechnung bezieht sich auf keine Bestellung. Deshalb kann das System Menge und Preis nicht abgleichen.');
        tun = 'Bitte bestätigen, dass die Leistung erbracht wurde und Menge und Preis stimmen.';
      } else {
        titel = 'Bestellnummer passt nicht';
        z.push(d.bestellung_lieferant
          ? `Die Bestellung ${d.ist} gehört zu einem anderen Lieferanten (${d.bestellung_lieferant}).`
          : `Die Bestellnummer ${d.ist} gibt es im ERP nicht.`);
        tun = 'Wurde die Nummer falsch gelesen, bitte korrigieren. Sonst bitte ablehnen.';
      }
      break;
    case 'abgleich_bestellung':
      titel = 'Abweichung zur Bestellung';
      if (d.befund === 'Positionen nicht zugeordnet') z.push(`Position ${(d.nicht_zugeordnet ?? []).join(', ')} passt zu keiner Position der Bestellung.`);
      for (const a of d.abweichungen ?? []) {
        const schon = Number(a.bereits_abgerechnet ?? 0) > 0 ? `, davon ${menge(a.bereits_abgerechnet)} schon mit einer früheren Rechnung abgerechnet` : '';
        if (a.art === 'Preis') z.push(`${a.stelle}: Preis ${betrag(a.ist)} statt ${betrag(a.soll)} laut Bestellung (${betrag(a.mehr_prozent)} % bzw. ${betrag(a.mehr_betrag)} € mehr).`);
        else if (a.art === 'Währung') z.push(`Die Rechnung ist in ${a.ist}, die Bestellung in ${a.soll}. Es wird nicht umgerechnet.`);
        else if (a.art === 'kein Wareneingang') z.push(`${a.stelle}: Für diese Position ist noch kein Wareneingang gebucht.`);
        else if (a.art === 'Menge über Wareneingang') z.push(`${a.stelle}: ${menge(a.ist)} berechnet, aber nur ${menge(a.geliefert)} geliefert${schon}.`);
        else if (a.art === 'Menge über Bestellung') z.push(`${a.stelle}: ${menge(a.ist)} berechnet, aber nur ${menge(a.bestellt)} bestellt${schon}.`);
        else z.push(`${a.stelle ?? ''}: ${a.art}`);
      }
      tun = 'Bitte mit dem Einkauf oder dem Lager klären. Ist die Abweichung in Ordnung, bitte freigeben, sonst ablehnen.';
      break;
    case 'konfidenz':
      titel = 'Angaben unsicher gelesen';
      z.push('Bei diesen Werten war sich das Sprachmodell nicht sicher:');
      for (const f of d.felder ?? []) {
        z.push(`  ${feld(f.feld)}${f.pos_nr ? ` (Position ${f.pos_nr})` : ''}: ${f.wert === null || f.wert === undefined ? 'nicht gelesen' : (['netto', 'steuer', 'brutto', 'einzelpreis'].includes(f.feld) && !isNaN(Number(f.wert)) ? betrag(f.wert) : f.wert)}${f.fundstelle ? `, gefunden bei „${f.fundstelle}“` : ''}`);
      }
      z.push('Diese Werte und Fundstellen stammen vom Sprachmodell und sind nicht geprüft.');
      tun = 'Bitte mit der Rechnung im Anhang vergleichen. Stimmt ein Wert nicht, bitte im Formular korrigieren.';
      break;
    case 'e_rechnung_validierung':
      titel = 'E-Rechnung fehlerhaft';
      z.push(`Die E-Rechnung entspricht nicht dem Standard. Der Prüfbericht nennt ${d.fehler ?? 0} Fehler:`);
      for (const m of (d.meldungen ?? []).filter((x) => x.stufe !== 'warning').slice(0, 10)) z.push(`  ${m.code ?? ''} ${m.text ?? ''}`.trimEnd());
      if (d.bericht_pfad) z.push(`Der vollständige Prüfbericht liegt im Archiv unter ${d.bericht_pfad}.`);
      tun = 'Bitte ablehnen und beim Lieferanten eine korrigierte E-Rechnung anfordern.';
      break;
    case 'steuersatz': {
      titel = 'Steuersatz nicht bestätigt';
      let vomModell = false;
      for (const p of (d.positionen ?? []).filter((x) => x.status !== 'OK')) {
        const wo = `Position ${p.pos_nr}${p.beschreibung ? ` (${p.beschreibung})` : ''}`;
        if (p.befund === 'unzulässiger Steuersatz') z.push(`${wo}: ${menge(p.ist)} % ist kein zulässiger Steuersatz (19, 7 oder 0 %).`);
        else if (p.befund === 'keine Steuer ausgewiesen') z.push(`${wo}: keine Umsatzsteuer ausgewiesen. ${p.grund}.`);
        else if (p.befund === 'nicht durchführbar') z.push(`${wo}: Prüfung nicht möglich, ${p.grund}.`);
        else if (p.befund === 'Antwort des Agenten unbrauchbar') z.push(`${wo}: ${menge(p.ist)} % ausgewiesen. Der Steuersatz-Agent hat keine verwertbare Antwort geliefert.`);
        else {
          vomModell = true;
          const einschaetzung = { nein: 'passt nicht', unklar: 'unklar', ja: 'passt' }[p.agent?.passt] ?? 'unklar';
          z.push(`${wo}: ${menge(p.ist)} % ausgewiesen. Einschätzung des Steuersatz-Agenten: ${einschaetzung}.`);
          if (p.agent?.begruendung) z.push(`  Begründung: ${p.agent.begruendung}`);
          if (p.agent?.fundstelle) z.push(`  Fundstelle: ${p.agent.fundstelle}`);
          if (p.regel === 6) z.push('  Die genannte Fundstelle ist nicht durch den abgerufenen Gesetzestext belegt.');
          if (p.regel === 5) z.push('  Für 7 % fehlt eine Fundstelle aus § 12 Abs. 2 UStG oder Anlage 2.');
        }
      }
      if (vomModell) z.push('Die Einschätzung stammt vom Sprachmodell und ist nicht geprüft.');
      tun = 'Bitte den Steuersatz anhand von § 12 UStG und Anlage 2 prüfen. Ist er falsch, bitte ablehnen und eine korrigierte Rechnung anfordern.';
      break;
    }
    case 'buchung':
      titel = 'Buchung im ERP fehlgeschlagen';
      z.push(`Die Prüfung war in Ordnung, aber das ERP hat die Buchung abgelehnt: ${d.meldung ?? 'unbekannter Fehler'}`);
      tun = 'Bitte den Fehler im ERP klären und danach freigeben.';
      break;
    default:
      titel = PRUEFUNG[e.pruefung] ?? e.pruefung;
      z.push(`${d.befund ?? e.status}`);
  }
  return { titel, z, tun };
}

const n = k.befunde.length;
const bestaetigung = link.zweck === 'bestaetigung_ohne_bestellung';
const befundText = k.befunde.flatMap((e, i) => {
  const b = baustein(e);
  return [`${i + 1}. ${b.titel}`, ...b.z.map((x) => (x.startsWith('  ') ? `     - ${x.trim()}` : `   ${x}`)), ...(b.tun ? [`   Was tun: ${b.tun}`] : []), ''];
});

const text = [
  'Hallo,',
  '',
  bestaetigung
    ? 'für diese Rechnung ohne Bestellung sind Sie als Ansprechperson hinterlegt. Bitte prüfen Sie, ob sie stimmt, und bestätigen oder lehnen Sie sie im Formular ab.'
    : `diese Rechnung wurde nicht automatisch gebucht, weil bei der Prüfung ${n === 1 ? 'ein Punkt' : `${n} Punkte`} aufgefallen ${n === 1 ? 'ist' : 'sind'}. Bitte prüfen Sie ${n === 1 ? 'ihn' : 'sie'} und entscheiden Sie im Formular, wie es weitergeht.`,
  '',
  'RECHNUNG',
  `Lieferant:        ${r.lieferant}${r.lieferanten_nr ? ` (${r.lieferanten_nr})` : ''}`,
  `Rechnungsnummer:  ${r.rechnungsnummer ?? '–'}`,
  `Rechnungsdatum:   ${datum(r.rechnungsdatum)}`,
  `Betrag (brutto):  ${betrag(r.brutto)} ${r.waehrung}`,
  `Bestellnummer:    ${r.bestell_nr ?? 'keine'}`,
  `Datei:            ${k.dateiname} (im Anhang)`,
  '',
  n === 1 ? 'WAS AUFGEFALLEN IST' : `WAS AUFGEFALLEN IST (${n} Punkte)`,
  '',
  ...befundText,
  'ENTSCHEIDEN',
  'Bitte prüfen Sie die Rechnung im Anhang sorgfältig und treffen Sie dann Ihre Entscheidung über diesen Link zum Formular:',
  `${FORMULAR_URL}?token=${link.token}`,
  '',
  'Im Formular haben Sie drei Möglichkeiten:',
  ...(bestaetigung
    ? ['Bestätigen: Die Rechnung stimmt und wird gebucht.',
       'Korrigieren: Ein Wert wurde falsch gelesen. Sie tragen den richtigen Wert ein, danach wird die Rechnung neu geprüft.',
       'Ablehnen: Die Rechnung wird nicht gebucht. Der Lieferant bekommt ein Schreiben, das Sie vorher freigeben.']
    : ['Freigeben: Die Rechnung ist trotzdem in Ordnung und wird gebucht.',
       'Korrigieren: Ein Wert wurde falsch gelesen. Sie tragen den richtigen Wert ein, danach wird die Rechnung neu geprüft.',
       'Ablehnen: Die Rechnung wird nicht gebucht. Der Lieferant bekommt ein Schreiben, das Sie vorher freigeben.']),
  '',
  `Der Link gilt bis ${datum(String(link.gueltig_bis).slice(0, 10))} und nur für eine Entscheidung. Bitte leiten Sie diese Mail nicht weiter.`,
  '',
  'GUT ZU WISSEN',
  `Die Angaben aus PDF-Rechnungen und Scans liest ein Sprachmodell aus. Ob eine Rechnung gebucht wird, entscheiden feste Prüfregeln, nicht das Sprachmodell. Fragen zu dieser Rechnung beantwortet der Klärungsagent${KLAERUNGSAGENT_URL ? `: ${KLAERUNGSAGENT_URL} (bitte die Rechnungsnummer nennen). Der Link steht auch im Formular` : ''}.`,
  '',
  `Eine kurze Anleitung zur Funktionsweise und zu den Grenzen des Prüfsystems finden Sie unter ${ANLEITUNG_PFAD}. Fragen dazu beantwortet auch der Klärungsagent.`,
  '',
  'Diese Mail wurde automatisch vom Prüfsystem erstellt.',
].join('\n');

const betreff = bestaetigung
  ? `Bitte bestätigen: Rechnung ${r.rechnungsnummer ?? k.dateiname} von ${r.lieferant} (${betrag(r.brutto)} ${r.waehrung})`
  : `Rechnung prüfen: ${r.lieferant}, ${r.rechnungsnummer ?? k.dateiname} (${n === 1 ? baustein(k.befunde[0]).titel : `${n} Punkte`})`;

return {
  json: {
    rechnung_id: k.rechnung_id,
    durchlauf_id: k.durchlauf_id,
    archiv_pfad: k.archiv_pfad,
    empfaenger: link.empfaenger,
    zweck: link.zweck,
    token_kurz: String(link.token).slice(0, 8),
    betreff,
    text,
    befunde: k.befunde.map((e) => e.pruefung),
    befundtext: befundText.join('\n').trim(),   // wird im Formular (Workflow 2) wieder angezeigt
  },
};
