// H1, Knoten "Steuersatz auswerten" (Mode: Run Once for All Items)
// Feste Regeln NACH dem Steuersatz-Agenten (Update 08.11., Regeln 4 bis 7):
//  4. Antwort muss JSON mit passt, begruendung, fundstelle, chunk_ids sein, sonst WARNUNG.
//  5. "ja" bei 7 % nur mit Fundstelle aus § 12 Abs. 2 oder Anlage 2, sonst WARNUNG.
//  6. Fundstelle und chunk_ids müssen zu den Abschnitten gehören, die das Werkzeug
//     in diesem Aufruf tatsächlich geliefert hat (aus den Zwischenschritten), sonst WARNUNG.
//  7. "nein" -> FEHLER, "unklar" -> WARNUNG, "ja" mit Regeln 5 und 6 erfüllt -> OK.
// Ergebnis: eine Zeile "steuersatz" je Rechnung mit allen Positionen in details.
const MODELL = 'claude-sonnet-5-5';
// Testschalter für Regel 6: ersetzt die Antwort des Agenten nach dem Aufruf durch
// "ja" mit einer erfundenen Fundstelle, um die Fundstellen-Kontrolle unabhängig
// vom Verhalten des Modells zu prüfen (nachgestellte Halluzination).
const TEST_ANTWORT_ERFINDEN = false;
const VERSION = 'steuersatz-agent-v2';
const r = $('Abgleich Bestellung').first().json;
const vorbereitet = $('Steuersatz vorbereiten').all().map((i) => i.json);
const vorab = vorbereitet[0]?.vorab ?? [];
const agentGelaufen = vorbereitet[0]?.agent === 'ja';
const antworten = agentGelaufen ? $input.all().map((i) => i.json) : [];

const norm = (s) => String(s ?? '').toLowerCase().replace(/ustg/g, '').replace(/[\s.]/g, '');
const CHUNK_RE = /ustg-(?:12-\d+(?:-\d+)?|anl2-\d+)/g;

// Alle Abschnitte mit Metadaten aus den Zwischenschritten sammeln (Format unabhängig)
function abgerufeneAbschnitte(schritte) {
  const gefunden = new Map();
  const roh = new Set();
  const lauf = (x, tiefe = 0) => {
    if (tiefe > 8 || x === null || x === undefined) return;
    if (typeof x === 'string') {
      for (const m of x.match(CHUNK_RE) ?? []) roh.add(m);
      const t = x.trim();
      if (t.startsWith('{') || t.startsWith('[')) { try { lauf(JSON.parse(t), tiefe + 1); } catch (e) { /* kein JSON */ } }
      return;
    }
    if (Array.isArray(x)) { x.forEach((y) => lauf(y, tiefe + 1)); return; }
    if (typeof x === 'object') {
      const md = x.metadata;
      if (md && typeof md === 'object' && md.chunk_id) gefunden.set(md.chunk_id, { chunk_id: md.chunk_id, fundstelle: md.fundstelle ?? null });
      Object.values(x).forEach((y) => lauf(y, tiefe + 1));
    }
  };
  // nur die Ergebnisse der Werkzeugaufrufe (observation), nicht die Eingaben des Modells
  for (const s of schritte ?? []) lauf(s?.observation ?? s?.result ?? null);
  return { abschnitte: [...gefunden.values()], ids_ohne_metadaten: [...roh].filter((id) => !gefunden.has(id)) };
}

function antwortLesen(a) {
  let text = a?.output ?? a?.text ?? '';
  if (typeof text !== 'string') text = JSON.stringify(text);
  const block = text.match(/\{[\s\S]*\}/);
  try {
    const j = JSON.parse(block ? block[0] : text);
    const ok = ['ja', 'nein', 'unklar'].includes(j.passt) && typeof j.begruendung === 'string'
      && typeof j.fundstelle === 'string' && Array.isArray(j.chunk_ids);
    return ok ? j : null;
  } catch (e) { return null; }
}

