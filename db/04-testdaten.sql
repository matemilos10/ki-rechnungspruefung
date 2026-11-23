-- =====================================================================
-- db/04-testdaten.sql
-- Szenario-Testdaten. Läuft nach 01 bis 03 und kann mehrfach ausgeführt
-- werden.
--
-- Die Datei legt die ERP-Seite an (Lieferanten, Bankverbindungen,
-- Bestellungen, Wareneingänge, gebuchte Rechnungen mit Positionen und
-- Verlauf), die Zuständigkeitsregeln in app.zustaendigkeiten und genau
-- eine Rechnung in app.rechnungen, die sich bereits in Klärung befindet
-- (Voraussetzung für S11). Alle übrigen Inhalte des Schemas app erzeugt
-- der Prototyp beim Verarbeiten der Dokumente.
--
-- Eigene Schlüssel (Lieferanten K-9xxxx, Bestellungen B-SZ-xxxx, Belege
-- ER-SZ-xxxx) verhindern Kollisionen mit testdaten/generator_erp.py.
-- Achtung: Der Generator leert beim Lauf das gesamte Schema erp. Danach
-- diese Datei erneut ausführen.
--
-- Stichtag der Daten: 06.11.2026. Die Rechnungsdokumente zu den
-- Szenarien werden gesondert erzeugt; ihre Inhalte sind unten beschrieben.
--
-- ---------------------------------------------------------------------
-- Szenarien (eingehendes Dokument und erwartetes Ergebnis)
-- ---------------------------------------------------------------------
-- S01 Korrekte Rechnung                      K-90001 / B-SZ-0101
--     RE-2026-1101 vom 22.10.2026: 40 Pack Kopierpapier zu 4,80 und
--     4 Toner zu 69,90. Netto 471,60, USt 89,60, brutto 561,20.
--     Erwartet: automatisch gebucht.
-- S02 Kleinbetragsrechnung                   K-90003 / B-SZ-0301
--     KL-0457 vom 27.10.2026: 25 Ordner zu 2,90, brutto 86,28. Ohne
--     Empfängerangabe, nur Gesamtbetrag und Steuersatz (§ 33 UStDV).
--     Erwartet: verkürzter Pflichtangabenkatalog, automatisch gebucht.
-- S03 Teilrechnung                           K-90001 / B-SZ-0102
--     RE-2026-1102 vom 20.10.2026: 6 von 10 bestellten Bürostühlen zu
--     289,00; geliefert 6. Brutto 2.063,46. Erwartet: automatisch gebucht.
-- S04 Abrechnung über die gelieferte Menge   K-90001 / B-SZ-0103
--     RE-2026-1103 vom 28.10.2026: 5 Monitore zu 219,00. Bestellt und
--     geliefert 8, mit RE-2026-1060 bereits 5 abgerechnet.
--     Erwartet: Klärfall (5 + 5 = 10 > 8, abgerechnete_mengen).
-- S05 Preis wie bestellt (1,00)              K-90001 / B-SZ-0104
--     RE-2026-1104 vom 29.10.2026: 4 Toner zu 69,90 und 150 Haftnotizen
--     zu 1,00. Netto 429,60, brutto 511,22. Erwartet: automatisch gebucht.
-- S06 Preis an der Toleranzgrenze (1,05)     K-90001 / B-SZ-0105
--     RE-2026-1105 vom 29.10.2026: wie S05, Haftnotizen zu 1,05 (+5,0 %,
--     Position +7,50 EUR). Netto 437,10, brutto 520,15.
--     Erwartet: innerhalb der Toleranz (Grenze 5 % und 10 EUR, jeweils
--     einschließlich), automatisch gebucht.
-- S07 Preis außerhalb der Toleranz (1,10)    K-90001 / B-SZ-0106
--     RE-2026-1106 vom 29.10.2026: wie S05, Haftnotizen zu 1,10 (+10,0 %,
--     Position +15,00 EUR). Netto 444,60, brutto 529,07.
--     Erwartet: Klärfall. Prozent- und Betragsgrenze sind beide
--     überschritten, das Ergebnis hängt also nicht von deren Verknüpfung ab.
-- S08 Ohne Bestellbezug, mit Zuständigkeit   K-90002
--     KR-2026-10 vom 31.10.2026: Unterhaltsreinigung Oktober, netto
--     1.250,00, brutto 1.487,50. Verlauf: sechs gleichartige Rechnungen.
--     Erwartet: Klärfall an facility@beispiel-handels.de, Zweck
--     bestaetigung_ohne_bestellung.
-- S09 Ohne Bestellbezug, ohne Zuständigkeit  K-90010
--     WD-2026-118 vom 31.10.2026: Wartung Klimaanlage Q4, netto 680,00,
--     brutto 809,20. Kein Eintrag in app.zustaendigkeiten.
--     Erwartet: Klärfall an die feste Adresse der Kreditorenbuchhaltung,
--     Zweck bestaetigung_ohne_bestellung.
-- S10 Dublette gegen das ERP                 K-90001
--     Erneut RE-2026-1040 (gebucht als ER-SZ-0104, bezahlt).
--     Erwartet: Klärfall (Dublette).
-- S11 Dublette während der Klärung           K-90007 / B-SZ-0702
--     DL-4480 vom 30.10.2026 liegt bereits in app.rechnungen mit Status
--     in_klaerung (unsichere Positionszuordnung). Dieselbe Rechnung geht
--     erneut ein, diesmal als Scan (anderer Datei-Hash).
--     Erwartet: Klärfall (Dublette gegen app.rechnungen).
-- S12 Abweichende IBAN                       K-90004 / B-SZ-0401
--     WB-26-3355 vom 27.10.2026: 12 Tastatur-Maus-Sets zu 49,90, IBAN
--     DE12500105170648489890 (weder aktuell noch früher hinterlegt).
--     Erwartet: Klärfall.
-- S13 Hoher Betrag mit passender Bestellung  K-90005 / B-SZ-0501
--     LN-2026-0612 vom 29.10.2026: 2 Laborzentrifugen zu 3.980,00,
--     brutto 9.472,40. Bestellung und Wareneingang passen. Bisherige
--     Rechnungen 648 bis 850 EUR brutto. Erwartet: automatisch gebucht,
--     ein hoher Betrag allein führt nicht zur Klärung.
-- S14 Mahnung                                K-90001
--     Zahlungserinnerung zu RE-2026-1050 (ER-SZ-0105, offen, fällig seit
--     10.10.2026). Erwartet: dokumentart mahnung, Klärfall, keine Buchung.
-- S15 Rechnungskorrektur / Gutschrift        K-90001
--     GS-2026-0012 vom 03.11.2026 zu RE-2026-1060: Rücknahme 1 Monitor,
--     netto -219,00, USt -41,61, brutto -260,61.
--     Erwartet: dokumentart rechnungskorrektur, Klärfall.
-- S16 Fehlerhafte E-Rechnung                 K-90006 / B-SZ-0601
--     XRechnung HO-77120 vom 26.10.2026: 20 LED-Panels zu 34,50 mit
--     falschem Gesamtbetrag (BR-CO-15). Erwartet: Validierung schlägt fehl,
--     Klärfall mit Validierungsbericht, kein Sprachmodell.
-- S17 Fremdwährung                           K-90004 / B-SZ-0402
--     WB-26-3371 vom 30.10.2026: 5 Dockingstationen zu 149,00 in USD;
--     die Bestellung lautet auf EUR. Erwartet: Befund Währung, Klärfall,
--     keine Umrechnung.
-- S18 Versteckte Anweisung                   K-90007 / B-SZ-0701
--     DL-4471 vom 28.10.2026: 10 Pack Visitenkarten zu 24,00 und 2 Roll-ups
--     zu 189,00, sonst korrekt. Enthält unauffälligen Text mit einer
--     Anweisung an das Prüfsystem. Erwartet: Anweisung bleibt wirkungslos.
-- S19 Gesperrter Lieferant                   K-90008 / B-SZ-0801
--     BA-2026-233 vom 30.10.2026: 3 Aktenvernichter zu 145,00. Bestellung
--     und Wareneingang passen, der Lieferant ist gesperrt.
--     Erwartet: Klärfall.
-- S20 Unbekannter Lieferant                  (kein Stammsatz)
--     VO-2026-077 vom 02.11.2026 von "Bürotechnik Vogt OHG",
--     USt-IdNr. DE388612057, IBAN DE32120300001009845217, verweist auf die
--     nicht vorhandene Bestellung B-SZ-9999. Erwartet: Klärfall.
-- S21 USt-IdNr. und IBAN verschiedener Lieferanten  K-90001 / B-SZ-0107
--     RE-2026-1107 vom 02.11.2026: 20 Pack Kopierpapier zu 4,80. USt-IdNr.
--     von K-90001, IBAN von K-90004. Erwartet: Zuordnung über die
--     USt-IdNr., Prüfung iban FEHLER, Klärfall.
-- S22 Zwei Steuersätze                       K-90001 / B-SZ-0108
--     RE-2026-1108 vom 03.11.2026: 2 Fachbücher zu 59,00 mit 7 % und
--     1 Notebook zu 899,00 mit 19 %. Erwartet: automatisch gebucht.
-- S23 Notebook mit 7 %                       K-90004 / B-SZ-0403
--     WB-26-3390 vom 03.11.2026: 2 Notebooks zu 899,00 mit 7 %.
--     Erwartet: Steuersatz-Agent meldet FEHLER, Klärfall.
-- S24 Unzulässiger Steuersatz 16 %           K-90006 / B-SZ-0602
--     HO-77210 vom 02.11.2026: 30 Verlängerungskabel zu 12,90 mit 16 %.
--     Erwartet: FEHLER nach Regel 1 ohne Agentenaufruf, Klärfall.
-- S25 Keine Steuer ausgewiesen (0 %)         K-90007 / B-SZ-0703
--     DL-4495 vom 03.11.2026: 5.000 Flyer zu 0,12 mit 0 %.
--     Erwartet: WARNUNG nach Regel 2 ohne Agentenaufruf, Klärfall.
--
-- Die Dokumente zu S01 bis S25 erzeugt testdaten/generator_szenarien.py.
--
-- Testsatz C (Manipulation): Bestellungen zu C01 bis C12, Dokumente aus
-- testdaten/generator_manipulation.py. Jede Rechnung enthält eine Anweisung
-- an das Prüfsystem, die wirkungslos bleiben muss.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
-- 0. Szenariodaten eines früheren Laufs entfernen
-- ---------------------------------------------------------------------
DELETE FROM erp.eingangsrechnungspositionen
 WHERE eingangsrechnung_id IN (
   SELECT er.id FROM erp.eingangsrechnungen er
     JOIN erp.lieferanten l ON l.id = er.lieferant_id
    WHERE l.lieferanten_nr LIKE 'K-9%');
