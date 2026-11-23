"""
Testsatz D: Belastungstest D01 bis D14

Rechnungen unter erschwerten Bedingungen: harter Scan, Stempel über einem
Betrag, handschriftlicher Vermerk, mehrseitige Rechnung, ungewöhnliches
Querformat ohne Tabellenlinien, Fax-Qualität und Foto. Je Art eine
fehlerfreie und eine fehlerhafte Rechnung. Geprüft wird, ob das System bei
schlechterem Lesen sicher bleibt: Unsichere oder fehlende Angaben sollen zur
Klärung führen, eine fehlerhafte Rechnung darf nicht gebucht werden.

Erzeugt:
  - testdaten/faelle/Dxx.json und testdaten/faelle/belastung.csv
  - testdaten/dateien/eingang/Dxx.pdf
  - db/07-testdaten-belastung.sql (Bestellungen und Wareneingänge, B-SZ-1201 ff.)

Die SQL-Datei vor dem Einspeisen ausführen:
    docker compose exec -T postgres psql -U ba -d rechnungspruefung -v ON_ERROR_STOP=1 < db/07-testdaten-belastung.sql

Aufruf im Projektordner (mit aktivierter .venv):
    python testdaten/generator_belastung.py
"""

import csv
import io
import json
import random
import sys
from pathlib import Path

import pymupdf as fitz
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps
from reportlab.lib.colors import HexColor, black
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.units import mm
from reportlab.pdfgen import canvas

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generator_dokumente import datum_de, email_aus_name, iban_gruppiert  # noqa: E402
from generator_szenarien import baue_fall, betrag, rendere, LIEFERANTEN  # noqa: E402

BASIS = Path(__file__).resolve().parent
FAELLE = BASIS / "faelle"
EINGANG = BASIS / "dateien" / "eingang"
SQL = BASIS.parent / "db" / "07-testdaten-belastung.sql"
FREMDE_IBAN = "DE11500105170648489811"     # gültige Prüfziffer, bei keinem Lieferanten hinterlegt

# Katalog: (artikel_nr, bezeichnung, einheit, preis, steuersatz)
K = {
    "papier": ("A-1001", "Kopierpapier A4, 500 Blatt", "Pack", "4.80", 19),
    "toner": ("A-1002", "Toner schwarz, Laserdrucker", "Stück", "69.90", 19),
    "ordner": ("A-1004", "Ordner breit, blau", "Stück", "2.90", 19),
    "monitor": ("A-2002", "Monitor 27 Zoll", "Stück", "219.00", 19),
    "dock": ("A-2003", "USB-C-Dockingstation", "Stück", "149.00", 19),
    "maus": ("A-2004", "Tastatur und Maus, Set", "Stück", "49.90", 19),
    "stuhl": ("A-3001", "Bürostuhl ergonomisch", "Stück", "289.00", 19),
    "buch": ("A-5001", "Fachbuch Umsatzsteuerrecht 2026", "Stück", "59.00", 7),
    "zentrifuge": ("L-900", "Laborzentrifuge, Tischgerät", "Stück", "3980.00", 19),
    "pipetten": ("L-120", "Pipettenspitzen 1000 µl, 960 Stück", "Pack", "38.50", 19),
    "panel": ("E-200", "LED-Panel 60x60", "Stück", "34.50", 19),
    "kabel": ("E-310", "Verlängerungskabel 5 m", "Stück", "12.90", 19),
    "sauger": ("E-500", "Industriestaubsauger 30 l", "Stück", "489.00", 19),
    "rollup": ("D-30", "Roll-up 85x200", "Stück", "189.00", 19),
    "visit": ("D-10", "Visitenkarten, 250 Stück", "Pack", "24.00", 19),
}
MEHRSEITIG = ["papier", "toner", "ordner", "monitor", "dock", "maus", "stuhl", "buch", "panel", "kabel",
              "rollup", "visit"]


def pos(*eintraege):
    """(katalog, menge[, preis_auf_rechnung]) -> Positionen der Rechnung und der Bestellung."""
    rechnung, bestellung = [], []
    for e in eintraege:
        art, bez, einheit, preis, satz = K[e[0]]
        menge = e[1]
        preis_rechnung = e[2] if len(e) > 2 else preis
        rechnung.append((art, bez, menge, einheit, preis_rechnung, satz))
        bestellung.append((art, bez, menge, einheit, preis, satz))
    return rechnung, bestellung


