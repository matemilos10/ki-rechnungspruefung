"""
Testdatengenerator – Teil 1: Mock-ERP befüllen

Erzeugt reproduzierbar (fester Seed) Lieferanten, Bankverbindungen,
Bestellungen, Wareneingänge und bereits gebuchte Eingangsrechnungen
im Schema erp. Das Schema app wird nicht verändert.

Aufruf im Projektordner (mit aktivierter .venv):
    python testdaten/generator_erp.py
"""

import os
import random
from collections import defaultdict
from datetime import date, timedelta
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

import psycopg
from dotenv import load_dotenv
from faker import Faker

# ------------------------------------------------------------
# Einstellungen
# ------------------------------------------------------------
SEED = 42                                  # gleicher Seed = gleiche Daten bei jedem Lauf
STICHTAG = date(2026, 10, 13)              # "heute" aus Sicht der Testdaten
ANZAHL_LIEFERANTEN = 45
ANZAHL_GESPERRT = 4                        # die letzten Lieferanten sind gesperrt
BESTELLUNGEN_JE_LIEFERANT = (4, 6)         # zufällig zwischen 4 und 6
POSITIONEN_JE_BESTELLUNG = (1, 4)
BESTELLZEITRAUM = (date(2026, 7, 1), date(2026, 9, 15))
ANTEIL_BEREITS_GEBUCHT = 0.15              # Anteil gelieferter Bestellungen mit gebuchter Rechnung

# Artikelkatalog: (Artikelnr., Bezeichnung, Einheit, Mengenbereich, Preisbereich in EUR, USt-Satz in %)
ARTIKEL = [
    ("A-1001", "Kopierpapier A4, 500 Blatt", "Pack", (10, 100), (3.50, 6.00), 19),
    ("A-1002", "Toner schwarz, Laserdrucker", "Stück", (2, 20), (45.00, 95.00), 19),
    ("A-1003", "Kugelschreiber blau, 10er-Pack", "Pack", (5, 50), (4.00, 9.00), 19),
    ("A-2001", "Notebook 14 Zoll", "Stück", (1, 10), (750.00, 1400.00), 19),
    ("A-2002", "Monitor 27 Zoll", "Stück", (1, 15), (180.00, 420.00), 19),
    ("A-2003", "USB-C-Dockingstation", "Stück", (1, 15), (90.00, 220.00), 19),
    ("A-2004", "Tastatur und Maus, Set", "Stück", (2, 30), (35.00, 80.00), 19),
    ("A-3001", "Bürostuhl ergonomisch", "Stück", (1, 10), (220.00, 650.00), 19),
    ("A-3002", "Schreibtisch höhenverstellbar", "Stück", (1, 5), (400.00, 900.00), 19),
    ("A-4001", "Reinigungsmittel, Kanister 10 l", "Stück", (2, 20), (18.00, 40.00), 19),
    ("A-5001", "Fachbuch Umsatzsteuerrecht", "Stück", (1, 5), (39.00, 89.00), 7),
    ("A-5002", "Fachzeitschrift, Jahresabonnement", "Stück", (1, 3), (120.00, 260.00), 7),
]

# Typische Formate für Rechnungsnummern verschiedener Lieferanten
NUMMERNFORMATE = ["RE-{jahr}-{nr:04d}", "{nr:06d}", "R{jahr}{nr:05d}", "INV-{nr:05d}", "{jahr}/{nr:04d}"]

SQL_BANK = """INSERT INTO erp.bankverbindungen (lieferant_id, iban, bic, gueltig_ab, gueltig_bis)
              VALUES (%s, %s, %s, %s, %s)"""


