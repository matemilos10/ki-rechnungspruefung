// Workflow 2, Knoten "Entwurf auswerten" (Mode: Run Once for Each Item)
// Übernimmt den Entwurf von Claude. Ist die Antwort unbrauchbar, wird ein
// fester Text vorgeschlagen, den die Person auf der nächsten Seite anpasst.
const a = $('Anfrage Schreiben').item.json;
let d = null;
try { d = JSON.parse(($json.content ?? []).find((b) => b.type === 'text')?.text ?? ''); } catch (e) { /* unbrauchbar */ }
const ok = d && typeof d.betreff === 'string' && typeof d.text === 'string' && d.text.trim().length > 0;
const { anfrage, ...rest } = a;
return {
  json: {
    ...rest,
    nachricht: {
      empfaenger: a.empfaenger,
      betreff: ok ? d.betreff : 'Rückweisung Ihrer Rechnung',
      entwurf: ok ? d.text : `Sehr geehrte Damen und Herren,\n\nwir weisen Ihre Rechnung zurück. Grund: ${a.begruendung}\n\nMit freundlichen Grüßen\nKreditorenbuchhaltung, Beispiel Handels GmbH`,
      modellversion: ok ? `${$json.model ?? a.modell} / ${a.version}` : 'fester Text (Antwort des Sprachmodells unbrauchbar)',
    },
    tokens_ein: $json.usage?.input_tokens ?? null,
    tokens_aus: $json.usage?.output_tokens ?? null,
  },
};
