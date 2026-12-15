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
| Warehouse | `PERF_LAB_QAS_WH` (MEDIUM, auto-suspend 60 s, QAS off) |
| Table | `PERF_LAB.QAS.EVENTS`, 100M rows by default, not clustered |

`EVENTS` columns: `event_id` (unique), `event_ts` (random over 365 days), `user_id` (5M values), `session_id` (unique MD5, for point lookups), `event_type` (skewed: 70% view, 20% click, 6% add_to_cart, 3% purchase, 1% refund), `country` (20), `device` (4), `amount`, `payload` (120 random chars to add bytes).

Values are random and the table has no cluster key, so filters cannot prune micro-partitions. Data is deterministic (`HASH(n, salt)`), so reloading gives identical rows.

## How to run

Run the scripts in `data/` in order, from Snowsight or the CLI (adjust the connection name):

```bash
snow sql -c <connection> -f data/01_create_objects.sql
snow sql -c <connection> -f data/02_generate_data.sql
snow sql -c <connection> -f data/03_verify_data.sql
```

- `02_generate_data.sql` sets the row count with `SET N_ROWS = ...` (default 100M, about 11 GB). Use 10M for a smoke test.
- Loading 100M rows on the MEDIUM warehouse costs a few credits at most; the script suspends the warehouse at the end.
- QAS requires Enterprise edition. The warehouse is created with QAS off so the baseline can run first.

## Experiment

Warehouse: `PERF_LAB_QAS_WH` resized to SMALL for all phases. The warehouse is suspended and resumed before every query, and each query runs 3 times: run 1 is cold (empty local disk cache), runs 2-3 are warm. The result cache is off.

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
- The baseline already scans the whole table (416 of 416 partitions), so differences come from compute, not pruning.
- Check `partitions_scanned` in the baseline: a much lower value than `partitions_total` would mean some automatic optimization is helping the baseline.
- QAS timings vary with serverless capacity; repeat a phase if a run looks like an outlier.

## Results

| Scenario | Elapsed (s) | Bytes scanned | Partitions scanned/total | Notes |
|---|---|---|---|---|
| Baseline | | | | |
| After applying the technique | | | | |

## Conclusion

_When to use it, what it costs, caveats._