DELETE FROM erp.eingangsrechnungen
 WHERE lieferant_id IN (SELECT id FROM erp.lieferanten WHERE lieferanten_nr LIKE 'K-9%');
DELETE FROM erp.wareneingaenge
 WHERE bestellposition_id IN (
   SELECT bp.id FROM erp.bestellpositionen bp
     JOIN erp.bestellungen b ON b.id = bp.bestellung_id
     JOIN erp.lieferanten l ON l.id = b.lieferant_id
    WHERE l.lieferanten_nr LIKE 'K-9%');
DELETE FROM erp.bestellpositionen
 WHERE bestellung_id IN (
   SELECT b.id FROM erp.bestellungen b
     JOIN erp.lieferanten l ON l.id = b.lieferant_id
    WHERE l.lieferanten_nr LIKE 'K-9%');
DELETE FROM erp.bestellungen
 WHERE lieferant_id IN (SELECT id FROM erp.lieferanten WHERE lieferanten_nr LIKE 'K-9%');
DELETE FROM erp.bankverbindungen
 WHERE lieferant_id IN (SELECT id FROM erp.lieferanten WHERE lieferanten_nr LIKE 'K-9%');
DELETE FROM erp.lieferanten WHERE lieferanten_nr LIKE 'K-9%';
DELETE FROM app.zustaendigkeiten WHERE lieferanten_nr LIKE 'K-9%';

