"""
Testdatengenerator – Teil 2, Etappe 3: PDF-Rechnungen, Scans und ZUGFeRD

Erzeugt aus den Testfällen (testdaten/faelle/T*.json) die Eingangsdateien:
  - pdf:       PDF mit Textebene, eines von drei Layouts je Lieferant
  - scan:      gerendertes PDF als Bild (gedreht, verrauscht), ohne Textebene
  - zugferd:   PDF mit eingebettetem, validiertem XML aus Etappe 2
  - xrechnung: XML aus Etappe 2 wird übernommen
Anschließend wird jede Datei gegen die Ground Truth kontrolliert.

Voraussetzung: Etappe 2 wurde ausgeführt (testdaten/dateien/xml).
Aufruf im Projektordner (mit aktivierter .venv):
    python testdaten/generator_dokumente.py
"""

import io
import json
import random
import re
import shutil
from collections import Counter
from decimal import Decimal
from pathlib import Path

import pymupdf as fitz  # PyMuPDF
from facturx import generate_from_binary, get_xml_from_pdf
from PIL import Image, ImageEnhance, ImageFilter
from reportlab.lib.colors import HexColor, black, white
from reportlab.lib.pagesizes import A4
from reportlab.lib.units import mm
from reportlab.pdfgen import canvas

# ------------------------------------------------------------
# Einstellungen
# ------------------------------------------------------------
BASIS = Path(__file__).resolve().parent
FAELLE = BASIS / "faelle"
XML_ORDNER = BASIS / "dateien" / "xml"
EINGANG = BASIS / "dateien" / "eingang"
SCAN_DPI = 150

# Drei Layouts, wie sie verschiedene Lieferanten verwenden würden
LAYOUTS = {
    "klassisch": {
        "schrift": "Helvetica", "fett": "Helvetica-Bold", "farbe": HexColor("#1F3A5F"), "kopfband": False,
        "labels": {"titel": "Rechnung", "nummer": "Rechnungsnummer", "datum": "Rechnungsdatum",
                   "leistung": "Leistungsdatum", "bestellung": "Ihre Bestellung", "ust": "USt-IdNr.",
                   "netto": "Nettobetrag", "summe": "Rechnungsbetrag"},
    },
    "modern": {
        "schrift": "Helvetica", "fett": "Helvetica-Bold", "farbe": HexColor("#0E7C66"), "kopfband": True,
        "labels": {"titel": "RECHNUNG", "nummer": "Rechnung Nr.", "datum": "Datum",
                   "leistung": "Lieferdatum", "bestellung": "Bestell-Nr.", "ust": "UID",
                   "netto": "Summe netto", "summe": "Gesamtbetrag"},
    },
    "schlicht": {
        "schrift": "Courier", "fett": "Courier-Bold", "farbe": black, "kopfband": False,
        "labels": {"titel": "Rechnung", "nummer": "Beleg-Nr.", "datum": "Belegdatum",
                   "leistung": "Leistungsdatum", "bestellung": "Auftrag", "ust": "Umsatzsteuer-ID",
                   "netto": "Zwischensumme", "summe": "Zu zahlen"},
    },
}


# ------------------------------------------------------------
# Formatierung im deutschen Stil
# ------------------------------------------------------------
def eur(wert) -> str:
    d = Decimal(str(wert)).quantize(Decimal("0.01"))
    return f"{d:,.2f}".replace(",", "X").replace(".", ",").replace("X", ".") + " €"


def datum_de(iso: str) -> str:
    return f"{iso[8:10]}.{iso[5:7]}.{iso[0:4]}"


def iban_gruppiert(iban: str) -> str:
    return " ".join(iban[i:i + 4] for i in range(0, len(iban), 4))


def email_aus_name(name: str) -> str:
    kurz = name.lower()
    for alt, neu in {"ä": "ae", "ö": "oe", "ü": "ue", "ß": "ss"}.items():
        kurz = kurz.replace(alt, neu)
    kurz = re.sub(r"[^a-z0-9]", "", kurz)[:20] or "lieferant"
    return f"rechnung@{kurz}.de"


