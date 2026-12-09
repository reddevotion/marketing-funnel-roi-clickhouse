-- Create an exact copy of visits_raw in a standard MergeTree table (1.67M rows).
CREATE TABLE IF NOT EXISTS marketing_analytics.visits_raw_mergetree AS marketing_analytics.visits_raw
ENGINE = MergeTree()
PARTITION BY toYYYYMM(StartDate)
ORDER BY (CounterID, StartDate, intHash32(UserID), VisitID);

TRUNCATE TABLE marketing_analytics.visits_raw_mergetree;

INSERT INTO marketing_analytics.visits_raw_mergetree
SELECT * FROM marketing_analytics.visits_raw;


-- 1. Merge parts so CollapsingMergeTree can physically remove matching -1/+1 pairs.
OPTIMIZE TABLE marketing_analytics.visits_raw FINAL;
OPTIMIZE TABLE marketing_analytics.visits_raw_mergetree FINAL;

-- 2. Compare physical row counts and on-disk sizes after merging (system.parts).
SELECT
    table,
    engine,
    SUM(rows) AS physical_rows_on_disk,
    formatReadableSize(SUM(bytes_on_disk)) AS compressed_size_on_disk
FROM system.parts
WHERE database = 'marketing_analytics'
  AND table IN ('visits_raw', 'visits_raw_mergetree')
  AND active = 1
GROUP BY table, engine;

-- 3. Run three queries for the same business task: visits and purchases by channel.

-- Test A: CollapsingMergeTree aggregated with SUM(Sign) (recommended approach).
SELECT TraficSourceID, SUM(Sign) AS visits, SUM(has(Goals.ID, 3260701) * Sign) AS purchases
FROM marketing_analytics.visits_raw
GROUP BY TraficSourceID;

-- Test B: CollapsingMergeTree with FINAL (collapse rows during read).
SELECT TraficSourceID, COUNT(*) AS visits, SUM(has(Goals.ID, 3260701)) AS purchases
FROM marketing_analytics.visits_raw FINAL
GROUP BY TraficSourceID;

-- Test C: Standard MergeTree with SUM(Sign).
SELECT TraficSourceID, SUM(Sign) AS visits, SUM(has(Goals.ID, 3260701) * Sign) AS purchases
FROM marketing_analytics.visits_raw_mergetree
GROUP BY TraficSourceID;

-- 4. Flush logs and inspect query execution metrics in system.query_log.
SYSTEM FLUSH LOGS;

SELECT
    query_duration_ms AS duration_ms,
    read_rows,
    formatReadableSize(memory_usage) AS peak_memory,
    substring(query, 1, 95) AS query_preview
FROM system.query_log
WHERE type = 'QueryFinish'
  AND query LIKE '%has(Goals.ID, 3260701)%'
  AND query NOT LIKE '%system.query_log%'
ORDER BY event_time DESC
LIMIT 3;
