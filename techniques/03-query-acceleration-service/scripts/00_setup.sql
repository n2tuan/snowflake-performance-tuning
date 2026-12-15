-- 00_setup.sql
-- Creates the lab database, schema and warehouse for the QAS experiment. Safe to re-run.
-- The test data is NOT created here: the experiment reads the shared sample data
-- SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000 (LINEITEM ~6B rows) and TPCH_SF100 (~600M rows).
-- Requires a role that can create databases and warehouses (SYSADMIN works) and Enterprise edition for QAS.

USE ROLE SYSADMIN;

CREATE DATABASE IF NOT EXISTS PERF_LAB;

-- TRANSIENT schema: no Fail-safe, cheaper for throwaway lab objects (04_collect_results.sql uses a temp table here).
CREATE TRANSIENT SCHEMA IF NOT EXISTS PERF_LAB.QAS
    DATA_RETENTION_TIME_IN_DAYS = 0;

-- QAS is OFF here: the baseline runs first, later scripts enable it with ALTER WAREHOUSE.
CREATE WAREHOUSE IF NOT EXISTS PERF_LAB_QAS_WH
    WAREHOUSE_SIZE      = 'XSMALL'
    AUTO_SUSPEND        = 60
    AUTO_RESUME         = TRUE
    INITIALLY_SUSPENDED = TRUE
    ENABLE_QUERY_ACCELERATION = FALSE
    COMMENT = 'PERF_LAB: query acceleration service experiment';

-- Check that the sample data is visible. Metadata-only counts, so they cost almost nothing.
USE WAREHOUSE PERF_LAB_QAS_WH;
SELECT COUNT(*) AS lineitem_sf1000_rows FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM;  -- expect ~6.0 billion
SELECT COUNT(*) AS lineitem_sf100_rows  FROM SNOWFLAKE_SAMPLE_DATA.TPCH_SF100.LINEITEM;   -- expect ~600 million

-- Optional cleanup of the earlier attempt with a self-generated EVENTS table (it was too small for QAS,
-- see results/eligibility_probes.md). Uncomment to drop it and stop paying for its storage:
-- DROP TABLE IF EXISTS PERF_LAB.QAS.EVENTS;

ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
