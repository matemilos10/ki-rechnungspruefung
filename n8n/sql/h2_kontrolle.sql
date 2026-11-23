-- Kontrolle nach dem Einlesen (Datenbank-Konsole): Anzahl, Metadaten, Embeddings
SELECT count(*) AS abschnitte,
       count(*) FILTER (WHERE metadata ? 'chunk_id' AND metadata ? 'fundstelle') AS mit_metadaten,
       count(DISTINCT metadata->>'chunk_id') AS verschiedene_chunk_ids,
       count(*) FILTER (WHERE embedding IS NOT NULL) AS mit_embedding
FROM wissen.kb_steuerrecht;

SELECT metadata->>'chunk_id' AS chunk_id, metadata->>'fundstelle' AS fundstelle, left(text, 60) AS anfang
FROM wissen.kb_steuerrecht WHERE metadata->>'chunk_id' IN ('ustg-12-1', 'ustg-12-2-15', 'ustg-anl2-32');
