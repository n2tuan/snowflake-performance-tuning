-- 99_cleanup.sql
-- Stops QAS and shuts the lab warehouse down. Run after the experiment to avoid further credit usage.

USE ROLE SYSADMIN;

ALTER WAREHOUSE PERF_LAB_QAS_WH SET ENABLE_QUERY_ACCELERATION = FALSE WAREHOUSE_SIZE = 'XSMALL';
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;

-- To remove everything from this experiment (destructive; the shared sample data is not affected):
-- DROP SCHEMA IF EXISTS PERF_LAB.QAS;
-- DROP WAREHOUSE IF EXISTS PERF_LAB_QAS_WH;
