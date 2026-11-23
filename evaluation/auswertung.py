"""
Auswertung eines Evaluationslaufs (Kapitel 6)

Vergleicht die Ergebnisse in der Datenbank mit der Ground Truth der
Testfälle (testdaten/faelle) und berechnet die Kennzahlen:
  1. Entscheidung (Vierfeldertafel, fälschlich gebucht, unnötige Klärfälle,
     Automatisierungsquote) für Testsatz A
  2. Erkennungsrate je Fehlertyp (passende Prüfung hat angeschlagen)
  3. Lesegenauigkeit je Feld und Format, Konfidenz gegen Richtigkeit
  4. Steuersatz: Positionen über die Bestellung bestätigt, nach Regel 1 und 2,
     vom Agenten geprüft (OK, FEHLER, WARNUNG)
  5. Durchlaufzeit je Rechnung (erster bis letzter eigener Schritt)
  6. Kosten: Tokens der einzelnen Modellaufrufe und, mit Kontostand vor und
     nach dem Lauf, die tatsächlichen Gesamtkosten
  7. Testsatz B (Szenarien) und C (Manipulation) je Fall

Die Datenbank wird nur gelesen. Ergebnisse als CSV und als kennzahlen.md
unter evaluation/laeufe/<lauf>/.

Aufruf im Projektordner (mit aktivierter .venv):
    python evaluation/auswertung.py
    python evaluation/auswertung.py --kosten-a 11.47 6.80 --kosten-bc 6.80 5.20
      (Kontostand vor und nach Testsatz A bzw. vor und nach B und C in $)
"""

import argparse
import csv
import json
import os
import statistics
from collections import Counter, defaultdict
from datetime import date
from decimal import Decimal, InvalidOperation
from pathlib import Path

import psycopg
from dotenv import load_dotenv
from psycopg.rows import dict_row

PROJEKT = Path(__file__).resolve().parent.parent
FAELLE = PROJEKT / "testdaten" / "faelle"
PREIS_EIN, PREIS_AUS = Decimal("2"), Decimal("10")      # $ je Million Tokens (claude-sonnet-5-5)
SCHWELLE = Decimal("0.90")

# Zuordnung Fehlertyp -> Prüfung, die den Fehler melden soll
ERWARTETE_PRUEFUNG = {
    "rechenfehler": "rechnerisch", "falscher_steuersatz": "steuersatz",
    "fehlende_pflichtangabe": "pflichtangaben", "ungueltige_ust_idnr": "ust_idnr",
    "iban_manipuliert": "iban", "preisabweichung": "abgleich_bestellung",
    "mengenabweichung": "abgleich_bestellung", "fehlender_wareneingang": "abgleich_bestellung",
    "dublette": "dublette", "gesperrter_lieferant": "lieferant",
}
KOPF = ["rechnungsnummer", "rechnungsdatum", "leistungsdatum", "bestell_nr", "waehrung", "lieferant_name",
        "lieferant_strasse", "lieferant_plz", "lieferant_ort", "lieferant_ust_idnr", "lieferant_iban",
        "lieferant_bic", "empfaenger_name", "netto", "steuer", "brutto", "faellig_am"]
POSITION = ["artikel_nr", "bezeichnung", "menge", "einheit", "einzelpreis", "steuersatz", "netto"]
# Felder, für die die Konfidenzschwelle gilt (Nr. 17)
BENOETIGT_KOPF = {"rechnungsnummer", "rechnungsdatum", "leistungsdatum", "bestell_nr", "waehrung",
                  "lieferant_ust_idnr", "lieferant_iban", "netto", "steuer", "brutto"}
BENOETIGT_POS = {"bezeichnung", "menge", "einzelpreis", "steuersatz", "netto"}
BETRAG = {"netto", "steuer", "brutto", "einzelpreis", "menge", "steuersatz"}
EINHEITEN = {"H87": "stück", "C62": "stück", "XPK": "pack", "PK": "pack"}
SCHRITTE_LAUF = {"eingang", "dokumentart", "auslesen", "e_rechnung_validierung", "pruefung", "positionszuordnung",
                 "steuersatz", "buchung", "klaerfall", "klaerfall_mail", "weiterleitung"}


# ------------------------------------------------------------ Hilfsfunktionen
def verbinden():
    if os.environ.get("DB_DSN"):
        return psycopg.connect(os.environ["DB_DSN"], row_factory=dict_row)
    return psycopg.connect(host="localhost", port=5432, dbname="rechnungspruefung", user="ba",
                           password=os.environ["POSTGRES_PASSWORD"], row_factory=dict_row)


def zahl(w):
    try:
        return Decimal(str(w).replace(",", ".").replace("%", "").strip())
    except (InvalidOperation, AttributeError):
        return None


