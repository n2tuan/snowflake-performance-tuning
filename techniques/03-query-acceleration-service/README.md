# Query Acceleration Service (QAS)

> Status: 🟢 Timings and per-query credits collected (2026-12-16); comparison with a bigger warehouse not run

Measure how much QAS speeds up queries with a large scan and a selective filter, and what it costs in serverless credits.

- **Edition required:** Enterprise or higher

## Goal

Check whether QAS shortens queries that scan a large table but return few rows, how the max scale factor changes the result, and what it costs.

## Hypothesis

On a small warehouse, a selective filter on an unclustered column scans most of the table. QAS offloads part of that scan to serverless compute, so the query should get faster on the same warehouse size. Short scans, or queries that need a high-cardinality aggregation, should gain little or be reported ineligible.

## Findings so far

QAS only accepts queries with a large enough scan, and Snowflake does not publish the threshold. A self-generated table (100M and 500M rows, up to 55 GB) was **not** large enough: queries running 1.6 to 37 s on XSMALL were all `ineligible`. A heavy scan of `TPCH_SF1000.LINEITEM` (6B rows, 105 s on XSMALL) was `eligible`, with estimated times of 58 / 41 / 27 / 18 / 16 s at scale factors 1 / 2 / 4 / 8 / 10. Rule of thumb from these probes: the query must run for well over a minute on the warehouse. Details and raw JSON: [`results/eligibility_probes.md`](results/eligibility_probes.md).

## Layout

| Folder | Contents |
|---|---|
| [`scripts/`](scripts/) | Experiment scripts, numbered in run order |
| [`results/`](results/) | Eligibility probes and (after the runs) CSV exports and notes |

There is no `data/` folder and no database or schema to create: the experiment reads one shared, read-only sample table, `SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM` (about 6B rows), so nothing is loaded and no storage is used. Only a dedicated warehouse is created, because QAS is enabled per warehouse.

## Experiment

Warehouse `PERF_LAB_QAS_WH`, XSMALL for every phase. The warehouse is suspended and resumed before every query and each query runs 3 times: run 1 is cold (empty local disk cache), runs 2-3 are warm. The result cache is off.

| Query | Shape | Expectation |
|---|---|---|
| `q1_comment_search` | `l_comment LIKE '%zqx%'` on SF1000, tiny result | Eligible (probe: 105 s, est. 16 s at SF 10) |
| `q2_filter_aggregate` | `l_comment LIKE` + 2 numeric filters, `GROUP BY l_shipmode` on SF1000 | Probably eligible |

Run in order, from Snowsight or the CLI (`snow sql -f scripts/<file>`):

| Script | Purpose |
|---|---|
| `00_setup.sql` | Create the warehouse `PERF_LAB_QAS_WH`; check the sample data is visible |
| `01_baseline.sql` | QAS off: baseline timings (several minutes of XSMALL time) |
| `02_check_eligibility.sql` | `SYSTEM$ESTIMATE_QUERY_ACCELERATION` for each query (save the JSON to `results/`) |
| `03_qas_enabled.sql` | QAS on with max scale factor 2, 4 and 8 (estimates say 10 is the useful upper limit) |
| `04_collect_results.sql` | Elapsed time, bytes and partitions scanned, QAS columns (needs ACCOUNTADMIN; `ACCOUNT_USAGE` lags up to ~45 min) |
| `05_qas_cost.sql` | QAS serverless credits vs warehouse credits, in total and per query and phase (run a few hours later) |
| `06_busy_warehouse_cost.sql` | Billed credits without suspending between queries, one warehouse per setting (not run yet; part 2 at least 3 hours later) |
| `99_cleanup.sql` | Disable QAS and suspend the warehouse |

The query text in `01`, `02` and `03` must stay identical, so edit all three together.

Rough cost (estimate, not measured): about 1-2 credits of XSMALL time for the whole run, plus the QAS serverless credits, which scale with the scale factor and run time.

To inspect one query right after it ran (the `ACCOUNT_USAGE` view lags), read its operator stats:

```sql
SELECT operator_type,
       operator_statistics:pruning:partitions_scanned::NUMBER AS partitions_scanned,
       operator_statistics:pruning:partitions_total::NUMBER   AS partitions_total,
       operator_statistics:io:bytes_scanned::NUMBER           AS bytes_scanned
FROM TABLE(GET_QUERY_OPERATOR_STATS('<query_id>'))
WHERE operator_type = 'TableScan';
```

## Results

Elapsed seconds on XSMALL. Baseline is QAS off; SF 2 / 4 / 8 are the max scale factor. Each cell is the median of the warm runs (runs 2-3), with the cold run (run 1) in parentheses. Source: [`results/summary.csv`](results/summary.csv), from `04_collect_results.sql`.

