// Workflow 1, Knoten "Je Anhang ein Eintrag" (Mode: Run Once for All Items)
// Jede angehängte Datei wird zu einem eigenen Eintrag (eine Rechnung je Anhang)
const ergebnis = [];
for (const mail of $input.all()) {
  const absender = mail.json.from?.text ?? String(mail.json.from ?? '');
  const betreff = mail.json.subject ?? '';
  const anhaenge = Object.keys(mail.binary ?? {});
  if (anhaenge.length === 0) {
    ergebnis.push({ json: { ohne_anhang: true, absender, betreff } });
    continue;
  }
  for (const schluessel of anhaenge) {
    const datei = mail.binary[schluessel];
    ergebnis.push({
      json: { ohne_anhang: false, dateiname: datei.fileName, mime_typ: datei.mimeType, absender, betreff },
      binary: { datei },
    });
  }
}
return ergebnis;
