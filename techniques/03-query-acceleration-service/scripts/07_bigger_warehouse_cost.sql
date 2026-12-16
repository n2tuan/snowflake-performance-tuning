-- 07_bigger_warehouse_cost.sql
-- Alternative to QAS: the same 6 queries (q1 and q2, three rounds) on SMALL and MEDIUM warehouses with QAS off.
-- Same method as 06: one warehouse per setting, queries back to back, suspend right after the last one, billed credits.
-- Compare with the PERF_LAB_QAS_BUSY_OFF / SF2 / SF4 / SF8 rows from 06; PART 2 lists all of them together.
-- The warehouses must be the same generation as those of 06 (see the SHOW WAREHOUSES check below).
-- Rough cost (estimate): about 0.5 credits, under 10 minutes.
--
-- HOW TO RUN: execute PART 1 with "Run All" in one go. Run PART 2 at least 3 hours later (ACCOUNT_USAGE latency).

-- ############################################################################
-- PART 1: run the queries
-- ############################################################################
USE ROLE SYSADMIN;

CREATE WAREHOUSE IF NOT EXISTS PERF_LAB_QAS_BUSY_SMALL
    WAREHOUSE_SIZE = 'SMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
    ENABLE_QUERY_ACCELERATION = FALSE;
CREATE WAREHOUSE IF NOT EXISTS PERF_LAB_QAS_BUSY_MEDIUM
    WAREHOUSE_SIZE = 'MEDIUM' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
    ENABLE_QUERY_ACCELERATION = FALSE;

-- Check that the new warehouses have the same generation as PERF_LAB_QAS_BUSY_OFF before comparing.
SHOW WAREHOUSES LIKE 'PERF_LAB_QAS_BUSY%';

-- Identical queries would otherwise be served from the result cache.
ALTER SESSION SET USE_CACHED_RESULT = FALSE;
ALTER SESSION SET QUERY_TAG = 'qas:busy';

-- ============================================================================
-- PERF_LAB_QAS_BUSY_SMALL: SMALL, QAS off
-- ============================================================================
USE WAREHOUSE PERF_LAB_QAS_BUSY_SMALL;
ALTER WAREHOUSE PERF_LAB_QAS_BUSY_SMALL RESUME IF SUSPENDED;
-- round 1
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- round 2
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- round 3
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- Suspend right away so no idle time is billed.
EXECUTE IMMEDIATE $$
BEGIN
    ALTER WAREHOUSE PERF_LAB_QAS_BUSY_SMALL SUSPEND;
EXCEPTION
    WHEN OTHER THEN NULL;  -- already suspended ("Invalid state"): nothing to do
END;
$$;

-- ============================================================================
-- PERF_LAB_QAS_BUSY_MEDIUM: MEDIUM, QAS off
-- ============================================================================
USE WAREHOUSE PERF_LAB_QAS_BUSY_MEDIUM;
ALTER WAREHOUSE PERF_LAB_QAS_BUSY_MEDIUM RESUME IF SUSPENDED;
-- round 1
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- round 2
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- round 3
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- Suspend right away so no idle time is billed.
EXECUTE IMMEDIATE $$
BEGIN
    ALTER WAREHOUSE PERF_LAB_QAS_BUSY_MEDIUM SUSPEND;
EXCEPTION
    WHEN OTHER THEN NULL;  -- already suspended ("Invalid state"): nothing to do
END;
$$;

-- ############################################################################
-- PART 2: billed credits for all settings of 06 and 07 (run at least 3 hours after PART 1)
-- ############################################################################
USE ROLE ACCOUNTADMIN;
-- Collect on the lab warehouse, not on a measured one, so this query is not billed to any setting.
USE WAREHOUSE PERF_LAB_QAS_WH;
ALTER SESSION SET QUERY_TAG = 'qas:collect';

-- Expect queries = 6 for every warehouse. Only the metering hours in which the test queries ran are counted.
WITH queries AS (
    SELECT warehouse_name,
           COUNT(*)                                  AS queries,
           ROUND(SUM(total_elapsed_time) / 1000, 1)  AS total_elapsed_s,
           MIN(start_time)                           AS first_start,
           MAX(end_time)                             AS last_end
    FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
    WHERE start_time >= DATEADD('day', -7, CURRENT_TIMESTAMP())
      AND warehouse_name LIKE 'PERF_LAB_QAS_BUSY_%'
      AND query_tag = 'qas:busy'
      AND query_text ILIKE 'SELECT /* q%'
      AND execution_status = 'SUCCESS'
    GROUP BY warehouse_name
),
warehouse_credits AS (
    SELECT q.warehouse_name, SUM(m.credits_used_compute) AS warehouse_credits
    FROM queries q
    JOIN SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY m
      ON m.warehouse_name = q.warehouse_name
     AND m.start_time >= DATE_TRUNC('hour', q.first_start)
     AND m.start_time <= q.last_end
    GROUP BY q.warehouse_name
),
qas_credits AS (
    SELECT q.warehouse_name, SUM(h.credits_used) AS qas_credits
    FROM queries q
    JOIN SNOWFLAKE.ACCOUNT_USAGE.QUERY_ACCELERATION_HISTORY h
      ON h.warehouse_name = q.warehouse_name
     AND h.start_time >= DATE_TRUNC('hour', q.first_start)
     AND h.start_time <= q.last_end
    GROUP BY q.warehouse_name
)
SELECT q.warehouse_name,
       q.queries,
       q.total_elapsed_s,
       ROUND(w.warehouse_credits, 4)                              AS warehouse_credits,
       ROUND(COALESCE(a.qas_credits, 0), 4)                       AS qas_credits,
       ROUND(w.warehouse_credits + COALESCE(a.qas_credits, 0), 4) AS total_credits
FROM queries q
LEFT JOIN warehouse_credits w ON w.warehouse_name = q.warehouse_name
LEFT JOIN qas_credits a ON a.warehouse_name = q.warehouse_name
ORDER BY q.total_elapsed_s DESC;

-- Cleanup when done (the warehouses are suspended, so keeping them costs nothing).
-- USE ROLE SYSADMIN;
-- DROP WAREHOUSE IF EXISTS PERF_LAB_QAS_BUSY_SMALL;
-- DROP WAREHOUSE IF EXISTS PERF_LAB_QAS_BUSY_MEDIUM;