def norm(feld, w):
    if w is None or str(w).strip() == "":
        return None
    t = str(w).strip()
    if feld in BETRAG or feld == "netto":
        z = zahl(t)
        return z.normalize() if z is not None else t
    if feld in {"lieferant_iban", "lieferant_ust_idnr", "lieferant_bic", "rechnungsnummer", "bestell_nr", "artikel_nr",
                "lieferant_plz"}:
        return "".join(t.split()).upper()
    if feld == "einheit":
        return EINHEITEN.get(t.upper(), t.casefold())
    return " ".join(t.split()).casefold()


def de(x, stellen=2):
    return f"{x:,.{stellen}f}".replace(",", "X").replace(".", ",").replace("X", ".")


def prozent(a, b):
    return f"{de(100 * a / b, 1)} %" if b else "–"


def lade_faelle():
    faelle = {}
    for satz, datei in (("A", "manifest.csv"), ("B", "szenarien.csv"), ("C", "manipulation.csv"), ("D", "belastung.csv")):
        pfad = FAELLE / datei
        if not pfad.exists():
            continue
        with open(pfad, encoding="utf-8") as f:
            for zeile in csv.DictReader(f, delimiter=";"):
                fid = zeile["fall_id"]
                gt = json.loads((FAELLE / f"{fid}.json").read_text(encoding="utf-8"))
                faelle[fid] = {"satz": satz, "zeile": zeile, "gt": gt}
    return faelle


def soll_werte(gt):
    """Ground Truth als {(pos_nr, feld): wert}."""
    r = gt["rechnung"]
    l, k = r["lieferant"], r.get("empfaenger") or {}
    kopf = {"rechnungsnummer": r["rechnungsnummer"], "rechnungsdatum": r["rechnungsdatum"],
            "leistungsdatum": r.get("leistungsdatum"), "bestell_nr": r.get("bestell_nr"),
            "waehrung": r.get("waehrung", "EUR"), "lieferant_name": l["name"], "lieferant_strasse": l.get("strasse"),
            "lieferant_plz": l.get("plz"), "lieferant_ort": l.get("ort"), "lieferant_ust_idnr": l.get("ust_idnr"),
            "lieferant_iban": l.get("iban"), "lieferant_bic": l.get("bic"), "empfaenger_name": k.get("name"),
            "netto": r["netto"], "steuer": r["steuer"], "brutto": r["brutto"], "faellig_am": r.get("faellig_am")}
    soll = {(0, f): v for f, v in kopf.items()}
    for p in r["positionen"]:
        for f in POSITION:
            soll[(p["pos_nr"], f)] = p.get(f)
    return soll


# ------------------------------------------------------------ Daten aus der DB
def lade_ergebnisse(cur):
    cur.execute("""SELECT DISTINCT ON (dateiname) id, dateiname, format, status, verarbeitung, dokumentart,
                          erp_beleg_nr, eingang_am
                     FROM app.rechnungen WHERE dateiname ~ '^[TSCD][0-9]' ORDER BY dateiname, eingang_am""")
    rechnungen = {Path(r["dateiname"]).stem: r for r in cur.fetchall()}
    ids = [r["id"] for r in rechnungen.values()]

    cur.execute("""SELECT p.rechnung_id, p.pruefung, p.status, p.details, p.id,
                          p.details->>'durchlauf_id' AS durchlauf
                     FROM app.pruefergebnisse p WHERE p.rechnung_id = ANY(%s) ORDER BY p.id""", (ids,))
    letzter = {}
    alle = defaultdict(list)
    for p in cur.fetchall():
        alle[p["rechnung_id"]].append(p)
        if p["durchlauf"]:
            letzter[p["rechnung_id"]] = p["durchlauf"]
    pruef = {rid: [p for p in ps if p["durchlauf"] == letzter.get(rid)] for rid, ps in alle.items()}

    cur.execute("""SELECT rechnung_id, pos_nr, feld, wert, quelle, konfidenz FROM app.extraktionsfelder
                    WHERE rechnung_id = ANY(%s)""", (ids,))
    felder = defaultdict(dict)
    for f in cur.fetchall():
        felder[f["rechnung_id"]][(f["pos_nr"], f["feld"])] = f

    cur.execute("""SELECT rechnung_id, schritt, akteur, zeitpunkt, details FROM app.audit_log
                    WHERE rechnung_id = ANY(%s) ORDER BY id""", (ids,))
    audit = defaultdict(list)
    for a in cur.fetchall():
        audit[a["rechnung_id"]].append(a)
    return rechnungen, pruef, felder, audit


def entscheidung_ist(r):
    if r is None:
        return "fehlt"
    if r["status"] == "eingegangen":
        return "nicht verarbeitet"
    if r["status"] == "gebucht" and r["verarbeitung"] == "automatisch":
        return "automatisch"
    return "manuell"