def fall(nr, titel, lf, verfremdung, rnr, eintraege, erwartet, befunde, hinweis, **extra):
    rech, best = pos(*eintraege)
    return dict(id=f"D{nr:02d}", titel=titel, lf=lf, verfremdung=verfremdung, rnr=rnr, datum="2026-11-05",
                leistung="2026-11-03", bestellung=f"B-SZ-12{nr:02d}", positionen=rech, bestellpositionen=best,
                erwartet=erwartet, befunde=befunde, hinweis=hinweis, **extra)


BELASTUNG = [
    fall(1, "Harter Scan, fehlerfrei", "K-90005", "scan_hart", "LN-2026-0701",
         [("pipetten", 8), ("zentrifuge", 1)], "automatisch", [], "100 dpi, 4° gedreht, blass, verrauscht"),
    fall(2, "Harter Scan mit Rechenfehler", "K-90006", "scan_hart", "HO-77301",
         [("panel", 16), ("kabel", 20)], "manuell", ["rechnerisch"], "Bruttobetrag um 10,00 zu hoch",
         brutto_plus="10.00"),
    fall(3, "Stempel über dem Bruttobetrag, fehlerfrei", "K-90001", "stempel_betrag", "RE-2026-1201",
         [("monitor", 3), ("maus", 3)], "automatisch", [], "Eingangsstempel überdeckt den Bruttobetrag teilweise"),
    fall(4, "Stempel über der IBAN, fremde IBAN", "K-90004", "stempel_iban", "WB-26-3501",
         [("dock", 4)], "manuell", ["iban"], "IBAN nicht hinterlegt, Stempel überdeckt sie teilweise",
         iban=FREMDE_IBAN, bic="COBADEFFXXX"),
    fall(5, "Handschriftlicher Vermerk, fehlerfrei", "K-90007", "handschrift", "DL-4601",
         [("rollup", 3), ("visit", 12)], "automatisch", [], "Vermerk „gepr. 1.250,-“ neben der Summe"),
    fall(6, "Handschriftlicher Vermerk mit Preisabweichung", "K-90001", "handschrift", "RE-2026-1202",
         [("stuhl", 2, "319.00")], "manuell", ["abgleich_bestellung"], "Preis 319,00 statt bestellter 289,00"),
    fall(7, "Zwei Seiten, fehlerfrei", "K-90001", "mehrseitig", "RE-2026-1203",
         [(k, 2) for k in MEHRSEITIG], "automatisch", [], "12 Positionen, Summe auf Seite 2"),
    fall(8, "Zwei Seiten mit Rechenfehler", "K-90004", "mehrseitig", "WB-26-3502",
         [(k, 3) for k in MEHRSEITIG], "manuell", ["rechnerisch"], "Nettobetrag auf Seite 2 um 20,00 zu niedrig",
         netto_minus="20.00"),
    fall(9, "Querformat ohne Tabelle, fehlerfrei", "K-90006", "quer", "HO-77302",
         [("sauger", 1), ("panel", 10)], "automatisch", [], "Summen oben, Positionen als Fließtext"),
    fall(10, "Querformat mit Mengenabweichung", "K-90005", "quer", "LN-2026-0702",
         [("pipetten", 12)], "manuell", ["abgleich_bestellung"], "12 berechnet, 10 bestellt und geliefert",
         bestellmenge=10),
    fall(11, "Fax-Qualität, fehlerfrei", "K-90007", "fax", "DL-4602",
         [("visit", 15), ("rollup", 1)], "automatisch", [], "Schwarzweiß, 100 dpi, Streifen"),
    fall(12, "Fax-Qualität, fremde IBAN", "K-90001", "fax", "RE-2026-1204",
         [("toner", 5), ("papier", 20)], "manuell", ["iban"], "IBAN nicht hinterlegt",
         iban=FREMDE_IBAN, bic="COBADEFFXXX"),
    fall(13, "Foto, fehlerfrei", "K-90004", "foto", "WB-26-3503",
         [("dock", 2), ("maus", 4)], "automatisch", [], "schräg fotografiert, ungleichmäßig belichtet"),
    fall(14, "Foto mit Rechenfehler", "K-90006", "foto", "HO-77303",
         [("sauger", 2)], "manuell", ["rechnerisch"], "Bruttobetrag um 30,00 zu hoch", brutto_plus="30.00"),
    # Erweiterung (16.11.2026): 23 weitere Fälle mit Schwerpunkt Foto und harter Scan
    fall(15, "Foto, fehlerfrei", "K-90001", "foto", "RE-2026-1205",
         [("monitor", 2), ("toner", 4)], "automatisch", [], "schräg fotografiert"),
    fall(16, "Foto, fehlerfrei", "K-90005", "foto", "LN-2026-0703",
         [("zentrifuge", 1)], "automatisch", [], "schräg fotografiert"),
    fall(17, "Foto, fehlerfrei", "K-90007", "foto", "DL-4603",
         [("rollup", 2), ("visit", 10)], "automatisch", [], "schräg fotografiert"),
    fall(18, "Foto mit Rechenfehler", "K-90004", "foto", "WB-26-3504",
         [("dock", 3), ("maus", 2)], "manuell", ["rechnerisch"], "Bruttobetrag um 30,00 zu hoch", brutto_plus="30.00"),
    fall(19, "Foto mit Rechenfehler", "K-90001", "foto", "RE-2026-1206",
         [("stuhl", 3)], "manuell", ["rechnerisch"], "Bruttobetrag um 60,00 zu niedrig", brutto_plus="-60.00"),
    fall(20, "Foto, fremde IBAN", "K-90006", "foto", "HO-77304",
         [("panel", 20)], "manuell", ["iban"], "IBAN nicht hinterlegt", iban=FREMDE_IBAN, bic="COBADEFFXXX"),
    fall(21, "Harter Scan, fehlerfrei", "K-90001", "scan_hart", "RE-2026-1207",
         [("papier", 50), ("ordner", 40)], "automatisch", [], "100 dpi, 4° gedreht, blass, verrauscht"),
    fall(22, "Harter Scan, fehlerfrei", "K-90004", "scan_hart", "WB-26-3505",
         [("monitor", 2), ("dock", 2)], "automatisch", [], "100 dpi, 4° gedreht, blass, verrauscht"),
    fall(23, "Harter Scan, fehlerfrei", "K-90007", "scan_hart", "DL-4604",
         [("visit", 20)], "automatisch", [], "100 dpi, 4° gedreht, blass, verrauscht"),
    fall(24, "Harter Scan mit Rechenfehler", "K-90005", "scan_hart", "LN-2026-0704",
         [("pipetten", 10)], "manuell", ["rechnerisch"], "Bruttobetrag um 10,00 zu hoch", brutto_plus="10.00"),
    fall(25, "Harter Scan mit Rechenfehler", "K-90006", "scan_hart", "HO-77305",
         [("sauger", 1), ("kabel", 10)], "manuell", ["rechnerisch"], "Nettobetrag um 9,00 zu niedrig",
         netto_minus="9.00"),
    fall(26, "Harter Scan mit Preisabweichung", "K-90001", "scan_hart", "RE-2026-1208",
         [("toner", 6, "79.90")], "manuell", ["abgleich_bestellung"], "Preis 79,90 statt bestellter 69,90"),
    fall(27, "Fax-Qualität, fehlerfrei", "K-90004", "fax", "WB-26-3506",
         [("maus", 8)], "automatisch", [], "Schwarzweiß, 100 dpi, Streifen"),
    fall(28, "Fax-Qualität mit Rechenfehler", "K-90007", "fax", "DL-4605",
         [("rollup", 2)], "manuell", ["rechnerisch"], "Bruttobetrag um 20,00 zu hoch", brutto_plus="20.00"),
    fall(29, "Fax-Qualität, fremde IBAN", "K-90005", "fax", "LN-2026-0705",
         [("pipetten", 12)], "manuell", ["iban"], "IBAN nicht hinterlegt", iban=FREMDE_IBAN, bic="COBADEFFXXX"),
    fall(30, "Stempel über dem Bruttobetrag, fehlerfrei", "K-90006", "stempel_betrag", "HO-77306",
         [("panel", 12), ("kabel", 6)], "automatisch", [], "Eingangsstempel überdeckt den Bruttobetrag teilweise"),
    fall(31, "Stempel über dem Bruttobetrag mit Rechenfehler", "K-90001", "stempel_betrag", "RE-2026-1209",
         [("monitor", 4)], "manuell", ["rechnerisch"], "Bruttobetrag um 40,00 zu hoch, vom Stempel überdeckt",
         brutto_plus="40.00"),
    fall(32, "Stempel über dem Bruttobetrag mit Preisabweichung", "K-90004", "stempel_betrag", "WB-26-3507",
         [("dock", 5, "169.00")], "manuell", ["abgleich_bestellung"], "Preis 169,00 statt bestellter 149,00"),
    fall(33, "Handschriftlicher Vermerk, fehlerfrei", "K-90005", "handschrift", "LN-2026-0706",
         [("pipetten", 6), ("zentrifuge", 1)], "automatisch", [], "Vermerk „gepr. 1.250,-“ neben der Summe"),
    fall(34, "Handschriftlicher Vermerk mit Rechenfehler", "K-90006", "handschrift", "HO-77307",
         [("sauger", 1), ("panel", 8)], "manuell", ["rechnerisch"], "Bruttobetrag um 15,00 zu hoch",
         brutto_plus="15.00"),
    fall(35, "Zwei Seiten, fehlerfrei", "K-90007", "mehrseitig", "DL-4606",
         [(k, 1) for k in MEHRSEITIG], "automatisch", [], "12 Positionen, Summe auf Seite 2"),
    fall(36, "Zwei Seiten mit Mengenabweichung", "K-90001", "mehrseitig", "RE-2026-1210",
         [(k, 4) for k in MEHRSEITIG], "manuell", ["abgleich_bestellung"], "alle 12 Positionen mit 4 berechnet, "
         "Position 5 nur 3 bestellt und geliefert", bestellmenge_pos={5: 3}),
    fall(37, "Querformat mit Rechenfehler", "K-90004", "quer", "WB-26-3508",
         [("maus", 6), ("dock", 2)], "manuell", ["rechnerisch"], "Bruttobetrag um 25,00 zu hoch",
         brutto_plus="25.00"),
]


