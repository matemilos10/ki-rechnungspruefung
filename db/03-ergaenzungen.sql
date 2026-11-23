-- =====================================================================
-- db/03-ergaenzungen.sql
-- Ergänzungen aus der Konzeption (Kapitel 4.4). Läuft nach 01-erp.sql und
-- 02-app.sql und kann mehrfach ausgeführt werden.
-- =====================================================================

-- ---------------------------------------------------------------------
-- ERP-Nachbildung
-- ---------------------------------------------------------------------

-- Adresse für Ablehnungen: Die Antwort geht immer an die hinterlegte
-- Adresse, nie an den Absender der Rechnung.
ALTER TABLE erp.lieferanten ADD COLUMN IF NOT EXISTS email_rechnungen TEXT;

-- Die interne Ansprechperson liegt nicht im ERP-Lieferantenstamm, sondern als
-- Zuständigkeitsregel im Prüfsystem (app.zustaendigkeiten). Eine früher
-- angelegte Spalte wird entfernt.
ALTER TABLE erp.lieferanten DROP COLUMN IF EXISTS ansprechpartner_email;

-- Rechnungspositionen gebuchter Rechnungen (entspricht RSEG).
-- Grundlage für die bereits abgerechnete Menge je Bestellposition (B3).
CREATE TABLE IF NOT EXISTS erp.eingangsrechnungspositionen (
  id                   SERIAL PRIMARY KEY,
  eingangsrechnung_id  INTEGER NOT NULL REFERENCES erp.eingangsrechnungen(id),
  pos_nr               INTEGER NOT NULL,
  bestellposition_id   INTEGER REFERENCES erp.bestellpositionen(id),
  menge                NUMERIC(12,3) NOT NULL,
  einzelpreis          NUMERIC(12,2) NOT NULL,
  steuersatz           NUMERIC(5,2) NOT NULL,
  UNIQUE (eingangsrechnung_id, pos_nr)
);

-- Bereits abgerechnete Menge je Bestellposition (B3)
CREATE OR REPLACE VIEW erp.abgerechnete_mengen AS
SELECT bp.id AS bestellposition_id,
       coalesce(sum(rp.menge), 0) AS abgerechnet,
       (SELECT coalesce(sum(we.menge), 0) FROM erp.wareneingaenge we
         WHERE we.bestellposition_id = bp.id) AS geliefert
FROM erp.bestellpositionen bp
LEFT JOIN erp.eingangsrechnungspositionen rp ON rp.bestellposition_id = bp.id
GROUP BY bp.id;

-- ---------------------------------------------------------------------
-- Prüfsystem: Erweiterung der Rechnungstabelle
-- ---------------------------------------------------------------------

-- 1. Dokumentklassifizierung. "format" beschreibt die Datei, "dokumentart"
--    den Inhalt. Eine Mahnung als PDF hat also format 'pdf' und
--    dokumentart 'mahnung'.
ALTER TABLE app.rechnungen
  ADD COLUMN IF NOT EXISTS dokumentart TEXT
    CHECK (dokumentart IN ('rechnung', 'rechnungskorrektur', 'mahnung', 'sonstiges')),
  ADD COLUMN IF NOT EXISTS validierungsbericht_pfad TEXT,   -- G4, Bericht liegt im Archiv
  ADD COLUMN IF NOT EXISTS aufbewahren_bis DATE,           -- G10
  -- Ergebnis der Lieferanten- und Bestellerkennung. Logische Verknüpfung zur
  -- ERP-Nachbildung (kein FK), benötigt u. a. für Dublettenprüfung und Ablehnung.
  ADD COLUMN IF NOT EXISTS lieferanten_nr TEXT,
  ADD COLUMN IF NOT EXISTS bestell_nr TEXT,
  -- Für die Dublettenprüfung auch gegen noch nicht gebuchte Rechnungen (B6)
  ADD COLUMN IF NOT EXISTS rechnungsnummer TEXT;
CREATE INDEX IF NOT EXISTS idx_rechnungen_lief_nr ON app.rechnungen (lieferanten_nr, rechnungsnummer);

