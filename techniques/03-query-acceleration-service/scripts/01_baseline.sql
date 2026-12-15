-- 01_baseline.sql
-- Baseline: QAS OFF, XSMALL warehouse. Each query runs 3 times (run 1 is cold, runs 2-3 are warm; the warehouse is suspended and resumed before every query).
-- Results are read later by 04_collect_results.sql using the QUERY_TAG and the /* qN_... */ labels.
-- Do not edit the query text between phases: the later phases must run identical queries.

USE ROLE SYSADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;

-- Measure real execution, not the result cache.
ALTER SESSION SET USE_CACHED_RESULT = FALSE;
ALTER SESSION SET QUERY_TAG = 'qas:setup';

-- Pick one session_id that exists in the table (this also resumes the warehouse).
SET SID = (SELECT session_id FROM EVENTS WHERE event_id = 4242);

-- ============================================================================
-- Phase: qas:baseline
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'XSMALL' ENABLE_QUERY_ACCELERATION = FALSE;

ALTER SESSION SET QUERY_TAG = 'qas:baseline';

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q1 point lookup on a unique, unclustered column (selective, 1 row)
-- run 1
SELECT /* q1_point_lookup */ event_id, event_ts, user_id, event_type, amount
FROM EVENTS
WHERE session_id = $SID;
-- run 2
SELECT /* q1_point_lookup */ event_id, event_ts, user_id, event_type, amount
FROM EVENTS
WHERE session_id = $SID;
-- run 3
SELECT /* q1_point_lookup */ event_id, event_ts, user_id, event_type, amount
FROM EVENTS
WHERE session_id = $SID;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q2 selective multi-column filter + aggregate (large scan, tiny result)
-- run 1
SELECT /* q2_filter_aggregate */ COUNT(*) AS n, SUM(amount) AS total
FROM EVENTS
WHERE event_type = 'refund' AND country = 'VN' AND device = 'ios' AND amount > 4900;
-- run 2
SELECT /* q2_filter_aggregate */ COUNT(*) AS n, SUM(amount) AS total
FROM EVENTS
WHERE event_type = 'refund' AND country = 'VN' AND device = 'ios' AND amount > 4900;
-- run 3
SELECT /* q2_filter_aggregate */ COUNT(*) AS n, SUM(amount) AS total
FROM EVENTS
WHERE event_type = 'refund' AND country = 'VN' AND device = 'ios' AND amount > 4900;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q3 high-cardinality GROUP BY + top-N (control: expected to benefit little or be ineligible)
-- run 1
SELECT /* q3_topn_aggregate */ user_id, COUNT(*) AS purchases, SUM(amount) AS total
FROM EVENTS
WHERE event_type = 'purchase'
GROUP BY user_id
ORDER BY total DESC
LIMIT 10;
-- run 2
SELECT /* q3_topn_aggregate */ user_id, COUNT(*) AS purchases, SUM(amount) AS total
FROM EVENTS
WHERE event_type = 'purchase'
GROUP BY user_id
ORDER BY total DESC
LIMIT 10;
-- run 3
SELECT /* q3_topn_aggregate */ user_id, COUNT(*) AS purchases, SUM(amount) AS total
FROM EVENTS
WHERE event_type = 'purchase'
GROUP BY user_id
ORDER BY total DESC
LIMIT 10;

-- Cold start for this query: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

-- Q4 substring search on the wide payload column (heavy scan, few matches)
-- run 1
SELECT /* q4_payload_search */ event_id, event_ts, country
FROM EVENTS
WHERE payload LIKE '%Zq9X%';
-- run 2
SELECT /* q4_payload_search */ event_id, event_ts, country
FROM EVENTS
WHERE payload LIKE '%Zq9X%';
-- run 3
SELECT /* q4_payload_search */ event_id, event_ts, country
FROM EVENTS
WHERE payload LIKE '%Zq9X%';