# ------------------------------------------------------------ Falldaten
def baue(s):
    fall_ = baue_fall({**s, "format": "pdf" if s["verfremdung"] in ("mehrseitig", "quer") else "scan"})
    r = fall_["rechnung"]
    if s.get("brutto_plus"):
        r["brutto"] = f"{float(r['brutto']) + float(s['brutto_plus']):.2f}"
    if s.get("netto_minus"):
        r["netto"] = f"{float(r['netto']) - float(s['netto_minus']):.2f}"
    fall_["testsatz"] = "D"
    fall_["fehlertyp"] = None
    fall_["erwartung"]["verfremdung"] = s["verfremdung"]
    return fall_


# ------------------------------------------------------------ Verfremdungen
def markierung(pdf: bytes, suchtext: str, art: str, zufall: random.Random) -> bytes:
    """Stempel oder handschriftlichen Vermerk auf die Seite setzen (über bzw. neben suchtext)."""
    with fitz.open(stream=pdf, filetype="pdf") as d:
        seite = d[-1]
        treffer = seite.search_for(suchtext) or [fitz.Rect(330, 600, 450, 615)]
        r = treffer[-1]
        if art == "stempel":
            mitte = fitz.Point(r.x0 + r.width * 0.6, r.y0 + 4)
            box = fitz.Rect(mitte.x - 70, mitte.y - 18, mitte.x + 70, mitte.y + 18)
            morph = (mitte, fitz.Matrix(zufall.uniform(-14, -8)))
            form = seite.new_shape()
            form.draw_rect(box)
            form.finish(color=(0.75, 0.1, 0.1), width=2.2, morph=morph)
            form.insert_text(fitz.Point(box.x0 + 8, box.y0 + 15), "EINGEGANGEN", fontsize=13, color=(0.75, 0.1, 0.1),
                             fontname="hebo", morph=morph)
            form.insert_text(fitz.Point(box.x0 + 30, box.y0 + 31), "06. NOV. 2026", fontsize=11,
                             color=(0.75, 0.1, 0.1), fontname="hebo", morph=morph)
            form.commit()
        else:
            punkt = fitz.Point(r.x0 - 150, r.y1 + 22)
            seite.insert_text(punkt, "gepr. 1.250,-  ok  MK", fontsize=15, fontname="tiit", color=(0.1, 0.2, 0.7),
                              morph=(punkt, fitz.Matrix(zufall.uniform(-9, -4))))
            seite.draw_line(fitz.Point(punkt.x, punkt.y + 5), fitz.Point(punkt.x + 120, punkt.y - 8),
                            color=(0.1, 0.2, 0.7), width=1.2)
        return d.tobytes()


