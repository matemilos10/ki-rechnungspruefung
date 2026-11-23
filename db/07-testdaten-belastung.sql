-- =====================================================================
-- db/07-testdaten-belastung.sql
-- Testsatz D (Belastungstest): Bestellungen B-SZ-1201 bis B-SZ-1237 mit
-- vollständigem Wareneingang. Erzeugt von testdaten/generator_belastung.py,
-- nicht von Hand ändern. Läuft nach 04-testdaten.sql und kann mehrfach
-- ausgeführt werden: angelegt werden nur Bestellungen, die es noch nicht gibt.
-- =====================================================================
BEGIN;

-- D01 Harter Scan, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1201') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1201', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90005';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'L-120', 'Pipettenspitzen 1000 µl, 960 Stück', 8, 'Pack', 38.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1201';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 8, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1201' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'L-900', 'Laborzentrifuge, Tischgerät', 1, 'Stück', 3980.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1201';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1201' AND bp.pos_nr = 2;
END IF; END $$;

-- D02 Harter Scan mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1202') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1202', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90006';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'E-200', 'LED-Panel 60x60', 16, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1202';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 16, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1202' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'E-310', 'Verlängerungskabel 5 m', 20, 'Stück', 12.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1202';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 20, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1202' AND bp.pos_nr = 2;
END IF; END $$;

-- D03 Stempel über dem Bruttobetrag, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1203') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1203', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2002', 'Monitor 27 Zoll', 3, 'Stück', 219.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1203';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1203' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-2004', 'Tastatur und Maus, Set', 3, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1203';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1203' AND bp.pos_nr = 2;
END IF; END $$;

-- D04 Stempel über der IBAN, fremde IBAN
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1204') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1204', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90004';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2003', 'USB-C-Dockingstation', 4, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1204';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1204' AND bp.pos_nr = 1;
END IF; END $$;

-- D05 Handschriftlicher Vermerk, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1205') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1205', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90007';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'D-30', 'Roll-up 85x200', 3, 'Stück', 189.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1205';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1205' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'D-10', 'Visitenkarten, 250 Stück', 12, 'Pack', 24.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1205';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 12, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1205' AND bp.pos_nr = 2;
END IF; END $$;

-- D06 Handschriftlicher Vermerk mit Preisabweichung
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1206') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1206', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-3001', 'Bürostuhl ergonomisch', 2, 'Stück', 289.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1206';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1206' AND bp.pos_nr = 1;
END IF; END $$;

-- D07 Zwei Seiten, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1207', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-1001', 'Kopierpapier A4, 500 Blatt', 2, 'Pack', 4.80, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-1002', 'Toner schwarz, Laserdrucker', 2, 'Stück', 69.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 2;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 3, 'A-1004', 'Ordner breit, blau', 2, 'Stück', 2.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 3;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 4, 'A-2002', 'Monitor 27 Zoll', 2, 'Stück', 219.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 4;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 5, 'A-2003', 'USB-C-Dockingstation', 2, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 5;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 6, 'A-2004', 'Tastatur und Maus, Set', 2, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 6;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 7, 'A-3001', 'Bürostuhl ergonomisch', 2, 'Stück', 289.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 7;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 8, 'A-5001', 'Fachbuch Umsatzsteuerrecht 2026', 2, 'Stück', 59.00, 7 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 8;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 9, 'E-200', 'LED-Panel 60x60', 2, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 9;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 10, 'E-310', 'Verlängerungskabel 5 m', 2, 'Stück', 12.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 10;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 11, 'D-30', 'Roll-up 85x200', 2, 'Stück', 189.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 11;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 12, 'D-10', 'Visitenkarten, 250 Stück', 2, 'Pack', 24.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1207';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1207' AND bp.pos_nr = 12;
END IF; END $$;