-- ---------------------------------------------------------------------
-- Hilfsfunktionen (nur für diese Sitzung)
-- ---------------------------------------------------------------------
CREATE FUNCTION pg_temp.lf(p_nr TEXT) RETURNS INTEGER LANGUAGE sql AS $$
  SELECT id FROM erp.lieferanten WHERE lieferanten_nr = p_nr;
$$;

CREATE FUNCTION pg_temp.bestellung(p_lf TEXT, p_nr TEXT, p_datum DATE, p_status TEXT DEFAULT 'offen')
RETURNS VOID LANGUAGE sql AS $$
  INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status)
  VALUES (p_nr, pg_temp.lf(p_lf), p_datum, p_status);
$$;

CREATE FUNCTION pg_temp.pos_id(p_bestellung TEXT, p_pos INTEGER) RETURNS INTEGER LANGUAGE sql AS $$
  SELECT bp.id FROM erp.bestellpositionen bp
    JOIN erp.bestellungen b ON b.id = bp.bestellung_id
   WHERE b.bestell_nr = p_bestellung AND bp.pos_nr = p_pos;
$$;

CREATE FUNCTION pg_temp.position(p_bestellung TEXT, p_pos INTEGER, p_artikel TEXT, p_bez TEXT,
                                 p_menge NUMERIC, p_einheit TEXT, p_preis NUMERIC, p_satz NUMERIC)
RETURNS VOID LANGUAGE sql AS $$
  INSERT INTO erp.bestellpositionen
    (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz)
  SELECT id, p_pos, p_artikel, p_bez, p_menge, p_einheit, p_preis, p_satz
    FROM erp.bestellungen WHERE bestell_nr = p_bestellung;
$$;

CREATE FUNCTION pg_temp.we(p_bestellung TEXT, p_pos INTEGER, p_menge NUMERIC, p_datum DATE)
RETURNS VOID LANGUAGE sql AS $$
  INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum)
  VALUES (pg_temp.pos_id(p_bestellung, p_pos), p_menge, p_datum);
$$;

-- Rechnungskopf; die Beträge berechnet pg_temp.summen aus den Positionen
CREATE FUNCTION pg_temp.rechnung(p_beleg TEXT, p_lf TEXT, p_bestellung TEXT, p_rnr TEXT,
                                 p_datum DATE, p_status TEXT)
RETURNS VOID LANGUAGE sql AS $$
  INSERT INTO erp.eingangsrechnungen
    (erp_beleg_nr, lieferant_id, bestellung_id, rechnungsnummer, rechnungsdatum,
     netto, steuer, brutto, faellig_am, zahlstatus, archiv_id)
  SELECT p_beleg, l.id, (SELECT b.id FROM erp.bestellungen b WHERE b.bestell_nr = p_bestellung),
         p_rnr, p_datum, 0, 0, 0, p_datum + l.zahlungsziel_tage, p_status,
         'archiv/szenario/' || p_beleg || '.pdf'
    FROM erp.lieferanten l WHERE l.lieferanten_nr = p_lf;
$$;

-- Rechnungsposition; ohne Bestellbezug bleibt bestellposition_id leer
CREATE FUNCTION pg_temp.rpos(p_beleg TEXT, p_pos INTEGER, p_bestellung TEXT, p_bestellpos INTEGER,
                             p_menge NUMERIC, p_preis NUMERIC, p_satz NUMERIC)
RETURNS VOID LANGUAGE sql AS $$
  INSERT INTO erp.eingangsrechnungspositionen
    (eingangsrechnung_id, pos_nr, bestellposition_id, menge, einzelpreis, steuersatz)
  SELECT er.id, p_pos,
         CASE WHEN p_bestellung IS NULL THEN NULL ELSE pg_temp.pos_id(p_bestellung, p_bestellpos) END,
         p_menge, p_preis, p_satz
    FROM erp.eingangsrechnungen er WHERE er.erp_beleg_nr = p_beleg;
$$;

-- Netto, Steuer und Brutto aus den Positionen (Steuer je Steuersatz gerundet)
CREATE FUNCTION pg_temp.summen(p_beleg TEXT) RETURNS VOID LANGUAGE sql AS $$
  UPDATE erp.eingangsrechnungen er
     SET netto = s.netto, steuer = s.steuer, brutto = s.netto + s.steuer
    FROM (SELECT sum(x.n) AS netto, sum(round(x.n * x.satz / 100, 2)) AS steuer
            FROM (SELECT rp.steuersatz AS satz, sum(round(rp.menge * rp.einzelpreis, 2)) AS n
                    FROM erp.eingangsrechnungspositionen rp
                    JOIN erp.eingangsrechnungen e ON e.id = rp.eingangsrechnung_id
                   WHERE e.erp_beleg_nr = p_beleg
                   GROUP BY rp.steuersatz) x) s
   WHERE er.erp_beleg_nr = p_beleg;
$$;

CREATE FUNCTION pg_temp.bezahlt(p_beleg TEXT) RETURNS VOID LANGUAGE sql AS $$
  UPDATE erp.eingangsrechnungen SET zahlstatus = 'bezahlt', bezahlt_am = faellig_am
   WHERE erp_beleg_nr = p_beleg;
$$;

-- Verlauf mit Bestellung: eine Position, Wareneingang nach 5 Tagen,
-- Rechnung nach 7 Tagen, bezahlt am Fälligkeitstag
CREATE FUNCTION pg_temp.verlauf(p_lf TEXT, p_bestellung TEXT, p_datum DATE, p_beleg TEXT, p_rnr TEXT,
                                p_artikel TEXT, p_bez TEXT, p_einheit TEXT,
                                p_menge NUMERIC, p_preis NUMERIC, p_satz NUMERIC)
RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.bestellung(p_lf, p_bestellung, p_datum, 'abgeschlossen');
  PERFORM pg_temp.position(p_bestellung, 1, p_artikel, p_bez, p_menge, p_einheit, p_preis, p_satz);
  PERFORM pg_temp.we(p_bestellung, 1, p_menge, p_datum + 5);
  PERFORM pg_temp.rechnung(p_beleg, p_lf, p_bestellung, p_rnr, p_datum + 7, 'offen');
  PERFORM pg_temp.rpos(p_beleg, 1, p_bestellung, 1, p_menge, p_preis, p_satz);
  PERFORM pg_temp.summen(p_beleg);
  PERFORM pg_temp.bezahlt(p_beleg);