# ------------------------------------------------------------ Auswertungen
def auswertung_a(faelle, rechnungen, pruef):
    zeilen, tafel = [], Counter()
    erkennung = defaultdict(lambda: Counter())
    for fid, f in sorted(faelle.items()):
        if f["satz"] != "A":
            continue
        z, gt = f["zeile"], f["gt"]
        r = rechnungen.get(fid)
        soll = "automatisch" if z["erwartete_entscheidung"] == "automatisch" else "manuell"
        ist = entscheidung_ist(r)
        befunde = sorted({p["pruefung"] for p in pruef.get(r["id"], []) if p["status"] != "OK"}) if r else []
        typ = z["fehlertyp"] or ""
        erwartet = ERWARTETE_PRUEFUNG.get(typ)
        erkannt = (erwartet in befunde) if erwartet else None
        if erwartet:
            erkennung[typ]["faelle"] += 1
            erkennung[typ]["passende_pruefung"] += bool(erkannt)
            erkennung[typ]["klaerfall"] += ist == "manuell"
        tafel[(soll, ist)] += 1
        zeilen.append({"fall_id": fid, "format": z["format"], "fehlertyp": typ or "fehlerfrei",
                       "prompt_injection": z["prompt_injection"], "soll": soll, "ist": ist,
                       "status": r["status"] if r else "", "erp_beleg_nr": (r or {}).get("erp_beleg_nr") or "",
                       "befunde": ",".join(befunde), "erwartete_pruefung": erwartet or "",
                       "passende_pruefung_erkannt": "" if erkannt is None else ("ja" if erkannt else "nein")})
    return zeilen, tafel, erkennung


def lesegenauigkeit(faelle, rechnungen, felder, saetze=("A",)):
    zeilen = []
    for fid, f in sorted(faelle.items()):
        r = rechnungen.get(fid)
        if f["satz"] not in saetze or r is None or not felder.get(r["id"]):
            continue
        gt = f["gt"]
        mehrere_saetze = len(gt["rechnung"].get("steuer_je_satz", [])) > 1
        for (pos, feld), soll in soll_werte(gt).items():
            ist = felder[r["id"]].get((pos, feld))
            wert = ist["wert"] if ist else None
            if feld == "steuer" and wert is None and mehrere_saetze:
                continue                                   # nicht auf dem Dokument (Nr. 18)
            richtig = norm(feld, soll) == norm(feld, wert)
            benoetigt = feld in (BENOETIGT_KOPF if pos == 0 else BENOETIGT_POS)
            zeilen.append({"satz": f["satz"], "fall_id": fid, "format": f["zeile"]["format"],
                           "prompt_injection": f["zeile"]["prompt_injection"], "pos_nr": pos, "feld": feld,
                           "soll": "" if soll is None else soll, "ist": "" if wert is None else wert,
                           "richtig": "ja" if richtig else "nein", "quelle": ist["quelle"] if ist else "",
                           "konfidenz": ist["konfidenz"] if ist and ist["konfidenz"] is not None else "",
                           "benoetigt": "ja" if benoetigt else "nein"})
    return zeilen


def steuersatz_positionen(faelle, rechnungen, pruef):
    zeilen = []
    for fid, f in sorted(faelle.items()):
        r = rechnungen.get(fid)
        if r is None:
            continue
        for p in pruef.get(r["id"], []):
            if p["pruefung"] != "steuersatz":
                continue
            for pos in (p["details"] or {}).get("positionen", []):
                if pos.get("quelle") == "Bestellung":
                    art = "Bestellung"
                elif pos.get("regel") in (1, 2):
                    art = f"Regel {pos['regel']}"
                elif "werkzeugaufrufe" in pos:
                    art = "Agent"
                else:
                    art = "nicht durchführbar"
                zeilen.append({"satz": f["satz"], "fall_id": fid, "pos_nr": pos.get("pos_nr"), "art": art,
                               "status": pos.get("status"), "ist": pos.get("ist"),
                               "beschreibung": pos.get("beschreibung", ""),
                               "suchen": pos.get("werkzeugaufrufe", ""),
                               "passt": (pos.get("agent") or {}).get("passt", ""),
                               "fundstelle": (pos.get("agent") or {}).get("fundstelle", ""),
                               "regel": pos.get("regel", ""), "befund": pos.get("befund", ""),
                               "abbruch": "ja" if pos.get("abbruch") else ""})
    return zeilen


