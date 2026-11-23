-- =====================================================================
-- db/05-benutzer-wissensbasen.sql
-- Eingeschränkte Datenbankbenutzer und Wissensbasen der Agenten.
-- Läuft nach 01 bis 04 und kann mehrfach ausgeführt werden.
--
-- Die Passwörter stehen nur in .env und werden beim Aufruf als
-- psql-Variablen übergeben (siehe README):
--   pw_pruefprozess, pw_steuersatz, pw_klaerung, pw_wissen, pw_postgrest
--
-- Benutzer und Rechte (Prinzip der geringsten Rechte):
--   pruefprozess      n8n-Workflows Prüfung, Entscheidung, Klärfall-Mail.
--                     Schreibt im Schema app, hat keinen direkten Zugriff
--                     auf das ERP (nur über die REST-Schnittstelle).
--   erp_api           Rolle der REST-Schnittstelle (PostgREST) auf das
--                     Schema erp: lesen und Rechnungen buchen.
--   postgrest         Anmeldebenutzer von PostgREST, wechselt in erp_api.
--   steuersatz_agent  liest nur die Wissensbasis kb_steuerrecht.
--   klaerungsagent    liest kb_klaerung und die Daten seiner festen
--                     Abfragen, ohne Namen entscheidender Personen (G17).
--   wissen_pflege     Workflow zum Einlesen der Wissensbasen.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Erweiterungen und Wissensbasen
-- ---------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";   -- erwarten ältere Versionen des n8n-Knotens

CREATE SCHEMA IF NOT EXISTS wissen;

-- Aufbau wie vom n8n-Knoten "Postgres PGVector Store" erwartet.
-- nomic-embed-text erzeugt Vektoren mit 768 Dimensionen.
CREATE TABLE IF NOT EXISTS wissen.kb_steuerrecht (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  text       TEXT,          -- Abschnitt aus dem Quelldokument
  metadata   JSONB,         -- Quelle und Fundstelle, z. B. § 12 Abs. 2 Nr. 1 UStG
  embedding  vector(768)
);

CREATE TABLE IF NOT EXISTS wissen.kb_klaerung (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  text       TEXT,
  metadata   JSONB,
  embedding  vector(768)
);

-- ---------------------------------------------------------------------
-- 2. Rollen anlegen (ohne Anmeldung, Passwort folgt unten)
-- ---------------------------------------------------------------------
DO $$
DECLARE
  r TEXT;
