"""
Testdatengenerator – Teil 2, Etappe 2: E-Rechnungen (XRechnung/ZUGFeRD-XML)

Erzeugt aus den Testfällen (testdaten/faelle/T*.json) für alle E-Rechnungen
eine XML-Datei in der Syntax UN/CEFACT CII nach XRechnung 3.0 und prüft
jede Datei mit dem KoSIT-Validator. Für ZUGFeRD wird dasselbe XML später
(Etappe 3) in ein PDF eingebettet.

Voraussetzung: KoSIT-Container läuft (docker compose up -d).
Aufruf im Projektordner (mit aktivierter .venv):
    python testdaten/generator_erechnung.py
"""

import csv
import json
import re
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET
from decimal import Decimal
from pathlib import Path

from faker import Faker

# ------------------------------------------------------------
# Einstellungen
# ------------------------------------------------------------
BASIS = Path(__file__).resolve().parent
FAELLE = BASIS / "faelle"
AUSGABE_XML = BASIS / "dateien" / "xml"
AUSGABE_PRUEFUNG = BASIS / "validierung"
KOSIT_URL = "http://localhost:8081/"

XRECHNUNG_ID = "urn:cen.eu:en16931:2017#compliant#urn:xeinkauf.de:kosit:xrechnung_3.0"
GESCHAEFTSPROZESS_ID = "urn:fdc:peppol.eu:2017:poacc:billing:01:1.0"   # BT-23
KAEUFERREFERENZ = "BH-EINKAUF-01"          # BT-10, in XRechnung Pflicht
KAEUFER_EMAIL = "rechnungseingang@beispiel-handels.de"
EINHEITEN = {"Stück": "H87", "Pack": "XPK"}  # UN/ECE-Einheitencodes

NS = {
    "rsm": "urn:un:unece:uncefact:data:standard:CrossIndustryInvoice:100",
    "ram": "urn:un:unece:uncefact:data:standard:ReusableAggregateBusinessInformationEntity:100",
    "udt": "urn:un:unece:uncefact:data:standard:UnqualifiedDataType:100",
    "qdt": "urn:un:unece:uncefact:data:standard:QualifiedDataType:100",
}
for praefix, uri in NS.items():
    ET.register_namespace(praefix, uri)


# ------------------------------------------------------------
# Hilfsfunktionen zum Aufbau des XML
# ------------------------------------------------------------
def el(eltern, tag, text=None, **attribute):
    praefix, name = tag.split(":")
    e = ET.SubElement(eltern, f"{{{NS[praefix]}}}{name}", {k: str(v) for k, v in attribute.items()})
    if text is not None:
        e.text = str(text)
    return e


def datum(eltern, tag, iso_datum):
    """Datum im CII-Format 102 (JJJJMMTT)."""
    el(el(eltern, tag), "udt:DateTimeString", iso_datum.replace("-", ""), format="102")


def geld(wert) -> str:
    return f"{Decimal(str(wert)):.2f}"


def email_aus_name(name: str) -> str:
    kurz = name.lower()
    for alt, neu in {"ä": "ae", "ö": "oe", "ü": "ue", "ß": "ss"}.items():
        kurz = kurz.replace(alt, neu)
    kurz = re.sub(r"[^a-z0-9]", "", kurz)[:20] or "lieferant"
    return f"rechnung@{kurz}.de"


def adresse(eltern, partei):
    a = el(eltern, "ram:PostalTradeAddress")
    el(a, "ram:PostcodeCode", partei["plz"])
    if partei.get("strasse"):
        el(a, "ram:LineOne", partei["strasse"])
    el(a, "ram:CityName", partei["ort"])
    el(a, "ram:CountryID", partei["land"])


def zahlungstext(zb) -> str:
    text = f"Zahlbar innerhalb von {zb['zahlungsziel_tage']} Tagen ohne Abzug."
    if zb.get("skonto_prozent"):
        prozent = Decimal(str(zb["skonto_prozent"]))
        text = f"#SKONTO#TAGE={zb['skonto_tage']}#PROZENT={prozent:.2f}#\n" + text
    return text