-- "entscheidung" heißt künftig "verarbeitung", damit es nicht mit der Tabelle
-- app.entscheidungen verwechselt wird. 'gesperrt' entfällt, weil das ein
-- Bearbeitungsstand ist (status = 'in_klaerung').
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.columns
              WHERE table_schema = 'app' AND table_name = 'rechnungen'
                AND column_name = 'entscheidung') THEN
    ALTER TABLE app.rechnungen DROP CONSTRAINT IF EXISTS rechnungen_entscheidung_check;
    ALTER TABLE app.rechnungen RENAME COLUMN entscheidung TO verarbeitung;
  END IF;
END $$;
ALTER TABLE app.rechnungen DROP CONSTRAINT IF EXISTS rechnungen_verarbeitung_check;
ALTER TABLE app.rechnungen ADD CONSTRAINT rechnungen_verarbeitung_check
  CHECK (verarbeitung IN ('automatisch', 'manuell'));

-- Erlaubte Bearbeitungsstände
ALTER TABLE app.rechnungen DROP CONSTRAINT IF EXISTS rechnungen_status_check;
ALTER TABLE app.rechnungen ADD CONSTRAINT rechnungen_status_check
  CHECK (status IN ('eingegangen', 'in_pruefung', 'in_klaerung', 'gebucht', 'abgelehnt'));

-- ---------------------------------------------------------------------
-- 2. Ausgelesene Angaben mit Konfidenz, Begründung und Korrektur
--    (G8, N1, N5, N6). Eine Zeile je Angabe; pos_nr 0 = Kopfdaten.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app.extraktionsfelder (
  id                 BIGSERIAL PRIMARY KEY,
  rechnung_id        UUID NOT NULL REFERENCES app.rechnungen(id),
  pos_nr             INTEGER NOT NULL DEFAULT 0,
  feld               TEXT NOT NULL,
  wert               TEXT,
  quelle             TEXT NOT NULL CHECK (quelle IN ('e-rechnung', 'sprachmodell')),
  konfidenz          NUMERIC(4,3) CHECK (konfidenz BETWEEN 0 AND 1),
  begruendung        TEXT,
  fundstelle         TEXT,
  korrigierter_wert  TEXT,
  korrigiert_von     TEXT,
  korrigiert_am      TIMESTAMPTZ,
  UNIQUE (rechnung_id, pos_nr, feld),
  CHECK (korrigierter_wert IS NULL OR (korrigiert_von IS NOT NULL AND korrigiert_am IS NOT NULL))
);

-- G8: Der ausgelesene Wert darf nach dem Anlegen nicht mehr verändert werden.
CREATE OR REPLACE FUNCTION app.wert_unveraenderbar()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.wert IS DISTINCT FROM OLD.wert OR NEW.konfidenz IS DISTINCT FROM OLD.konfidenz THEN
    RAISE EXCEPTION 'Ausgelesene Werte sind unveränderbar; Korrektur über korrigierter_wert';
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS extraktion_wert_schuetzen ON app.extraktionsfelder;
CREATE TRIGGER extraktion_wert_schuetzen
  BEFORE UPDATE ON app.extraktionsfelder
  FOR EACH ROW EXECUTE FUNCTION app.wert_unveraenderbar();

