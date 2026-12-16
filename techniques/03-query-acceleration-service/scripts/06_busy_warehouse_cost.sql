-- 06_busy_warehouse_cost.sql
-- Is QAS really more expensive than no QAS when the warehouse is NOT suspended between queries?
--
-- 01/03 suspend and resume before every query, so every query pays a resume (60 s minimum billing) and the credits
-- attributed per query are distorted. Here each configuration runs q1 and q2 three times back to back on its own
-- warehouse, which is suspended only after the last query. One warehouse per configuration lets the metering views,
-- which report per warehouse and hour, separate the configurations even when they run within the same hour.
--
-- Compare BILLED credits: warehouse compute credits + QAS credits, for the same 6 queries.
-- Rough cost (estimate): about 1-1.5 credits in total, roughly 20 minutes.
--
-- HOW TO RUN: execute PART 1 with "Run All" in one go (statement-by-statement pauses are billed as idle time).
-- Run PART 2 at least 3 hours later (ACCOUNT_USAGE latency). Run PART 1 only once before reading PART 2,
-- because PART 2 adds up everything these warehouses used in the last 24 hours.

-- ############################################################################
-- PART 1: run the queries
-- ############################################################################
USE ROLE SYSADMIN;
CREATE WAREHOUSE IF NOT EXISTS PERF_LAB_QAS_BUSY_OFF
    WAREHOUSE_SIZE = 'XSMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
    ENABLE_QUERY_ACCELERATION = FALSE;
CREATE WAREHOUSE IF NOT EXISTS PERF_LAB_QAS_BUSY_SF2
    WAREHOUSE_SIZE = 'XSMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
    ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 2;
CREATE WAREHOUSE IF NOT EXISTS PERF_LAB_QAS_BUSY_SF4
    WAREHOUSE_SIZE = 'XSMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
    ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 4;
CREATE WAREHOUSE IF NOT EXISTS PERF_LAB_QAS_BUSY_SF8
    WAREHOUSE_SIZE = 'XSMALL' AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
    ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 8;

-- Identical queries would otherwise be served from the result cache.
ALTER SESSION SET USE_CACHED_RESULT = FALSE;
ALTER SESSION SET QUERY_TAG = 'qas:busy';

-- ============================================================================
-- PERF_LAB_QAS_BUSY_OFF: QAS off
-- ============================================================================
USE WAREHOUSE PERF_LAB_QAS_BUSY_OFF;
ALTER WAREHOUSE PERF_LAB_QAS_BUSY_OFF RESUME IF SUSPENDED;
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
    ALTER WAREHOUSE PERF_LAB_QAS_BUSY_OFF SUSPEND;
EXCEPTION
    WHEN OTHER THEN NULL;  -- already suspended ("Invalid state"): nothing to do
END;
$$;

-- ============================================================================
-- PERF_LAB_QAS_BUSY_SF2: QAS on, max scale factor 2
-- ============================================================================
USE WAREHOUSE PERF_LAB_QAS_BUSY_SF2;
ALTER WAREHOUSE PERF_LAB_QAS_BUSY_SF2 RESUME IF SUSPENDED;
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
    ALTER WAREHOUSE PERF_LAB_QAS_BUSY_SF2 SUSPEND;
EXCEPTION
    WHEN OTHER THEN NULL;  -- already suspended ("Invalid state"): nothing to do
END;
$$;

-- ============================================================================
-- PERF_LAB_QAS_BUSY_SF4: QAS on, max scale factor 4
-- ============================================================================
USE WAREHOUSE PERF_LAB_QAS_BUSY_SF4;
ALTER WAREHOUSE PERF_LAB_QAS_BUSY_SF4 RESUME IF SUSPENDED;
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
    ALTER WAREHOUSE PERF_LAB_QAS_BUSY_SF4 SUSPEND;
EXCEPTION
    WHEN OTHER THEN NULL;  -- already suspended ("Invalid state"): nothing to do
END;
$$;

-- ============================================================================
-- PERF_LAB_QAS_BUSY_SF8: QAS on, max scale factor 8
-- ============================================================================
USE WAREHOUSE PERF_LAB_QAS_BUSY_SF8;
ALTER WAREHOUSE PERF_LAB_QAS_BUSY_SF8 RESUME IF SUSPENDED;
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
    ALTER WAREHOUSE PERF_LAB_QAS_BUSY_SF8 SUSPEND;
EXCEPTION
    WHEN OTHER THEN NULL;  -- already suspended ("Invalid state"): nothing to do
END;
$$;

-- ############################################################################
-- PART 2: billed credits (run at least 3 hours after PART 1)
-- ############################################################################
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PERF_LAB_QAS_BUSY_OFF;
ALTER SESSION SET QUERY_TAG = 'qas:collect';

-- Expect queries = 6 for every warehouse. total_credits is what the 6 queries really cost.
WITH queries AS (
    SELECT warehouse_name,
           COUNT(*)                                  AS queries,
           ROUND(SUM(total_elapsed_time) / 1000, 1)  AS total_elapsed_s
    FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
    WHERE start_time >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
      AND query_tag = 'qas:busy'
      AND query_text ILIKE 'SELECT /* q%'
      AND execution_status = 'SUCCESS'
    GROUP BY warehouse_name
),
warehouse_credits AS (
    SELECT warehouse_name, SUM(credits_used_compute) AS warehouse_credits
    FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
    WHERE start_time >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
      AND warehouse_name LIKE 'PERF_LAB_QAS_BUSY_%'
    GROUP BY warehouse_name
),
qas_credits AS (
    SELECT warehouse_name, SUM(credits_used) AS qas_credits
    FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_ACCELERATION_HISTORY
    WHERE start_time >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
      AND warehouse_name LIKE 'PERF_LAB_QAS_BUSY_%'
    GROUP BY warehouse_name
)
SELECT q.warehouse_name,
       q.queries,
       q.total_elapsed_s,
       ROUND(w.warehouse_credits, 4)                            AS warehouse_credits,
       ROUND(COALESCE(a.qas_credits, 0), 4)                     AS qas_credits,
       ROUND(w.warehouse_credits + COALESCE(a.qas_credits, 0), 4) AS total_credits
FROM queries q
LEFT JOIN warehouse_credits w ON w.warehouse_name = q.warehouse_name
LEFT JOIN qas_credits a ON a.warehouse_name = q.warehouse_name
ORDER BY q.warehouse_name;

-- Cleanup when done (the warehouses are suspended, so keeping them costs nothing).
-- USE ROLE SYSADMIN;
-- DROP WAREHOUSE IF EXISTS PERF_LAB_QAS_BUSY_OFF;
-- DROP WAREHOUSE IF EXISTS PERF_LAB_QAS_BUSY_SF2;
-- DROP WAREHOUSE IF EXISTS PERF_LAB_QAS_BUSY_SF4;
-- DROP WAREHOUSE IF EXISTS PERF_LAB_QAS_BUSY_SF8;
