// Workflow 2, Knoten "Formular vorbereiten" (Mode: Run Once for Each Item)
// Baut Seite 1 des Formulars: Rechnung, Befunde aus der Klärfall-Mail und die Entscheidung.
// Ohne Bestellbezug (Zweck bestaetigung_ohne_bestellung) heißt "Freigeben" "Bestätigen".
// Adresse des Klärungsagenten (Chat Trigger in Workflow 3, Production URL). Leer = ohne Chat.
const KLAERUNGSAGENT_URL = '';
const l = $json;
const esc = (s) => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const wert = (feld, pos = 0) => (l.felder ?? []).find((f) => f.feld === feld && f.pos_nr === pos)?.wert ?? null;
const betrag = (x) => (x === null || x === '' || isNaN(Number(x)) ? (x ?? '–') : Number(x).toLocaleString('de-DE', { minimumFractionDigits: 2, maximumFractionDigits: 2 }));
const datum = (d) => (d && /^\d{4}-\d{2}-\d{2}/.test(d) ? `${d.slice(8, 10)}.${d.slice(5, 7)}.${d.slice(0, 4)}` : d ?? '–');
const bestaetigung = l.zweck === 'bestaetigung_ohne_bestellung';

// Befundtext aus der Mail in Absätze umwandeln (bricht im Formular passend um):
// je Befund ein Absatz, erste Zeile fett, "Was tun" kursiv
function alsHtml(text) {
  return String(text).split(/\n\s*\n/).filter((b) => b.trim()).map((block) => {
    const zeilen = block.split('\n').map((z) => z.trim()).filter(Boolean);
    const [titel, ...rest] = zeilen;
    const inhalt = rest.map((z) => (z.startsWith('Was tun:') ? `<i>${esc(z)}</i>` : esc(z.replace(/^- /, '• ')))).join('<br>');
    return `<p><b>${esc(titel)}</b>${inhalt ? `<br>${inhalt}` : ''}</p>`;
  }).join('');
}
const befunde = l.befundtext
  ? alsHtml(l.befundtext)
  : `<ul>${(l.befunde ?? []).map((b) => `<li>${esc(b.pruefung)}: ${esc(b.befund ?? b.status)}</li>`).join('')}</ul>`;

const info = [
  '<h3><b>Rechnung</b></h3>',
  '<table><tbody>',
  `<tr><td>Lieferant</td><td><b>${esc(wert('lieferant_name'))}</b>${l.lieferanten_nr ? ` (${esc(l.lieferanten_nr)})` : ''}</td></tr>`,
  `<tr><td>Rechnungsnummer</td><td>${esc(wert('rechnungsnummer') ?? '–')}</td></tr>`,
  `<tr><td>Rechnungsdatum</td><td>${esc(datum(wert('rechnungsdatum')))}</td></tr>`,
  `<tr><td>Betrag (brutto)</td><td>${esc(betrag(wert('brutto')))} ${esc(wert('waehrung') ?? 'EUR')}</td></tr>`,
  `<tr><td>Bestellnummer</td><td>${esc(wert('bestell_nr') ?? 'keine')}</td></tr>`,
  `<tr><td>Datei</td><td>${esc(l.dateiname)} (Original im Anhang der Klärfall-Mail)</td></tr>`,
  '</tbody></table>',
  '<h3><b>Was aufgefallen ist</b></h3>',
  befunde,
  // Klärungsagent als Link in einem eigenen Tab: eingebettet zeigt die n8n-Chatseite kein Eingabefeld
  ...(KLAERUNGSAGENT_URL ? [
    '<h3><b>Fragen zur Rechnung?</b></h3>',
    `<p>Der Klärungsagent beantwortet Rückfragen, zum Beispiel zur Bestellung, zum Wareneingang oder zu früheren Rechnungen des Lieferanten. ${wert('rechnungsnummer') ? `Nennen Sie ihm die Rechnungsnummer ${esc(wert('rechnungsnummer'))}. ` : 'Nennen Sie ihm die Rechnungsnummer. '}Er kann nichts ändern und gibt keine Empfehlung zur Entscheidung.<br>`,
    `<a href="${esc(KLAERUNGSAGENT_URL)}" target="klaerungsagent" rel="noopener"><b>Klärungsagent in neuem Tab öffnen</b></a> (dieses Formular bleibt geöffnet)</p>`,
  ] : []),
  '<h3><b>Ihre Möglichkeiten</b></h3>',
  '<p><b>Freigeben</b>: Die Rechnung ist trotzdem in Ordnung und wird gebucht.<br>',
  '<b>Korrigieren</b>: Ein Wert wurde falsch gelesen. Sie tragen auf der nächsten Seite den richtigen Wert ein, danach wird die Rechnung neu geprüft.<br>',
  '<b>Ablehnen</b>: Die Rechnung wird nicht gebucht. Auf der nächsten Seite prüfen Sie das Schreiben an den Lieferanten und geben es frei.</p>',
].join('');

const optionen = bestaetigung
  ? ['Bestätigen', 'Korrigieren', 'Ablehnen']
  : ['Freigeben', 'Korrigieren', 'Ablehnen'];

return {
  json: {
    ...l,
    formular: [
      { fieldType: 'html', elementName: 'info', html: bestaetigung ? info.replace('<b>Freigeben</b>: Die Rechnung ist trotzdem in Ordnung', '<b>Bestätigen</b>: Die Leistung wurde erbracht, die Rechnung stimmt') : info },
      { fieldLabel: 'Entscheidung', fieldName: 'entscheidung', fieldType: 'dropdown', requiredField: true,
        fieldOptions: { values: optionen.map((o) => ({ option: o })) } },
      { fieldLabel: 'Begründung', fieldName: 'begruendung', fieldType: 'textarea', requiredField: true,
        placeholder: 'Kurz begründen, zum Beispiel: Preiserhöhung mit Einkauf abgestimmt / Wert falsch gelesen / Rechnung doppelt' },
    ],
  },
};
