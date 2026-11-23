"""Bereitet die Wissensbasis kb_steuerrecht aus dem amtlichen UStG-XML vor.

Quelle: wissen/quellen/ustg_xml.zip (https://www.gesetze-im-internet.de/ustg_1980/xml.zip)
Ergebnis: wissen/kb_steuerrecht.json, eine Liste von Abschnitten mit text und metadata.

Jeder Abschnitt ist eine Fundstelle: § 12 Abs. 1, je Nummer aus § 12 Abs. 2 und 3
sowie je laufende Nummer der Anlage 2. Der Text bleibt wörtlich, nur das
XML-Markup wird entfernt. Weggefallene Nummern und die Altfassung von
§ 12 Abs. 2 Nr. 10 (gültig bis 2011) werden nicht übernommen.

Aufruf:  python skripte/kb_steuerrecht_vorbereiten.py
"""
import json
import re
import sys
import zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

PROJEKT = Path(__file__).resolve().parent.parent
QUELLE = PROJEKT / "wissen" / "quellen" / "ustg_xml.zip"
ZIEL = PROJEKT / "wissen" / "kb_steuerrecht.json"


def text_von(el):
    """Text eines Elements ohne Markup; Aufzählungszeichen (DT) bleiben erhalten."""
    teile = []

    def lauf(e):
        if e.tag == "BR":
            teile.append(" ")
        elif e.tag == "DT":
            teile.append(" " + "".join(e.itertext()).strip() + " ")
            if e.tail:
                teile.append(e.tail)
            return
        if e.text:
            teile.append(e.text)
        for k in e:
            lauf(k)
        if e.tail:
            teile.append(e.tail)

    lauf(el)
    return re.sub(r"\s+", " ", "".join(teile)).strip()


def nummern(dl):
    """Paare (Nummer, DD-Element) einer Aufzählung DL auf oberster Ebene."""
    kinder = list(dl)
    for i, k in enumerate(kinder):
        if k.tag == "DT" and i + 1 < len(kinder) and kinder[i + 1].tag == "DD":
            yield k.text.strip().rstrip("."), kinder[i + 1]


def lade_normen():
    with zipfile.ZipFile(QUELLE) as z:
        name = next(n for n in z.namelist() if n.endswith(".xml"))
        roh = z.read(name).decode("utf-8")
    roh = re.sub(r"<!DOCTYPE[^>]*>", "", roh)
    wurzel = ET.fromstring(roh)
    stand = next((s.findtext("standkommentar") for s in wurzel.iter("standangabe")
                  if s.findtext("standtyp") == "Stand"), None)
    normen = {}
    for norm in wurzel.iter("norm"):
        enbez = norm.findtext("metadaten/enbez")
        if enbez:
            normen[enbez] = norm
    return normen, stand, wurzel.get("builddate")


def abschnitte_12(norm):
    absaetze = norm.find("textdaten/text/Content").findall("P")
    ergebnis = []
    for p in absaetze:
        kopf = re.match(r"\((\d+)\)", (p.text or "").strip())
        if not kopf:
            continue
        absatz = kopf.group(1)
        dl = p.find("DL")
        if dl is None:
            ergebnis.append((f"§ 12 Abs. {absatz} UStG", f"ustg-12-{absatz}", re.sub(r"^\(\d+\)\s*", "", text_von(p))))
            continue
        einleitung = re.sub(r"\s+", " ", p.text).strip()
        einleitung = re.sub(r"^\(\d+\)\s*", "", einleitung)
        for nr, dd in nummern(dl):
            inhalt = text_von(dd)
            if not nr.isdigit() or inhalt.startswith("(weggefallen)"):
                continue
            ergebnis.append((f"§ 12 Abs. {absatz} Nr. {nr} UStG", f"ustg-12-{absatz}-{nr}",
                             f"{einleitung} {nr}. {inhalt}"))
    return ergebnis


def abschnitte_anlage2(norm):
    titel = text_von(norm.find("metadaten/titel"))
    gruppen = []          # [lfd_nr, [Zeilen]]
    for row in norm.iter("row"):
        zellen = row.findall("entry")
        if len(zellen) == 2:          # Folgezeile einer Nummer (Buchstaben b, c, ...)
            zellen = [None] + zellen
        if len(zellen) < 3:
            continue
        nr = "".join(zellen[0].itertext()).strip() if zellen[0] is not None else ""
        ware = text_von(zellen[1])
        zoll = text_von(zellen[2])
        if nr.startswith("Lfd"):
            continue
        if nr:
            gruppen.append([nr, []])
        if not gruppen or not ware:
            continue
        gruppen[-1][1].append(ware + (f" [Zolltarif: {zoll}]" if zoll else ""))
    ergebnis = []
    for nr, zeilen in gruppen:
        inhalt = " ".join(zeilen)
        if inhalt.strip() in ("(weggefallen)", ""):
            continue
        ergebnis.append((f"Anlage 2 Nr. {nr} UStG", f"ustg-anl2-{nr}",
                         f"Anlage 2 zum UStG {titel}. Lfd. Nr. {nr}: {inhalt}"))
    return ergebnis


def main():
    if not QUELLE.exists():
        sys.exit(f"Quelldatei fehlt: {QUELLE}")
    normen, stand, build = lade_normen()
    roh = abschnitte_12(normen["§ 12"]) + abschnitte_anlage2(normen["Anlage 2"])
    abschnitte = []
    for fundstelle, chunk_id, text in roh:
        abschnitte.append({
            "text": text,
            "metadata": {
                "chunk_id": chunk_id,
                "fundstelle": fundstelle,
                "quelle": "Umsatzsteuergesetz, amtliche XML-Fassung von gesetze-im-internet.de",
                "stand": f"{stand} (Abruf {build[:4]}-{build[4:6]}-{build[6:8]})",
            },
        })
    ids = [a["metadata"]["chunk_id"] for a in abschnitte]
    assert len(ids) == len(set(ids)), "chunk_id doppelt"
    ZIEL.write_text(json.dumps(abschnitte, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"{len(abschnitte)} Abschnitte geschrieben nach {ZIEL.relative_to(PROJEKT)}")
    print(f"Stand des Gesetzes: {stand}")
    print(f"längster Abschnitt: {max(len(a['text']) for a in abschnitte)} Zeichen")


if __name__ == "__main__":
    main()