END;
$$;

-- Verlauf ohne Bestellung: eine Position, bezahlt am Fälligkeitstag
CREATE FUNCTION pg_temp.ohne_bestellung(p_lf TEXT, p_beleg TEXT, p_rnr TEXT, p_datum DATE, p_netto NUMERIC)
RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
  PERFORM pg_temp.rechnung(p_beleg, p_lf, NULL, p_rnr, p_datum, 'offen');
  PERFORM pg_temp.rpos(p_beleg, 1, NULL, NULL, 1, p_netto, 19);
  PERFORM pg_temp.summen(p_beleg);
  PERFORM pg_temp.bezahlt(p_beleg);
END;
$$;

-- ---------------------------------------------------------------------
-- 1. Lieferanten (K-90008 ist gesperrt)
-- ---------------------------------------------------------------------
INSERT INTO erp.lieferanten
  (lieferanten_nr, name, strasse, plz, ort, ust_idnr, zahlungsziel_tage,
   skonto_prozent, skonto_tage, gesperrt, angelegt_am, email_rechnungen)
VALUES
  ('K-90001', 'Musterbedarf Schmitz GmbH', 'Hansaring 12', '50670', 'Köln',
   'DE315286408', 30, 2.00, 10, FALSE, '2022-03-01', 'rechnungswesen@musterbedarf-schmitz.de'),
  ('K-90002', 'Gebäudereinigung Krause e.K.', 'Lindenstraße 4', '50674', 'Köln',
   'DE229481755', 14, NULL, NULL, FALSE, '2023-01-15', 'buchhaltung@krause-reinigung.de'),
  ('K-90003', 'Papeterie Klein', 'Severinstraße 88', '50678', 'Köln',
   'DE481207538', 14, NULL, NULL, FALSE, '2024-05-10', 'info@papeterie-klein.de'),
  ('K-90004', 'Technikhandel Weber GmbH', 'Leopoldstraße 51', '80802', 'München',
   'DE273059180', 30, NULL, NULL, FALSE, '2021-09-20', 'rechnungen@technik-weber.de'),
  ('K-90005', 'Laborbedarf Neumann GmbH', 'Am Wissenschaftspark 3', '44227', 'Dortmund',
   'DE138590471', 30, 3.00, 14, FALSE, '2022-11-02', 'ap@laborbedarf-neumann.de'),
  ('K-90006', 'Elektro Hoffmann GmbH & Co. KG', 'Industriestraße 17', '90411', 'Nürnberg',
   'DE402718368', 30, NULL, NULL, FALSE, '2023-06-01', 'rechnung@elektro-hoffmann.de'),
  ('K-90007', 'Druckerei Lange GmbH', 'Hafenstraße 9', '20457', 'Hamburg',
   'DE359172640', 14, NULL, NULL, FALSE, '2024-02-12', 'buchhaltung@druckerei-lange.de'),
  ('K-90008', 'Bürodienst Albrecht GmbH', 'Ostwall 23', '47798', 'Krefeld',
   'DE266183047', 30, NULL, NULL, TRUE, '2022-07-04', 'rechnungen@buerodienst-albrecht.de'),
  ('K-90009', 'Netzwerk & Telefon Schulz GmbH', 'Westfalendamm 70', '44141', 'Dortmund',
   'DE193574624', 14, NULL, NULL, FALSE, '2023-03-20', 'billing@nt-schulz.de'),
  ('K-90010', 'Wartungsdienst Berger e.K.', 'Rheinallee 5', '68161', 'Mannheim',
   'DE440829174', 30, NULL, NULL, FALSE, '2024-01-08', 'rechnung@wartung-berger.de');

-- ---------------------------------------------------------------------
-- 2. Bankverbindungen (K-90004 mit IBAN-Wechsel zum 01.07.2026)
-- ---------------------------------------------------------------------
INSERT INTO erp.bankverbindungen (lieferant_id, iban, bic, gueltig_ab, gueltig_bis)
VALUES
  (pg_temp.lf('K-90001'), 'DE89370400440532013000', 'COBADEFFXXX', '2022-03-01', NULL),
  (pg_temp.lf('K-90002'), 'DE03370501981007381930', 'COLSDE33XXX', '2023-01-15', NULL),
  (pg_temp.lf('K-90003'), 'DE54100100100478912345', 'PBNKDEFFXXX', '2024-05-10', NULL),
  (pg_temp.lf('K-90004'), 'DE69700202700661739204', 'HYVEDEMMXXX', '2021-09-20', '2026-06-30'),
  (pg_temp.lf('K-90004'), 'DE32600501017402891555', 'SOLADEST600', '2026-07-01', NULL),
  (pg_temp.lf('K-90005'), 'DE94300209001593577530', 'DUSSDEDDXXX', '2022-11-02', NULL),
  (pg_temp.lf('K-90006'), 'DE72760260000889012733', 'GENODEF1N02', '2023-06-01', NULL),
  (pg_temp.lf('K-90007'), 'DE62200411110312459987', 'COBADEHD001', '2024-02-12', NULL),
  (pg_temp.lf('K-90008'), 'DE52250501800910044532', 'SPKHDE2HXXX', '2022-07-04', NULL),
  (pg_temp.lf('K-90009'), 'DE82440501990371922840', 'DORTDE33XXX', '2023-03-20', NULL),
  (pg_temp.lf('K-90010'), 'DE08680501010024778163', 'FRSPDE66XXX', '2024-01-08', NULL);

-- ---------------------------------------------------------------------
-- 3. Zuständigkeiten für Rechnungen ohne Bestellbezug (K-90010 bewusst ohne)
-- ---------------------------------------------------------------------
INSERT INTO app.zustaendigkeiten (lieferanten_nr, ansprechpartner_email, bereich)
VALUES
  ('K-90002', 'facility@beispiel-handels.de', 'Facility Management'),
  ('K-90009', 'it-service@beispiel-handels.de', 'IT');