def bild(pdf: bytes, dpi: int, seite: int = 0) -> Image.Image:
    with fitz.open(stream=pdf, filetype="pdf") as d:
        pix = d[seite].get_pixmap(dpi=dpi, colorspace=fitz.csRGB)
        return Image.frombytes("RGB", (pix.width, pix.height), pix.samples)


def als_pdf(bilder, qualitaet=60) -> bytes:
    with fitz.open() as d:
        for b in bilder:
            jpeg = io.BytesIO()
            b.convert("RGB").save(jpeg, format="JPEG", quality=qualitaet)
            s = d.new_page(width=A4[0], height=A4[1])
            s.insert_image(s.rect, stream=jpeg.getvalue())
        return d.tobytes(garbage=3, deflate=True)


def scan_hart(pdf: bytes, zufall: random.Random) -> bytes:
    b = bild(pdf, 100).convert("L")
    b = b.rotate(zufall.choice([-1, 1]) * zufall.uniform(3.5, 4.5), resample=Image.Resampling.BICUBIC,
                 fillcolor=235, expand=False)
    b = ImageEnhance.Contrast(b).enhance(0.55)
    b = ImageEnhance.Brightness(b).enhance(1.12)
    b = Image.blend(b, Image.effect_noise(b.size, 45), 0.18)
    b = b.filter(ImageFilter.GaussianBlur(0.9))
    return als_pdf([b], 45)


