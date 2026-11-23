"""
Testrechnungen ins Rechnungspostfach einspeisen

Schickt die Dateien aus testdaten/dateien/eingang als E-Mail mit Anhang an
das lokale Testpostfach (GreenMail). Workflow 1 holt sie dort per IMAP ab.
Die Mails werden nacheinander mit einer Pause verschickt, damit sich die
Rechnungen nicht gegenseitig in der Warteschlange aufhalten und die
Durchlaufzeit je Rechnung nicht verfälscht wird.

Aufruf im Projektordner (mit aktivierter .venv):
    python testdaten/einspeisen.py T001 T010 T024     einzelne Fälle
    python testdaten/einspeisen.py --alle              alle 126 Fälle (Testsatz A)
    python testdaten/einspeisen.py --satz A B C        ganze Testsätze nacheinander
    python testdaten/einspeisen.py --alle --pause 90   Pause in Sekunden
    python testdaten/einspeisen.py T001 --probelauf    nur anzeigen, nichts senden
    python testdaten/einspeisen.py --datei testdaten/dateien/entwicklung/zahlungserinnerung_test.pdf
"""

import argparse
import json
import mimetypes
import smtplib
import sys
import time
from email.message import EmailMessage
from email.utils import formatdate, make_msgid
from pathlib import Path

ORDNER = Path(__file__).resolve().parent
EINGANG = ORDNER / "dateien" / "eingang"
FAELLE = ORDNER / "faelle"

SMTP_HOST = "localhost"
SMTP_PORT = 3025                      # GreenMail, nur lokal erreichbar
EMPFAENGER = "rechnungen@beispiel-handels.de"


def datei_zum_fall(fall_id: str) -> Path:
    treffer = sorted(EINGANG.glob(f"{fall_id}.*"))
    if not treffer:
        sys.exit(f"Keine Datei für {fall_id} in {EINGANG}")
    return treffer[0]


def baue_mail(fall_id: str, datei: Path | None = None) -> EmailMessage:
    datei = datei or datei_zum_fall(fall_id)
    daten = {}
    fall_datei = FAELLE / f"{fall_id}.json"
    if fall_datei.exists():
        daten = json.loads(fall_datei.read_text(encoding="utf-8")).get("rechnung", {})

    lieferant = daten.get("lieferant", {}).get("name", "Lieferant")
    rechnungsnummer = daten.get("rechnungsnummer", fall_id)

    mail = EmailMessage()
    mail["From"] = f"{lieferant} <rechnung@lieferant.test>"
    mail["To"] = EMPFAENGER
    mail["Subject"] = f"Rechnung {rechnungsnummer}"
    mail["Date"] = formatdate(localtime=True)
    mail["Message-ID"] = make_msgid(domain="lieferant.test")
    mail.set_content(
        "Sehr geehrte Damen und Herren,\n\n"
        "anbei erhalten Sie unsere Rechnung.\n\n"
        f"Mit freundlichen Grüßen\n{lieferant}\n"
    )

    typ, _ = mimetypes.guess_type(datei.name)
    haupt, unter = (typ or "application/octet-stream").split("/")
    mail.add_attachment(datei.read_bytes(), maintype=haupt, subtype=unter, filename=datei.name)
    return mail


def main() -> None:
    parser = argparse.ArgumentParser(description="Testrechnungen per Mail einspeisen")
    parser.add_argument("faelle", nargs="*", help="Fall-IDs, z. B. T001 T002")
    parser.add_argument("--alle", action="store_true", help="alle Fälle aus Testsatz A")
    parser.add_argument("--satz", nargs="+", choices=["A", "B", "C", "D"], default=[],
                        help="ganze Testsätze: A (T001 bis T126), B (S01 bis S25), C (C01 bis C12), D (D01 bis D14)")
    parser.add_argument("--pause", type=float, default=60, help="Pause zwischen zwei Mails in Sekunden")
    parser.add_argument("--probelauf", action="store_true", help="nur anzeigen, nichts senden")
    parser.add_argument("--datei", action="append", type=Path, default=[], help="beliebige Datei einspeisen")
    args = parser.parse_args()

    if args.datei:
        for datei in args.datei:
            mail = baue_mail(datei.stem, datei)
            del mail["Subject"]
            mail["Subject"] = f"Dokument {datei.name}"
            print(f"{datei.name}: {mail['Subject']}")
            if not args.probelauf:
                with smtplib.SMTP(SMTP_HOST, SMTP_PORT, timeout=30) as smtp:
                    smtp.send_message(mail)
        if not args.faelle and not args.alle and not args.satz:
            print("Fertig." if not args.probelauf else "Probelauf, nichts gesendet.")
            return

    praefixe = {"A": "T", "B": "S", "C": "C", "D": "D"}
    saetze = (["A"] if args.alle else []) + [s for s in args.satz if not (s == "A" and args.alle)]
    if saetze:
        faelle = [p.stem for satz in saetze
                  for p in sorted(EINGANG.iterdir(), key=lambda p: p.stem) if p.stem.startswith(praefixe[satz])]
    else:
        faelle = [f.upper() for f in args.faelle]
    if not faelle:
        parser.error("Fall-IDs angeben oder --alle verwenden")

    for nr, fall_id in enumerate(faelle, start=1):
        mail = baue_mail(fall_id)
        anhang = next(mail.iter_attachments()).get_filename()
        print(f"[{nr}/{len(faelle)}] {fall_id}: {mail['Subject']} ({anhang})")
        if not args.probelauf:
            with smtplib.SMTP(SMTP_HOST, SMTP_PORT, timeout=30) as smtp:
                smtp.send_message(mail)
            if nr < len(faelle):
                time.sleep(args.pause)

    print("Fertig." if not args.probelauf else "Probelauf, nichts gesendet.")


if __name__ == "__main__":
    main()
