// H1, Knoten "Buchung auswerten" (Mode: Run Once for Each Item)
// Antwort der ERP-Schnittstelle prüfen. Schlägt die Buchung fehl
// (z. B. Rechnungsnummer im ERP schon vorhanden), wird ein Klärfall daraus.
const v = $('Buchung vorbereiten').item.json;
const status = $json.statusCode ?? 200;
const body = typeof $json.body === 'string' ? JSON.parse($json.body || '{}') : ($json.body ?? $json);
const ok = status >= 200 && status < 300 && !!body?.erp_beleg_nr;
return {
  json: {
    rechnung_id: v.rechnung_id,
    durchlauf_id: v.durchlauf_id,
    verarbeitung: v.verarbeitung,
    gebucht: ok,
    erp_beleg_nr: ok ? body.erp_beleg_nr : null,
    fehler: ok ? null : { http_status: status, meldung: body?.message ?? body?.details ?? JSON.stringify(body).slice(0, 300) },
    befunde: ok ? [] : ['buchung'],
  },
};
