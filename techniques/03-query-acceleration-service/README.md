# Query Acceleration Service (QAS)

> Status: 🟡 In progress (data loaded, experiment scripts written, not yet run)

Test QAS on large scans with selective filters: use `SYSTEM$ESTIMATE_QUERY_ACCELERATION`, compare with QAS on and off, and vary the scale factor.

- **Edition required:** Enterprise or higher

## Goal

Check whether QAS shortens queries that scan a large table but return few rows, and what it costs in serverless credits.

## Hypothesis

On a small warehouse, a selective filter on an unclustered column scans most of the table. QAS offloads part of that scan to serverless compute, so the query should get faster with the same warehouse size. Queries with large result sets, or whose filters prune well, should gain little or be reported ineligible.

## Layout

| Folder | Contents |
|---|---|
| [`data/`](data/) | Test data scripts (prefer generating with SQL `GENERATOR`; do not commit large files) |
| [`scripts/`](scripts/) | Experiment scripts, numbered in run order (`01_...`, `02_...`) |
| [`results/`](results/) | Results: raw numbers (csv/json), query profile screenshots, notes |

## Test data

Objects, all in `PERF_LAB` (created by the data scripts):

| Object | Detail |
|---|---|
| Database / schema | `PERF_LAB.QAS` (transient schema, 0-day retention) |
| Warehouse | `PERF_LAB_QAS_WH` (XSMALL for the experiment, LARGE only while loading; auto-suspend 60 s, QAS off) |
| Table | `PERF_LAB.QAS.EVENTS`, 500M rows by default (about 55 GB), not clustered |

`EVENTS` columns: `event_id` (unique), `event_ts` (random over 365 days), `user_id` (5M values), `session_id` (unique MD5, for point lookups), `event_type` (skewed: 70% view, 20% click, 6% add_to_cart, 3% purchase, 1% refund), `country` (20), `device` (4), `amount`, `payload` (120 random chars to add bytes).

Values are random and the table has no cluster key, so filters cannot prune micro-partitions. Data is deterministic (`HASH(n, salt)`), so reloading gives identical rows.

## How to run

Run the scripts in `data/` in order, from Snowsight or the CLI (adjust the connection name):

```bash
snow sql -c <connection> -f data/01_create_objects.sql
snow sql -c <connection> -f data/02_generate_data.sql
snow sql -c <connection> -f data/03_verify_data.sql
```

- `02_generate_data.sql` sets the row count with `SET N_ROWS = ...` (default 500M, about 55 GB). Use 10M for a smoke test.
- Loading 500M rows on LARGE costs roughly 1 credit; the script resizes the warehouse back to XSMALL and suspends it at the end.
- The first attempt with 100M rows (11 GB, 416 partitions) was too small: see [Findings so far](#findings-so-far).
- QAS requires Enterprise edition. The warehouse is created with QAS off so the baseline can run first.

## Experiment

Warehouse: `PERF_LAB_QAS_WH` resized to XSMALL for all phases. The warehouse is suspended and resumed before every query, and each query runs 3 times: run 1 is cold (empty local disk cache), runs 2-3 are warm. The result cache is off.

| Query | Shape | Expectation |
|---|---|---|
| `q1_point_lookup` | `WHERE session_id = <one value>`, 1 row | Eligible: full scan, tiny result |
| `q2_filter_aggregate` | 4 selective filters + `COUNT`/`SUM`, a few hundred rows | Eligible |
| `q3_topn_aggregate` | `GROUP BY user_id` (high cardinality) + top 10 | Control: little or no benefit |
| `q4_payload_search` | `payload LIKE '%Zq9X%'`, wide column scan | Eligible |

Run in order, from `scripts/`:

| Script | Purpose |
|---|---|
| `01_baseline.sql` | QAS off: baseline timings |
| `02_check_eligibility.sql` | `SYSTEM$ESTIMATE_QUERY_ACCELERATION` for each query (save the JSON to `results/`) |
| `03_qas_enabled.sql` | QAS on with max scale factor 2, 8 and 16 |
| `04_collect_results.sql` | Elapsed time, bytes and partitions scanned, QAS columns (export CSV to `results/`) |
| `05_qas_cost.sql` | QAS serverless credits vs warehouse credits (run a few hours later; ACCOUNT_USAGE latency) |
| `99_cleanup.sql` | Disable QAS and suspend the warehouse |

Do not change the query text between scripts 01-03. The scripts are generated from one set of queries, so edit all three files together.

Notes:
- The baseline already scans the whole table (all partitions are scanned), so differences come from compute, not pruning.
- Check `partitions_scanned` in the baseline: a much lower value than `partitions_total` would mean some automatic optimization is helping the baseline.
- QAS timings vary with serverless capacity; repeat a phase if a run looks like an outlier.

## Findings so far

- **100M rows (11 GB, 416 partitions), SMALL warehouse:** `SYSTEM$ESTIMATE_QUERY_ACCELERATION` returned `ineligible` with `NO_LARGE_ENOUGH_SCAN` for `q1_point_lookup` (1.6 s, scanned 416/416 partitions, 1.56 GiB) and `q4_payload_search` (2.6 s). The table was fully scanned, so Optima did not help; the scan was simply too short for QAS. Raw JSON in [`results/100M_eligibility.md`](results/100M_eligibility.md). The table was then enlarged to 500M rows and the baseline moved to XSMALL.

## Results

| Scenario | Elapsed (s) | Bytes scanned | Partitions scanned/total | Notes |
|---|---|---|---|---|
| Baseline | | | | |
| After applying the technique | | | | |

## Conclusion

_When to use it, what it costs, caveats._

### Inspecting a single query right away

`SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY` lags by up to ~45 minutes. For one query straight after it ran, read its operator stats (use the query id from the Query History page or `LAST_QUERY_ID()`):

```sql
SELECT operator_type,
       operator_statistics:pruning:partitions_scanned::NUMBER AS partitions_scanned,
       operator_statistics:pruning:partitions_total::NUMBER   AS partitions_total,
       operator_statistics:io:bytes_scanned::NUMBER           AS bytes_scanned
FROM TABLE(GET_QUERY_OPERATOR_STATS('<query_id>'))
WHERE operator_type = 'TableScan';
```
