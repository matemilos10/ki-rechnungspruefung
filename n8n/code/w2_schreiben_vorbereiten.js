// Workflow 2, Knoten "Schreiben vorbereiten" (Mode: Run Once for Each Item)
// Baut Seite "Schreiben prüfen": Empfänger und Betreff zur Ansicht, das
// Schreiben als bearbeitbares Textfeld mit dem Entwurf des Sprachmodells.
const s = $json;   // Ergebnis von "Entscheidung speichern"
const esc = (x) => String(x ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const info = [
  '<p>Die Ablehnung ist gespeichert. Den folgenden Entwurf hat ein Sprachmodell erstellt. ',
  'Bitte prüfen und bei Bedarf anpassen. Versendet wird erst nach Ihrer Freigabe.</p>',
  `<p><b>An:</b> ${s.empfaenger ? esc(s.empfaenger) : 'keine Rechnungsadresse im Lieferantenstamm hinterlegt (Schreiben wird nur gespeichert)'}<br>`,
  `<b>Betreff:</b> ${esc(s.betreff)}</p>`,
].join('');
return {
  json: {
    ...s,
    formular: [
      { fieldType: 'html', elementName: 'info', html: info },
      { fieldLabel: 'Schreiben an den Lieferanten', fieldName: 'schreiben', fieldType: 'textarea', requiredField: true, defaultValue: s.entwurf },
    ],
  },
};
