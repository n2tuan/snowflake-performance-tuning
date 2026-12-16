-- 05_qas_cost.sql
-- Serverless credits spent by QAS on the lab warehouse. QAS is billed separately from the warehouse.
-- ACCOUNT_USAGE has latency (up to about 3 hours), so run this later than 04_collect_results.sql.
-- Needs access to the SNOWFLAKE database (ACCOUNTADMIN or a role granted IMPORTED PRIVILEGES on it).

USE ROLE ACCOUNTADMIN;

SELECT start_time, end_time, credits_used
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_ACCELERATION_HISTORY
WHERE warehouse_name = 'PERF_LAB_QAS_WH'
  AND start_time >= DATEADD('day', -2, CURRENT_TIMESTAMP())
ORDER BY start_time;

SELECT SUM(credits_used) AS qas_credits_total
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_ACCELERATION_HISTORY
WHERE warehouse_name = 'PERF_LAB_QAS_WH'
  AND start_time >= DATEADD('day', -2, CURRENT_TIMESTAMP());

-- Warehouse credits for the same period, to compare with the QAS cost.
SELECT SUM(credits_used) AS warehouse_credits_total
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE warehouse_name = 'PERF_LAB_QAS_WH'
  AND start_time >= DATEADD('day', -2, CURRENT_TIMESTAMP());

-- Credits per query and phase. QUERY_ATTRIBUTION_HISTORY gives, for each query, the warehouse credits attributed to
-- it (idle time excluded) and the QAS credits (NULL when the query was not accelerated). Total cost of a query =
-- credits_attributed_compute + credits_used_query_acceleration. Latency is up to ~3 hours, and very short
-- queries are not attributed.
-- Compare avg_total_credits with the baseline row of the same query, and divide the extra credits by the seconds
-- saved to see what each scale factor buys.
SELECT
    h.query_tag                                                          AS phase,
    REGEXP_SUBSTR(h.query_text, 'q[0-9]_[a-z_]+')                        AS query_label,
    COUNT(*)                                                             AS runs,
    ROUND(AVG(h.total_elapsed_time / 1000), 1)                           AS avg_elapsed_s,
    ROUND(AVG(a.credits_attributed_compute), 5)                          AS avg_warehouse_credits,
    ROUND(AVG(COALESCE(a.credits_used_query_acceleration, 0)), 5)        AS avg_qas_credits,
    ROUND(AVG(a.credits_attributed_compute
              + COALESCE(a.credits_used_query_acceleration, 0)), 5)      AS avg_total_credits
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY h
JOIN SNOWFLAKE.ACCOUNT_USAGE.QUERY_ATTRIBUTION_HISTORY a
  ON a.query_id = h.query_id
WHERE h.start_time >= DATEADD('day', -2, CURRENT_TIMESTAMP())
  AND h.warehouse_name = 'PERF_LAB_QAS_WH'
  AND h.query_tag IN ('qas:baseline', 'qas:sf2', 'qas:sf4', 'qas:sf8')
  AND h.query_text ILIKE 'SELECT /* q%'
  AND h.execution_status = 'SUCCESS'
GROUP BY phase, query_label
ORDER BY query_label, phase;
