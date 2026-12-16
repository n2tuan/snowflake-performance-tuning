-- 00_setup.sql
-- Creates a dedicated warehouse for the QAS experiment. Safe to re-run.
-- No database, schema or table is needed: the experiment only reads the shared, read-only sample data
-- SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000 (LINEITEM ~6B rows) and TPCH_SF100 (~600M rows).
-- A dedicated warehouse is still required: QAS is switched on or off per warehouse, so using your own
-- warehouse would change its behaviour, and a separate one keeps the credits of this lab easy to track.
-- Requires a role that can create warehouses (SYSADMIN works) and Enterprise edition for QAS.

USE ROLE SYSADMIN;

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

-- Leftovers from the first attempt, which used a self-generated PERF_LAB.QAS.EVENTS table (too small for QAS,
-- see results/eligibility_probes.md). If you created it, drop it to stop paying for its storage (destructive):
-- DROP DATABASE IF EXISTS PERF_LAB;

ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