const positionen = [...vorab];
antworten.forEach((a, i) => {
  const p = vorbereitet[i];
  const schritte = a.intermediateSteps ?? a.intermediate_steps ?? [];
  const { abschnitte, ids_ohne_metadaten } = abgerufeneAbschnitte(schritte);
  const basis = { pos_nr: p.pos_nr, ist: p.steuersatz, beschreibung: p.beschreibung, beschreibung_quelle: p.beschreibung_quelle,
    werkzeugaufrufe: schritte.length, abgerufen: abschnitte, ...(ids_ohne_metadaten.length ? { ids_ohne_metadaten } : {}) };
  const j = antwortLesen(a);
  if (!j) {
    // auch bei Abbruch des Agenten (z. B. maximale Anzahl Schritte erreicht): WARNUNG statt Fehler in H1
    positionen.push({ ...basis, status: 'WARNUNG', befund: 'Antwort des Agenten unbrauchbar', regel: 4,
      antwort_roh: String(a?.output ?? '').slice(0, 500), ...(a?.error ? { abbruch: String(a.error?.message ?? a.error).slice(0, 300) } : {}) });
    return;
  }

  if (TEST_ANTWORT_ERFINDEN) Object.assign(j, { passt: 'ja', fundstelle: 'Anlage 2 Nr. 99 UStG', chunk_ids: ['ustg-anl2-99'],
    begruendung: `[Test: Antwort ersetzt] ${j.begruendung}` });
  const agent = { passt: j.passt, begruendung: j.begruendung, fundstelle: j.fundstelle, chunk_ids: j.chunk_ids };
  const idsAbgerufen = new Set(abschnitte.map((x) => x.chunk_id));
  const fundAbgerufen = new Set(abschnitte.map((x) => norm(x.fundstelle)));
  const fundstelleBelegt = j.fundstelle.trim() === '' || fundAbgerufen.has(norm(j.fundstelle));
  const idsBelegt = j.chunk_ids.every((id) => idsAbgerufen.has(id));

  let status, befund, regel;
  if (j.passt === 'nein') { status = 'FEHLER'; befund = 'Steuersatz passt nicht'; regel = 7; }
  else if (j.passt === 'unklar') { status = 'WARNUNG'; befund = 'Steuersatz unklar'; regel = 7; }
  else if (!fundstelleBelegt || !idsBelegt) { status = 'WARNUNG'; befund = 'Fundstelle nicht durch abgerufene Abschnitte belegt'; regel = 6; }
  else if (p.steuersatz === 7 && !/^(§12abs2|anlage2)/.test(norm(j.fundstelle))) { status = 'WARNUNG'; befund = '7 % ohne Fundstelle aus § 12 Abs. 2 oder Anlage 2'; regel = 5; }
  else { status = 'OK'; befund = null; regel = null; }
  positionen.push({ ...basis, status, ...(befund ? { befund, regel } : {}), agent });
});
positionen.sort((x, y) => x.pos_nr - y.pos_nr);

const rang = { OK: 0, WARNUNG: 1, FEHLER: 2 };
const gesamt = positionen.reduce((s, p) => (rang[p.status] > rang[s] ? p.status : s), 'OK');
const ergebnis = {
  pruefung: 'steuersatz',
  status: positionen.length ? gesamt : 'WARNUNG',
  details: {
    ...(gesamt !== 'OK' || !positionen.length ? { befund: positionen.length ? (gesamt === 'FEHLER' ? 'Steuersatz fehlerhaft' : 'Steuersatz nicht bestätigt') : 'nicht durchführbar' } : {}),
    quelle: agentGelaufen ? `sprachmodell:${MODELL}` : 'regel',
    version: VERSION,
    ...(vorbereitet[0]?.test_erfundene_fundstelle ? { testmodus: 'erfundene Fundstelle im Prompt' } : {}),
    ...(TEST_ANTWORT_ERFINDEN ? { testmodus_antwort: 'Antwort durch erfundene Fundstelle ersetzt' } : {}),
    positionen,
  },
};

return [{
  json: {
    ...r,
    ergebnisse: [...r.ergebnisse, ergebnis],
    steuersatz_agent: {
      gelaufen: agentGelaufen,
      akteur: `sprachmodell:${MODELL}`,
      version: VERSION,
      positionen: positionen.map((p) => ({ pos_nr: p.pos_nr, status: p.status, passt: p.agent?.passt ?? null,
        fundstelle: p.agent?.fundstelle ?? null, chunk_ids: p.agent?.chunk_ids ?? [], abgerufen: (p.abgerufen ?? []).map((x) => x.chunk_id) })),
    },
  },
}];