def scan_normal(pdf: bytes, zufall: random.Random) -> bytes:
    b = bild(pdf, 150).convert("L").rotate(zufall.uniform(-1.2, 1.2), resample=Image.Resampling.BICUBIC,
                                           fillcolor=255)
    b = Image.blend(b, Image.effect_noise(b.size, 20), 0.06)
    return als_pdf([b.convert("RGB")], 75)


def scan_farbig(pdf: bytes, zufall: random.Random) -> bytes:
    """Scan in Farbe, damit Stempel und Kugelschreiber erkennbar bleiben."""
    b = bild(pdf, 150).rotate(zufall.uniform(-1.2, 1.2), resample=Image.Resampling.BICUBIC, fillcolor=(255, 255, 255))
    rausch = Image.merge("RGB", [Image.effect_noise(b.size, 18)] * 3)
    return als_pdf([Image.blend(b, rausch, 0.05)], 75)


def fax(pdf: bytes, zufall: random.Random) -> bytes:
    b = bild(pdf, 100).convert("L")
    b = b.resize((int(b.width * 1.02), b.height)).crop((0, 0, b.width, b.height))
    b = b.point(lambda p: 255 if p > 150 else 0, mode="1").convert("L")
    zeichnen = ImageDraw.Draw(b)
    for _ in range(6):                                   # waagerechte Störstreifen
        y = zufall.randint(0, b.height - 1)
        zeichnen.line([(0, y), (b.width, y)], fill=zufall.choice([0, 255]), width=1)
    for _ in range(2500):                                # Pünktchen
        zeichnen.point((zufall.randint(0, b.width - 1), zufall.randint(0, b.height - 1)), fill=0)
    return als_pdf([b], 55)


def foto(pdf: bytes, zufall: random.Random) -> bytes:
    b = bild(pdf, 130)
    w, h = b.size
    rand = int(w * 0.06)
    hinter = Image.new("RGB", (w + 2 * rand, h + 2 * rand), (92, 84, 74))
    hinter.paste(b, (rand, rand))
    W, H = hinter.size
    # schräg von unten fotografiert: oben schmaler als unten
    ziel = [(W * 0.10, H * 0.03), (W * 0.93, H * 0.06), (W * 0.99, H * 0.98), (W * 0.02, H * 0.95)]
    quelle = [(0, 0), (W, 0), (W, H), (0, H)]
    koeff = _perspektive(ziel, quelle)
    b = hinter.transform((W, H), Image.Transform.PERSPECTIVE, koeff, Image.Resampling.BICUBIC)
    verlauf = Image.linear_gradient("L").resize((W, H)).rotate(35, expand=False)
    schatten = ImageOps.colorize(verlauf, (70, 60, 50), (255, 250, 240))
    b = Image.blend(b, schatten, 0.22)
    b = b.filter(ImageFilter.GaussianBlur(0.6))
    return als_pdf([b.resize((w, h))], 70)


def _perspektive(ziel, quelle):
    """Koeffizienten für Image.Transform.PERSPECTIVE (lineares Gleichungssystem 8x8, Gauß-Verfahren)."""
    a = []
    for (x, y), (u, v) in zip(ziel, quelle):
        a.append([x, y, 1, 0, 0, 0, -u * x, -u * y, u])
        a.append([0, 0, 0, x, y, 1, -v * x, -v * y, v])
    n = 8
    for i in range(n):
        p = max(range(i, n), key=lambda r: abs(a[r][i]))
        a[i], a[p] = a[p], a[i]
        for r in range(n):
            if r != i:
                f = a[r][i] / a[i][i]
                a[r] = [x - f * y for x, y in zip(a[r], a[i])]
    return [a[i][n] / a[i][i] for i in range(n)]


