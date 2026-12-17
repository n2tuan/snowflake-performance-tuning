# Query Acceleration Service (QAS)

> Status: 🟢 Done: timings, per-query and billed credits, and a comparison with SMALL and MEDIUM warehouses (one run each)

Measure how much QAS speeds up queries with a large scan and a selective filter, and what it costs in serverless credits.

- **Edition required:** Enterprise or higher

**Full summary of the results:** [`results/SUMMARY.md`](results/SUMMARY.md)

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
| `06_busy_warehouse_cost.sql` | Billed credits without suspending between queries, one warehouse per setting (part 2 at least 3 hours later) |
| `07_bigger_warehouse_cost.sql` | Same test on SMALL and MEDIUM without QAS; part 2 lists all settings of 06 and 07 |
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

Average credits per query with a suspend/resume before every query, from `QUERY_ATTRIBUTION_HISTORY` in `05_qas_cost.sql` ([`results/cost_per_query.csv`](results/cost_per_query.csv); the `q1_point_lookup` and `q4_payload_search` rows there are from an earlier experiment).

| Query | Baseline | SF 2 | SF 4 | SF 8 |
|---|---|---|---|---|
| `q1_comment_search` | 0.0452 | 0.0451 | 0.0408 | 0.0395 |
| `q2_filter_aggregate` | 0.0362 | 0.0352 | 0.0343 | 0.0350 |

### Billed credits (warehouse not suspended between queries)

The main cost measurement. From `06_busy_warehouse_cost.sql` and `07_bigger_warehouse_cost.sql` ([`results/busy_warehouse_cost.csv`](results/busy_warehouse_cost.csv)): q1 and q2, three rounds back to back (6 queries) on one warehouse per setting. QAS settings are XSMALL. Credits come from the metering views.

| Setting | Total elapsed (s) | Speedup | Warehouse credits | QAS credits | Total credits | vs XSMALL, QAS off |
|---|---|---|---|---|---|---|
| XSMALL, QAS off | 572.0 | 1.0x | 0.2419 | 0.0000 | 0.2419 | |
| SMALL, QAS off | 291.4 | 2.0x | 0.2408 | 0.0000 | 0.2408 | 0% |
| XSMALL, SF 2 | 255.8 | 2.2x | 0.1028 | 0.1347 | 0.2375 | -2% |
| XSMALL, SF 4 | 157.8 | 3.6x | 0.0623 | 0.1557 | 0.2179 | -10% |
| MEDIUM, QAS off | 146.3 | 3.9x | 0.2550 | 0.0000 | 0.2550 | +5% |
| XSMALL, SF 8 | 104.8 | 5.5x | 0.0428 | 0.1775 | 0.2203 | -9% |

The lab warehouses are **generation 2** (Gen2), which bills at a higher rate than the 1 credit/hour of a Gen1 XSMALL; that fits warehouse credits being 1.4-1.5 times `elapsed / 3600` in every row.

Notes:

1. q1 reports `query_acceleration_bytes_scanned = 0` in every phase, yet its warehouse-scanned bytes fell from 59 GB to 12 GB and it was charged 0.023-0.030 QAS credits per query. QAS worked; that column just did not record it. For q2 the two byte columns add up to about the baseline scan (32.8 + 52.9 = 85.7 GB vs 85.9 GB).
2. The `qas_upper_limit_sf` column of the summary CSV is Snowflake's own estimate of the useful maximum scale factor for that query (it varies between runs), not the value configured on the warehouse, so it is not in the table.
3. The eligibility JSON for q1 and q2 was not saved. q1 was `eligible` in the earlier probe.
4. A third query, a `l_partkey` point lookup, was dropped from the experiment: its scan is too short to say anything about QAS (ineligible in the estimate, timings dominated by noise). The raw CSVs still contain its rows.

## Conclusion

Verdicts from the billed test (6 queries, Gen2, one run per setting):

| Verdict | Setting | Numbers | Why |
|---|---|---|---|
| Fastest | XSMALL, SF 8 | 105 s, 0.2203 credits | 5.5x faster than XSMALL without QAS |
| Cheapest | XSMALL, SF 4 | 158 s, 0.2179 credits | Only 1% below SF 8, so effectively a tie |
| Most efficient (lowest credits × seconds) | XSMALL, SF 8 | 23 credit-seconds | SF 4: 34, MEDIUM: 37, XSMALL without QAS: 138 |
| Best balance | XSMALL, SF 8 | 105 s, 0.2203 credits | Fastest, at about 1% above the cheapest |
| Best without QAS | SMALL or MEDIUM | 291 s / 0.2408, 146 s / 0.2550 | SMALL if cost matters, MEDIUM if speed matters |
| Worst choice | XSMALL, QAS off | 572 s, 0.2419 credits | Slowest, and no cheaper than SMALL |

- **Big, scan-bound queries benefit a lot.** On XSMALL, q1 and q2 (about 60-86 GB scanned, about 95 s without QAS) dropped to about 37 s at scale factor 2, 27 s at 4 and 20 s at 8. For q1 that matches `SYSTEM$ESTIMATE_QUERY_ACCELERATION` (41 / 27 / 18 s).
- **Best setting here: SF 8.** In the billed test it costs about the same as SF 4 (1% more) and takes 34% less time, and it is 2.4 times faster than SF 2 for 7% fewer credits. The scale factor is a ceiling, not a fixed charge. Values above 8 were not tested.
- **QAS was not more expensive.** For the same 6 queries it billed 2-10% fewer credits than QAS off while running 2.2-5.5x faster. The per-query attribution points the same way. This was measured once, and the 2% at SF 2 is too small to tell apart from noise.
- **Short queries are out of scope.** The earlier probes marked queries running a few seconds to 37 s on XSMALL as ineligible.
- **For this workload, QAS beat a bigger warehouse.** XSMALL with SF 8 took 28% less time than MEDIUM and billed 14% fewer credits. SF 2 was 12% faster than SMALL for about the same credits. SF 4 was 8% slower than MEDIUM but 15% cheaper. SMALL and MEDIUM scaled almost linearly, so they cost about the same as XSMALL.
- **Limits of that comparison.** QAS only speeds up eligible queries, while a bigger warehouse speeds up everything, so a mixed workload may come out differently. LARGE was not tested.
- **Caveats.** Gen2 warehouses only: Gen1 has a different rate and speed, so the cost comparison may not hold there. One account, one day, 3 runs per cell, a shared sample table, result cache off. Treat the numbers as indicative, not as a benchmark.