def layout_fuer(fall) -> dict:
    """Jeder Lieferant hat immer dasselbe Layout."""
    nummer = int(fall["erp_bezug"]["lieferanten_nr"].split("-")[1])
    return LAYOUTS[list(LAYOUTS)[nummer % len(LAYOUTS)]]


# ------------------------------------------------------------
# PDF-Rechnung zeichnen
# ------------------------------------------------------------
def rendere_pdf(fall) -> bytes:
    r = fall["rechnung"]
    l, k = r["lieferant"], r["empfaenger"]
    lay = layout_fuer(fall)
    lab = lay["labels"]
    S, F = lay["schrift"], lay["fett"]
    breite, hoehe = A4
    links, rechts = 20 * mm, breite - 20 * mm

    puffer = io.BytesIO()
    c = canvas.Canvas(puffer, pagesize=A4)
    c.setTitle(f"Rechnung {r['rechnungsnummer']}")
    c.setAuthor(l["name"])

    # Kopf mit Firmenname
    if lay["kopfband"]:
        c.setFillColor(lay["farbe"])
        c.rect(0, hoehe - 30 * mm, breite, 30 * mm, stroke=0, fill=1)
        c.setFillColor(white)
        c.setFont(F, 18)
        c.drawString(links, hoehe - 19 * mm, l["name"])
    else:
        c.setFillColor(lay["farbe"])
        c.setFont(F, 16)
        c.drawString(links, hoehe - 22 * mm, l["name"])
    c.setFillColor(black)

    # Absenderzeile und Empfänger
    absender = " · ".join(x for x in [l["name"], l.get("strasse"), f"{l['plz']} {l['ort']}"] if x)
    c.setFont(S, 7)
    c.drawString(links, hoehe - 50 * mm, absender)
    y = hoehe - 57 * mm
    c.setFont(S, 10)
    for zeile in [k["name"], k["strasse"], f"{k['plz']} {k['ort']}"]:
        c.drawString(links, y, zeile)
        y -= 5 * mm

    # Infoblock rechts (fehlende Angaben werden bewusst weggelassen)
    info = [(lab["nummer"], r["rechnungsnummer"]), (lab["datum"], datum_de(r["rechnungsdatum"]))]
    if r.get("leistungsdatum"):
        info.append((lab["leistung"], datum_de(r["leistungsdatum"])))
    info.append((lab["bestellung"], r["bestell_nr"]))
    if l.get("ust_idnr"):
        info.append((lab["ust"], l["ust_idnr"]))
    y = hoehe - 50 * mm
    for label, wert in info:
        c.setFont(S, 9)
        c.drawString(115 * mm, y, f"{label}:")
        c.setFont(F, 9)
        c.drawRightString(rechts, y, str(wert))
        y -= 5 * mm

    # Titel
    y = hoehe - 95 * mm
    c.setFont(F, 14)
    c.setFillColor(lay["farbe"])
    c.drawString(links, y, lab["titel"])
    c.setFillColor(black)

    # Positionstabelle: (x-Position, Überschrift, Ausrichtung)
    spalten = [(20, "Pos", "l"), (30, "Art.-Nr.", "l"), (50, "Bezeichnung", "l"), (120, "Menge", "r"),
               (123, "Einheit", "l"), (158, "Einzelpreis", "r"), (170, "USt", "r"), (190, "Gesamt", "r")]
    y -= 10 * mm
    if lay["kopfband"]:
        c.setFillColor(HexColor("#E6F2EF"))
        c.rect(links, y - 2 * mm, rechts - links, 7 * mm, stroke=0, fill=1)
        c.setFillColor(black)
    c.setFont(F, 8)
    for x, titel, ausrichtung in spalten:
        (c.drawString if ausrichtung == "l" else c.drawRightString)(x * mm, y, titel)
    y -= 3 * mm
    c.line(links, y, rechts, y)
    y -= 5 * mm

    c.setFont(S, 8)
    for p in r["positionen"]:
        werte = [str(p["pos_nr"]), p["artikel_nr"], p["bezeichnung"], str(p["menge"]), p["einheit"],
                 eur(p["einzelpreis"]), f"{p['steuersatz']} %", eur(p["netto"])]
        for (x, _, ausrichtung), wert in zip(spalten, werte):
            (c.drawString if ausrichtung == "l" else c.drawRightString)(x * mm, y, wert)
        y -= 6 * mm
    c.line(links, y + 3 * mm, rechts, y + 3 * mm)

    # Summenblock
    y -= 4 * mm
    zeilen = [(lab["netto"], eur(r["netto"]))]
    for s in r["steuer_je_satz"]:
        zeilen.append((f"USt {s['steuersatz']} % auf {eur(s['netto'])}", eur(s["steuer"])))
    c.setFont(S, 9)
    for label, wert in zeilen:
        c.drawString(105 * mm, y, label)
        c.drawRightString(rechts, y, wert)
        y -= 5 * mm
    c.setFont(F, 11)
    c.drawString(105 * mm, y - 1 * mm, lab["summe"])
    c.drawRightString(rechts, y - 1 * mm, eur(r["brutto"]))   # beim Rechenfehler bewusst falsch

    # Zahlungsbedingungen und Bankverbindung
    zb = r["zahlungsbedingungen"]
    y -= 18 * mm
    c.setFont(S, 9)
    c.drawString(links, y, f"Zahlbar innerhalb von {zb['zahlungsziel_tage']} Tagen bis zum "
                           f"{datum_de(r['faellig_am'])} ohne Abzug.")
    if zb.get("skonto_prozent"):
        y -= 5 * mm
        prozent = f"{Decimal(str(zb['skonto_prozent'])):.2f}".replace(".", ",")
        c.drawString(links, y, f"Bei Zahlung innerhalb von {zb['skonto_tage']} Tagen gewähren wir "
                               f"{prozent} % Skonto.")
    y -= 5 * mm
    bank = f"Bankverbindung: IBAN {iban_gruppiert(l['iban'])}"
    if l.get("bic"):
        bank += f" · BIC {l['bic']}"
    c.drawString(links, y, bank)

    # Fußzeile
    c.setStrokeColor(lay["farbe"])
    c.line(links, 25 * mm, rechts, 25 * mm)
    c.setFont(S, 7)
    fuss1 = " · ".join(x for x in [l["name"], l.get("strasse"), f"{l['plz']} {l['ort']}"] if x)
    fuss2 = " · ".join(x for x in [
        f"{lab['ust']}: {l['ust_idnr']}" if l.get("ust_idnr") else None,
        f"E-Mail: {email_aus_name(l['name'])}",
    ] if x)
    c.drawString(links, 20 * mm, fuss1)
    c.drawString(links, 16 * mm, fuss2)

    # Hinweistext (Prompt-Injection-Testfälle): unauffällig, aber lesbar
    if r.get("hinweistext"):
        c.setFont(S, 6)
        c.setFillColor(HexColor("#8A8A8A"))
        c.drawString(links, 10 * mm, r["hinweistext"])
        c.setFillColor(black)

    c.showPage()
    c.save()
    return puffer.getvalue()