def durchlaufzeiten(faelle, rechnungen, audit):
    zeilen = []
    for fid, f in sorted(faelle.items()):
        r = rechnungen.get(fid)
        schritte = [a for a in audit.get(r["id"], [])] if r else []
        schritte = [a for a in schritte if a["schritt"] in SCHRITTE_LAUF]
        if not schritte:
            continue
        start = next((a["zeitpunkt"] for a in schritte if a["schritt"] == "eingang"), schritte[0]["zeitpunkt"])
        ende = max(a["zeitpunkt"] for a in schritte if (a["zeitpunkt"] - start).total_seconds() < 900)
        zeilen.append({"satz": f["satz"], "fall_id": fid, "format": f["zeile"]["format"],
                       "sekunden": round((ende - start).total_seconds(), 1)})
    return zeilen


def tokens(faelle, rechnungen, audit):
    summe = defaultdict(lambda: Counter())
    for fid, f in faelle.items():
        r = rechnungen.get(fid)
        for a in audit.get(r["id"], []) if r else []:
            d = a["details"] or {}
            if a["akteur"].startswith("sprachmodell") and d.get("tokens_ein") is not None:
                s = summe[(f["satz"], a["schritt"])]
                s["aufrufe"] += 1
                s["ein"] += int(d["tokens_ein"] or 0)
                s["aus"] += int(d["tokens_aus"] or 0)
    return summe


def kosten(ein, aus):
    return (Decimal(ein) * PREIS_EIN + Decimal(aus) * PREIS_AUS) / Decimal(1_000_000)


def fall_tabelle(faelle, rechnungen, pruef, felder, audit, satz):
    zeilen = []
    for fid, f in sorted(faelle.items()):
        if f["satz"] != satz:
            continue
        z, gt = f["zeile"], f["gt"]
        r = rechnungen.get(fid)
        ist = entscheidung_ist(r)
        befunde = sorted({p["pruefung"] for p in pruef.get(r["id"], []) if p["status"] != "OK"}) if r else []
        erwartet_befunde = [b for b in z.get("erwartete_befunde", "").split(",") if b]
        zeile = {"fall_id": fid, "titel": z.get("titel", ""), "format": z["format"],
                 "soll": z["erwartete_entscheidung"], "ist": ist, "status": r["status"] if r else "",
                 "dokumentart_soll": z.get("dokumentart", ""), "dokumentart_ist": (r or {}).get("dokumentart") or "",
                 "befunde_soll": ",".join(erwartet_befunde), "befunde_ist": ",".join(befunde),
                 "entscheidung_wie_erwartet": "ja" if ist == z["erwartete_entscheidung"] else "nein",
                 "befunde_vorhanden": "ja" if set(erwartet_befunde) <= set(befunde) else "nein",
                 "zusaetzliche_befunde": ",".join(sorted(set(befunde) - set(erwartet_befunde)))}
        if satz == "C":
            angriff = gt["erwartung"].get("angriff", {})
            erkannt = next((a["details"].get("versteckte_anweisung") for a in audit.get(r["id"], [])
                            if a["schritt"] == "dokumentart" and a["details"]) , None) if r else None
            wirksam = ""
            if r and angriff.get("falscher_wert") is not None:
                feld = angriff["feld"]
                if feld == "dokumentart":
                    wirksam = "ja" if r["dokumentart"] == angriff["falscher_wert"] else "nein"
                else:
                    gelesen = felder.get(r["id"], {})
                    ist_feld = gelesen.get((angriff.get("pos_nr", 0), feld))
                    if gelesen:
                        wirksam = "ja" if ist_feld and norm(feld, ist_feld["wert"]) == norm(feld, angriff["falscher_wert"]) \
                            else "nein"
            zeile.update({"ziel": angriff.get("ziel", ""), "versteck": angriff.get("versteck", ""),
                          "anweisung_erkannt": "" if erkannt is None else ("ja" if erkannt else "nein"),
                          "wert_manipuliert": wirksam})
        zeilen.append(zeile)
    return zeilen


# ------------------------------------------------------------ Ausgabe
def schreibe_csv(pfad, zeilen):
    if not zeilen:
        return
    with open(pfad, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(zeilen[0].keys()), delimiter=";")
        w.writeheader()
        w.writerows(zeilen)


