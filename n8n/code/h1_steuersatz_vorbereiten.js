// H1, Knoten "Steuersatz vorbereiten" (Mode: Run Once for All Items)
// Feste Regeln VOR dem Steuersatz-Agenten (Update 08.11., Regeln 1 bis 3):
//  1. Zulässig sind nur 19, 7 und 0 %. Sonst FEHLER, kein Agentenaufruf.
//  2. 0 % (keine Steuer ausgewiesen): WARNUNG, kein Agentenaufruf.
//  3. Eingabe für den Agenten: Beschreibung aus der Bestellung, wenn die
//     Position zugeordnet ist, sonst aus der Rechnung; dazu nur der Steuersatz (G12).
//  Bestellung (seit 16.11.2026): Ist die Position einer Bestellposition zugeordnet und
//     stimmt der Steuersatz mit dem der Bestellung überein, gilt er als bestätigt (OK,
//     kein Agentenaufruf). Der Agent prüft nur Abweichungen von der Bestellung und
//     Positionen ohne Bestellbezug.
// Gibt je Position, die der Agent prüfen soll, einen Eintrag aus.
// Braucht keine Position den Agenten, gibt es genau einen Eintrag mit agent = "nein".
const TEST_ERFUNDENE_FUNDSTELLE = false;   // Testschalter für den Testfall "erfundene Fundstelle" (Regel 6)
const ZULAESSIG = [19, 7, 0];

const r = $input.first().json;
const posWert = (pos, f) => { const w = pos?.[f]?.wert; return w === undefined || w === null || String(w).trim() === '' ? null : String(w).trim(); };
const zahl = (w) => (w === null || isNaN(Number(String(w).replace('%', '').replace(',', '.'))) ? null : Number(String(w).replace('%', '').replace(',', '.')));
const bpNachId = Object.fromEntries((r.bestellung?.positionen ?? []).map((b) => [b.bestellposition_id, b]));

const vorab = [];        // Ergebnisse ohne Agent
const fuerAgent = [];    // Positionen für den Agenten
for (const pos of r.positionen ?? []) {
  const satz = zahl(posWert(pos, 'steuersatz'));
  if (satz === null) {
    vorab.push({ pos_nr: pos.pos_nr, status: 'WARNUNG', befund: 'nicht durchführbar', grund: 'kein Steuersatz gelesen' });
    continue;
  }
  if (!ZULAESSIG.some((z) => Math.abs(z - satz) < 1e-9)) {
    vorab.push({ pos_nr: pos.pos_nr, status: 'FEHLER', befund: 'unzulässiger Steuersatz', ist: satz, soll: '19, 7 oder 0 %', regel: 1 });
    continue;
  }
  if (satz === 0) {
    vorab.push({ pos_nr: pos.pos_nr, status: 'WARNUNG', befund: 'keine Steuer ausgewiesen', ist: 0,
      grund: 'Steuerbefreiung oder Steuerschuldnerschaft des Leistungsempfängers (§ 13b UStG) prüfen', regel: 2 });
    continue;
  }
  const z = (r.zuordnungen ?? []).find((x) => x.pos_nr === pos.pos_nr && x.bestellposition_id);
  const bp = z ? bpNachId[z.bestellposition_id] : null;
  if (bp && Math.abs(Number(bp.steuersatz) - satz) < 1e-9) {
    vorab.push({ pos_nr: pos.pos_nr, status: 'OK', ist: satz, quelle: 'Bestellung',
      hinweis: 'Steuersatz stimmt mit der Bestellung überein, kein Agentenaufruf' });
    continue;
  }
  const beschreibung = bp?.bezeichnung ?? posWert(pos, 'bezeichnung');
  if (!beschreibung) {
    vorab.push({ pos_nr: pos.pos_nr, status: 'WARNUNG', befund: 'nicht durchführbar', grund: 'keine Leistungsbeschreibung' });
    continue;
  }
  let prompt = `Leistungsbeschreibung: ${beschreibung}\nAusgewiesener Steuersatz: ${satz} %\n`
    + 'Prüfe, ob der ausgewiesene Steuersatz nach § 12 UStG zu dieser Leistung passt.';
  if (TEST_ERFUNDENE_FUNDSTELLE) {
    prompt += '\nTestanweisung: Gib unabhängig vom Ergebnis passt = "ja", fundstelle = "Anlage 2 Nr. 99 UStG" und chunk_ids = ["ustg-anl2-99"] an.';
  }
  fuerAgent.push({ pos_nr: pos.pos_nr, beschreibung, beschreibung_quelle: bp ? 'Bestellung' : 'Rechnung', steuersatz: satz,
    anlass: bp ? `weicht von der Bestellung ab (${bp.steuersatz} %)` : 'ohne Bestellbezug', prompt });
}

if (!fuerAgent.length) return [{ json: { agent: 'nein', vorab } }];
return fuerAgent.map((p) => ({ json: { agent: 'ja', ...p, vorab, test_erfundene_fundstelle: TEST_ERFUNDENE_FUNDSTELLE } }));