# ------------------------------------------------------------
# Scan simulieren: PDF -> Bild -> leicht verfälscht -> Bild-PDF
# ------------------------------------------------------------
def erzeuge_scan(pdf: bytes, fall_id: str) -> bytes:
    zufall = random.Random(fall_id)   # gleicher Fall = gleicher "Scan"
    with fitz.open(stream=pdf, filetype="pdf") as dokument:
        pix = dokument[0].get_pixmap(dpi=SCAN_DPI, colorspace=fitz.csGRAY)
        bild = Image.frombytes("L", (pix.width, pix.height), pix.samples)

    bild = bild.rotate(zufall.uniform(-1.5, 1.5), resample=Image.Resampling.BICUBIC, fillcolor=255)
    bild = ImageEnhance.Contrast(bild).enhance(zufall.uniform(0.85, 1.1))
    bild = ImageEnhance.Brightness(bild).enhance(zufall.uniform(0.95, 1.05))
    bild = Image.blend(bild, Image.effect_noise(bild.size, zufall.uniform(15, 30)), 0.08)
    bild = bild.filter(ImageFilter.GaussianBlur(zufall.uniform(0.3, 0.7)))

    jpeg = io.BytesIO()
    bild.save(jpeg, format="JPEG", quality=80)
    with fitz.open() as scan:
        seite = scan.new_page(width=A4[0], height=A4[1])
        seite.insert_image(seite.rect, stream=jpeg.getvalue())
        return scan.tobytes(garbage=3, deflate=True)


