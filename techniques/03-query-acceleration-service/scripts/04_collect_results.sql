-- 04_collect_results.sql
-- Collects the metrics of every measured query from the last 24 hours (real time, no ACCOUNT_USAGE latency).
-- Export both result sets as CSV into ../results/ (for example results/runs.csv and results/summary.csv).
-- INFORMATION_SCHEMA.QUERY_HISTORY only returns queries of the current user, so run this as the same user.

USE ROLE SYSADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;
ALTER SESSION SET QUERY_TAG = 'qas:collect';

CREATE OR REPLACE TEMPORARY TABLE QAS_RUNS AS
SELECT
    query_tag                                                       AS phase,
    REGEXP_SUBSTR(query_text, 'q[0-9]_[a-z_]+')                     AS query_label,
    ROW_NUMBER() OVER (PARTITION BY query_tag, REGEXP_SUBSTR(query_text, 'q[0-9]_[a-z_]+')
                       ORDER BY start_time)                         AS run_no,
    query_id,
    warehouse_size,
    ROUND(total_elapsed_time / 1000, 2)                             AS elapsed_s,
    ROUND(compilation_time / 1000, 2)                               AS compile_s,
    ROUND(execution_time / 1000, 2)                                 AS execution_s,
    ROUND(bytes_scanned / POWER(1024, 3), 3)                        AS scanned_gb,
    partitions_scanned,
    partitions_total,
    percentage_scanned_from_cache                                   AS pct_from_cache,
    ROUND(query_acceleration_bytes_scanned / POWER(1024, 3), 3)     AS qas_scanned_gb,
    query_acceleration_partitions_scanned                           AS qas_partitions_scanned,
    query_acceleration_upscale_num_servers                          AS qas_servers,
    rows_produced,
    start_time
FROM TABLE(PERF_LAB.INFORMATION_SCHEMA.QUERY_HISTORY(
         END_TIME_RANGE_START => DATEADD('hour', -24, CURRENT_TIMESTAMP()),
         RESULT_LIMIT         => 10000))
WHERE query_tag IN ('qas:baseline', 'qas:eligibility', 'qas:sf2', 'qas:sf8', 'qas:sf16')
  AND query_text ILIKE 'SELECT /* q%'
  AND execution_status = 'SUCCESS';

-- 1. Every run. Compare partitions_scanned with partitions_total, and look at qas_* columns:
--    qas_scanned_gb > 0 means part of the scan was offloaded to serverless compute.
SELECT * FROM QAS_RUNS
WHERE phase <> 'qas:eligibility'
ORDER BY query_label, phase, run_no;

-- 2. Summary per query and phase: cold run (run 1) vs median of the warm runs (runs 2-3).
SELECT
    query_label,
    phase,
    MAX(IFF(run_no = 1, elapsed_s, NULL))                  AS cold_elapsed_s,
    MEDIAN(IFF(run_no > 1, elapsed_s, NULL))               AS warm_elapsed_s,
    MAX(scanned_gb)                                        AS scanned_gb,
    MAX(qas_scanned_gb)                                    AS qas_scanned_gb,
    MAX(qas_servers)                                       AS qas_servers
FROM QAS_RUNS
WHERE phase <> 'qas:eligibility'
GROUP BY query_label, phase
ORDER BY query_label, phase;
