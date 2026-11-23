-- Prüfsystem: Rechnungen, Prüfergebnisse und manipulationssicheres Audit-Log.

CREATE SCHEMA IF NOT EXISTS app;

-- Jede eingegangene Rechnung mit ihrem Verarbeitungsstand
CREATE TABLE IF NOT EXISTS app.rechnungen (
  id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  eingang_am         TIMESTAMPTZ NOT NULL DEFAULT now(),
  eingangskanal      TEXT NOT NULL,
  dateiname          TEXT NOT NULL,
  dokument_hash      TEXT NOT NULL,
  archiv_pfad        TEXT,
  format             TEXT CHECK (format IN ('xrechnung', 'zugferd', 'pdf', 'scan')),
  status             TEXT NOT NULL DEFAULT 'eingegangen',
  extrahierte_daten  JSONB,
  entscheidung       TEXT CHECK (entscheidung IN ('automatisch', 'manuell', 'gesperrt')),
  erp_beleg_nr       TEXT,
  aktualisiert_am    TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_rechnungen_hash ON app.rechnungen (dokument_hash);

-- Ein Eintrag je durchgeführter Prüfung
CREATE TABLE IF NOT EXISTS app.pruefergebnisse (
  id            BIGSERIAL PRIMARY KEY,
  rechnung_id   UUID NOT NULL REFERENCES app.rechnungen(id),
  pruefung      TEXT NOT NULL,
  status        TEXT NOT NULL CHECK (status IN ('OK', 'WARNUNG', 'FEHLER')),
  details       JSONB,
  regelversion  TEXT,
  geprueft_am   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Audit-Log: wird nur ergänzt, nie geändert oder gelöscht
CREATE TABLE IF NOT EXISTS app.audit_log (
  id               BIGSERIAL PRIMARY KEY,
  zeitpunkt        TIMESTAMPTZ NOT NULL DEFAULT now(),
  rechnung_id      UUID,
  schritt          TEXT NOT NULL,
  akteur           TEXT NOT NULL,
  ergebnis         TEXT NOT NULL,
  details          JSONB,
  version          TEXT,
  dokument_hash    TEXT,
  vorheriger_hash  TEXT,
  eintrag_hash     TEXT
);

-- Berechnet den Hash eines Eintrags aus seinem Inhalt und dem Vorgänger-Hash
CREATE OR REPLACE FUNCTION app.berechne_audit_hash(e app.audit_log)
RETURNS TEXT LANGUAGE sql STABLE AS $$
  SELECT encode(sha256(convert_to(concat_ws('|',
    coalesce(e.vorheriger_hash, ''),
    to_char(e.zeitpunkt AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US'),
    coalesce(e.rechnung_id::text, ''),
    e.schritt,
    e.akteur,
    e.ergebnis,
    coalesce(e.details::text, ''),
    coalesce(e.version, ''),
    coalesce(e.dokument_hash, '')
  ), 'UTF8')), 'hex');
$$;

-- Vor jedem neuen Eintrag: Zeitstempel setzen und an die Hash-Kette anhängen
CREATE OR REPLACE FUNCTION app.audit_vor_einfuegen()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  letzter_hash TEXT;
BEGIN
  PERFORM pg_advisory_xact_lock(424242);  -- immer nur ein Eintrag gleichzeitig
  SELECT a.eintrag_hash INTO letzter_hash
    FROM app.audit_log a ORDER BY a.id DESC LIMIT 1;
  NEW.zeitpunkt       := clock_timestamp();
  NEW.vorheriger_hash := coalesce(letzter_hash, 'START');
  NEW.eintrag_hash    := app.berechne_audit_hash(NEW);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS audit_hash_kette ON app.audit_log;
CREATE TRIGGER audit_hash_kette
  BEFORE INSERT ON app.audit_log
  FOR EACH ROW EXECUTE FUNCTION app.audit_vor_einfuegen();

-- Ändern, Löschen und Leeren des Audit-Logs verhindern
CREATE OR REPLACE FUNCTION app.audit_unveraenderbar()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'Audit-Log ist unveränderbar: % ist nicht erlaubt', TG_OP;
END;
$$;

DROP TRIGGER IF EXISTS audit_keine_aenderung ON app.audit_log;
CREATE TRIGGER audit_keine_aenderung
  BEFORE UPDATE OR DELETE ON app.audit_log
  FOR EACH ROW EXECUTE FUNCTION app.audit_unveraenderbar();

DROP TRIGGER IF EXISTS audit_kein_leeren ON app.audit_log;
CREATE TRIGGER audit_kein_leeren
  BEFORE TRUNCATE ON app.audit_log
  FOR EACH STATEMENT EXECUTE FUNCTION app.audit_unveraenderbar();

-- Prüft die gesamte Kette: Ist jeder Eintrag unverändert und richtig verkettet?
CREATE OR REPLACE FUNCTION app.pruefe_audit_kette()
RETURNS TABLE (id BIGINT, schritt TEXT, kette_ok BOOLEAN, hash_ok BOOLEAN)
LANGUAGE sql STABLE AS $$
  SELECT a.id,
         a.schritt,
         a.vorheriger_hash = coalesce(lag(a.eintrag_hash) OVER (ORDER BY a.id), 'START'),
         a.eintrag_hash = app.berechne_audit_hash(a)
  FROM app.audit_log a
  ORDER BY a.id;
$$;