"""
Prüfsystem vor einem Evaluationslauf zurücksetzen

Setzt die Datenbank auf einen sauberen Ausgangsstand, damit alle Ergebnisse
eines Laufs aus demselben Stand stammen:
  1. Sicherung der Schemas app, erp und wissen nach evaluation/sicherungen/
  2. Verarbeitungsdaten (Schema app) leeren: Rechnungen, ausgelesene Angaben,
     Prüfergebnisse, Positionszuordnungen, Klärfall-Links, Entscheidungen,
     Lieferantennachrichten und Audit-Log. Prüfparameter und
     Zuständigkeiten bleiben erhalten.
  3. Abgeschlossene Klärfälle aus der Wissensbasis kb_klaerung entfernen
     (Prüfrichtlinien, Anleitung und kb_steuerrecht bleiben erhalten).
  4. ERP-Nachbildung neu aufbauen: testdaten/generator_erp.py (Testsatz A),
     db/04-testdaten.sql (Testsätze B und C) und db/07-testdaten-belastung.sql
     (Testsatz D), Belegnummern ab 1.
  5. Optional Mailpit leeren.
  6. Kontrolle des neuen Stands.

Das Audit-Log ist im Betrieb unveränderbar (Trigger). Für das Zurücksetzen
der Testumgebung werden diese Trigger nur innerhalb derselben Transaktion
kurz ausgeschaltet. Die Originale im Archiv bleiben unverändert; wird eine
Datei erneut abgelegt, entsteht eine neue Version.

Aufruf im Projektordner (mit aktivierter .venv, Container laufen):
    python skripte/zuruecksetzen.py
    python skripte/zuruecksetzen.py --mailpit-leeren
"""

import argparse
import os
import subprocess
import sys
import urllib.request
from datetime import datetime
from pathlib import Path

import psycopg
from dotenv import load_dotenv

PROJEKT = Path(__file__).resolve().parent.parent
SICHERUNGEN = PROJEKT / "evaluation" / "sicherungen"
MAILPIT_API = "http://localhost:8025/api/v1/messages"

APP_TABELLEN = ["app.lieferantennachrichten", "app.entscheidungen", "app.klaerfall_links",
                "app.positionszuordnungen", "app.extraktionsfelder", "app.pruefergebnisse",
                "app.audit_log", "app.rechnungen"]


def verbinden():
    return psycopg.connect(host=os.environ.get("DB_HOST", "localhost"), port=int(os.environ.get("DB_PORT", 5432)),
                           dbname="rechnungspruefung", user="ba", password=os.environ["POSTGRES_PASSWORD"])


def sichern() -> Path:
    SICHERUNGEN.mkdir(parents=True, exist_ok=True)
    ziel = SICHERUNGEN / f"vor_reset_{datetime.now():%Y-%m-%d_%H-%M}.sql"
    with open(ziel, "wb") as datei:
        subprocess.run(["docker", "compose", "exec", "-T", "postgres", "pg_dump", "-U", "ba", "-d", "rechnungspruefung",
                        "-n", "app", "-n", "erp", "-n", "wissen", "--no-owner"],
                       cwd=PROJEKT, stdout=datei, check=True)
    if ziel.stat().st_size < 1000:
        sys.exit(f"Sicherung {ziel} ist leer. Abbruch, es wurde nichts gelöscht.")
    return ziel


def app_leeren() -> None:
    with verbinden() as v, v.cursor() as cur:
        cur.execute("ALTER TABLE app.audit_log DISABLE TRIGGER USER")
        cur.execute(f"TRUNCATE {', '.join(APP_TABELLEN)} RESTART IDENTITY CASCADE")
        cur.execute("ALTER TABLE app.audit_log ENABLE TRIGGER USER")
        cur.execute("DELETE FROM wissen.kb_klaerung WHERE metadata->>'chunk_id' LIKE 'klaerfall-%'")
        geloescht = cur.rowcount
        cur.execute("ALTER SEQUENCE erp.belegnummer_pruefsystem RESTART")
    print(f"  Verarbeitungsdaten geleert, {geloescht} Klärfälle aus kb_klaerung entfernt")