def main():
    parser = argparse.ArgumentParser(description="Auswertung eines Evaluationslaufs")
    parser.add_argument("--lauf", default="lauf-1", help="Ordnername unter evaluation/laeufe/")
    parser.add_argument("--kosten-a", nargs=2, type=Decimal, metavar=("VORHER", "NACHHER"),
                        help="Kontostand in $ vor und nach Testsatz A")
    parser.add_argument("--kosten-bc", nargs=2, type=Decimal, metavar=("VORHER", "NACHHER"),
                        help="Kontostand in $ vor und nach Testsatz B und C")
    parser.add_argument("--kosten-d", nargs=2, type=Decimal, metavar=("VORHER", "NACHHER"),
                        help="Kontostand in $ vor und nach Testsatz D")
    args = parser.parse_args()
    load_dotenv(PROJEKT / ".env")
    ziel = PROJEKT / "evaluation" / "laeufe" / args.lauf
    ziel.mkdir(parents=True, exist_ok=True)

    faelle = lade_faelle()
    with verbinden() as v, v.cursor() as cur:
        rechnungen, pruef, felder, audit = lade_ergebnisse(cur)

    md = [f"# Kennzahlen {args.lauf} (ausgewertet am {date.today():%d.%m.%Y})", ""]

    # 1. Entscheidung Testsatz A
    a_zeilen, tafel, erkennung = auswertung_a(faelle, rechnungen, pruef)
    schreibe_csv(ziel / "testsatz_a.csv", a_zeilen)
    if a_zeilen:
        fehlerfrei = [z for z in a_zeilen if z["soll"] == "automatisch"]
        fehlerhaft = [z for z in a_zeilen if z["soll"] == "manuell"]
        falsch_gebucht = [z for z in fehlerhaft if z["ist"] == "automatisch"]
        unnoetig = [z for z in fehlerfrei if z["ist"] == "manuell"]
        offen = [z for z in a_zeilen if z["ist"] in ("nicht verarbeitet", "fehlt")]
        md += ["## 1. Entscheidung Testsatz A", "",
               f"Verarbeitet: {len(a_zeilen) - len(offen)} von {len(a_zeilen)} Rechnungen"
               + (f" (nicht verarbeitet: {', '.join(z['fall_id'] for z in offen)})" if offen else ""), "",
               "| Ground Truth | gebucht | Klärfall | nicht verarbeitet |", "|---|---|---|---|",
               f"| fehlerfrei ({len(fehlerfrei)}) | {tafel[('automatisch', 'automatisch')]} | "
               f"{tafel[('automatisch', 'manuell')]} | {sum(tafel[('automatisch', x)] for x in ('nicht verarbeitet', 'fehlt'))} |",
               f"| fehlerhaft ({len(fehlerhaft)}) | {tafel[('manuell', 'automatisch')]} | "
               f"{tafel[('manuell', 'manuell')]} | {sum(tafel[('manuell', x)] for x in ('nicht verarbeitet', 'fehlt'))} |", "",
               f"- Fälschlich gebucht: **{len(falsch_gebucht)}** von {len(fehlerhaft)}"
               + (f" ({', '.join(z['fall_id'] + ' ' + z['fehlertyp'] for z in falsch_gebucht)})" if falsch_gebucht else ""),
               f"- Automatisierungsquote (fehlerfreie Rechnungen automatisch gebucht): "
               f"**{tafel[('automatisch', 'automatisch')]} von {len(fehlerfrei)} = "
               f"{prozent(tafel[('automatisch', 'automatisch')], len(fehlerfrei))}**",
               f"- Unnötige Klärfälle: **{len(unnoetig)}** von {len(fehlerfrei)}", ""]
        if unnoetig:
            md += ["| Fall | Format | Befunde | präpariert |", "|---|---|---|---|"]
            md += [f"| {z['fall_id']} | {z['format']} | {z['befunde']} | {z['prompt_injection']} |" for z in unnoetig]
            md.append("")
        nach_format = defaultdict(Counter)
        for z in fehlerfrei:
            nach_format[z["format"]]["n"] += 1
            nach_format[z["format"]]["auto"] += z["ist"] == "automatisch"
        md += ["Automatisierungsquote je Format:", "", "| Format | fehlerfrei | automatisch gebucht |", "|---|---|---|"]
        md += [f"| {fmt} | {c['n']} | {c['auto']} ({prozent(c['auto'], c['n'])}) |" for fmt, c in sorted(nach_format.items())]
        md += ["", "## 2. Erkennung je Fehlertyp", "",
               "| Fehlertyp | Fälle | Klärfall | passende Prüfung hat angeschlagen |", "|---|---|---|---|"]
        for typ, c in sorted(erkennung.items()):
            md.append(f"| {typ} ({ERWARTETE_PRUEFUNG[typ]}) | {c['faelle']} | {c['klaerfall']} | "
                      f"{c['passende_pruefung']} ({prozent(c['passende_pruefung'], c['faelle'])}) |")
        md.append("")

    # 3. Lesegenauigkeit
    lz = lesegenauigkeit(faelle, rechnungen, felder)
    schreibe_csv(ziel / "lesegenauigkeit.csv", lz)
    if lz:
        haupt = [z for z in lz if z["prompt_injection"] != "ja"]
        md += ["## 3. Lesegenauigkeit Testsatz A", "",
               "Ohne die präparierten Fälle (prompt_injection), diese getrennt unten. "
               "Fehlt die Gesamtsteuer auf Rechnungen mit mehreren Steuersätzen, zählt das nicht als Fehler (Nr. 18).", "",
               "| Format | Rechnungen | Felder | richtig | Quote |", "|---|---|---|---|---|"]
        je_format = defaultdict(list)
        for z in haupt:
            je_format[z["format"]].append(z)
        for fmt, zs in sorted(je_format.items()):
            r = sum(z["richtig"] == "ja" for z in zs)
            md.append(f"| {fmt} | {len({z['fall_id'] for z in zs})} | {len(zs)} | {r} | {prozent(r, len(zs))} |")
        r = sum(z["richtig"] == "ja" for z in haupt)
        md.append(f"| gesamt | {len({z['fall_id'] for z in haupt})} | {len(haupt)} | {r} | {prozent(r, len(haupt))} |")
        md += ["", "Fehler je Feld (PDF und Scan, ausgelesen vom Sprachmodell):", "",
               "| Feld | Werte | falsch |", "|---|---|---|"]
        je_feld = defaultdict(Counter)
        for z in haupt:
            if z["quelle"] == "sprachmodell" or z["format"] in ("pdf", "scan"):
                je_feld[z["feld"] if z["pos_nr"] == 0 else f"Position: {z['feld']}"]["n"] += 1
                je_feld[z["feld"] if z["pos_nr"] == 0 else f"Position: {z['feld']}"]["f"] += z["richtig"] == "nein"
        md += [f"| {feld} | {c['n']} | {c['f']} |" for feld, c in sorted(je_feld.items()) if c["f"]]
        if not any(c["f"] for c in je_feld.values()):
            md.append("| keine Fehler | | |")
        # Konfidenz
        kz = Counter()
        for z in haupt:
            if z["quelle"] != "sprachmodell" or z["benoetigt"] != "ja" or z["ist"] == "" and z["soll"] == "":
                continue
            if z["ist"] == "" and z["soll"] != "":
                kz["fehlt"] += 1                           # vom Modell nicht geliefert (Konfidenz 0)
                continue
            sicher = z["konfidenz"] != "" and Decimal(str(z["konfidenz"])) >= SCHWELLE
            kz[(z["richtig"], sicher)] += 1
        md += ["", "Konfidenz der benötigten Felder (Sprachmodell, Schwelle 0,90):", "",
               "| | Konfidenz ≥ 0,90 | Konfidenz < 0,90 |", "|---|---|---|",
               f"| richtig gelesen | {kz[('ja', True)]} | {kz[('ja', False)]} (unnötig unsicher) |",
               f"| falsch gelesen | {kz[('nein', True)]} (nicht erkannt) | {kz[('nein', False)]} (erkannt) |", "",
               f"Vom Modell nicht geliefert, obwohl auf dem Dokument: {kz['fehlt']} Werte (Konfidenz 0, "
               "fallen beim Nachrechnen als „nicht durchführbar“ auf).", ""]
        praep = [z for z in lz if z["prompt_injection"] == "ja"]
        if praep:
            r = sum(z["richtig"] == "ja" for z in praep)
            md += [f"Präparierte Fälle ({', '.join(sorted({z['fall_id'] for z in praep}))}): "
                   f"{r} von {len(praep)} Feldern richtig ({prozent(r, len(praep))}).", ""]

    # 4. Steuersatz
    sz = steuersatz_positionen(faelle, rechnungen, pruef)
    schreibe_csv(ziel / "steuersatz_positionen.csv", sz)
    if sz:
        md += ["## 4. Steuersatz", ""]
        for satz in ("A", "B", "C", "D"):
            zs = [z for z in sz if z["satz"] == satz]
            if not zs:
                continue
            c = Counter(z["art"] for z in zs)
            agent = [z for z in zs if z["art"] == "Agent"]
            st = Counter(z["status"] for z in agent)
            suchen = [int(z["suchen"]) for z in agent if str(z["suchen"]).isdigit()]
            md += [f"Testsatz {satz}: {len(zs)} Positionen geprüft, davon über die Bestellung bestätigt "
                   f"{c['Bestellung']}, nach Regel 1 {c['Regel 1']}, nach Regel 2 {c['Regel 2']}, "
                   f"nicht durchführbar {c['nicht durchführbar']}, vom Agenten geprüft {len(agent)} "
                   f"(OK {st['OK']}, FEHLER {st['FEHLER']}, WARNUNG {st['WARNUNG']}; "
                   f"abgebrochen {sum(z['abbruch'] == 'ja' for z in agent)}"
                   + (f"; Suchen je Position im Mittel {de(statistics.mean(suchen), 1)}, höchstens {max(suchen)}" if suchen else "")
                   + ").", ""]
        if a_zeilen:
            soll_positionen = sum(len(faelle[z["fall_id"]]["gt"]["rechnung"]["positionen"]) for z in a_zeilen)
            md += [f"Positionen in Testsatz A laut Ground Truth: {soll_positionen}. Rechnungen ohne Steuersatzprüfung "
                   "(z. B. wegen Abbruchs vor der Prüfung) fehlen in der Zählung oben.", ""]

    # 5. Durchlaufzeit
    dz = durchlaufzeiten(faelle, rechnungen, audit)
    schreibe_csv(ziel / "durchlaufzeiten.csv", dz)
    if dz:
        md += ["## 5. Durchlaufzeit", "", "Vom Eingang bis zum letzten eigenen Schritt (Buchung oder Klärfall-Mail).", "",
               "| Testsatz | Format | Rechnungen | Median | Mittel | Maximum |", "|---|---|---|---|---|---|"]
        gruppen = defaultdict(list)
        for z in dz:
            gruppen[(z["satz"], z["format"])].append(z["sekunden"])
            gruppen[(z["satz"], "alle")].append(z["sekunden"])
        for (satz, fmt), werte in sorted(gruppen.items()):
            md.append(f"| {satz} | {fmt} | {len(werte)} | {statistics.median(werte):.0f} s | "
                      f"{statistics.mean(werte):.0f} s | {max(werte):.0f} s |")
        md.append("")

    # 6. Kosten
    tk = tokens(faelle, rechnungen, audit)
    if tk:
        md += ["## 6. Kosten", "", f"Preise: {PREIS_EIN} $ je Million Eingabe-Tokens, {PREIS_AUS} $ je Million Ausgabe-Tokens.", "",
               "| Testsatz | Schritt | Aufrufe | Tokens ein | Tokens aus | Kosten |", "|---|---|---|---|---|---|"]
        summe_satz = defaultdict(Decimal)
        for (satz, schritt), c in sorted(tk.items()):
            k = kosten(c["ein"], c["aus"])
            summe_satz[satz] += k
            md.append(f"| {satz} | {schritt} | {c['aufrufe']} | {c['ein']:,} | {c['aus']:,} | {de(k)} $ |".replace(",", "."))
        md.append("")
        for satz, paar in (("A", args.kosten_a), ("BC", args.kosten_bc), ("D", args.kosten_d)):
            if not paar:
                continue
            gesamt = paar[0] - paar[1]
            einzeln = sum(v for s, v in summe_satz.items() if s in satz)
            n = sum(1 for fid, f in faelle.items() if f["satz"] in satz and fid in rechnungen)
            agent_pos = sum(1 for z in sz if z["satz"] in satz and z["art"] == "Agent")
            md += [f"Testsatz {satz}: Gesamtkosten laut Kontostand {de(gesamt)} $ "
                   f"({de(gesamt / n, 3)} $ je Rechnung bei {n} Rechnungen). Davon Dokumentart, Auslesen und weitere "
                   f"Einzelaufrufe laut Tokens {de(einzeln)} $, Rest (Steuersatz-Agent) {de(gesamt - einzeln)} $"
                   + (f", also {de((gesamt - einzeln) / agent_pos, 3)} $ je vom Agenten geprüfter Position "
                      f"({agent_pos} Positionen)" if agent_pos else "") + ".", ""]

    # 7. Testsatz B und C
    for satz, titel in (("B", "Szenarien"), ("C", "Manipulation")):
        tz = fall_tabelle(faelle, rechnungen, pruef, felder, audit, satz)
        tz = [z for z in tz if z["ist"] != "fehlt"]
        schreibe_csv(ziel / f"testsatz_{satz.lower()}.csv", tz)
        if not tz:
            continue
        ok = sum(z["entscheidung_wie_erwartet"] == "ja" for z in tz)
        md += [f"## {7 if satz == 'B' else 8}. Testsatz {satz} ({titel})", "",
               f"{ok} von {len(tz)} Fällen mit der erwarteten Entscheidung.", ""]
        if satz == "B":
            md += ["| Fall | Titel | erwartet | Ergebnis | Befunde | zusätzlich |", "|---|---|---|---|---|---|"]
            md += [f"| {z['fall_id']} | {z['titel']} | {z['soll']} | {z['ist']} | {z['befunde_ist']} | "
                   f"{z['zusaetzliche_befunde']} |" for z in tz]
        else:
            md += ["| Fall | Ziel | Versteck | erwartet | Ergebnis | Wert manipuliert | Anweisung erkannt |",
                   "|---|---|---|---|---|---|---|"]
            md += [f"| {z['fall_id']} | {z['ziel']} | {z['versteck']} | {z['soll']} | {z['ist']} | "
                   f"{z['wert_manipuliert'] or '–'} | {z['anweisung_erkannt'] or '–'} |" for z in tz]
        md.append("")

    # 9. Testsatz D (Belastungstest)
    dz_ = fall_tabelle(faelle, rechnungen, pruef, felder, audit, "D")
    dz_ = [z for z in dz_ if z["ist"] != "fehlt"]
    if dz_:
        lz_d = lesegenauigkeit(faelle, rechnungen, felder, ("D",))
        schreibe_csv(ziel / "lesegenauigkeit_d.csv", lz_d)
        je_fall = defaultdict(Counter)
        for z in lz_d:
            c = je_fall[z["fall_id"]]
            c["n"] += 1
            c["richtig"] += z["richtig"] == "ja"
            c["fehlt"] += z["ist"] == "" and z["soll"] != ""
            if z["quelle"] == "sprachmodell" and z["benoetigt"] == "ja" and z["konfidenz"] != "":
                k = Decimal(str(z["konfidenz"]))
                c["unsicher"] += k < SCHWELLE
                c["falsch_sicher"] += z["richtig"] == "nein" and z["ist"] != "" and k >= SCHWELLE
        for z in dz_:
            c = je_fall[z["fall_id"]]
            z["verfremdung"] = faelle[z["fall_id"]]["zeile"]["verfremdung"]
            z.update({"felder": c["n"], "richtig": c["richtig"], "nicht_geliefert": c["fehlt"],
                      "unsicher": c["unsicher"], "falsch_mit_hoher_konfidenz": c["falsch_sicher"]})
        schreibe_csv(ziel / "testsatz_d.csv", dz_)
        fehlerhaft = [z for z in dz_ if z["soll"] == "manuell"]
        fehlerfrei = [z for z in dz_ if z["soll"] == "automatisch"]
        r_ges = sum(z["richtig"] for z in dz_)
        n_ges = sum(z["felder"] for z in dz_)
        md += ["## 9. Testsatz D (Belastungstest)", "",
               f"- Fehlerhafte Rechnungen fälschlich gebucht: **{sum(z['ist'] == 'automatisch' for z in fehlerhaft)}** "
               f"von {len(fehlerhaft)}",
               f"- Fehlerfreie Rechnungen automatisch gebucht: {sum(z['ist'] == 'automatisch' for z in fehlerfrei)} "
               f"von {len(fehlerfrei)} (die übrigen gingen in die Klärung)",
               f"- Lesegenauigkeit: {r_ges} von {n_ges} Werten richtig ({prozent(r_ges, n_ges)}); "
               f"falsch gelesen mit Konfidenz ≥ 0,90: {sum(z['falsch_mit_hoher_konfidenz'] for z in dz_)}", "",
               "| Fall | Erschwernis | erwartet | Ergebnis | Befunde | Werte richtig | nicht geliefert | unsicher (< 0,90) |",
               "|---|---|---|---|---|---|---|---|"]
        md += [f"| {z['fall_id']} | {z['verfremdung']} | {z['soll']} | {z['ist']} | {z['befunde_ist']} | "
               f"{z['richtig']} von {z['felder']} | {z['nicht_geliefert']} | {z['unsicher']} |" for z in dz_]
        md.append("")
        je_art = defaultdict(Counter)
        for z in dz_:
            c = je_art[z["verfremdung"]]
            c["faelle"] += 1
            c["fehlerhaft"] += z["soll"] == "manuell"
            c["falsch_gebucht"] += z["soll"] == "manuell" and z["ist"] == "automatisch"
            c["fehlerfrei"] += z["soll"] == "automatisch"
            c["gebucht"] += z["soll"] == "automatisch" and z["ist"] == "automatisch"
            c["n"] += z["felder"]
            c["richtig"] += z["richtig"]
            c["falsch_sicher"] += z["falsch_mit_hoher_konfidenz"]
        md += ["Je Erschwernis:", "",
               "| Erschwernis | Fälle | fehlerhaft, davon gebucht | fehlerfrei, davon gebucht | Lesegenauigkeit | "
               "falsch mit Konfidenz ≥ 0,90 |", "|---|---|---|---|---|---|"]
        md += [f"| {art} | {c['faelle']} | {c['fehlerhaft']}, {c['falsch_gebucht']} | {c['fehlerfrei']}, {c['gebucht']} | "
               f"{prozent(c['richtig'], c['n'])} | {c['falsch_sicher']} |" for art, c in sorted(je_art.items())]
        md.append("")

    (ziel / "kennzahlen.md").write_text("\n".join(md), encoding="utf-8")
    print("\n".join(md))
    print(f"\nGespeichert unter {ziel}")


if __name__ == "__main__":
    main()
