-- H2, Knoten "Alte Abschnitte löschen" (Postgres, DB wissen_pflege)
-- Die Wissensbasis wird bei jedem Einlesen vollständig ersetzt,
-- damit keine Abschnitte einer älteren Gesetzesfassung übrig bleiben.
DELETE FROM wissen.kb_steuerrecht;