-- D08 Zwei Seiten mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1208', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90004';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-1001', 'Kopierpapier A4, 500 Blatt', 3, 'Pack', 4.80, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-1002', 'Toner schwarz, Laserdrucker', 3, 'Stück', 69.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 2;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 3, 'A-1004', 'Ordner breit, blau', 3, 'Stück', 2.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 3;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 4, 'A-2002', 'Monitor 27 Zoll', 3, 'Stück', 219.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 4;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 5, 'A-2003', 'USB-C-Dockingstation', 3, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 5;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 6, 'A-2004', 'Tastatur und Maus, Set', 3, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 6;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 7, 'A-3001', 'Bürostuhl ergonomisch', 3, 'Stück', 289.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 7;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 8, 'A-5001', 'Fachbuch Umsatzsteuerrecht 2026', 3, 'Stück', 59.00, 7 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 8;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 9, 'E-200', 'LED-Panel 60x60', 3, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 9;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 10, 'E-310', 'Verlängerungskabel 5 m', 3, 'Stück', 12.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 10;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 11, 'D-30', 'Roll-up 85x200', 3, 'Stück', 189.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 11;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 12, 'D-10', 'Visitenkarten, 250 Stück', 3, 'Pack', 24.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1208';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1208' AND bp.pos_nr = 12;
END IF; END $$;

-- D09 Querformat ohne Tabelle, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1209') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1209', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90006';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'E-500', 'Industriestaubsauger 30 l', 1, 'Stück', 489.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1209';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1209' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'E-200', 'LED-Panel 60x60', 10, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1209';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 10, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1209' AND bp.pos_nr = 2;
END IF; END $$;

-- D10 Querformat mit Mengenabweichung
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1210') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1210', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90005';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'L-120', 'Pipettenspitzen 1000 µl, 960 Stück', 10, 'Pack', 38.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1210';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 10, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1210' AND bp.pos_nr = 1;
END IF; END $$;

-- D11 Fax-Qualität, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1211') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1211', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90007';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'D-10', 'Visitenkarten, 250 Stück', 15, 'Pack', 24.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1211';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 15, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1211' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'D-30', 'Roll-up 85x200', 1, 'Stück', 189.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1211';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1211' AND bp.pos_nr = 2;
END IF; END $$;

-- D12 Fax-Qualität, fremde IBAN
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1212') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1212', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-1002', 'Toner schwarz, Laserdrucker', 5, 'Stück', 69.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1212';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 5, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1212' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-1001', 'Kopierpapier A4, 500 Blatt', 20, 'Pack', 4.80, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1212';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 20, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1212' AND bp.pos_nr = 2;
END IF; END $$;

-- D13 Foto, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1213') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1213', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90004';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2003', 'USB-C-Dockingstation', 2, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1213';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1213' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-2004', 'Tastatur und Maus, Set', 4, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1213';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1213' AND bp.pos_nr = 2;
END IF; END $$;

-- D14 Foto mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1214') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1214', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90006';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'E-500', 'Industriestaubsauger 30 l', 2, 'Stück', 489.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1214';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1214' AND bp.pos_nr = 1;
END IF; END $$;

-- D15 Foto, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1215') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1215', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2002', 'Monitor 27 Zoll', 2, 'Stück', 219.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1215';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1215' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-1002', 'Toner schwarz, Laserdrucker', 4, 'Stück', 69.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1215';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1215' AND bp.pos_nr = 2;
END IF; END $$;

-- D16 Foto, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1216') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1216', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90005';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'L-900', 'Laborzentrifuge, Tischgerät', 1, 'Stück', 3980.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1216';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1216' AND bp.pos_nr = 1;
END IF; END $$;

-- D17 Foto, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1217') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1217', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90007';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'D-30', 'Roll-up 85x200', 2, 'Stück', 189.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1217';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1217' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'D-10', 'Visitenkarten, 250 Stück', 10, 'Pack', 24.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1217';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 10, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1217' AND bp.pos_nr = 2;
END IF; END $$;

-- D18 Foto mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1218') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1218', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90004';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2003', 'USB-C-Dockingstation', 3, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1218';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1218' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-2004', 'Tastatur und Maus, Set', 2, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1218';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1218' AND bp.pos_nr = 2;
END IF; END $$;

-- D19 Foto mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1219') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1219', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-3001', 'Bürostuhl ergonomisch', 3, 'Stück', 289.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1219';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1219' AND bp.pos_nr = 1;
END IF; END $$;

