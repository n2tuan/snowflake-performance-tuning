# Query Acceleration Service (QAS)

> Status: 🟡 Timings collected (2026-12-16); QAS credit cost (`05_qas_cost.sql`) not measured yet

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
| `q3_point_lookup` | `l_partkey = 1234567` on SF1000 (about 15 s) | Control: short scan, probe said ineligible (`OTHER`) |

Run in order, from Snowsight or the CLI (`snow sql -f scripts/<file>`):

| Script | Purpose |
|---|---|
| `00_setup.sql` | Create the warehouse `PERF_LAB_QAS_WH`; check the sample data is visible |
| `01_baseline.sql` | QAS off: baseline timings (several minutes of XSMALL time) |
| `02_check_eligibility.sql` | `SYSTEM$ESTIMATE_QUERY_ACCELERATION` for each query (save the JSON to `results/`) |
| `03_qas_enabled.sql` | QAS on with max scale factor 2, 4 and 8 (estimates say 10 is the useful upper limit) |
| `04_collect_results.sql` | Elapsed time, bytes and partitions scanned, QAS columns (needs ACCOUNTADMIN; `ACCOUNT_USAGE` lags up to ~45 min) |
| `05_qas_cost.sql` | QAS serverless credits vs warehouse credits, in total and per query and phase (run a few hours later) |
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
| `q3_point_lookup` | 14.0 (17.4) | 8.0 (7.3) | 8.7 (19.8) | 9.3 (4.8) | 21.1 / 13.1 / 12.2 / 12.0 | 7.7 / 0 / 0 (see note 2) |

Speedup vs baseline (warm medians):

| Query | SF 2 | SF 4 | SF 8 |
|---|---|---|---|
| `q1_comment_search` | 2.4x | 3.6x | 4.7x |
| `q2_filter_aggregate` | 2.5x | 3.3x | 4.7x |
| `q3_point_lookup` | 1.8x | 1.6x | 1.5x |

Notes:

1. q1 reports `query_acceleration_bytes_scanned = 0` in every phase, yet its warehouse-scanned bytes fell from 59 GB to 12 GB and its time fell with them. The remaining bytes were scanned somewhere else, so QAS clearly worked; the QAS column just did not record it for this query. For q2 the two columns add up to about the baseline scan (32.8 + 52.9 = 85.7 GB vs 85.9 GB), which is the pattern to expect.
2. q3 (the ineligible control) also got faster, including at SF 4 and SF 8 where it reports 0 QAS bytes. So part of its gain is not QAS: with 3 runs per cell and a 7-20 s query, treat q3 as inconclusive. The cold run of q3 at SF 4 (19.8 s) shows how noisy single runs are: a manual rerun of q3 at SF 4 gave 11 s cold and 7.8 s warm (one run each, not in the CSV), so 19.8 s was an outlier.
3. The `qas_upper_limit_sf` column of the CSV is Snowflake's own estimate of the useful maximum scale factor for that query (it varies between runs), not the value configured on the warehouse, so it is not in the table.
4. Eligibility estimates are in [`results/eligibility_estimates.md`](results/eligibility_estimates.md): q3 is `ineligible` (`OTHER`, 14.0 s), yet its SF 2 phase shows 7.7 GB scanned by QAS, so the estimate is a prediction, not a guarantee. The q1 and q2 JSON are not saved yet.
5. Not captured: the serverless credits.

## Conclusion

- **Big, scan-bound queries benefit a lot.** On an XSMALL warehouse, q1 and q2 (about 60-86 GB scanned, about 95 s without QAS) dropped to about 39 s at scale factor 2, 27 s at 4 and 20 s at 8. That matches the estimates from `SYSTEM$ESTIMATE_QUERY_ACCELERATION` (41 / 27 / 18 s for q1), so the estimate function is a reliable predictor.
- **Diminishing returns.** Going from SF 2 to SF 8 quadruples the serverless capacity allowed but only about doubles the speedup (2.4x to 4.7x). The cheaper settings are likely the better value, but that needs the credit numbers.
- **Short queries: no clear gain.** The earlier probes marked everything running a few seconds to 37 s on XSMALL as ineligible. The 14 s point lookup q3 is murkier: it was `OTHER` in the probe, yet its SF 2 phase reports 7.7 GB scanned by QAS, and it sped up even where no QAS bytes are reported (note 2). Eligibility for borderline queries is not stable, so check `02_check_eligibility.sql` output rather than assume.
- **Open: cost.** QAS bills serverless credits on top of the warehouse. Run `05_qas_cost.sql` a few hours after the experiment (the `ACCOUNT_USAGE` views lag) and add the credits here before concluding that QAS is cheaper than a bigger warehouse. Comparing against the same queries on SMALL or MEDIUM without QAS is the natural next test.
- **Caveats.** One account, one day, 3 runs per cell, a shared sample table, and the result cache off. Treat the numbers as indicative, not as a benchmark.