# ------------------------------------------------------------
# XRechnung (CII) aus einem Testfall erzeugen
# ------------------------------------------------------------
def baue_cii(fall) -> bytes:
    r = fall["rechnung"]
    l, k = r["lieferant"], r["empfaenger"]
    kontakt = Faker("de_DE")
    kontakt.seed_instance(fall["fall_id"])          # gleicher Fall = gleicher Ansprechpartner
    lieferant_email = email_aus_name(l["name"])

    wurzel = ET.Element(f"{{{NS['rsm']}}}CrossIndustryInvoice")

    kontext = el(wurzel, "rsm:ExchangedDocumentContext")
    el(el(kontext, "ram:BusinessProcessSpecifiedDocumentContextParameter"), "ram:ID", GESCHAEFTSPROZESS_ID)
    el(el(kontext, "ram:GuidelineSpecifiedDocumentContextParameter"), "ram:ID", XRECHNUNG_ID)

    dokument = el(wurzel, "rsm:ExchangedDocument")
    el(dokument, "ram:ID", r["rechnungsnummer"])          # BT-1
    el(dokument, "ram:TypeCode", "380")                   # Rechnung
    datum(dokument, "ram:IssueDateTime", r["rechnungsdatum"])

    vorgang = el(wurzel, "rsm:SupplyChainTradeTransaction")

    # Positionen
    for p in r["positionen"]:
        pos = el(vorgang, "ram:IncludedSupplyChainTradeLineItem")
        el(el(pos, "ram:AssociatedDocumentLineDocument"), "ram:LineID", p["pos_nr"])
        produkt = el(pos, "ram:SpecifiedTradeProduct")
        el(produkt, "ram:SellerAssignedID", p["artikel_nr"])
        el(produkt, "ram:Name", p["bezeichnung"])
        el(el(el(pos, "ram:SpecifiedLineTradeAgreement"), "ram:NetPriceProductTradePrice"),
           "ram:ChargeAmount", geld(p["einzelpreis"]))
        el(el(pos, "ram:SpecifiedLineTradeDelivery"), "ram:BilledQuantity", p["menge"],
           unitCode=EINHEITEN[p["einheit"]])
        abrechnung = el(pos, "ram:SpecifiedLineTradeSettlement")
        steuer = el(abrechnung, "ram:ApplicableTradeTax")
        el(steuer, "ram:TypeCode", "VAT")
        el(steuer, "ram:CategoryCode", "S")
        el(steuer, "ram:RateApplicablePercent", p["steuersatz"])
        el(el(abrechnung, "ram:SpecifiedTradeSettlementLineMonetarySummation"),
           "ram:LineTotalAmount", geld(p["netto"]))

    # Vereinbarung: Käuferreferenz, Verkäufer, Käufer, Bestellbezug
    vereinbarung = el(vorgang, "ram:ApplicableHeaderTradeAgreement")
    el(vereinbarung, "ram:BuyerReference", KAEUFERREFERENZ)

    verkaeufer = el(vereinbarung, "ram:SellerTradeParty")
    el(verkaeufer, "ram:Name", l["name"])
    ansprechpartner = el(verkaeufer, "ram:DefinedTradeContact")
    el(ansprechpartner, "ram:PersonName", kontakt.name())
    el(el(ansprechpartner, "ram:TelephoneUniversalCommunication"), "ram:CompleteNumber", kontakt.phone_number())
    el(el(ansprechpartner, "ram:EmailURIUniversalCommunication"), "ram:URIID", lieferant_email)
    adresse(verkaeufer, l)
    el(el(verkaeufer, "ram:URIUniversalCommunication"), "ram:URIID", lieferant_email, schemeID="EM")
    if l.get("ust_idnr"):
        el(el(verkaeufer, "ram:SpecifiedTaxRegistration"), "ram:ID", l["ust_idnr"], schemeID="VA")

    kaeufer = el(vereinbarung, "ram:BuyerTradeParty")
    el(kaeufer, "ram:Name", k["name"])
    adresse(kaeufer, k)
    el(el(kaeufer, "ram:URIUniversalCommunication"), "ram:URIID", KAEUFER_EMAIL, schemeID="EM")

    el(el(vereinbarung, "ram:BuyerOrderReferencedDocument"), "ram:IssuerAssignedID", r["bestell_nr"])

    # Lieferung: Leistungsdatum (fehlt bei einem Teil der Fehlerfälle bewusst)
    lieferung = el(vorgang, "ram:ApplicableHeaderTradeDelivery")
    if r.get("leistungsdatum"):
        datum(el(lieferung, "ram:ActualDeliverySupplyChainEvent"), "ram:OccurrenceDateTime", r["leistungsdatum"])

    # Abrechnung: Zahlungsweg, Steuern, Zahlungsbedingungen, Summen
    abrechnung = el(vorgang, "ram:ApplicableHeaderTradeSettlement")
    el(abrechnung, "ram:InvoiceCurrencyCode", "EUR")

    zahlweg = el(abrechnung, "ram:SpecifiedTradeSettlementPaymentMeans")
    el(zahlweg, "ram:TypeCode", "58")                     # SEPA-Überweisung
    el(el(zahlweg, "ram:PayeePartyCreditorFinancialAccount"), "ram:IBANID", l["iban"])
    if l.get("bic"):
        el(el(zahlweg, "ram:PayeeSpecifiedCreditorFinancialInstitution"), "ram:BICID", l["bic"])

    for s in r["steuer_je_satz"]:
        steuer = el(abrechnung, "ram:ApplicableTradeTax")
        el(steuer, "ram:CalculatedAmount", geld(s["steuer"]))
        el(steuer, "ram:TypeCode", "VAT")
        el(steuer, "ram:BasisAmount", geld(s["netto"]))
        el(steuer, "ram:CategoryCode", "S")
        el(steuer, "ram:RateApplicablePercent", s["steuersatz"])

    bedingungen = el(abrechnung, "ram:SpecifiedTradePaymentTerms")
    el(bedingungen, "ram:Description", zahlungstext(r["zahlungsbedingungen"]))
    datum(bedingungen, "ram:DueDateDateTime", r["faellig_am"])

    summen = el(abrechnung, "ram:SpecifiedTradeSettlementHeaderMonetarySummation")
    el(summen, "ram:LineTotalAmount", geld(r["netto"]))
    el(summen, "ram:TaxBasisTotalAmount", geld(r["netto"]))
    el(summen, "ram:TaxTotalAmount", geld(r["steuer"]), currencyID="EUR")
    el(summen, "ram:GrandTotalAmount", geld(r["brutto"]))   # beim Rechenfehler bewusst falsch
    el(summen, "ram:DuePayableAmount", geld(r["brutto"]))

    ET.indent(wurzel)
    return ET.tostring(wurzel, encoding="UTF-8", xml_declaration=True)