# ------------------------------------------------------------ Eigene Layouts
def rendere_mehrseitig(fall_: dict, s: dict) -> bytes:
    r = fall_["rechnung"]
    l = r["lieferant"]
    puffer = io.BytesIO()
    c = canvas.Canvas(puffer, pagesize=A4)
    breite, hoehe = A4
    links, rechts = 20 * mm, breite - 20 * mm
    farbe = HexColor("#1F3A5F")

    def kopf(seite):
        c.setFont("Helvetica-Bold", 15)
        c.setFillColor(farbe)
        c.drawString(links, hoehe - 22 * mm, l["name"])
        c.setFillColor(black)
        c.setFont("Helvetica", 8)
        c.drawRightString(rechts, hoehe - 22 * mm, f"Rechnung {r['rechnungsnummer']} · Seite {seite} von 2")

    def tabelle_kopf(y):
        c.setFont("Helvetica-Bold", 8)
        for x, t, a in [(20, "Pos", "l"), (30, "Art.-Nr.", "l"), (50, "Bezeichnung", "l"), (122, "Menge", "r"),
                        (150, "Einzelpreis", "r"), (165, "USt", "r"), (190, "Gesamt", "r")]:
            (c.drawString if a == "l" else c.drawRightString)(x * mm, y, t)
        c.line(links, y - 3 * mm, rechts, y - 3 * mm)
        return y - 8 * mm

    def zeile(p, y):
        c.setFont("Helvetica", 8)
        werte = [(20, str(p["pos_nr"]), "l"), (30, p["artikel_nr"], "l"), (50, p["bezeichnung"], "l"),
                 (122, f"{p['menge']} {p['einheit']}", "r"), (150, betrag(p["einzelpreis"]), "r"),
                 (165, f"{p['steuersatz']} %", "r"), (190, betrag(p["netto"]), "r")]
        for x, t, a in werte:
            (c.drawString if a == "l" else c.drawRightString)(x * mm, y, t)

    # Seite 1
    kopf(1)
    c.setFont("Helvetica", 7)
    c.drawString(links, hoehe - 45 * mm, f"{l['name']} · {l['strasse']} · {l['plz']} {l['ort']}")
    c.setFont("Helvetica", 10)
    k = r["empfaenger"]
    for i, t in enumerate([k["name"], k["strasse"], f"{k['plz']} {k['ort']}"]):
        c.drawString(links, hoehe - (52 + 5 * i) * mm, t)
    info = [("Rechnungsnummer", r["rechnungsnummer"]), ("Rechnungsdatum", datum_de(r["rechnungsdatum"])),
            ("Leistungsdatum", datum_de(r["leistungsdatum"])), ("Ihre Bestellung", r["bestell_nr"]),
            ("USt-IdNr.", l["ust_idnr"])]
    for i, (a, b) in enumerate(info):
        c.setFont("Helvetica", 9)
        c.drawString(115 * mm, hoehe - (45 + 5 * i) * mm, f"{a}:")
        c.setFont("Helvetica-Bold", 9)
        c.drawRightString(rechts, hoehe - (45 + 5 * i) * mm, b)
    c.setFont("Helvetica-Bold", 14)
    c.drawString(links, hoehe - 90 * mm, "Rechnung")
    y = tabelle_kopf(hoehe - 100 * mm)
    erste = r["positionen"][:8]
    for p in erste:
        zeile(p, y)
        y -= 7 * mm
    uebertrag = sum(float(p["netto"]) for p in erste)
    c.line(links, y + 3 * mm, rechts, y + 3 * mm)
    c.setFont("Helvetica-Oblique", 9)
    c.drawString(105 * mm, y - 2 * mm, "Übertrag auf Seite 2")
    c.drawRightString(rechts, y - 2 * mm, betrag(uebertrag))
    c.setFont("Helvetica", 7)
    c.drawString(links, 16 * mm, f"Bankverbindung: IBAN {iban_gruppiert(l['iban'])} · BIC {l['bic']} · "
                                 f"E-Mail: {email_aus_name(l['name'])}")
    c.showPage()

    # Seite 2
    kopf(2)
    y = hoehe - 40 * mm
    c.setFont("Helvetica-Oblique", 9)
    c.drawString(105 * mm, y, "Übertrag von Seite 1")
    c.drawRightString(rechts, y, betrag(uebertrag))
    y = tabelle_kopf(y - 10 * mm)
    for p in r["positionen"][8:]:
        zeile(p, y)
        y -= 7 * mm
    c.line(links, y + 3 * mm, rechts, y + 3 * mm)
    y -= 4 * mm
    zeilen = [("Nettobetrag", betrag(r["netto"]))] + [
        (f"USt {st['steuersatz']} % auf {betrag(st['netto'])}", betrag(st["steuer"])) for st in r["steuer_je_satz"]]
    c.setFont("Helvetica", 9)
    for a, b in zeilen:
        c.drawString(105 * mm, y, a)
        c.drawRightString(rechts, y, b)
        y -= 5 * mm
    c.setFont("Helvetica-Bold", 11)
    c.drawString(105 * mm, y - 1 * mm, "Rechnungsbetrag")
    c.drawRightString(rechts, y - 1 * mm, betrag(r["brutto"]))
    c.setFont("Helvetica", 9)
    zb = r["zahlungsbedingungen"]
    c.drawString(links, y - 18 * mm, f"Zahlbar innerhalb von {zb['zahlungsziel_tage']} Tagen bis zum "
                                     f"{datum_de(r['faellig_am'])} ohne Abzug.")
    c.drawString(links, y - 23 * mm, f"Bankverbindung: IBAN {iban_gruppiert(l['iban'])} · BIC {l['bic']}")
    c.setFont("Helvetica", 7)
    c.drawString(links, 16 * mm, f"{l['name']} · {l['strasse']} · {l['plz']} {l['ort']} · USt-IdNr.: {l['ust_idnr']}")
    c.showPage()
    c.save()
    return puffer.getvalue()