-- Zuordnung Rechnungsposition -> Bestellposition (zweistufig: Regel, dann
-- Sprachmodell). Logische Verknüpfung zu erp.bestellpositionen, kein FK.
-- Neue Zuordnungen werden ergänzt, nicht überschrieben; es gilt die jüngste.
-- (rechnung_id, pos_nr) verweist auf die Position in app.extraktionsfelder.
CREATE TABLE IF NOT EXISTS app.positionszuordnungen (
  id                  BIGSERIAL PRIMARY KEY,
  rechnung_id         UUID NOT NULL REFERENCES app.rechnungen(id),
  pos_nr              INTEGER NOT NULL,
  bestellposition_id  INTEGER,
  methode             TEXT NOT NULL CHECK (methode IN ('regel', 'sprachmodell', 'manuell')),
  konfidenz           NUMERIC(4,3) CHECK (konfidenz BETWEEN 0 AND 1),
  begruendung         TEXT,
  zugeordnet_von      TEXT NOT NULL DEFAULT 'system',
  zugeordnet_am       TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 3. Entscheidungen der Mitarbeitenden (G15). Mehrere Einträge je Rechnung
--    möglich; stufe 2 = zweite Person beim Vier-Augen-Prinzip.
--    Die Personenangabe dient nur der Nachvollziehbarkeit, nicht der
--    Leistungsbewertung (G17).
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app.entscheidungen (
  id               BIGSERIAL PRIMARY KEY,
  rechnung_id      UUID NOT NULL REFERENCES app.rechnungen(id),
  art              TEXT NOT NULL CHECK (art IN ('freigabe', 'korrektur', 'ablehnung')),
  begruendung      TEXT,
  entschieden_von  TEXT NOT NULL,
  entschieden_am   TIMESTAMPTZ NOT NULL DEFAULT now(),
  stufe            SMALLINT NOT NULL DEFAULT 1 CHECK (stufe IN (1, 2)),
  CHECK (art = 'freigabe' OR begruendung IS NOT NULL)
);

-- Vier-Augen-Prinzip: Die zweite Stufe muss von einer anderen Person kommen.
CREATE OR REPLACE FUNCTION app.vier_augen_pruefen()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.stufe = 2 AND EXISTS (
       SELECT 1 FROM app.entscheidungen e
        WHERE e.rechnung_id = NEW.rechnung_id AND e.stufe = 1
          AND e.entschieden_von = NEW.entschieden_von) THEN
    RAISE EXCEPTION 'Vier-Augen-Prinzip: zweite Entscheidung durch dieselbe Person';
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS entscheidung_vier_augen ON app.entscheidungen;
CREATE TRIGGER entscheidung_vier_augen
  BEFORE INSERT ON app.entscheidungen
  FOR EACH ROW EXECUTE FUNCTION app.vier_augen_pruefen();

-- ---------------------------------------------------------------------
-- 4. Lieferantenkommunikation: Entwurf durch das Sprachmodell, Freigabe
--    durch Mitarbeitende, danach Versand (G15).
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app.lieferantennachrichten (
  id               BIGSERIAL PRIMARY KEY,
  entscheidung_id  BIGINT NOT NULL REFERENCES app.entscheidungen(id),
  empfaenger       TEXT NOT NULL,          -- aus erp.lieferanten.email_rechnungen
  betreff          TEXT,
  entwurf          TEXT NOT NULL,          -- unveränderter Entwurf des Modells
  modellversion    TEXT,                   -- G7
  erstellt_am      TIMESTAMPTZ NOT NULL DEFAULT now(),
  endfassung       TEXT,                   -- ggf. von Mitarbeitenden angepasst
  freigegeben_von  TEXT,
  freigegeben_am   TIMESTAMPTZ,
  versendet_am     TIMESTAMPTZ,
  status           TEXT NOT NULL DEFAULT 'entwurf'
                   CHECK (status IN ('entwurf', 'freigegeben', 'versendet', 'verworfen')),
  -- kein Versand ohne Freigabe
  CHECK (versendet_am IS NULL OR (freigegeben_von IS NOT NULL AND endfassung IS NOT NULL))
);

-- ---------------------------------------------------------------------
-- Einstellbare Prüfparameter (B1, B4, B9, N6). Änderungen werden als neue
-- Zeile ergänzt, sodass jedes Prüfergebnis einer Parameterversion
-- zugeordnet werden kann (pruefergebnisse.regelversion).
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app.pruefparameter (
  id             SERIAL PRIMARY KEY,
  name           TEXT NOT NULL,
  wert           NUMERIC(12,4) NOT NULL,
  einheit        TEXT,
  gueltig_ab     TIMESTAMPTZ NOT NULL DEFAULT now(),
  geaendert_von  TEXT NOT NULL DEFAULT 'system',
  UNIQUE (name, gueltig_ab)
);

-- Aktuell gültige Werte
CREATE OR REPLACE VIEW app.aktuelle_pruefparameter AS
SELECT DISTINCT ON (name) name, wert, einheit, gueltig_ab
FROM app.pruefparameter
ORDER BY name, gueltig_ab DESC;

-- Startwerte (Beispielwerte, vor dem Test festlegen)
INSERT INTO app.pruefparameter (name, wert, einheit)
SELECT v.name, v.wert, v.einheit FROM (VALUES
  ('rundungstoleranz',          0.02, 'EUR'),     -- B1
  ('preistoleranz_prozent',     5.00, '%'),       -- B4
  ('preistoleranz_betrag',     10.00, 'EUR'),     -- B4
  ('mengentoleranz_prozent',    0.00, '%'),       -- B4
  ('betragsabweichung_faktor',  3.00, 'x'),       -- B9
  ('konfidenzschwelle',         0.90, NULL),      -- N6
  ('kleinbetragsgrenze',      250.00, 'EUR')      -- G2, brutto
) AS v(name, wert, einheit)
WHERE NOT EXISTS (SELECT 1 FROM app.pruefparameter p WHERE p.name = v.name);

-- ---------------------------------------------------------------------
-- Persönliche Links für Klärfälle (G8, G15): Jede Klärfall-Mail enthält
-- einen Link mit zufälliger Kennung. Über die Kennung ordnet das System
-- eine Entscheidung eindeutig Person und Rechnung zu, ohne Anmeldung.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app.klaerfall_links (
  token         TEXT PRIMARY KEY DEFAULT replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
  rechnung_id   UUID NOT NULL REFERENCES app.rechnungen(id),
  empfaenger    TEXT NOT NULL,               -- E-Mail-Adresse der zuständigen Person
  zweck         TEXT NOT NULL DEFAULT 'entscheidung'
                CHECK (zweck IN ('entscheidung', 'bestaetigung_ohne_bestellung')),
  erstellt_am   TIMESTAMPTZ NOT NULL DEFAULT now(),
  gueltig_bis   TIMESTAMPTZ NOT NULL DEFAULT now() + interval '14 days',
  verwendet_am  TIMESTAMPTZ
);

-- Die Ablehnung samt Freigabe des Schreibens läuft im selben mehrseitigen
-- Formular, daher gibt es keinen eigenen Zweck für die Freigabe des Schreibens.
ALTER TABLE app.klaerfall_links DROP CONSTRAINT IF EXISTS klaerfall_links_zweck_check;
ALTER TABLE app.klaerfall_links ADD CONSTRAINT klaerfall_links_zweck_check
  CHECK (zweck IN ('entscheidung', 'bestaetigung_ohne_bestellung'));

-- Entscheidungen verweisen auf den verwendeten Link
ALTER TABLE app.entscheidungen
  ADD COLUMN IF NOT EXISTS token TEXT REFERENCES app.klaerfall_links(token);

-- ---------------------------------------------------------------------
-- Zuständigkeitsregeln (B5): Welche interne Stelle bestätigt Rechnungen
-- eines Lieferanten ohne Bestellbezug? Logische Verknüpfung zur
-- ERP-Nachbildung über die Lieferantennummer. Fehlt ein Eintrag, geht der
-- Fall an die Kreditorenbuchhaltung.
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS app.zustaendigkeiten (
  lieferanten_nr         TEXT PRIMARY KEY,
  ansprechpartner_email  TEXT NOT NULL,
  bereich                TEXT,                 -- z. B. Facility Management
  geaendert_am           TIMESTAMPTZ NOT NULL DEFAULT now(),
  geaendert_von          TEXT NOT NULL DEFAULT 'system'
);

-- ---------------------------------------------------------------------
-- Währung (ISO 4217), damit Beträge in unterschiedlichen Währungen nicht
-- fälschlich als übereinstimmend gelten. Entspricht in SAP der Währung im
-- Bestellkopf (EKKO) bzw. Rechnungskopf (RBKP).
-- ---------------------------------------------------------------------
ALTER TABLE erp.bestellungen       ADD COLUMN IF NOT EXISTS waehrung CHAR(3) NOT NULL DEFAULT 'EUR';
ALTER TABLE erp.eingangsrechnungen ADD COLUMN IF NOT EXISTS waehrung CHAR(3) NOT NULL DEFAULT 'EUR';
ALTER TABLE app.rechnungen         ADD COLUMN IF NOT EXISTS waehrung CHAR(3);