| Query | Baseline | SF 2 | SF 4 | SF 8 | Warehouse-scanned GB (base / 2 / 4 / 8) | QAS-scanned GB (2 / 4 / 8) |
|---|---|---|---|---|---|---|
| `q1_comment_search` | 95.2 (102.8) | 38.9 (44.3) | 26.6 (30.4) | 20.4 (17.6) | 59.4 / 24.5 / 16.8 / 11.6 | 0 / 0 / 0 (see note 1) |
| `q2_filter_aggregate` | 90.5 (98.8) | 35.5 (37.2) | 27.6 (29.5) | 19.3 (18.3) | 85.9 / 32.8 / 22.6 / 14.7 | 52.9 / 66.0 / 71.0 |

Speedup vs baseline (warm medians):

| Query | SF 2 | SF 4 | SF 8 |
|---|---|---|---|
| `q1_comment_search` | 2.4x | 3.6x | 4.7x |
| `q2_filter_aggregate` | 2.5x | 3.3x | 4.7x |

### Cost per query

Average credits per query, from `05_qas_cost.sql` ([`results/cost_per_query.csv`](results/cost_per_query.csv); the `q1_point_lookup` and `q4_payload_search` rows there are from an earlier experiment). Two views, because they disagree:

- **Attributed**: `QUERY_ATTRIBUTION_HISTORY`, warehouse credits plus QAS credits.
- **Run time**: QAS credits plus `average elapsed / 3600` × 1 credit/hour (XSMALL), computed here. It ignores idle time and the 60 s minimum billed on each resume.

| Query | View | Baseline | SF 2 | SF 4 | SF 8 |
|---|---|---|---|---|---|
| `q1_comment_search` | attributed | 0.0452 | 0.0451 | 0.0408 | 0.0395 |
| `q1_comment_search` | run time | 0.0272 | 0.0344 | 0.0352 | 0.0350 |
| `q2_filter_aggregate` | attributed | 0.0362 | 0.0352 | 0.0343 | 0.0350 |
| `q2_filter_aggregate` | run time | 0.0259 | 0.0305 | 0.0322 | 0.0323 |

The attributed warehouse credits are 1.4-1.7 times higher than run time would explain for q1 and q2 at baseline (and far higher for the queries of a few seconds in the earlier experiment), probably because of the suspend/resume before every query.

Notes:

1. q1 reports `query_acceleration_bytes_scanned = 0` in every phase, yet its warehouse-scanned bytes fell from 59 GB to 12 GB and it was charged 0.023-0.030 QAS credits per query. QAS worked; that column just did not record it. For q2 the two byte columns add up to about the baseline scan (32.8 + 52.9 = 85.7 GB vs 85.9 GB).
2. The `qas_upper_limit_sf` column of the summary CSV is Snowflake's own estimate of the useful maximum scale factor for that query (it varies between runs), not the value configured on the warehouse, so it is not in the table.
3. The eligibility JSON for q1 and q2 was not saved. q1 was `eligible` in the earlier probe.
4. A third query, a `l_partkey` point lookup, was dropped from the experiment: its scan is too short to say anything about QAS (ineligible in the estimate, timings dominated by noise). The raw CSVs still contain its rows.

## Conclusion

- **Big, scan-bound queries benefit a lot.** On XSMALL, q1 and q2 (about 60-86 GB scanned, about 95 s without QAS) dropped to about 37 s at scale factor 2, 27 s at 4 and 20 s at 8. For q1 that matches `SYSTEM$ESTIMATE_QUERY_ACCELERATION` (41 / 27 / 18 s).
- **Best setting here: SF 8.** Total cost per query for q1 and q2 is nearly flat across SF 2, 4 and 8 (within about 13% in either view), while SF 8 is about twice as fast as SF 2. The scale factor is a ceiling, not a fixed charge. SF 4 is the more cautious choice; values above 8 were not tested.
- **Cheaper or dearer than no QAS depends on how you count.** Attributed credits say q1 and q2 cost the same or up to 13% less with QAS. On run time alone they cost about 20-30% more. Either way, the 4.7x speedup at SF 8 costs less than 0.01 extra credits per query.
- **Short queries are out of scope.** The earlier probes marked queries running a few seconds to 37 s on XSMALL as ineligible.
- **Not tested: a bigger warehouse.** Run q1 and q2 on SMALL and MEDIUM without QAS to see whether it reaches the same speed for fewer credits.
- **Caveats.** One account, one day, 3 runs per cell, a shared sample table, result cache off. Treat the numbers as indicative, not as a benchmark.
