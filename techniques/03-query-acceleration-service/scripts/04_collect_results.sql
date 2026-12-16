-- 04_collect_results.sql
-- Collects the metrics of every measured query from the last 24 hours.
-- Reads SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY, which has the partition and QAS columns but a latency of up to
-- ~45 minutes: run this after the experiment, not right away. (INFORMATION_SCHEMA.QUERY_HISTORY has no
-- PARTITIONS_* columns.) For one query right now, use GET_QUERY_OPERATOR_STATS or the Query Profile instead.
-- Needs access to the SNOWFLAKE database, so it runs as ACCOUNTADMIN.
-- No table is created: the same CTE is repeated in both queries.
-- Export both result sets as CSV into ../results/ (for example results/runs.csv and results/summary.csv).

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
ALTER SESSION SET QUERY_TAG = 'qas:collect';

-- 1. Every run. Compare partitions_scanned with partitions_total, and look at qas_* columns:
--    qas_scanned_gb > 0 means part of the scan was offloaded to serverless compute.
WITH qas_runs AS (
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
        query_acceleration_upper_limit_scale_factor                     AS qas_upper_limit_sf,
        rows_produced,
        start_time
    FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
    WHERE start_time >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
      AND warehouse_name = 'PERF_LAB_QAS_WH'
      AND query_tag IN ('qas:baseline', 'qas:eligibility', 'qas:sf2', 'qas:sf4', 'qas:sf8')
      AND query_text ILIKE 'SELECT /* q%'
      AND execution_status = 'SUCCESS'
)
SELECT * FROM qas_runs
WHERE phase <> 'qas:eligibility'
ORDER BY query_label, phase, run_no;

-- 2. Summary per query and phase: cold run (run 1) vs median of the warm runs (runs 2-3).
WITH qas_runs AS (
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
        query_acceleration_upper_limit_scale_factor                     AS qas_upper_limit_sf,
        rows_produced,
        start_time
    FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
    WHERE start_time >= DATEADD('hour', -24, CURRENT_TIMESTAMP())
      AND warehouse_name = 'PERF_LAB_QAS_WH'
      AND query_tag IN ('qas:baseline', 'qas:eligibility', 'qas:sf2', 'qas:sf4', 'qas:sf8')
      AND query_text ILIKE 'SELECT /* q%'
      AND execution_status = 'SUCCESS'
)
SELECT
    query_label,
    phase,
    MAX(IFF(run_no = 1, elapsed_s, NULL))                  AS cold_elapsed_s,
    MEDIAN(IFF(run_no > 1, elapsed_s, NULL))               AS warm_elapsed_s,
    MAX(scanned_gb)                                        AS scanned_gb,
    MAX(qas_scanned_gb)                                    AS qas_scanned_gb,
    MAX(qas_upper_limit_sf)                                AS qas_upper_limit_sf
FROM qas_runs
WHERE phase <> 'qas:eligibility'
GROUP BY query_label, phase
ORDER BY query_label, phase;
