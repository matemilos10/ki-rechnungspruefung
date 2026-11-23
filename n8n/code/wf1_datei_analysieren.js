// Workflow 1, Knoten "Datei analysieren" (Mode: Run Once for All Items)
// Berechnet je Datei den Hash, bestimmt das Format, liest bei ZUGFeRD das
// eingebettete XML aus und legt Ablageort und Aufbewahrungsfrist fest.
// Benötigt in n8n: NODE_FUNCTION_ALLOW_BUILTIN=crypto,zlib
const crypto = require('crypto');
const zlib = require('zlib');

// Eingebettetes Rechnungs-XML aus einer PDF lesen (ZUGFeRD / Factur-X)
function eingebettetesXml(puffer) {
  const text = puffer.toString('latin1');
  const objekt = /\d+\s+\d+\s+obj\b/g;
  let treffer;
  while ((treffer = objekt.exec(text))) {
    const ende = text.indexOf('endobj', treffer.index);
    if (ende < 0) break;
    const inhalt = text.slice(treffer.index, ende);
    const streamPos = inhalt.indexOf('stream');
    if (streamPos < 0) continue;
    const kopf = inhalt.slice(0, streamPos);
    if (!/\/Type\s*\/EmbeddedFile/.test(kopf)) continue;
    let start = treffer.index + streamPos + 6;
    if (text[start] === '\r') start++;
    if (text[start] === '\n') start++;
    const stop = text.indexOf('endstream', start);
    let daten = puffer.subarray(start, stop);
    try {
      if (/FlateDecode/.test(kopf)) {
        daten = zlib.inflateSync(daten, { finishFlush: zlib.constants.Z_SYNC_FLUSH });
      }
    } catch (e) {
      continue;
    }
    const xml = daten.toString('utf8');
    if (/CrossIndustryInvoice|<Invoice[\s>]|<CreditNote[\s>]/.test(xml)) return xml;
  }
  return null;
}

const ergebnis = [];
const eintraege = $input.all();

for (let i = 0; i < eintraege.length; i++) {
  const eintrag = eintraege[i];
  const j = eintrag.json;
  const puffer = await this.helpers.getBinaryDataBuffer(i, 'datei');

  const dokument_hash = crypto.createHash('sha256').update(puffer).digest('hex');
  const endung = (j.dateiname.split('.').pop() || '').toLowerCase();
  const mime = (j.mime_typ || '').toLowerCase();

  let format = null;
  let xml = null;
  if (endung === 'xml' || mime.includes('xml')) {
    format = 'xrechnung';
    xml = puffer.toString('utf8');
  } else if (endung === 'pdf' || mime === 'application/pdf') {
    xml = eingebettetesXml(puffer);
    format = xml ? 'zugferd' : 'pdf';   // 'pdf' ist vorläufig, Textebene wird danach geprüft
  } else if (mime.startsWith('image/')) {
    format = 'scan';
  }

  ergebnis.push({
    json: {
      ...j,
      dokument_hash,
      format,
      xml,
      ordner: `originale/${dokument_hash}`,
      archiv_pfad: `originale/${dokument_hash}/${j.dateiname}`,
      aufbewahren_bis: `${new Date().getFullYear() + 8}-12-31`,
    },
    binary: eintrag.binary,
    pairedItem: { item: i },
  });
}

return ergebnis;
