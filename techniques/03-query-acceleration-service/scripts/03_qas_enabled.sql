-- 03_qas_enabled.sql
-- Same queries as the baseline, with QAS ON at three max scale factors (2, 8, 16), same SMALL warehouse.
-- Each phase starts from a cold warehouse and runs every query 3 times.
-- Scale factor n lets QAS use up to n times the warehouse's compute as serverless compute.

USE ROLE SYSADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;

-- Measure real execution, not the result cache.
ALTER SESSION SET USE_CACHED_RESULT = FALSE;
ALTER SESSION SET QUERY_TAG = 'qas:setup';

-- Pick one session_id that exists in the table (this also resumes the warehouse).
SET SID = (SELECT session_id FROM EVENTS WHERE event_id = 4242);

-- ============================================================================
-- Phase: qas:sf2
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'SMALL' ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 2;

-- Cold start: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

ALTER SESSION SET QUERY_TAG = 'qas:sf2';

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

-- ============================================================================
-- Phase: qas:sf8
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'SMALL' ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 8;

-- Cold start: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

ALTER SESSION SET QUERY_TAG = 'qas:sf8';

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

-- ============================================================================
-- Phase: qas:sf16
-- ============================================================================
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'SMALL' ENABLE_QUERY_ACCELERATION = TRUE QUERY_ACCELERATION_MAX_SCALE_FACTOR = 16;

-- Cold start: suspend + resume clears the local disk cache, so run 1 reads from remote storage.
-- If SUSPEND fails with "Invalid state", the warehouse was already suspended; ignore the error.
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
ALTER WAREHOUSE PERF_LAB_QAS_WH RESUME IF SUSPENDED;

ALTER SESSION SET QUERY_TAG = 'qas:sf16';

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