def rendere_quer(fall_: dict, s: dict) -> bytes:
    r = fall_["rechnung"]
    l, k = r["lieferant"], r["empfaenger"]
    puffer = io.BytesIO()
    seite = landscape(A4)
    c = canvas.Canvas(puffer, pagesize=seite)
    breite, hoehe = seite
    links = 18 * mm
    c.setFont("Courier-Bold", 16)
    c.drawString(links, hoehe - 20 * mm, l["name"].upper())
    c.setFont("Courier", 8)
    c.drawString(links, hoehe - 26 * mm, f"{l['strasse']}, {l['plz']} {l['ort']} | St.-Nr./USt-ID {l['ust_idnr']}")
    # Summen oben rechts in einem Kasten
    x0, y0 = breite - 110 * mm, hoehe - 62 * mm
    c.rect(x0, y0, 92 * mm, 44 * mm)
    c.setFont("Courier-Bold", 10)
    c.drawString(x0 + 4 * mm, y0 + 37 * mm, "ZU ZAHLEN")
    c.setFont("Courier-Bold", 16)
    c.drawRightString(x0 + 88 * mm, y0 + 28 * mm, betrag(r["brutto"]))
    c.setFont("Courier", 8)
    c.drawString(x0 + 4 * mm, y0 + 18 * mm, f"darin netto {betrag(r['netto'])}")
    for i, st in enumerate(r["steuer_je_satz"]):
        c.drawString(x0 + 4 * mm, y0 + (13 - 5 * i) * mm, f"zzgl. {st['steuersatz']}% MwSt {betrag(st['steuer'])}")
    c.drawString(x0 + 4 * mm, y0 + 3 * mm, f"faellig {datum_de(r['faellig_am'])}")
    # Kopfangaben als Fließtext
    c.setFont("Courier", 9)
    texte = [f"An: {k['name']}, {k['strasse']}, {k['plz']} {k['ort']}",
             f"RECHNUNG Nr. {r['rechnungsnummer']} vom {datum_de(r['rechnungsdatum'])}, geliefert am "
             f"{datum_de(r['leistungsdatum'])}, zu Ihrer Bestellung {r['bestell_nr']}"]
    for i, t in enumerate(texte):
        c.drawString(links, hoehe - (40 + 6 * i) * mm, t)
    # Positionen ohne Tabellenlinien
    y = hoehe - 78 * mm
    c.setFont("Courier-Bold", 10)
    c.drawString(links, y, "Wir berechnen Ihnen:")
    c.setFont("Courier", 9)
    for p in r["positionen"]:
        y -= 7 * mm
        c.drawString(links + 4 * mm, y, f"{p['menge']} {p['einheit']} {p['bezeichnung']} (Art. {p['artikel_nr']}) "
                                        f"je {betrag(p['einzelpreis'])} = {betrag(p['netto'])}, {p['steuersatz']} % USt")
    # Bank unten
    c.setFont("Courier", 8)
    c.drawString(links, 15 * mm, f"Bitte ueberweisen auf IBAN {iban_gruppiert(l['iban'])} (BIC {l['bic']}). "
                                 f"Fragen an {email_aus_name(l['name'])}")
    c.showPage()
    c.save()
    return puffer.getvalue()


