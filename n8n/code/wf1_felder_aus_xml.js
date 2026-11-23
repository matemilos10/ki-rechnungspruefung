// Workflow 1, Knoten "Felder aus XML" (Mode: Run Once for Each Item)
// Übernimmt die Angaben einer E-Rechnung (CII: XRechnung oder ZUGFeRD)
// unverändert aus dem XML. Kein Sprachmodell, Konfidenz immer 1,0.
// Feldnamen wie in der Ground Truth (testdaten/faelle).

// --- kleiner XML-Leser: Elemente, Attribute, Text (ohne Namensraum-Präfix) ---
function lies(xml) {
  const wurzel = { name: '#', attr: {}, kinder: [], text: '' };
  const stapel = [wurzel];
  const muster = /<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<!\[CDATA\[([\s\S]*?)\]\]>|<\/([^\s>]+)\s*>|<([^\s>/!?]+)([^>]*?)(\/?)>|([^<]+)/g;
  const entitaeten = (s) => s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'").replace(/&#(\d+);/g, (_, n) => String.fromCharCode(n)).replace(/&amp;/g, '&');
  let m;
  while ((m = muster.exec(xml))) {
    const oben = stapel[stapel.length - 1];
    if (m[1] !== undefined) oben.text += m[1];
    else if (m[2]) stapel.pop();
    else if (m[3]) {
      const attr = {};
      for (const a of m[4].matchAll(/([\w:.-]+)\s*=\s*"([^"]*)"/g)) attr[a[1].split(':').pop()] = entitaeten(a[2]);
      const knoten = { name: m[3].split(':').pop(), attr, kinder: [], text: '' };
      oben.kinder.push(knoten);
      if (!m[5]) stapel.push(knoten);
    } else if (m[6]) oben.text += entitaeten(m[6]);
  }
  return wurzel;
}
const kind = (k, name) => k?.kinder.find((c) => c.name === name);
const kinder = (k, name) => (k?.kinder ?? []).filter((c) => c.name === name);
const pfad = (k, weg) => weg.split('/').reduce((akt, teil) => kind(akt, teil), k);
const text = (k, weg) => {
  const ziel = weg ? pfad(k, weg) : k;
  const t = ziel?.text?.trim();
  return t === undefined || t === '' ? null : t;
};
const datum = (t) => (t && /^\d{8}$/.test(t) ? `${t.slice(0, 4)}-${t.slice(4, 6)}-${t.slice(6, 8)}` : t);

// --- Auslesen ---
const xml = String($('Dokumentart').item.json.xml ?? '');
const doc = lies(xml);
const rechnung = kind(doc, 'CrossIndustryInvoice');
const felder = [];
const neu = (pos_nr, feld, wert, fundstelle) => felder.push({ pos_nr, feld, wert: wert ?? null, fundstelle });

