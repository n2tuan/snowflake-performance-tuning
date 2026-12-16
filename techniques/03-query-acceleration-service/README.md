# Query Acceleration Service (QAS)

> Status: 🟡 In progress (scripts rewritten for the sample data, not yet run)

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

There is no `data/` folder and no database or schema to create: the experiment reads the shared, read-only sample data `SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000` and `TPCH_SF100`, so nothing is loaded and no storage is used. Only a dedicated warehouse is created, because QAS is enabled per warehouse.

## Experiment

Warehouse `PERF_LAB_QAS_WH`, XSMALL for every phase. The warehouse is suspended and resumed before every query and each query runs 3 times: run 1 is cold (empty local disk cache), runs 2-3 are warm. The result cache is off.

| Query | Shape | Expectation |
|---|---|---|
| `q1_comment_search` | `l_comment LIKE '%zqx%'` on SF1000, tiny result | Eligible (probe: 105 s, est. 16 s at SF 10) |
| `q2_filter_aggregate` | `l_comment LIKE` + 2 numeric filters, `GROUP BY l_shipmode` on SF1000 | Probably eligible |
| `q3_point_lookup` | `l_partkey = 1234567` on SF1000 (about 15 s) | Control: short scan, probe said ineligible (`OTHER`) |
| `q4_groupby_topn` | `GROUP BY l_suppkey` + top 10 on SF100 | Control: high-cardinality aggregate |

Run in order, from Snowsight or the CLI (`snow sql -f scripts/<file>`):

| Script | Purpose |
|---|---|
| `00_setup.sql` | Create the warehouse `PERF_LAB_QAS_WH`; check the sample data is visible |
| `01_baseline.sql` | QAS off: baseline timings (several minutes of XSMALL time) |
| `02_check_eligibility.sql` | `SYSTEM$ESTIMATE_QUERY_ACCELERATION` for each query (save the JSON to `results/`) |
| `03_qas_enabled.sql` | QAS on with max scale factor 2, 4 and 8 (estimates say 10 is the useful upper limit) |
| `04_collect_results.sql` | Elapsed time, bytes and partitions scanned, QAS columns (needs ACCOUNTADMIN; `ACCOUNT_USAGE` lags up to ~45 min) |
| `05_qas_cost.sql` | QAS serverless credits vs warehouse credits (run a few hours later) |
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

| Query | Baseline cold (s) | Baseline warm (s) | SF 2 (s) | SF 4 (s) | SF 8 (s) | QAS scanned (GB) | Notes |
|---|---|---|---|---|---|---|---|
| `q1_comment_search` | | | | | | | |
| `q2_filter_aggregate` | | | | | | | |
| `q3_point_lookup` | | | | | | | |
| `q4_groupby_topn` | | | | | | | |

## Conclusion

_When to use it, what it costs, caveats._