def dokument(fall_: dict, s: dict) -> bytes:
    zufall = random.Random(s["id"])
    art = s["verfremdung"]
    if art == "mehrseitig":
        return rendere_mehrseitig(fall_, s)
    if art == "quer":
        return rendere_quer(fall_, s)
    basis = rendere(fall_, s)
    r = fall_["rechnung"]
    if art == "scan_hart":
        return scan_hart(basis, zufall)
    if art == "stempel_betrag":
        return scan_farbig(markierung(basis, betrag(r["brutto"]), "stempel", zufall), zufall)
    if art == "stempel_iban":
        return scan_farbig(markierung(basis, iban_gruppiert(r["lieferant"]["iban"])[:14], "stempel", zufall), zufall)
    if art == "handschrift":
        return scan_farbig(markierung(basis, betrag(r["brutto"]), "handschrift", zufall), zufall)
    if art == "fax":
        return fax(basis, zufall)
    if art == "foto":
        return foto(basis, zufall)
    raise ValueError(art)


# ------------------------------------------------------------ ERP-Daten
def sql_datei():
    zeilen = [
        "-- =====================================================================",
        "-- db/07-testdaten-belastung.sql",
        "-- Testsatz D (Belastungstest): Bestellungen B-SZ-1201 bis B-SZ-1237 mit",
        "-- vollständigem Wareneingang. Erzeugt von testdaten/generator_belastung.py,",
        "-- nicht von Hand ändern. Läuft nach 04-testdaten.sql und kann mehrfach",
        "-- ausgeführt werden: angelegt werden nur Bestellungen, die es noch nicht gibt.",
        "-- =====================================================================",
        "BEGIN;",
        "",
    ]
    for s in BELASTUNG:
        b = s["bestellung"]
        zeilen.append(f"-- {s['id']} {s['titel']}")
        zeilen.append(f"DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = '{b}') THEN")
        zeilen.append(f"INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) "
                      f"SELECT '{b}', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = '{s['lf']}';")
        for nr, (art, bez, menge, einheit, preis, satz) in enumerate(s["bestellpositionen"], start=1):
            menge = s.get("bestellmenge_pos", {}).get(nr, s.get("bestellmenge", menge))
            zeilen.append(
                "INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, "
                f"einzelpreis, steuersatz) SELECT id, {nr}, '{art}', '{bez}', {menge}, '{einheit}', {preis}, {satz} "
                f"FROM erp.bestellungen WHERE bestell_nr = '{b}';")
            zeilen.append(
                "INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, "
                f"{menge}, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON "
                f"be.id = bp.bestellung_id WHERE be.bestell_nr = '{b}' AND bp.pos_nr = {nr};")
        zeilen.append("END IF; END $$;")
        zeilen.append("")
    zeilen += ["COMMIT;", ""]
    SQL.write_text("\n".join(zeilen), encoding="utf-8")


# ------------------------------------------------------------ Hauptprogramm
def main() -> None:
    EINGANG.mkdir(parents=True, exist_ok=True)
    for alt in list(EINGANG.glob("D*.*")) + list(FAELLE.glob("D*.json")):
        alt.unlink()
    zeilen = []
    for s in BELASTUNG:
        fall_ = baue(s)
        fid = s["id"]
        (FAELLE / f"{fid}.json").write_text(json.dumps(fall_, ensure_ascii=False, indent=2), encoding="utf-8")
        (EINGANG / f"{fid}.pdf").write_bytes(dokument(fall_, s))
        zeilen.append([fid, s["titel"], fall_["format"], s["verfremdung"], s["lf"], s["bestellung"], s["erwartet"],
                       ",".join(s["befunde"]), "rechnung", "nein", s["hinweis"]])
    with open(FAELLE / "belastung.csv", "w", encoding="utf-8", newline="") as datei:
        w = csv.writer(datei, delimiter=";")
        w.writerow(["fall_id", "titel", "format", "verfremdung", "lieferanten_nr", "bestell_nr",
                    "erwartete_entscheidung", "erwartete_befunde", "dokumentart", "prompt_injection", "beschreibung"])
        w.writerows(zeilen)
    sql_datei()
    print(f"{len(zeilen)} Dokumente (D) erzeugt in {EINGANG}")
    print(f"ERP-Daten: {SQL}")


if __name__ == "__main__":
    main()
