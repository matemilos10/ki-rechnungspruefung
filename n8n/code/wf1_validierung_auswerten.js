// Workflow 1, Knoten "Validierung auswerten" (Mode: Run Once for Each Item)
// Wertet den Prüfbericht des KoSIT-Validators aus und legt ihn als Datei
// für das Archiv bereit. HTTP 200 = annehmbar, 406 = nicht annehmbar.
const d = $('Dokumentart').item.json;
const status = $json.statusCode ?? null;
const roh = $json.body ?? $json.data ?? '';
const bericht = typeof roh === 'string' ? roh : JSON.stringify(roh);

const annehmbar = /<rep:accept\s*\/?>/.test(bericht) || (status === 200 && !/<rep:reject/.test(bericht));
const meldungen = [...bericht.matchAll(/<rep:message\b([^>]*)>([\s\S]*?)<\/rep:message>/g)]
  .map((m) => ({
    stufe: m[1].match(/level="([^"]+)"/)?.[1] ?? null,
    code: m[1].match(/code="([^"]+)"/)?.[1] ?? null,
    text: m[2].replace(/\s+/g, ' ').trim().slice(0, 300),
  }))
  .filter((m) => m.stufe === 'error' || m.stufe === 'warning');

const datei = await this.helpers.prepareBinaryData(
  Buffer.from(bericht, 'utf8'), 'kosit-bericht.xml', 'application/xml');

return {
  json: {
    rechnung_id: d.rechnung_id,
    http_status: status,
    annehmbar,
    fehler: meldungen.filter((m) => m.stufe === 'error').length,
    warnungen: meldungen.filter((m) => m.stufe === 'warning').length,
    meldungen,
    ordner: `berichte/${d.dokument_hash}`,
    bericht_pfad: `berichte/${d.dokument_hash}/kosit-bericht.xml`,
    aufbewahren_bis: $('Metadaten').item.json.aufbewahren_bis,
  },
  binary: { bericht: datei },
};
