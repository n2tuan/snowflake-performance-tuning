-- 01_create_objects.sql
-- Creates the lab database, schema, warehouse and the (empty) EVENTS table for the QAS experiment.
-- Safe to re-run: the table is recreated empty, the other objects are created only if missing.
-- Requires a role that can create databases and warehouses (SYSADMIN works).

USE ROLE SYSADMIN;

CREATE DATABASE IF NOT EXISTS PERF_LAB;

-- TRANSIENT schema: tables in it have no Fail-safe, which keeps storage cost down for throwaway lab data.
CREATE TRANSIENT SCHEMA IF NOT EXISTS PERF_LAB.QAS
    DATA_RETENTION_TIME_IN_DAYS = 0;

-- Dedicated warehouse. QAS is deliberately OFF here: the baseline runs first,
-- later scripts turn it on with ALTER WAREHOUSE ... SET ENABLE_QUERY_ACCELERATION = TRUE.
-- XSMALL is the size used by the experiment; 02_generate_data.sql temporarily resizes it to LARGE for loading.
CREATE WAREHOUSE IF NOT EXISTS PERF_LAB_QAS_WH
    WAREHOUSE_SIZE      = 'XSMALL'
    AUTO_SUSPEND        = 60
    AUTO_RESUME         = TRUE
    INITIALLY_SUSPENDED = TRUE
    ENABLE_QUERY_ACCELERATION = FALSE
    COMMENT = 'PERF_LAB: query acceleration service experiment';

USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;

-- Fact table of web/app events.
-- No CLUSTER BY on purpose: values are spread randomly across micro-partitions,
-- so filters on most columns cannot be pruned and the queries must scan most of the table.
-- That is the workload QAS is built for (large scan, selective filter, small result).
CREATE OR REPLACE TABLE EVENTS (
    event_id    NUMBER(38,0)   NOT NULL,  -- 1..N, unique
    event_ts    TIMESTAMP_NTZ  NOT NULL,  -- random, spread over the year before 2026-12-01
    user_id     NUMBER(38,0)   NOT NULL,  -- 1..5,000,000
    session_id  VARCHAR(32)    NOT NULL,  -- MD5 hex, unique per row (selective point lookups)
    event_type  VARCHAR(20)    NOT NULL,  -- view | click | add_to_cart | purchase | refund (skewed)
    country     VARCHAR(2)     NOT NULL,  -- 20 values
    device      VARCHAR(10)    NOT NULL,  -- ios | android | web | tablet
    amount      NUMBER(12,2)   NOT NULL,  -- 0.00 .. 4999.99
    payload     VARCHAR(120)   NOT NULL   -- random string; adds bytes so scans are expensive
)
COMMENT = 'Synthetic events for the QAS experiment. Randomly distributed, not clustered.';
