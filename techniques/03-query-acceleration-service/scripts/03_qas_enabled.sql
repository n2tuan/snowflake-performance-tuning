-- 03_qas_enabled.sql
-- Same queries as the baseline, with QAS ON at max scale factors 2, 4 and 8 (the default), same XSMALL warehouse.
-- The warehouse is suspended and resumed before every query, so run 1 of each query starts cold; each query runs 3 times.
-- Scale factor n lets QAS use up to n times the warehouse's compute as serverless compute.
-- In the probe, Snowflake estimated q1 at 105 s without QAS and 41 s / 27 s / 18 s at scale factors 2 / 4 / 8
-- (upperLimitScaleFactor 10, so factors above 10 add nothing).

USE ROLE SYSADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;

-- Measure real execution, not the result cache.
ALTER SESSION SET USE_CACHED_RESULT = FALSE;

-- ============================================================================
-- Phase: qas:sf2
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'XSMALL' ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 2;
ALTER SESSION SET QUERY_TAG = 'qas:sf2';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q1 selective filter on the wide l_comment column, tiny result (heavy scan, ~100 s on XSMALL; eligible in the probe)
-- run 1
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
-- run 2
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
-- run 3
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q2 multi-column filter + small aggregate (heavy scan, 7 result rows)
-- run 1
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- run 2
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- run 3
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q3 point lookup on l_partkey (control: short scan, ~15 s; reported ineligible with reason OTHER in the probe)
-- run 1
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;
-- run 2
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;
-- run 3
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q4 high-cardinality GROUP BY + top-N on the 600M-row table (control: expected to benefit little or be ineligible)
-- run 1
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;
-- run 2
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;
-- run 3
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;

-- ============================================================================
-- Phase: qas:sf4
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'XSMALL' ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 4;
ALTER SESSION SET QUERY_TAG = 'qas:sf4';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q1 selective filter on the wide l_comment column, tiny result (heavy scan, ~100 s on XSMALL; eligible in the probe)
-- run 1
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
-- run 2
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
-- run 3
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q2 multi-column filter + small aggregate (heavy scan, 7 result rows)
-- run 1
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- run 2
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- run 3
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q3 point lookup on l_partkey (control: short scan, ~15 s; reported ineligible with reason OTHER in the probe)
-- run 1
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;
-- run 2
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;
-- run 3
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q4 high-cardinality GROUP BY + top-N on the 600M-row table (control: expected to benefit little or be ineligible)
-- run 1
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;
-- run 2
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;
-- run 3
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;

-- ============================================================================
-- Phase: qas:sf8
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'XSMALL' ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 8;
ALTER SESSION SET QUERY_TAG = 'qas:sf8';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q1 selective filter on the wide l_comment column, tiny result (heavy scan, ~100 s on XSMALL; eligible in the probe)
-- run 1
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
-- run 2
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
-- run 3
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q2 multi-column filter + small aggregate (heavy scan, 7 result rows)
-- run 1
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- run 2
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
-- run 3
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q3 point lookup on l_partkey (control: short scan, ~15 s; reported ineligible with reason OTHER in the probe)
-- run 1
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;
-- run 2
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;
-- run 3
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q4 high-cardinality GROUP BY + top-N on the 600M-row table (control: expected to benefit little or be ineligible)
-- run 1
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;
-- run 2
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;
-- run 3
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;
