"""Bereitet die Dokumente der Wissensbasis kb_klaerung vor.

Quellen: wissen/klaerung/pruefrichtlinien.md und wissen/klaerung/anleitung.md
Ergebnis: wissen/kb_klaerung_dokumente.json, ein Abschnitt je Überschrift "## ".

Die abgeschlossenen Klärfälle kommen nicht aus dieser Datei, sondern liest H2
beim Einlesen direkt aus der Datenbank (ohne Namen der entscheidenden Person, G17).

Aufruf:  python skripte/kb_klaerung_vorbereiten.py
"""
import json
import re
from pathlib import Path

PROJEKT = Path(__file__).resolve().parent.parent
QUELLEN = [
    ("pruefrichtlinien.md", "richtlinie", "Interne Prüfrichtlinien"),
    ("anleitung.md", "anleitung", "Anleitung zum Prüfsystem"),
]
ZIEL = PROJEKT / "wissen" / "kb_klaerung_dokumente.json"


def abschnitte(datei, kuerzel, titel):
    text = (PROJEKT / "wissen" / "klaerung" / datei).read_text(encoding="utf-8")
    teile = re.split(r"^## ", text, flags=re.M)[1:]
    for teil in teile:
        kopf, _, rumpf = teil.partition("\n")
        m = re.match(r"(\d+)\.\s*(.*)", kopf.strip())
        nr, ueberschrift = m.group(1), m.group(2)
        yield {
            "text": f"{titel}, Abschnitt {nr}: {ueberschrift}\n{rumpf.strip()}",
            "metadata": {
                "chunk_id": f"{kuerzel}-{nr}",
                "fundstelle": f"{titel}, Abschnitt {nr} ({ueberschrift})",
                "quelle": titel,
                "stand": "November 2026",
            },
        }


def main():
    alle = [a for q in QUELLEN for a in abschnitte(*q)]
    ids = [a["metadata"]["chunk_id"] for a in alle]
    assert len(ids) == len(set(ids)), "chunk_id doppelt"
    ZIEL.write_text(json.dumps(alle, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"{len(alle)} Abschnitte geschrieben nach {ZIEL.relative_to(PROJEKT)}")


if __name__ == "__main__":
    main()