-- D20 Foto, fremde IBAN
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1220') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1220', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90006';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'E-200', 'LED-Panel 60x60', 20, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1220';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 20, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1220' AND bp.pos_nr = 1;
END IF; END $$;

-- D21 Harter Scan, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1221') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1221', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-1001', 'Kopierpapier A4, 500 Blatt', 50, 'Pack', 4.80, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1221';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 50, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1221' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-1004', 'Ordner breit, blau', 40, 'Stück', 2.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1221';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 40, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1221' AND bp.pos_nr = 2;
END IF; END $$;

-- D22 Harter Scan, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1222') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1222', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90004';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2002', 'Monitor 27 Zoll', 2, 'Stück', 219.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1222';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1222' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-2003', 'USB-C-Dockingstation', 2, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1222';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1222' AND bp.pos_nr = 2;
END IF; END $$;

-- D23 Harter Scan, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1223') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1223', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90007';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'D-10', 'Visitenkarten, 250 Stück', 20, 'Pack', 24.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1223';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 20, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1223' AND bp.pos_nr = 1;
END IF; END $$;

-- D24 Harter Scan mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1224') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1224', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90005';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'L-120', 'Pipettenspitzen 1000 µl, 960 Stück', 10, 'Pack', 38.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1224';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 10, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1224' AND bp.pos_nr = 1;
END IF; END $$;

-- D25 Harter Scan mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1225') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1225', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90006';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'E-500', 'Industriestaubsauger 30 l', 1, 'Stück', 489.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1225';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1225' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'E-310', 'Verlängerungskabel 5 m', 10, 'Stück', 12.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1225';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 10, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1225' AND bp.pos_nr = 2;
END IF; END $$;

-- D26 Harter Scan mit Preisabweichung
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1226') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1226', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-1002', 'Toner schwarz, Laserdrucker', 6, 'Stück', 69.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1226';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 6, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1226' AND bp.pos_nr = 1;
END IF; END $$;

-- D27 Fax-Qualität, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1227') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1227', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90004';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2004', 'Tastatur und Maus, Set', 8, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1227';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 8, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1227' AND bp.pos_nr = 1;
END IF; END $$;

-- D28 Fax-Qualität mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1228') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1228', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90007';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'D-30', 'Roll-up 85x200', 2, 'Stück', 189.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1228';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1228' AND bp.pos_nr = 1;
END IF; END $$;

-- D29 Fax-Qualität, fremde IBAN
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1229') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1229', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90005';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'L-120', 'Pipettenspitzen 1000 µl, 960 Stück', 12, 'Pack', 38.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1229';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 12, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1229' AND bp.pos_nr = 1;
END IF; END $$;

-- D30 Stempel über dem Bruttobetrag, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1230') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1230', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90006';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'E-200', 'LED-Panel 60x60', 12, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1230';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 12, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1230' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'E-310', 'Verlängerungskabel 5 m', 6, 'Stück', 12.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1230';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 6, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1230' AND bp.pos_nr = 2;
END IF; END $$;

-- D31 Stempel über dem Bruttobetrag mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1231') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1231', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2002', 'Monitor 27 Zoll', 4, 'Stück', 219.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1231';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1231' AND bp.pos_nr = 1;
END IF; END $$;

-- D32 Stempel über dem Bruttobetrag mit Preisabweichung
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1232') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1232', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90004';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2003', 'USB-C-Dockingstation', 5, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1232';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 5, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1232' AND bp.pos_nr = 1;
END IF; END $$;

-- D33 Handschriftlicher Vermerk, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1233') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1233', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90005';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'L-120', 'Pipettenspitzen 1000 µl, 960 Stück', 6, 'Pack', 38.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1233';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 6, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1233' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'L-900', 'Laborzentrifuge, Tischgerät', 1, 'Stück', 3980.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1233';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1233' AND bp.pos_nr = 2;
END IF; END $$;

-- D34 Handschriftlicher Vermerk mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1234') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1234', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90006';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'E-500', 'Industriestaubsauger 30 l', 1, 'Stück', 489.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1234';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1234' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'E-200', 'LED-Panel 60x60', 8, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1234';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 8, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1234' AND bp.pos_nr = 2;
END IF; END $$;