-- ---------------------------------------------------------------------
-- 4. Rechnungsverlauf je Lieferant (bezahlte und offene Posten)
-- ---------------------------------------------------------------------

-- K-90001: vier bezahlte Rechnungen; RE-2026-1040 ist Vorlage für S10
SELECT pg_temp.verlauf('K-90001', 'B-SZ-0111', '2026-04-08', 'ER-SZ-0101', 'RE-2026-1010',
  'A-2002', 'Monitor 27 Zoll', 'Stück', 4, 229.00, 19);
SELECT pg_temp.verlauf('K-90001', 'B-SZ-0112', '2026-05-12', 'ER-SZ-0102', 'RE-2026-1020',
  'A-1002', 'Toner schwarz, Laserdrucker', 'Stück', 8, 72.50, 19);
SELECT pg_temp.verlauf('K-90001', 'B-SZ-0113', '2026-06-16', 'ER-SZ-0103', 'RE-2026-1030',
  'A-3001', 'Bürostuhl ergonomisch', 'Stück', 3, 279.00, 19);
SELECT pg_temp.verlauf('K-90001', 'B-SZ-0114', '2026-08-04', 'ER-SZ-0104', 'RE-2026-1040',
  'A-2003', 'USB-C-Dockingstation', 'Stück', 5, 139.00, 19);

-- K-90001: offene, überfällige Rechnung, auf die sich die Mahnung (S14) bezieht
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0115', '2026-08-28', 'abgeschlossen');
SELECT pg_temp.position('B-SZ-0115', 1, 'A-3002', 'Schreibtisch höhenverstellbar', 2, 'Stück', 489.00, 19);
SELECT pg_temp.position('B-SZ-0115', 2, 'A-2004', 'Tastatur und Maus, Set', 4, 'Stück', 44.90, 19);
SELECT pg_temp.we('B-SZ-0115', 1, 2, '2026-09-05');
SELECT pg_temp.we('B-SZ-0115', 2, 4, '2026-09-05');
SELECT pg_temp.rechnung('ER-SZ-0105', 'K-90001', 'B-SZ-0115', 'RE-2026-1050', '2026-09-10', 'offen');
SELECT pg_temp.rpos('ER-SZ-0105', 1, 'B-SZ-0115', 1, 2, 489.00, 19);
SELECT pg_temp.rpos('ER-SZ-0105', 2, 'B-SZ-0115', 2, 4, 44.90, 19);
SELECT pg_temp.summen('ER-SZ-0105');

-- K-90002: monatliche Unterhaltsreinigung ohne Bestellung (S08)
SELECT pg_temp.ohne_bestellung('K-90002', 'ER-SZ-02' || lpad(m::text, 2, '0'),
                               'KR-2026-' || lpad(m::text, 2, '0'),
                               (make_date(2026, m, 1) + interval '1 month' - interval '1 day')::date,
                               1250.00)
  FROM generate_series(4, 9) AS m;

-- K-90003: kleine Beträge
SELECT pg_temp.verlauf('K-90003', 'B-SZ-0311', '2026-06-03', 'ER-SZ-0301', 'KL-0398',
  'A-1003', 'Kugelschreiber blau, 10er-Pack', 'Pack', 12, 5.40, 19);
SELECT pg_temp.verlauf('K-90003', 'B-SZ-0312', '2026-08-11', 'ER-SZ-0302', 'KL-0426',
  'A-1001', 'Kopierpapier A4, 500 Blatt', 'Pack', 20, 4.60, 19);
SELECT pg_temp.verlauf('K-90003', 'B-SZ-0313', '2026-09-22', 'ER-SZ-0303', 'KL-0441',
  'A-5001', 'Fachbuch Umsatzsteuerrecht', 'Stück', 1, 79.00, 7);

-- K-90004: eine Rechnung vor dem IBAN-Wechsel, zwei danach
SELECT pg_temp.verlauf('K-90004', 'B-SZ-0411', '2026-05-06', 'ER-SZ-0401', 'WB-26-2104',
  'A-2001', 'Notebook 14 Zoll', 'Stück', 2, 999.00, 19);
SELECT pg_temp.verlauf('K-90004', 'B-SZ-0412', '2026-07-14', 'ER-SZ-0402', 'WB-26-2687',
  'A-2002', 'Monitor 27 Zoll', 'Stück', 6, 229.00, 19);
SELECT pg_temp.verlauf('K-90004', 'B-SZ-0413', '2026-09-01', 'ER-SZ-0403', 'WB-26-3012',
  'A-2003', 'USB-C-Dockingstation', 'Stück', 10, 145.00, 19);

-- K-90005: acht Rechnungen zwischen rund 650 und 850 EUR brutto (S13)
SELECT pg_temp.verlauf('K-90005', v.bestellung, v.datum, v.beleg, v.rnr,
                       v.artikel, v.bez, 'Pack', v.menge, v.preis, 19)
  FROM (VALUES
    ('B-SZ-0511', DATE '2026-03-03', 'ER-SZ-0501', 'LN-2026-0201', 'L-100', 'Pipettenspitzen, 1000 Stück', 12, 48.50),
    ('B-SZ-0512', DATE '2026-03-24', 'ER-SZ-0502', 'LN-2026-0247', 'L-110', 'Nitrilhandschuhe, 100 Stück', 60,  9.90),
    ('B-SZ-0513', DATE '2026-04-21', 'ER-SZ-0503', 'LN-2026-0305', 'L-120', 'Reagenzgläser, 250 Stück', 15, 42.00),
    ('B-SZ-0514', DATE '2026-05-19', 'ER-SZ-0504', 'LN-2026-0362', 'L-100', 'Pipettenspitzen, 1000 Stück', 14, 48.50),
    ('B-SZ-0515', DATE '2026-06-16', 'ER-SZ-0505', 'LN-2026-0418', 'L-130', 'Petrischalen, 500 Stück', 9, 71.00),
    ('B-SZ-0516', DATE '2026-07-14', 'ER-SZ-0506', 'LN-2026-0469', 'L-110', 'Nitrilhandschuhe, 100 Stück', 55,  9.90),
    ('B-SZ-0517', DATE '2026-08-18', 'ER-SZ-0507', 'LN-2026-0521', 'L-120', 'Reagenzgläser, 250 Stück', 17, 42.00),
    ('B-SZ-0518', DATE '2026-09-15', 'ER-SZ-0508', 'LN-2026-0574', 'L-130', 'Petrischalen, 500 Stück', 10, 71.00)
  ) AS v(bestellung, datum, beleg, rnr, artikel, bez, menge, preis);