def erp_neu_aufbauen() -> None:
    subprocess.run([sys.executable, str(PROJEKT / "testdaten" / "generator_erp.py")], cwd=PROJEKT, check=True)
    for datei in ("04-testdaten.sql", "07-testdaten-belastung.sql"):
        with open(PROJEKT / "db" / datei, "rb") as sql:
            subprocess.run(["docker", "compose", "exec", "-T", "postgres", "psql", "-U", "ba", "-d",
                            "rechnungspruefung", "-q", "-v", "ON_ERROR_STOP=1"], cwd=PROJEKT, stdin=sql,
                           stdout=subprocess.DEVNULL, check=True)
    print("  ERP-Nachbildung neu aufgebaut (Testsatz A bis D)")


def mailpit_leeren() -> None:
    anfrage = urllib.request.Request(MAILPIT_API, method="DELETE")
    with urllib.request.urlopen(anfrage, timeout=10):
        pass
    print("  Mailpit geleert")


def kontrolle() -> bool:
    ok = True
    with verbinden() as v, v.cursor() as cur:
        for tabelle in APP_TABELLEN:
            cur.execute(f"SELECT count(*) FROM {tabelle}")
            anzahl = cur.fetchone()[0]
            erwartet = 1 if tabelle == "app.rechnungen" else 0     # DL-4480 aus 04-testdaten.sql (S11)
            zeichen = "✔" if anzahl == erwartet else "✘"
            ok &= anzahl == erwartet
            print(f"  {zeichen} {tabelle:28} {anzahl}")
        abfragen = [
            ("erp.lieferanten", "SELECT count(*) FROM erp.lieferanten", 55),
            ("kb_steuerrecht", "SELECT count(*) FROM wissen.kb_steuerrecht", 67),
            ("kb_klaerung", "SELECT count(*) FROM wissen.kb_klaerung", 20),
            ("app.pruefparameter", "SELECT count(*) FROM app.pruefparameter", None),
        ]
        for name, sql, erwartet in abfragen:
            cur.execute(sql)
            anzahl = cur.fetchone()[0]
            gut = anzahl == erwartet if erwartet is not None else anzahl > 0
            ok &= gut
            print(f"  {'✔' if gut else '✘'} {name:28} {anzahl}")
    return ok


def main() -> None:
    parser = argparse.ArgumentParser(description="Prüfsystem vor einem Evaluationslauf zurücksetzen")
    parser.add_argument("--mailpit-leeren", action="store_true", help="auch alle Mails in Mailpit löschen")
    parser.add_argument("--ja", action="store_true", help="ohne Rückfrage")
    args = parser.parse_args()
    load_dotenv(PROJEKT / ".env")

    if not args.ja:
        print("Alle Verarbeitungsdaten (Rechnungen, Prüfergebnisse, Entscheidungen, Audit-Log) werden gelöscht.")
        print("Vorher wird eine Sicherung angelegt.")
        if input("Zum Fortfahren ZURUECKSETZEN eingeben: ").strip() != "ZURUECKSETZEN":
            sys.exit("Abgebrochen, nichts geändert.")

    print("1. Sicherung")
    print(f"  {sichern()}")
    print("2. Verarbeitungsdaten und Klärfälle")
    app_leeren()
    print("3. ERP-Nachbildung")
    erp_neu_aufbauen()
    if args.mailpit_leeren:
        print("4. Mailpit")
        mailpit_leeren()
    print("Kontrolle")
    if kontrolle():
        print("\nZurückgesetzt. Das Prüfsystem ist bereit für den Lauf. ✔")
    else:
        print("\nACHTUNG: Mindestens eine Kontrolle ist fehlgeschlagen (✘).")


if __name__ == "__main__":
    main()
