-- 03_verify_data.sql
-- Sanity checks after loading. Run each statement and compare with the expectations in the comments.

USE ROLE SYSADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;

-- 1. Row count, key uniqueness and time range. Expect: rows = N_ROWS, distinct_ids = rows,
--    distinct_sessions = rows, min_ts ~ 2025-12-01, max_ts ~ 2026-12-01.
SELECT COUNT(*)                    AS row_count,
       COUNT(DISTINCT event_id)    AS distinct_ids,
       COUNT(DISTINCT session_id)  AS distinct_sessions,
       MIN(event_ts)               AS min_ts,
       MAX(event_ts)               AS max_ts
FROM EVENTS;

-- 2. Distribution. Expect: view 70%, click 20%, add_to_cart 6%, purchase 3%, refund 1%.
SELECT event_type, COUNT(*) AS cnt, ROUND(100 * RATIO_TO_REPORT(COUNT(*)) OVER (), 2) AS pct
FROM EVENTS
GROUP BY event_type
ORDER BY cnt DESC;

-- 3. Size on disk and micro-partition count (many partitions = a meaningful scan).
SELECT table_name, row_count, ROUND(bytes / POWER(1024, 3), 2) AS size_gb
FROM PERF_LAB.INFORMATION_SCHEMA.TABLES
WHERE table_schema = 'QAS' AND table_name = 'EVENTS';

-- 4. Confirm the table is NOT naturally clustered, so filters cannot be pruned.
--    Expect: a high average_depth and average_overlaps close to total_partition_count.
SELECT SYSTEM$CLUSTERING_INFORMATION('PERF_LAB.QAS.EVENTS', '(event_ts)');
SELECT SYSTEM$CLUSTERING_INFORMATION('PERF_LAB.QAS.EVENTS', '(user_id)');

-- 5. Nulls: all columns are NOT NULL, so this must return 0.
SELECT COUNT_IF(payload IS NULL OR country IS NULL OR device IS NULL) AS null_rows FROM EVENTS;

ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