-- D35 Zwei Seiten, fehlerfrei
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1235', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90007';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-1001', 'Kopierpapier A4, 500 Blatt', 1, 'Pack', 4.80, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-1002', 'Toner schwarz, Laserdrucker', 1, 'Stück', 69.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 2;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 3, 'A-1004', 'Ordner breit, blau', 1, 'Stück', 2.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 3;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 4, 'A-2002', 'Monitor 27 Zoll', 1, 'Stück', 219.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 4;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 5, 'A-2003', 'USB-C-Dockingstation', 1, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 5;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 6, 'A-2004', 'Tastatur und Maus, Set', 1, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 6;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 7, 'A-3001', 'Bürostuhl ergonomisch', 1, 'Stück', 289.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 7;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 8, 'A-5001', 'Fachbuch Umsatzsteuerrecht 2026', 1, 'Stück', 59.00, 7 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 8;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 9, 'E-200', 'LED-Panel 60x60', 1, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 9;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 10, 'E-310', 'Verlängerungskabel 5 m', 1, 'Stück', 12.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 10;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 11, 'D-30', 'Roll-up 85x200', 1, 'Stück', 189.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 11;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 12, 'D-10', 'Visitenkarten, 250 Stück', 1, 'Pack', 24.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1235';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 1, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1235' AND bp.pos_nr = 12;
END IF; END $$;

-- D36 Zwei Seiten mit Mengenabweichung
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1236', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90001';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-1001', 'Kopierpapier A4, 500 Blatt', 4, 'Pack', 4.80, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-1002', 'Toner schwarz, Laserdrucker', 4, 'Stück', 69.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 2;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 3, 'A-1004', 'Ordner breit, blau', 4, 'Stück', 2.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 3;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 4, 'A-2002', 'Monitor 27 Zoll', 4, 'Stück', 219.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 4;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 5, 'A-2003', 'USB-C-Dockingstation', 3, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 3, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 5;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 6, 'A-2004', 'Tastatur und Maus, Set', 4, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 6;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 7, 'A-3001', 'Bürostuhl ergonomisch', 4, 'Stück', 289.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 7;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 8, 'A-5001', 'Fachbuch Umsatzsteuerrecht 2026', 4, 'Stück', 59.00, 7 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 8;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 9, 'E-200', 'LED-Panel 60x60', 4, 'Stück', 34.50, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 9;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 10, 'E-310', 'Verlängerungskabel 5 m', 4, 'Stück', 12.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 10;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 11, 'D-30', 'Roll-up 85x200', 4, 'Stück', 189.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 11;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 12, 'D-10', 'Visitenkarten, 250 Stück', 4, 'Pack', 24.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1236';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 4, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1236' AND bp.pos_nr = 12;
END IF; END $$;

-- D37 Querformat mit Rechenfehler
DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1237') THEN
INSERT INTO erp.bestellungen (bestell_nr, lieferant_id, bestelldatum, status) SELECT 'B-SZ-1237', id, DATE '2026-10-26', 'offen' FROM erp.lieferanten WHERE lieferanten_nr = 'K-90004';
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 1, 'A-2004', 'Tastatur und Maus, Set', 6, 'Stück', 49.90, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1237';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 6, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1237' AND bp.pos_nr = 1;
INSERT INTO erp.bestellpositionen (bestellung_id, pos_nr, artikel_nr, bezeichnung, menge, einheit, einzelpreis, steuersatz) SELECT id, 2, 'A-2003', 'USB-C-Dockingstation', 2, 'Stück', 149.00, 19 FROM erp.bestellungen WHERE bestell_nr = 'B-SZ-1237';
INSERT INTO erp.wareneingaenge (bestellposition_id, menge, eingangsdatum) SELECT bp.id, 2, DATE '2026-11-03' FROM erp.bestellpositionen bp JOIN erp.bestellungen be ON be.id = bp.bestellung_id WHERE be.bestell_nr = 'B-SZ-1237' AND bp.pos_nr = 2;
END IF; END $$;

COMMIT;
