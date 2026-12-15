-- 02_check_eligibility.sql
-- Asks Snowflake whether each query would benefit from QAS, using SYSTEM$ESTIMATE_QUERY_ACCELERATION.
-- Run with QAS OFF. Each query runs once, then the estimate is requested for it.
-- Result JSON: status (eligible / ineligible), upperLimitScaleFactor and estimatedQueryTimes per scale factor.
-- Copy the JSON of every query into results/ (for example results/eligibility.json).

USE ROLE SYSADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;

-- Measure real execution, not the result cache.
ALTER SESSION SET USE_CACHED_RESULT = FALSE;
ALTER SESSION SET QUERY_TAG = 'qas:setup';

-- Pick one session_id that exists in the table (this also resumes the warehouse).
SET SID = (SELECT session_id FROM EVENTS WHERE event_id = 4242);

-- ============================================================================
-- Phase: qas:eligibility
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'XSMALL' ENABLE_QUERY_ACCELERATION = FALSE;

ALTER SESSION SET QUERY_TAG = 'qas:eligibility';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q1 point lookup on a unique, unclustered column (selective, 1 row)
SELECT /* q1_point_lookup */ event_id, event_ts, user_id, event_type, amount
FROM EVENTS
WHERE session_id = $SID;
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS q1_acceleration_estimate;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q2 selective multi-column filter + aggregate (large scan, tiny result)
SELECT /* q2_filter_aggregate */ COUNT(*) AS n, SUM(amount) AS total
FROM EVENTS
WHERE event_type = 'refund' AND country = 'VN' AND device = 'ios' AND amount > 4900;
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS q2_acceleration_estimate;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q3 high-cardinality GROUP BY + top-N (control: expected to benefit little or be ineligible)
SELECT /* q3_topn_aggregate */ user_id, COUNT(*) AS purchases, SUM(amount) AS total
FROM EVENTS
WHERE event_type = 'purchase'
GROUP BY user_id
ORDER BY total DESC
LIMIT 10;
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS q3_acceleration_estimate;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q4 substring search on the wide payload column (heavy scan, few matches)
SELECT /* q4_payload_search */ event_id, event_ts, country
FROM EVENTS
WHERE payload LIKE '%Zq9X%';
SELECT PARSE_JSON(SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())) AS q4_acceleration_estimate;
