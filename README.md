# KI-basierte Rechnungsprüfung – Prototyp

Prototyp zur Bachelorarbeit „KI-basierte Automatisierung der Rechnungsprüfung
in Unternehmen“ (Wirtschaftsinformatik, TH Köln).

## Aufbau
- `docker-compose.yml` – Infrastruktur (n8n, PostgreSQL, PostgREST, SeaweedFS, KoSIT-Validator)
- `db/` – Datenbankschemas und Audit-Trigger
- `n8n/` – exportierte Workflows
- `testdaten/` – Generator für synthetische Rechnungen
- `evaluation/` – Auswertungsskripte und Ergebnisse

## Status
Stand der Abgabe der Bachelorarbeit.