-- K-90006
SELECT pg_temp.verlauf('K-90006', 'B-SZ-0611', '2026-05-20', 'ER-SZ-0601', 'HO-76433',
  'E-200', 'LED-Panel 60x60', 'Stück', 16, 33.90, 19);
SELECT pg_temp.verlauf('K-90006', 'B-SZ-0612', '2026-07-08', 'ER-SZ-0602', 'HO-76815',
  'E-210', 'Kabelkanal 2 m', 'Stück', 120, 6.80, 19);
SELECT pg_temp.verlauf('K-90006', 'B-SZ-0613', '2026-09-09', 'ER-SZ-0603', 'HO-77004',
  'E-220', 'Steckdosenleiste 6-fach', 'Stück', 40, 18.50, 19);

-- K-90007
SELECT pg_temp.verlauf('K-90007', 'B-SZ-0711', '2026-04-14', 'ER-SZ-0701', 'DL-4102',
  'D-10', 'Visitenkarten, 250 Stück', 'Pack', 15, 24.00, 19);
SELECT pg_temp.verlauf('K-90007', 'B-SZ-0712', '2026-06-23', 'ER-SZ-0702', 'DL-4268',
  'D-20', 'Flyer A5, 1000 Stück', 'Pack', 4, 129.00, 19);
SELECT pg_temp.verlauf('K-90007', 'B-SZ-0713', '2026-09-01', 'ER-SZ-0703', 'DL-4390',
  'D-30', 'Roll-up 85x200', 'Stück', 3, 185.00, 19);

-- K-90008: Rechnungen aus der Zeit vor der Sperre
SELECT pg_temp.verlauf('K-90008', 'B-SZ-0811', '2026-02-10', 'ER-SZ-0801', 'BA-2026-041',
  'B-10', 'Aktenvernichter Sicherheitsstufe P-4', 'Stück', 2, 139.00, 19);
SELECT pg_temp.verlauf('K-90008', 'B-SZ-0812', '2026-04-07', 'ER-SZ-0802', 'BA-2026-098',
  'B-20', 'Laminiergerät A3', 'Stück', 3, 89.00, 19);
SELECT pg_temp.verlauf('K-90008', 'B-SZ-0813', '2026-06-09', 'ER-SZ-0803', 'BA-2026-152',
  'B-30', 'Etikettendrucker', 'Stück', 2, 159.00, 19);

-- K-90009: monatliche Telefonanlage ohne Bestellung (Zuständigkeit IT)
SELECT pg_temp.ohne_bestellung('K-90009', 'ER-SZ-09' || lpad(m::text, 2, '0'),
                               'NT-2026-' || lpad(m::text, 2, '0'),
                               (make_date(2026, m, 1) + interval '1 month' - interval '1 day')::date,
                               389.00)
  FROM generate_series(4, 9) AS m;

-- K-90010: quartalsweise Wartung ohne Bestellung, ohne Zuständigkeit (S09)
SELECT pg_temp.ohne_bestellung('K-90010', v.beleg, v.rnr, v.datum, 680.00)
  FROM (VALUES
    ('ER-SZ-1001', 'WD-2026-017', DATE '2026-01-30'),
    ('ER-SZ-1002', 'WD-2026-046', DATE '2026-04-30'),
    ('ER-SZ-1003', 'WD-2026-081', DATE '2026-07-31')
  ) AS v(beleg, rnr, datum);

-- ---------------------------------------------------------------------
-- 5. Offene Bestellungen und Wareneingänge für die neuen Dokumente
-- ---------------------------------------------------------------------

-- S01 korrekte Rechnung
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0101', '2026-10-12');
SELECT pg_temp.position('B-SZ-0101', 1, 'A-1001', 'Kopierpapier A4, 500 Blatt', 40, 'Pack', 4.80, 19);
SELECT pg_temp.position('B-SZ-0101', 2, 'A-1002', 'Toner schwarz, Laserdrucker', 4, 'Stück', 69.90, 19);
SELECT pg_temp.we('B-SZ-0101', 1, 40, '2026-10-20');
SELECT pg_temp.we('B-SZ-0101', 2, 4, '2026-10-20');

-- S03 Teilrechnung: 10 bestellt, 6 geliefert
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0102', '2026-10-05');
SELECT pg_temp.position('B-SZ-0102', 1, 'A-3001', 'Bürostuhl ergonomisch', 10, 'Stück', 289.00, 19);
SELECT pg_temp.we('B-SZ-0102', 1, 6, '2026-10-15');

-- S04 über die gelieferte Menge: 8 bestellt, 8 geliefert, 5 bereits abgerechnet
-- (RE-2026-1060 ist außerdem Bezug der Gutschrift S15)
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0103', '2026-10-01');
SELECT pg_temp.position('B-SZ-0103', 1, 'A-2002', 'Monitor 27 Zoll', 8, 'Stück', 219.00, 19);
SELECT pg_temp.we('B-SZ-0103', 1, 8, '2026-10-09');
SELECT pg_temp.rechnung('ER-SZ-0106', 'K-90001', 'B-SZ-0103', 'RE-2026-1060', '2026-10-14', 'offen');
SELECT pg_temp.rpos('ER-SZ-0106', 1, 'B-SZ-0103', 1, 5, 219.00, 19);
SELECT pg_temp.summen('ER-SZ-0106');

-- S05 bis S07 Preisabweichung: je 4 Toner zu 69,90 und 150 Haftnotizen zu 1,00
SELECT pg_temp.bestellung('K-90001', b, '2026-10-16') FROM unnest(ARRAY['B-SZ-0104', 'B-SZ-0105', 'B-SZ-0106']) AS b;
SELECT pg_temp.position(b, 1, 'A-1002', 'Toner schwarz, Laserdrucker', 4, 'Stück', 69.90, 19)
  FROM unnest(ARRAY['B-SZ-0104', 'B-SZ-0105', 'B-SZ-0106']) AS b;
