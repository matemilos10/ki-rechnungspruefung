-- Mock-ERP: simuliert die Stamm- und Bewegungsdaten eines ERP-Systems.
-- Der Prüfprozess greift später nur über die REST-Schnittstelle darauf zu.

CREATE SCHEMA IF NOT EXISTS erp;

-- Lieferantenstamm
CREATE TABLE IF NOT EXISTS erp.lieferanten (
  id                 SERIAL PRIMARY KEY,
  lieferanten_nr     TEXT NOT NULL UNIQUE,
  name               TEXT NOT NULL,
  strasse            TEXT,
  plz                TEXT,
  ort                TEXT,
  land               TEXT NOT NULL DEFAULT 'DE',
  ust_idnr           TEXT,
  steuernummer       TEXT,
  zahlungsziel_tage  INTEGER NOT NULL DEFAULT 30,
  skonto_prozent     NUMERIC(5,2),
  skonto_tage        INTEGER,
  gesperrt           BOOLEAN NOT NULL DEFAULT FALSE,
  angelegt_am        TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Bankverbindungen mit Gültigkeitszeitraum (macht IBAN-Änderungen nachvollziehbar)
CREATE TABLE IF NOT EXISTS erp.bankverbindungen (
  id            SERIAL PRIMARY KEY,
  lieferant_id  INTEGER NOT NULL REFERENCES erp.lieferanten(id),
  iban          TEXT NOT NULL,
  bic           TEXT,
  gueltig_ab    DATE NOT NULL DEFAULT CURRENT_DATE,
  gueltig_bis   DATE
);

-- Bestellungen (Kopf)
CREATE TABLE IF NOT EXISTS erp.bestellungen (
  id            SERIAL PRIMARY KEY,
  bestell_nr    TEXT NOT NULL UNIQUE,
  lieferant_id  INTEGER NOT NULL REFERENCES erp.lieferanten(id),
  bestelldatum  DATE NOT NULL,
  status        TEXT NOT NULL DEFAULT 'offen'
);

-- Bestellpositionen
CREATE TABLE IF NOT EXISTS erp.bestellpositionen (
  id             SERIAL PRIMARY KEY,
  bestellung_id  INTEGER NOT NULL REFERENCES erp.bestellungen(id),
  pos_nr         INTEGER NOT NULL,
  artikel_nr     TEXT,
  bezeichnung    TEXT NOT NULL,
  menge          NUMERIC(12,3) NOT NULL,
  einheit        TEXT NOT NULL DEFAULT 'Stück',
  einzelpreis    NUMERIC(12,2) NOT NULL,
  steuersatz     NUMERIC(5,2) NOT NULL DEFAULT 19.00,
  UNIQUE (bestellung_id, pos_nr)
);

-- Wareneingänge je Bestellposition (Grundlage für den 3-Way-Match)
CREATE TABLE IF NOT EXISTS erp.wareneingaenge (
  id                  SERIAL PRIMARY KEY,
  bestellposition_id  INTEGER NOT NULL REFERENCES erp.bestellpositionen(id),
  menge               NUMERIC(12,3) NOT NULL,
  eingangsdatum       DATE NOT NULL
);

-- Gebuchte Eingangsrechnungen = offene und bezahlte Posten
CREATE TABLE IF NOT EXISTS erp.eingangsrechnungen (
  id               SERIAL PRIMARY KEY,
  erp_beleg_nr     TEXT NOT NULL UNIQUE,
  lieferant_id     INTEGER NOT NULL REFERENCES erp.lieferanten(id),
  bestellung_id    INTEGER REFERENCES erp.bestellungen(id),
  rechnungsnummer  TEXT NOT NULL,
  rechnungsdatum   DATE NOT NULL,
  netto            NUMERIC(12,2) NOT NULL,
  steuer           NUMERIC(12,2) NOT NULL,
  brutto           NUMERIC(12,2) NOT NULL,
  faellig_am       DATE,
  zahlstatus       TEXT NOT NULL DEFAULT 'offen'
                   CHECK (zahlstatus IN ('offen', 'gesperrt', 'bezahlt')),
  bezahlt_am       DATE,
  archiv_id        TEXT,
  angelegt_am      TIMESTAMPTZ NOT NULL DEFAULT now(),
  -- wie im echten ERP: dieselbe Rechnungsnummer je Lieferant nur einmal
  UNIQUE (lieferant_id, rechnungsnummer)
);