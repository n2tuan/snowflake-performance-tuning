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