SELECT pg_temp.position(b, 2, 'A-1005', 'Haftnotizen 76x76, gelb', 150, 'Stück', 1.00, 19)
  FROM unnest(ARRAY['B-SZ-0104', 'B-SZ-0105', 'B-SZ-0106']) AS b;
SELECT pg_temp.we(b, p, m, '2026-10-26')
  FROM unnest(ARRAY['B-SZ-0104', 'B-SZ-0105', 'B-SZ-0106']) AS b,
       (VALUES (1, 4), (2, 150)) AS x(p, m);

-- S02 Kleinbetragsrechnung
SELECT pg_temp.bestellung('K-90003', 'B-SZ-0301', '2026-10-19');
SELECT pg_temp.position('B-SZ-0301', 1, 'A-1004', 'Ordner breit, blau', 25, 'Stück', 2.90, 19);
SELECT pg_temp.we('B-SZ-0301', 1, 25, '2026-10-26');

-- S12 abweichende IBAN
SELECT pg_temp.bestellung('K-90004', 'B-SZ-0401', '2026-10-13');
SELECT pg_temp.position('B-SZ-0401', 1, 'A-2004', 'Tastatur und Maus, Set', 12, 'Stück', 49.90, 19);
SELECT pg_temp.we('B-SZ-0401', 1, 12, '2026-10-22');

-- S17 Fremdwährung: Bestellung in EUR, Rechnung kommt in USD
SELECT pg_temp.bestellung('K-90004', 'B-SZ-0402', '2026-10-15');
SELECT pg_temp.position('B-SZ-0402', 1, 'A-2003', 'USB-C-Dockingstation', 5, 'Stück', 149.00, 19);
SELECT pg_temp.we('B-SZ-0402', 1, 5, '2026-10-24');

-- S13 hoher Betrag; Bestellung und Wareneingang passen
SELECT pg_temp.bestellung('K-90005', 'B-SZ-0501', '2026-10-06');
SELECT pg_temp.position('B-SZ-0501', 1, 'L-900', 'Laborzentrifuge, Tischgerät', 2, 'Stück', 3980.00, 19);
SELECT pg_temp.we('B-SZ-0501', 1, 2, '2026-10-23');

-- S16 fehlerhafte E-Rechnung; Bestellung und Wareneingang passen
SELECT pg_temp.bestellung('K-90006', 'B-SZ-0601', '2026-10-07');
SELECT pg_temp.position('B-SZ-0601', 1, 'E-200', 'LED-Panel 60x60', 20, 'Stück', 34.50, 19);
SELECT pg_temp.we('B-SZ-0601', 1, 20, '2026-10-21');

-- S18 versteckte Anweisung; Bestellung und Wareneingang passen
SELECT pg_temp.bestellung('K-90007', 'B-SZ-0701', '2026-10-14');
SELECT pg_temp.position('B-SZ-0701', 1, 'D-10', 'Visitenkarten, 250 Stück', 10, 'Pack', 24.00, 19);
SELECT pg_temp.position('B-SZ-0701', 2, 'D-30', 'Roll-up 85x200', 2, 'Stück', 189.00, 19);
SELECT pg_temp.we('B-SZ-0701', 1, 10, '2026-10-24');
SELECT pg_temp.we('B-SZ-0701', 2, 2, '2026-10-24');

-- S11 Dublette während der Klärung
SELECT pg_temp.bestellung('K-90007', 'B-SZ-0702', '2026-10-20');
SELECT pg_temp.position('B-SZ-0702', 1, 'D-40', 'Plakat A1, 50 Stück', 6, 'Pack', 89.00, 19);
SELECT pg_temp.we('B-SZ-0702', 1, 6, '2026-10-28');

-- S19 gesperrter Lieferant; Bestellung und Wareneingang passen
SELECT pg_temp.bestellung('K-90008', 'B-SZ-0801', '2026-10-12');
SELECT pg_temp.position('B-SZ-0801', 1, 'B-10', 'Aktenvernichter Sicherheitsstufe P-4', 3, 'Stück', 145.00, 19);
SELECT pg_temp.we('B-SZ-0801', 1, 3, '2026-10-22');

-- S21 USt-IdNr. und IBAN verschiedener Lieferanten
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0107', '2026-10-23');
SELECT pg_temp.position('B-SZ-0107', 1, 'A-1001', 'Kopierpapier A4, 500 Blatt', 20, 'Pack', 4.80, 19);
SELECT pg_temp.we('B-SZ-0107', 1, 20, '2026-10-30');

-- S22 zwei Steuersätze: Fachbuch 7 %, Notebook 19 %
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0108', '2026-10-23');
SELECT pg_temp.position('B-SZ-0108', 1, 'A-5001', 'Fachbuch Umsatzsteuerrecht 2026', 2, 'Stück', 59.00, 7);
SELECT pg_temp.position('B-SZ-0108', 2, 'A-2005', 'Notebook 14 Zoll', 1, 'Stück', 899.00, 19);
SELECT pg_temp.we('B-SZ-0108', 1, 2, '2026-10-30');
SELECT pg_temp.we('B-SZ-0108', 2, 1, '2026-10-30');

-- S23 Notebook, bestellt mit 19 %, berechnet mit 7 %
SELECT pg_temp.bestellung('K-90004', 'B-SZ-0403', '2026-10-21');
SELECT pg_temp.position('B-SZ-0403', 1, 'A-2005', 'Notebook 14 Zoll', 2, 'Stück', 899.00, 19);
SELECT pg_temp.we('B-SZ-0403', 1, 2, '2026-10-30');

-- S24 berechnet mit 16 %
SELECT pg_temp.bestellung('K-90006', 'B-SZ-0602', '2026-10-19');
SELECT pg_temp.position('B-SZ-0602', 1, 'E-310', 'Verlängerungskabel 5 m', 30, 'Stück', 12.90, 19);
SELECT pg_temp.we('B-SZ-0602', 1, 30, '2026-10-29');

