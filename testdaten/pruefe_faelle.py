"""
Abgleich der 126 Testfälle mit dem aktuellen Datenbankstand

Prüft, ob die Ground Truth in testdaten/faelle noch zum Mock-ERP und zu
den Prüfparametern aus 03-ergaenzungen.sql passt. Die Datenbank wird
dabei nur gelesen.

Geprüft wird:
  1. Lieferant und Bestellung gibt es im ERP, die Bestellung gehört
     zum Lieferanten.
  2. Die Bestellung ist noch nicht abgerechnet (außer bei Dubletten).
  3. Kleinbetragsrechnung (G2): Fälle bis zur Kleinbetragsgrenze, bei
     denen der verkürzte Pflichtangabenkatalog das Ergebnis ändern kann.
  4. Preistoleranz (B4): Preisabweichungen, die nur eine der beiden
     Grenzen überschreiten.

Aufruf im Projektordner (mit aktivierter .venv):
    python testdaten/pruefe_faelle.py
"""

import csv
import json
import os
from decimal import Decimal
from pathlib import Path

import psycopg
from dotenv import load_dotenv
from psycopg.rows import dict_row

ORDNER = Path(__file__).resolve().parent / "faelle"


def lade_faelle():
    with open(ORDNER / "manifest.csv", encoding="utf-8") as f:
        manifest = list(csv.DictReader(f, delimiter=";"))
    faelle = []
    for zeile in manifest:
        with open(ORDNER / f"{zeile['fall_id']}.json", encoding="utf-8") as f:
            faelle.append({**zeile, "daten": json.load(f)})
    return faelle


def main() -> None:
    load_dotenv(Path(__file__).resolve().parent.parent / ".env")
    faelle = lade_faelle()

    with psycopg.connect(
        host="localhost", port=5432, dbname="rechnungspruefung",
        user="ba", password=os.environ["POSTGRES_PASSWORD"], row_factory=dict_row,
    ) as verbindung, verbindung.cursor() as cur:
        cur.execute("SELECT name, wert FROM app.aktuelle_pruefparameter")
        parameter = {r["name"]: Decimal(r["wert"]) for r in cur.fetchall()}

        cur.execute("SELECT id, lieferanten_nr, gesperrt FROM erp.lieferanten")
        lieferanten = {r["lieferanten_nr"]: r for r in cur.fetchall()}

        cur.execute("SELECT id, bestell_nr, lieferant_id FROM erp.bestellungen")
        bestellungen = {r["bestell_nr"]: r for r in cur.fetchall()}

        cur.execute(
            """SELECT b.bestell_nr, COALESCE(SUM(m.abgerechnet), 0) AS abgerechnet
               FROM erp.bestellungen b
               JOIN erp.bestellpositionen p ON p.bestellung_id = b.id
               LEFT JOIN erp.abgerechnete_mengen m ON m.bestellposition_id = p.id
               GROUP BY b.bestell_nr"""
        )
        abgerechnet = {r["bestell_nr"]: r["abgerechnet"] for r in cur.fetchall()}

        cur.execute(
            """SELECT b.bestell_nr FROM erp.bestellungen b
               WHERE EXISTS (SELECT 1 FROM erp.eingangsrechnungen e
                             WHERE e.bestellung_id = b.id)"""
        )
        mit_rechnung = {r["bestell_nr"] for r in cur.fetchall()}

    kleinbetrag = parameter["kleinbetragsgrenze"]
    tol_prozent = parameter["preistoleranz_prozent"]
    tol_betrag = parameter["preistoleranz_betrag"]

    fehler, hinweise = [], []

    for fall in faelle:
        fid = fall["fall_id"]
        typ = fall["fehlertyp"]
        lnr = fall["lieferanten_nr"]
        bnr = fall["bestell_nr"]
        rechnung = fall["daten"]["rechnung"]
        brutto = Decimal(rechnung["brutto"])

        # 1. Lieferant und Bestellung vorhanden und zusammengehörig
        if lnr not in lieferanten:
            fehler.append(f"{fid}: Lieferant {lnr} fehlt im ERP")
            continue
        if bnr not in bestellungen:
            fehler.append(f"{fid}: Bestellung {bnr} fehlt im ERP")
            continue
        if bestellungen[bnr]["lieferant_id"] != lieferanten[lnr]["id"]:
            fehler.append(f"{fid}: Bestellung {bnr} gehört nicht zu {lnr}")
        if (typ == "gesperrter_lieferant") != lieferanten[lnr]["gesperrt"]:
            fehler.append(f"{fid}: Sperrkennzeichen von {lnr} passt nicht zum Fehlertyp")

        # 2. Bestellung noch nicht abgerechnet
        if typ != "dublette" and (bnr in mit_rechnung or abgerechnet.get(bnr, 0) > 0):
            fehler.append(f"{fid}: Bestellung {bnr} ist bereits abgerechnet")

        # 3. Kleinbetragsrechnung (G2)
        if brutto <= kleinbetrag and typ in ("fehlende_pflichtangabe", "ungueltige_ust_idnr"):
            hinweise.append(
                f"{fid} ({typ}): brutto {brutto} <= {kleinbetrag}, Kleinbetragsrechnung (G2)"
            )

        # 4. Preistoleranz (B4)
        if typ == "preisabweichung":
            # erp_bezug enthält die bestellten Preise nicht, daher aus der Beschreibung
            beschreibung = fall["beschreibung"]
            teile = beschreibung.split("Einzelpreis ")[1].replace(" EUR", "").split(" statt ")
            neu, alt = Decimal(teile[0]), Decimal(teile[1])
            pos_nr = int(beschreibung.split(":")[0].split()[-1])
            pos = next(p for p in rechnung["positionen"] if p["pos_nr"] == pos_nr)
            prozent = (neu - alt) / alt * 100
            betrag = (neu - alt) * Decimal(pos["menge"])
            ueber_prozent = prozent > tol_prozent
            ueber_betrag = betrag > tol_betrag
            if ueber_prozent != ueber_betrag:
                hinweise.append(
                    f"{fid} (preisabweichung): +{prozent:.1f} % und +{betrag:.2f} EUR, "
                    f"nur eine Grenze überschritten (B4)"
                )

    print(f"{len(faelle)} Testfälle geprüft.\n")
    print(f"Fehler ({len(fehler)}):")
    for f in fehler or ["keine"]:
        print(f"  {f}")
    print(f"\nHinweise ({len(hinweise)}):")
    for h in hinweise or ["keine"]:
        print(f"  {h}")


if __name__ == "__main__":
    main()