# ------------------------------------------------------------
# Prüfung mit dem KoSIT-Validator
# ------------------------------------------------------------
def validiere(xml: bytes, dateiname: str):
    anfrage = urllib.request.Request(
        KOSIT_URL + dateiname, data=xml, method="POST",
        headers={"Content-Type": "application/xml"},
    )
    try:
        with urllib.request.urlopen(anfrage, timeout=60) as antwort:
            return antwort.status, antwort.read()
    except urllib.error.HTTPError as fehler:
        return fehler.code, fehler.read()


def fehlerregeln(bericht: bytes) -> list:
    """Regel-IDs aller Fehler (error/fatal) aus dem Prüfbericht."""
    regeln = set()
    try:
        wurzel = ET.fromstring(bericht)
    except ET.ParseError:
        return ["Bericht nicht lesbar"]
    for e in wurzel.iter():
        if e.tag.endswith("message") and e.attrib.get("level") in ("error", "fatal"):
            regeln.add(e.attrib.get("code") or e.attrib.get("id") or "?")
    return sorted(regeln)


def erwartet_abgelehnt(fall) -> bool:
    """Welche Testfälle verletzen technische Geschäftsregeln (EN 16931/XRechnung)?"""
    if fall["fehlertyp"] == "rechenfehler":
        return True                                     # BR-CO-15
    if fall["fehlertyp"] == "fehlende_pflichtangabe" and not fall["rechnung"]["lieferant"]["ust_idnr"]:
        return True                                     # BR-S-02
    return False