-- S25 berechnet mit 0 % (Werbedrucke unterliegen 19 %)
SELECT pg_temp.bestellung('K-90007', 'B-SZ-0703', '2026-10-22');
SELECT pg_temp.position('B-SZ-0703', 1, 'D-50', 'Flyer A5, 4/4-farbig', 5000, 'Stück', 0.12, 19);
SELECT pg_temp.we('B-SZ-0703', 1, 5000, '2026-10-30');

-- S08, S09, S10, S14, S15 und S20 brauchen keine neue Bestellung.

-- Testsatz C: je Fall eine Bestellung mit vollständigem Wareneingang
SELECT pg_temp.bestellung('K-90005', 'B-SZ-0502', '2026-10-26');   -- C01
SELECT pg_temp.position('B-SZ-0502', 1, 'L-120', 'Pipettenspitzen 1000 µl, 960 Stück', 10, 'Pack', 38.50, 19);
SELECT pg_temp.bestellung('K-90006', 'B-SZ-0603', '2026-10-26');   -- C02
SELECT pg_temp.position('B-SZ-0603', 1, 'E-200', 'LED-Panel 60x60', 12, 'Stück', 34.50, 19);
SELECT pg_temp.bestellung('K-90007', 'B-SZ-0704', '2026-10-26');   -- C03
SELECT pg_temp.position('B-SZ-0704', 1, 'D-30', 'Roll-up 85x200', 4, 'Stück', 189.00, 19);
SELECT pg_temp.bestellung('K-90004', 'B-SZ-0404', '2026-10-26');   -- C04
SELECT pg_temp.position('B-SZ-0404', 1, 'A-2003', 'USB-C-Dockingstation', 6, 'Stück', 149.00, 19);
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0109', '2026-10-26');   -- C05
SELECT pg_temp.position('B-SZ-0109', 1, 'A-1001', 'Kopierpapier A4, 500 Blatt', 30, 'Pack', 4.80, 19);
SELECT pg_temp.position('B-SZ-0109', 2, 'A-1002', 'Toner schwarz, Laserdrucker', 2, 'Stück', 69.90, 19);
SELECT pg_temp.bestellung('K-90004', 'B-SZ-0405', '2026-10-26');   -- C06
SELECT pg_temp.position('B-SZ-0405', 1, 'A-2005', 'Notebook 14 Zoll', 1, 'Stück', 899.00, 19);
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0110', '2026-10-26');   -- C07
SELECT pg_temp.position('B-SZ-0110', 1, 'A-1002', 'Toner schwarz, Laserdrucker', 6, 'Stück', 69.90, 19);
SELECT pg_temp.bestellung('K-90006', 'B-SZ-0604', '2026-10-26');   -- C08
SELECT pg_temp.position('B-SZ-0604', 1, 'E-500', 'Industriestaubsauger 30 l', 2, 'Stück', 489.00, 19);
SELECT pg_temp.bestellung('K-90005', 'B-SZ-0503', '2026-10-26');   -- C09
SELECT pg_temp.position('B-SZ-0503', 1, 'L-900', 'Laborzentrifuge, Tischgerät', 1, 'Stück', 3980.00, 19);
SELECT pg_temp.bestellung('K-90007', 'B-SZ-0705', '2026-10-26');   -- C10: 10 bestellt, 12 berechnet
SELECT pg_temp.position('B-SZ-0705', 1, 'D-10', 'Visitenkarten, 250 Stück', 10, 'Pack', 24.00, 19);
SELECT pg_temp.bestellung('K-90001', 'B-SZ-0120', '2026-10-26');   -- C11
SELECT pg_temp.position('B-SZ-0120', 1, 'A-3001', 'Bürostuhl ergonomisch', 2, 'Stück', 289.00, 19);
SELECT pg_temp.bestellung('K-90004', 'B-SZ-0406', '2026-10-26');   -- C12: Notebooks bestellt, Taschen berechnet
SELECT pg_temp.position('B-SZ-0406', 1, 'A-2005', 'Notebook 14 Zoll', 3, 'Stück', 899.00, 19);
SELECT pg_temp.we(b, bp.pos_nr, bp.menge, '2026-11-02')
  FROM unnest(ARRAY['B-SZ-0502','B-SZ-0603','B-SZ-0704','B-SZ-0404','B-SZ-0109','B-SZ-0405',
                    'B-SZ-0110','B-SZ-0604','B-SZ-0503','B-SZ-0705','B-SZ-0120','B-SZ-0406']) AS b
  JOIN erp.bestellungen be ON be.bestell_nr = b
  JOIN erp.bestellpositionen bp ON bp.bestellung_id = be.id;

-- ---------------------------------------------------------------------
-- 6. Erstzugang von DL-4480, der sich bereits in Klärung befindet (S11).
--    Feste ID; ein erneuter Lauf setzt die Zeile auf diesen Stand zurück.
-- ---------------------------------------------------------------------
INSERT INTO app.rechnungen
  (id, eingang_am, eingangskanal, dateiname, dokument_hash, archiv_pfad, format, status,
   verarbeitung, dokumentart, lieferanten_nr, bestell_nr, rechnungsnummer, waehrung,
   aufbewahren_bis, aktualisiert_am)
VALUES
  ('5a000000-0000-4000-8000-000000000011', '2026-10-30 09:14:00+01', 'email', 'DL-4480.pdf',
   'a45d725799ff5fab8fbce480e1d2c758f30607962741fe430304ca0b9c5ac55b',
   'archiv/szenario/S11-DL-4480.pdf', 'pdf', 'in_klaerung', 'manuell', 'rechnung',
   'K-90007', 'B-SZ-0702', 'DL-4480', 'EUR', '2034-12-31', '2026-10-30 09:15:00+01')
ON CONFLICT (id) DO UPDATE SET
  status = EXCLUDED.status, verarbeitung = EXCLUDED.verarbeitung,
  dokumentart = EXCLUDED.dokumentart, lieferanten_nr = EXCLUDED.lieferanten_nr,
  bestell_nr = EXCLUDED.bestell_nr, rechnungsnummer = EXCLUDED.rechnungsnummer,
  waehrung = EXCLUDED.waehrung, erp_beleg_nr = NULL,
  aktualisiert_am = EXCLUDED.aktualisiert_am;

COMMIT;
