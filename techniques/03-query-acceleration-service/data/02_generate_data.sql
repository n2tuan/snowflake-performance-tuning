-- 02_generate_data.sql
-- Fills PERF_LAB.QAS.EVENTS with synthetic rows. Deterministic: HASH(n, salt) replaces RANDOM(),
-- so the same row count always gives the same data. INSERT OVERWRITE makes it safe to re-run.
--
-- Row count: change N_ROWS below. Rough guide (payload is ~120 incompressible chars per row):
--   10,000,000   ~1.1 GB   quick smoke test
--   100,000,000  ~11 GB    measured: 11.08 GB, 416 partitions. Too small for QAS: q1 and q4 were
--                          ineligible (NO_LARGE_ENOUGH_SCAN), see ../results/
--   500,000,000  ~55 GB    default; roughly 2000 partitions, about 1 credit to load on LARGE
-- If your account rejects a variable in GENERATOR(ROWCOUNT => $N_ROWS), replace $N_ROWS with a literal.

USE ROLE SYSADMIN;
USE WAREHOUSE PERF_LAB_QAS_WH;
USE SCHEMA PERF_LAB.QAS;

SET N_ROWS = 500000000;

-- Load on a LARGE warehouse (about the same credits as a smaller one, but faster).
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'LARGE';

INSERT OVERWRITE INTO EVENTS
WITH g AS (
    SELECT SEQ8() AS n
    FROM TABLE(GENERATOR(ROWCOUNT => $N_ROWS))
),
h AS (
    SELECT
        n,
        ABS(MOD(HASH(n, 1), 31536000)) AS secs_ago,   -- 365 days
        ABS(MOD(HASH(n, 2), 5000000))  AS user_idx,
        ABS(MOD(HASH(n, 3), 100))      AS type_roll,  -- 0..99, drives the skew of event_type
        ABS(MOD(HASH(n, 4), 20))       AS country_idx,
        ABS(MOD(HASH(n, 5), 4))        AS device_idx,
        ABS(MOD(HASH(n, 6), 500000))   AS amount_cents
    FROM g
)
SELECT
    n + 1                                                                   AS event_id,
    DATEADD(second, -secs_ago, '2026-12-01 00:00:00'::TIMESTAMP_NTZ)        AS event_ts,
    user_idx + 1                                                            AS user_id,
    MD5(TO_VARCHAR(n))                                                      AS session_id,
    CASE
        WHEN type_roll < 70 THEN 'view'          -- 70%
        WHEN type_roll < 90 THEN 'click'         -- 20%
        WHEN type_roll < 96 THEN 'add_to_cart'   --  6%
        WHEN type_roll < 99 THEN 'purchase'      --  3%
        ELSE 'refund'                            --  1%
    END                                                                     AS event_type,
    ARRAY_CONSTRUCT('US','VN','GB','DE','FR','JP','KR','SG','AU','CA',
                    'BR','IN','ID','TH','MY','PH','ES','IT','NL','SE')[country_idx]::VARCHAR AS country,
    ARRAY_CONSTRUCT('ios','android','web','tablet')[device_idx]::VARCHAR    AS device,
    (amount_cents / 100)::NUMBER(12,2)                                      AS amount,
    RANDSTR(120, HASH(n, 7))                                                AS payload
FROM h;

-- Back to the experiment size and suspend promptly to stop credit usage.
ALTER WAREHOUSE PERF_LAB_QAS_WH SET WAREHOUSE_SIZE = 'XSMALL';
ALTER WAREHOUSE PERF_LAB_QAS_WH SUSPEND;
