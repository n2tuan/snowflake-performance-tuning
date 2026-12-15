-- 02_check_eligibility.sql
-- Asks Snowflake whether each query would benefit from QAS, using SYSTEM$ESTIMATE_QUERY_ACCELERATION.
-- Run with QAS OFF. Each query runs once, then the estimate is requested for it.
-- Result JSON: status (eligible / ineligible), upperLimitScaleFactor and estimatedQueryTimes per scale factor.
-- Save the JSON of every query into results/ (for example results/eligibility.md).

USE ROLE SYSADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;

-- Measure real execution, not the result cache.
ALTER SESSION SET USE_CACHED_RESULT = FALSE;

-- ============================================================================
-- Phase: qas:eligibility
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'XSMALL' ENABLE_QUERY_ACCELERATION = FALSE;
ALTER SESSION SET QUERY_TAG = 'qas:eligibility';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q1 selective filter on the wide l_comment column, tiny result (heavy scan, ~100 s on XSMALL; eligible in the probe)
SELECT /* q1_comment_search */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%zqx%';
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS q1_acceleration_estimate;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q2 multi-column filter + small aggregate (heavy scan, 7 result rows)
SELECT /* q2_filter_aggregate */ l_shipmode, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_comment LIKE '%furiously%express%' AND l_discount = 0.10 AND l_quantity > 49
GROUP BY l_shipmode
ORDER BY l_shipmode;
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS q2_acceleration_estimate;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q3 point lookup on l_partkey (control: short scan, ~15 s; reported ineligible with reason OTHER in the probe)
SELECT /* q3_point_lookup */ COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM
WHERE l_partkey = 1234567;
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS q3_acceleration_estimate;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q4 high-cardinality GROUP BY + top-N on the 600M-row table (control: expected to benefit little or be ineligible)
SELECT /* q4_groupby_topn */ l_suppkey, COUNT(*) AS n, SUM(l_extendedprice) AS revenue
FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM
GROUP BY l_suppkey
ORDER BY revenue DESC
LIMIT 10;
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS q4_acceleration_estimate;