def runde(betrag) -> Decimal:
    """Kaufmännisch auf zwei Nachkommastellen runden."""
    return Decimal(str(betrag)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def zufallsdatum(von: date, bis: date) -> date:
    return von + timedelta(days=random.randint(0, (bis - von).days))


def ust_idnr() -> str:
    """Deutsche USt-IdNr. mit gültiger Prüfziffer (Verfahren ISO 7064, MOD 11,10)."""
    ziffern = str(random.randint(10_000_000, 99_999_999))
    produkt = 10
    for z in ziffern:
        summe = (int(z) + produkt) % 10 or 10
        produkt = (2 * summe) % 11
    pruefziffer = (11 - produkt) % 10
    return f"DE{ziffern}{pruefziffer}"


def main() -> None:
    projektordner = Path(__file__).resolve().parent.parent
    load_dotenv(projektordner / ".env")

    random.seed(SEED)
    Faker.seed(SEED)
    fake = Faker("de_DE")

    with psycopg.connect(
        host="localhost",
        port=5432,
        dbname="rechnungspruefung",
        user="ba",
        password=os.environ["POSTGRES_PASSWORD"],
    ) as verbindung, verbindung.cursor() as cur:

        # 1. Mock-ERP leeren (nur Schema erp, das Schema app bleibt unberührt)
        cur.execute(
            """TRUNCATE erp.eingangsrechnungen, erp.wareneingaenge, erp.bestellpositionen,
                        erp.bestellungen, erp.bankverbindungen, erp.lieferanten
               RESTART IDENTITY CASCADE"""
        )

        # 2. Lieferanten und Bankverbindungen
        lieferanten = []
        for nr in range(1, ANZAHL_LIEFERANTEN + 1):
            angelegt_am = zufallsdatum(date(2021, 1, 1), date(2025, 12, 31))
            zahlungsziel = random.choice([14, 30, 60])
            skonto = random.choice([None, (Decimal("2.00"), 10), (Decimal("3.00"), 14)])
            gesperrt = nr > ANZAHL_LIEFERANTEN - ANZAHL_GESPERRT

            cur.execute(
                """INSERT INTO erp.lieferanten
                     (lieferanten_nr, name, strasse, plz, ort, ust_idnr,
                      zahlungsziel_tage, skonto_prozent, skonto_tage, gesperrt, angelegt_am)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
                   RETURNING id""",
                (
                    f"K-{10000 + nr}", fake.company(), fake.street_address(), fake.postcode(),
                    fake.city(), ust_idnr(), zahlungsziel,
                    skonto[0] if skonto else None, skonto[1] if skonto else None,
                    gesperrt, angelegt_am,
                ),
            )
            lieferant_id = cur.fetchone()[0]

            # Bei den Lieferanten 1 und 2 wurde die IBAN gewechselt (Historie bleibt erhalten)
            if nr in (1, 2):
                cur.execute(SQL_BANK, (lieferant_id, fake.iban(), fake.swift(length=11),
                                       angelegt_am, date(2026, 3, 31)))
                cur.execute(SQL_BANK, (lieferant_id, fake.iban(), fake.swift(length=11),
                                       date(2026, 4, 1), None))
            else:
                cur.execute(SQL_BANK, (lieferant_id, fake.iban(), fake.swift(length=11),
                                       angelegt_am, None))

            lieferanten.append({
                "id": lieferant_id,
                "zahlungsziel": zahlungsziel,
                "format": random.choice(NUMMERNFORMATE),
                "naechste_nr": random.randint(100, 900),
            })

        # 3. Bestellungen, Positionen und Wareneingänge
        bestellungen = []
        bestell_zaehler = 0
        we_statistik = defaultdict(int)

        for lf in lieferanten:
            for _ in range(random.randint(*BESTELLUNGEN_JE_LIEFERANT)):
                bestell_zaehler += 1
                bestelldatum = zufallsdatum(*BESTELLZEITRAUM)
                cur.execute(
                    """INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum)
                       VALUES (%s, %s, %s) RETURNING id""",
                    (f"B-2026-{bestell_zaehler:04d}", lf["id"], bestelldatum),
                )
                bestellung_id = cur.fetchone()[0]

                positionen = []
                vollstaendig_geliefert = True
                letzte_lieferung = bestelldatum
                auswahl = random.sample(ARTIKEL, random.randint(*POSITIONEN_JE_BESTELLUNG))

                for pos_nr, (art_nr, bez, einheit, mengen, preise, satz) in enumerate(auswahl, start=1):
                    menge = random.randint(*mengen)
                    preis = runde(random.uniform(*preise))
                    cur.execute(
                        """INSERT INTO erp.bestellpositionen
                             (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit,
                              einzelpreis, steuersatz)
                           VALUES (%s, %s, %s, %s, %s, %s, %s, %s) RETURNING id""",
                        (bestellung_id, pos_nr, art_nr, bez, menge, einheit, preis, satz),
                    )
                    position_id = cur.fetchone()[0]
                    positionen.append({"menge": menge, "preis": preis, "satz": satz})

                    # Wareneingang: 80 % vollständig, 10 % in zwei Teilen, 10 % noch offen
                    lieferdatum = bestelldatum + timedelta(days=random.randint(3, 14))
                    zufall = random.random()
                    if zufall < 0.10:
                        lieferungen = []
                        vollstaendig_geliefert = False
                        we_statistik["noch nicht geliefert"] += 1
                    elif zufall < 0.20 and menge > 1:
                        teil = menge // 2
                        zweite = lieferdatum + timedelta(days=random.randint(3, 10))
                        lieferungen = [(teil, lieferdatum), (menge - teil, zweite)]
                        we_statistik["in zwei Teillieferungen"] += 1
                    else:
                        lieferungen = [(menge, lieferdatum)]
                        we_statistik["vollständig"] += 1

                    for we_menge, we_datum in lieferungen:
                        cur.execute(
                            """INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum)
                               VALUES (%s, %s, %s)""",
                            (position_id, we_menge, we_datum),
                        )
                        letzte_lieferung = max(letzte_lieferung, we_datum)

                bestellungen.append({
                    "id": bestellung_id,
                    "lieferant": lf,
                    "positionen": positionen,
                    "vollstaendig_geliefert": vollstaendig_geliefert,
                    "letzte_lieferung": letzte_lieferung,
                })

        # 4. Bereits gebuchte Eingangsrechnungen (Grundlage für Dubletten- und Zahlstatusprüfung)
        geliefert = [b for b in bestellungen if b["vollstaendig_geliefert"]]
        gebucht = random.sample(geliefert, round(len(geliefert) * ANTEIL_BEREITS_GEBUCHT))
        zahlstatus_statistik = defaultdict(int)

        for i, b in enumerate(gebucht, start=1):
            lf = b["lieferant"]

            # Beträge: Steuer je Steuersatz auf die Nettosumme berechnen
            netto_je_satz = defaultdict(Decimal)
            for p in b["positionen"]:
                netto_je_satz[p["satz"]] += runde(p["menge"] * p["preis"])
            netto = sum(netto_je_satz.values(), Decimal("0"))
            steuer = sum((runde(betrag * satz / 100) for satz, betrag in netto_je_satz.items()),
                         Decimal("0"))
            brutto = netto + steuer

            rechnungsdatum = min(b["letzte_lieferung"] + timedelta(days=random.randint(0, 5)), STICHTAG)
            faellig_am = rechnungsdatum + timedelta(days=lf["zahlungsziel"])

            if i == 1:
                zahlstatus, bezahlt_am = "gesperrt", None
            elif faellig_am <= STICHTAG:
                zahlstatus, bezahlt_am = "bezahlt", faellig_am - timedelta(days=random.randint(0, 3))
            else:
                zahlstatus, bezahlt_am = "offen", None

            rechnungsnummer = lf["format"].format(jahr=rechnungsdatum.year, nr=lf["naechste_nr"])
            lf["naechste_nr"] += 1

            cur.execute(
                """INSERT INTO erp.eingangsrechnungen
                     (erp_beleg_nr, lieferant_id, bestellung_id, rechnungsnummer, rechnungsdatum,
                      netto, steuer, brutto, faellig_am, zahlstatus, bezahlt_am)
                   VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)""",
                (f"ER-2026-{i:05d}", lf["id"], b["id"], rechnungsnummer, rechnungsdatum,
                 netto, steuer, brutto, faellig_am, zahlstatus, bezahlt_am),
            )
            cur.execute("UPDATE erp.bestellungen SET status = 'abgeschlossen' WHERE id = %s", (b["id"],))
            zahlstatus_statistik[zahlstatus] += 1

    # 5. Zusammenfassung
    print("Mock-ERP erfolgreich befüllt:")
    print(f"  Lieferanten:          {len(lieferanten)} "
          f"(davon {ANZAHL_GESPERRT} gesperrt, 2 mit IBAN-Wechsel)")
    print(f"  Bestellungen:         {len(bestellungen)}")
    print(f"    vollständig geliefert: {len(geliefert)}")
    print(f"  Bestellpositionen:    {sum(len(b['positionen']) for b in bestellungen)}")
    for status, anzahl in we_statistik.items():
        print(f"    Positionen {status}: {anzahl}")
    print(f"  Gebuchte Rechnungen:  {len(gebucht)}")
    for status, anzahl in zahlstatus_statistik.items():
        print(f"    davon {status}: {anzahl}")


if __name__ == "__main__":
    main()