if (rechnung) {
  const kopf = pfad(rechnung, 'SupplyChainTradeTransaction');
  const vereinbarung = kind(kopf, 'ApplicableHeaderTradeAgreement');
  const lieferung = kind(kopf, 'ApplicableHeaderTradeDelivery');
  const abrechnung = kind(kopf, 'ApplicableHeaderTradeSettlement');
  const verkaeufer = kind(vereinbarung, 'SellerTradeParty');
  const kaeufer = kind(vereinbarung, 'BuyerTradeParty');
  const zahlung = kind(abrechnung, 'SpecifiedTradeSettlementPaymentMeans');
  const summen = kind(abrechnung, 'SpecifiedTradeSettlementHeaderMonetarySummation');
  const ustId = kinder(verkaeufer, 'SpecifiedTaxRegistration')
    .map((r) => kind(r, 'ID')).find((id) => id?.attr.schemeID === 'VA');
  const steuer = kinder(summen, 'TaxTotalAmount')[0];

  neu(0, 'rechnungsnummer', text(rechnung, 'ExchangedDocument/ID'), 'BT-1 ExchangedDocument/ID');
  neu(0, 'rechnungsdatum', datum(text(rechnung, 'ExchangedDocument/IssueDateTime/DateTimeString')), 'BT-2 ExchangedDocument/IssueDateTime');
  neu(0, 'leistungsdatum', datum(text(lieferung, 'ActualDeliverySupplyChainEvent/OccurrenceDateTime/DateTimeString')), 'BT-72 ActualDeliverySupplyChainEvent');
  neu(0, 'bestell_nr', text(vereinbarung, 'BuyerOrderReferencedDocument/IssuerAssignedID'), 'BT-13 BuyerOrderReferencedDocument');
  neu(0, 'waehrung', text(abrechnung, 'InvoiceCurrencyCode'), 'BT-5 InvoiceCurrencyCode');
  neu(0, 'lieferant_name', text(verkaeufer, 'Name'), 'BT-27 SellerTradeParty/Name');
  neu(0, 'lieferant_strasse', text(verkaeufer, 'PostalTradeAddress/LineOne'), 'BT-35 SellerTradeParty/PostalTradeAddress');
  neu(0, 'lieferant_plz', text(verkaeufer, 'PostalTradeAddress/PostcodeCode'), 'BT-38 SellerTradeParty/PostalTradeAddress');
  neu(0, 'lieferant_ort', text(verkaeufer, 'PostalTradeAddress/CityName'), 'BT-37 SellerTradeParty/PostalTradeAddress');
  neu(0, 'lieferant_ust_idnr', text(ustId), 'BT-31 SellerTradeParty/SpecifiedTaxRegistration');
  neu(0, 'lieferant_iban', text(zahlung, 'PayeePartyCreditorFinancialAccount/IBANID'), 'BT-84 PayeePartyCreditorFinancialAccount');
  neu(0, 'lieferant_bic', text(zahlung, 'PayeeSpecifiedCreditorFinancialInstitution/BICID'), 'BT-86 PayeeSpecifiedCreditorFinancialInstitution');
  neu(0, 'empfaenger_name', text(kaeufer, 'Name'), 'BT-44 BuyerTradeParty/Name');
  neu(0, 'netto', text(summen, 'TaxBasisTotalAmount'), 'BT-109 TaxBasisTotalAmount');
  neu(0, 'steuer', text(steuer), 'BT-110 TaxTotalAmount');
  neu(0, 'brutto', text(summen, 'GrandTotalAmount'), 'BT-112 GrandTotalAmount');
  neu(0, 'faellig_am', datum(text(abrechnung, 'SpecifiedTradePaymentTerms/DueDateDateTime/DateTimeString')), 'BT-9 SpecifiedTradePaymentTerms');

  kinder(kopf, 'IncludedSupplyChainTradeLineItem').forEach((zeile, i) => {
    const nr = Number(text(zeile, 'AssociatedDocumentLineDocument/LineID')) || i + 1;
    const menge = pfad(zeile, 'SpecifiedLineTradeDelivery/BilledQuantity');
    const stelle = `Position ${nr}`;
    neu(nr, 'artikel_nr', text(zeile, 'SpecifiedTradeProduct/SellerAssignedID'), `BT-155 ${stelle}`);
    neu(nr, 'bezeichnung', text(zeile, 'SpecifiedTradeProduct/Name'), `BT-153 ${stelle}`);
    neu(nr, 'menge', text(menge), `BT-129 ${stelle}`);
    neu(nr, 'einheit', menge?.attr.unitCode ?? null, `BT-130 ${stelle}`);
    neu(nr, 'einzelpreis', text(zeile, 'SpecifiedLineTradeAgreement/NetPriceProductTradePrice/ChargeAmount'), `BT-146 ${stelle}`);
    neu(nr, 'steuersatz', text(zeile, 'SpecifiedLineTradeSettlement/ApplicableTradeTax/RateApplicablePercent'), `BT-152 ${stelle}`);
    neu(nr, 'netto', text(zeile, 'SpecifiedLineTradeSettlement/SpecifiedTradeSettlementLineMonetarySummation/LineTotalAmount'), `BT-131 ${stelle}`);
  });
}

return {
  json: {
    rechnung_id: $('Dokumentart').item.json.rechnung_id,
    syntax: rechnung ? 'CII' : 'nicht unterstützt',
    anzahl_felder: felder.length,
    felder,
  },
};