# ------------------------------------------------------------
# Hauptprogramm
# ------------------------------------------------------------
def main() -> None:
    try:
        urllib.request.urlopen(KOSIT_URL, timeout=10)
    except urllib.error.HTTPError:
        pass                                            # Server antwortet, das reicht
    except Exception:
        raise SystemExit("KoSIT-Validator nicht erreichbar. Läuft 'docker compose up -d'?")

    AUSGABE_XML.mkdir(parents=True, exist_ok=True)
    AUSGABE_PRUEFUNG.mkdir(parents=True, exist_ok=True)
    for alt in list(AUSGABE_XML.glob("T*.xml")) + list(AUSGABE_PRUEFUNG.glob("T*.xml")):
        alt.unlink()

    faelle = []
    for pfad in sorted(FAELLE.glob("T*.json")):
        fall = json.loads(pfad.read_text(encoding="utf-8"))
        if fall["format"] in ("xrechnung", "zugferd"):
            faelle.append(fall)

    ergebnisse, abweichungen = [], []
    for fall in faelle:
        dateiname = f"{fall['fall_id']}.xml"
        xml = baue_cii(fall)
        (AUSGABE_XML / dateiname).write_bytes(xml)

        status, bericht = validiere(xml, dateiname)
        (AUSGABE_PRUEFUNG / dateiname).write_bytes(bericht)
        akzeptiert = status == 200
        regeln = [] if akzeptiert else fehlerregeln(bericht)

        erwartung = not erwartet_abgelehnt(fall)
        if akzeptiert != erwartung:
            abweichungen.append((fall["fall_id"], fall["fehlertyp"], status, regeln))
        ergebnisse.append([fall["fall_id"], fall["format"], fall["fehlertyp"] or "fehlerfrei",
                           "akzeptiert" if akzeptiert else "abgelehnt",
                           "akzeptiert" if erwartung else "abgelehnt", ",".join(regeln)])

    with open(AUSGABE_PRUEFUNG / "ergebnis.csv", "w", encoding="utf-8", newline="") as datei:
        w = csv.writer(datei, delimiter=";")
        w.writerow(["fall_id", "format", "fehlertyp", "kosit_ergebnis", "erwartet", "verletzte_regeln"])
        w.writerows(ergebnisse)

    akzeptiert = sum(1 for e in ergebnisse if e[3] == "akzeptiert")
    print(f"{len(faelle)} E-Rechnungen erzeugt und geprüft")
    print(f"  akzeptiert: {akzeptiert}, abgelehnt: {len(faelle) - akzeptiert}")
    print(f"  Dateien:    {AUSGABE_XML}")
    print(f"  Berichte:   {AUSGABE_PRUEFUNG}")
    if abweichungen:
        print(f"\nACHTUNG: {len(abweichungen)} Ergebnisse weichen von der Erwartung ab:")
        for fall_id, typ, status, regeln in abweichungen:
            print(f"  {fall_id} ({typ or 'fehlerfrei'}): HTTP {status}, Regeln {regeln}")
    else:
        print("\nAlle Validierungsergebnisse entsprechen der Erwartung. ✔")


if __name__ == "__main__":
    main()