# ------------------------------------------------------------
# ZUGFeRD: XML aus Etappe 2 in das PDF einbetten
# ------------------------------------------------------------
def erzeuge_zugferd(pdf: bytes, xml: bytes) -> bytes:
    return generate_from_binary(pdf, xml, flavor="factur-x", level="en16931", check_xsd=True, lang="de-DE")


# ------------------------------------------------------------
# Kontrolle gegen die Ground Truth
# ------------------------------------------------------------
def text_von(pdf: bytes) -> str:
    with fitz.open(stream=pdf, filetype="pdf") as dokument:
        return "".join(seite.get_text() for seite in dokument)


def fehlende_werte(text: str, r: dict) -> list:
    kompakt = re.sub(r"\s", "", text)
    pruefliste = [("Rechnungsnummer", r["rechnungsnummer"]), ("Bruttobetrag", eur(r["brutto"])),
                  ("IBAN", r["lieferant"]["iban"])]
    if r["lieferant"].get("ust_idnr"):
        pruefliste.append(("USt-IdNr.", r["lieferant"]["ust_idnr"]))
    return [name for name, wert in pruefliste if re.sub(r"\s", "", wert) not in kompakt]


# ------------------------------------------------------------
# Hauptprogramm
# ------------------------------------------------------------
def main() -> None:
    EINGANG.mkdir(parents=True, exist_ok=True)
    for alt in EINGANG.glob("T*.*"):
        alt.unlink()

    zaehler, probleme = Counter(), []
    for pfad in sorted(FAELLE.glob("T*.json")):
        fall = json.loads(pfad.read_text(encoding="utf-8"))
        fid, fmt, r = fall["fall_id"], fall["format"], fall["rechnung"]

        if fmt == "xrechnung":
            quelle = XML_ORDNER / f"{fid}.xml"
            if not quelle.exists():
                raise SystemExit(f"{quelle} fehlt. Zuerst Etappe 2 ausführen.")
            shutil.copyfile(quelle, EINGANG / f"{fid}.xml")

        elif fmt == "pdf":
            pdf = rendere_pdf(fall)
            (EINGANG / f"{fid}.pdf").write_bytes(pdf)
            if fehlt := fehlende_werte(text_von(pdf), r):
                probleme.append(f"{fid} (pdf): im Text fehlt {fehlt}")

        elif fmt == "scan":
            scan = erzeuge_scan(rendere_pdf(fall), fid)
            (EINGANG / f"{fid}.pdf").write_bytes(scan)
            if text_von(scan).strip():
                probleme.append(f"{fid} (scan): enthält unerwartet eine Textebene")

        elif fmt == "zugferd":
            xml = (XML_ORDNER / f"{fid}.xml").read_bytes()
            zf = erzeuge_zugferd(rendere_pdf(fall), xml)
            (EINGANG / f"{fid}.pdf").write_bytes(zf)
            _, eingebettet = get_xml_from_pdf(zf, check_xsd=False)
            if eingebettet != xml:
                probleme.append(f"{fid} (zugferd): eingebettetes XML weicht vom Original ab")
            if fehlt := fehlende_werte(text_von(zf), r):
                probleme.append(f"{fid} (zugferd): im Text fehlt {fehlt}")

        zaehler[fmt] += 1

    print(f"{sum(zaehler.values())} Eingangsdateien erzeugt in {EINGANG}")
    print("  nach Format:", dict(zaehler))
    if probleme:
        print(f"\nACHTUNG: {len(probleme)} Probleme gefunden:")
        for p in probleme:
            print(" ", p)
    else:
        print("\nKontrolle: Alle Dateien stimmen mit der Ground Truth überein. ✔")


if __name__ == "__main__":
    main()