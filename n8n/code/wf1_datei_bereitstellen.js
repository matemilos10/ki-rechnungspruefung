// Workflow 1, Knoten "Datei bereitstellen" (Mode: Run Once for Each Item)
// Holt nach dem Speichern die Angaben und die Datei wieder zusammen,
// weil die Postgres-Knoten die Datei nicht weitergeben.
const m = $('Metadaten').item;
return {
  json: {
    rechnung_id: $('Rechnung anlegen').item.json.id,
    dateiname: m.json.dateiname,
    mime_typ: m.json.mime_typ,
    format: m.json.format,
    dokument_hash: m.json.dokument_hash,
    archiv_pfad: m.json.archiv_pfad,
    xml: m.json.xml ?? null,
    text: m.json.text ?? null,
  },
  binary: m.binary,
};
