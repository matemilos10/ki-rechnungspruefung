// Workflow 1, Knoten "Dokumentart aus XML" (Mode: Run Once for Each Item)
// Bei E-Rechnungen steht die Dokumentart als Code im XML (UNTDID 1001).
// Feste Regel, kein Sprachmodell.
const xml = String($json.xml ?? '');
let code = null;
if (/<(\w+:)?CreditNote[\s>]/.test(xml)) {
  code = '381';                                   // UBL-Gutschrift
} else {
  const cii = xml.match(/<rsm:ExchangedDocument>[\s\S]*?<ram:TypeCode>\s*(\d+)\s*</);
  const ubl = xml.match(/<cbc:(?:Invoice|CreditNote)TypeCode[^>]*>\s*(\d+)\s*</);
  code = (cii ?? ubl)?.[1] ?? null;
}
// UNTDID 1001: 381 Credit note, 384 Corrected invoice, 261 Self billed credit note.
// 389 Self-billed invoice (Gutschrift im Sinne des UStG) bleibt bewusst "rechnung" und wird voll geprüft.
const korrektur = ['381', '384', '261'];
const dokumentart = code && korrektur.includes(code) ? 'rechnungskorrektur' : 'rechnung';
return {
  json: {
    ...$json,
    dokumentart,
    akteur: 'regel',
    version: 'dokumentart-xml-v1',
    begruendung: code ? `Dokumenttyp-Code ${code} im XML` : 'kein Dokumenttyp-Code gefunden, als Rechnung behandelt',
    details: { typecode: code },
  },
};