BEGIN
  FOREACH r IN ARRAY ARRAY['pruefprozess', 'erp_api', 'postgrest', 'steuersatz_agent',
                           'klaerungsagent', 'wissen_pflege'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('CREATE ROLE %I NOLOGIN', r);
    END IF;
  END LOOP;
END;
$$;

ALTER ROLE pruefprozess     LOGIN PASSWORD :'pw_pruefprozess';
ALTER ROLE steuersatz_agent LOGIN PASSWORD :'pw_steuersatz';
ALTER ROLE klaerungsagent   LOGIN PASSWORD :'pw_klaerung';
ALTER ROLE wissen_pflege    LOGIN PASSWORD :'pw_wissen';
ALTER ROLE postgrest        LOGIN NOINHERIT PASSWORD :'pw_postgrest';
ALTER ROLE erp_api          NOLOGIN;
GRANT erp_api TO postgrest;

-- Der n8n-Knoten für Vektorspeicher sucht die Tabelle über den Suchpfad.
-- public steht dahinter, weil dort die Operatoren von pgvector liegen
-- (z. B. <=> für die Ähnlichkeitssuche); Tabellen liegen in public keine.
ALTER ROLE steuersatz_agent SET search_path = wissen, public;
ALTER ROLE klaerungsagent   SET search_path = wissen, public;
ALTER ROLE wissen_pflege    SET search_path = wissen, public;

-- ---------------------------------------------------------------------
-- 3. Alle bisherigen Rechte entziehen, damit die Datei mehrfach
--    ausgeführt werden kann und immer denselben Stand erzeugt
-- ---------------------------------------------------------------------
DO $$
DECLARE
  r TEXT;
  s TEXT;
BEGIN
  FOREACH r IN ARRAY ARRAY['pruefprozess', 'erp_api', 'postgrest', 'steuersatz_agent',
                           'klaerungsagent', 'wissen_pflege'] LOOP
    FOREACH s IN ARRAY ARRAY['app', 'erp', 'wissen'] LOOP
      EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA %I FROM %I', s, r);
      EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA %I FROM %I', s, r);
      EXECUTE format('REVOKE ALL ON SCHEMA %I FROM %I', s, r);
    END LOOP;
  END LOOP;
END;
$$;

-- Niemand außer dem Eigentümer legt Tabellen in app und erp an
REVOKE CREATE ON SCHEMA app, erp FROM PUBLIC;

-- ---------------------------------------------------------------------
-- 4. pruefprozess: Prüfsystem, kein direkter ERP-Zugriff
-- ---------------------------------------------------------------------
GRANT USAGE ON SCHEMA app TO pruefprozess;

GRANT SELECT, INSERT, UPDATE ON app.rechnungen TO pruefprozess;
GRANT SELECT, INSERT         ON app.pruefergebnisse,
                                app.audit_log,
                                app.positionszuordnungen,
                                app.entscheidungen TO pruefprozess;
GRANT SELECT, INSERT         ON app.extraktionsfelder TO pruefprozess;
-- begruendung: H1 vermerkt dort, ob und womit ein Feld bestätigt ist (N6);
-- wert und konfidenz schützt zusätzlich der Trigger extraktion_wert_schuetzen
GRANT UPDATE (begruendung, korrigierter_wert, korrigiert_von, korrigiert_am)
                             ON app.extraktionsfelder TO pruefprozess;
GRANT SELECT, INSERT         ON app.lieferantennachrichten TO pruefprozess;
GRANT UPDATE (endfassung, freigegeben_von, freigegeben_am, versendet_am, status)
                             ON app.lieferantennachrichten TO pruefprozess;
GRANT SELECT, INSERT         ON app.klaerfall_links TO pruefprozess;
GRANT UPDATE (verwendet_am)  ON app.klaerfall_links TO pruefprozess;
GRANT SELECT                 ON app.pruefparameter,
                                app.aktuelle_pruefparameter,
                                app.zustaendigkeiten TO pruefprozess;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA app TO pruefprozess;

-- ---------------------------------------------------------------------
-- 5. erp_api: REST-Schnittstelle auf das ERP (wie eine ERP-API)
-- ---------------------------------------------------------------------
GRANT USAGE ON SCHEMA erp TO erp_api;
GRANT SELECT ON ALL TABLES IN SCHEMA erp TO erp_api;        -- inkl. Sicht abgerechnete_mengen
GRANT INSERT ON erp.eingangsrechnungen,
                erp.eingangsrechnungspositionen TO erp_api;  -- Rechnung buchen
GRANT USAGE ON SEQUENCE erp.eingangsrechnungen_id_seq,
                        erp.eingangsrechnungspositionen_id_seq TO erp_api;

-- ---------------------------------------------------------------------
-- 6. Steuersatz-Agent: nur die eigene Wissensbasis
--    CREATE auf dem Schema ist nötig, weil der n8n-Knoten bei jedem
--    Aufruf "CREATE TABLE IF NOT EXISTS" ausführt. Lesen kann der
--    Agent trotzdem nur kb_steuerrecht.
-- ---------------------------------------------------------------------
GRANT USAGE, CREATE ON SCHEMA wissen TO steuersatz_agent;
GRANT SELECT ON wissen.kb_steuerrecht TO steuersatz_agent;

-- ---------------------------------------------------------------------
-- 7. Klärungsagent: nur lesen, ohne Personen in Entscheidungen (G17),
--    ohne Formular-Links und ohne Bankverbindungen
-- ---------------------------------------------------------------------
GRANT USAGE, CREATE ON SCHEMA wissen TO klaerungsagent;
GRANT SELECT ON wissen.kb_klaerung TO klaerungsagent;

GRANT USAGE ON SCHEMA app, erp TO klaerungsagent;
GRANT SELECT ON app.rechnungen,
                app.pruefergebnisse,
                app.extraktionsfelder,
                app.positionszuordnungen,
                app.aktuelle_pruefparameter TO klaerungsagent;
GRANT SELECT (id, rechnung_id, art, begruendung, entschieden_am, stufe)
             ON app.entscheidungen TO klaerungsagent;
GRANT SELECT ON erp.lieferanten,
                erp.bestellungen,
                erp.bestellpositionen,
                erp.wareneingaenge,
                erp.eingangsrechnungen,
                erp.eingangsrechnungspositionen,
                erp.abgerechnete_mengen TO klaerungsagent;

-- ---------------------------------------------------------------------
-- 8. wissen_pflege: Wissensbasen füllen, abgeschlossene Klärfälle
--    ohne Namen der entscheidenden Person lesen (G17)
-- ---------------------------------------------------------------------
GRANT USAGE, CREATE ON SCHEMA wissen TO wissen_pflege;
GRANT SELECT, INSERT, DELETE ON wissen.kb_steuerrecht, wissen.kb_klaerung TO wissen_pflege;

GRANT USAGE ON SCHEMA app TO wissen_pflege;
GRANT SELECT ON app.rechnungen, app.pruefergebnisse TO wissen_pflege;
GRANT SELECT (id, rechnung_id, art, begruendung, entschieden_am, stufe)
             ON app.entscheidungen TO wissen_pflege;
