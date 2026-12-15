# Snowflake Performance Tuning Lab

A place to test performance tuning techniques on Snowflake and record the results.
Each technique is an independent subfolder with its own **test data**, **scripts** and **results**.

## Structure

```
techniques/
├── 01-clustering/
├── 02-multi-cluster-warehouse/
├── 03-query-acceleration-service/
├── 04-search-optimization-service/
├── 05-warehouse-sizing/
├── 06-materialized-views/
└── _template/                 # copy this to add a new technique
    ├── README.md              # goal, hypothesis, how to run, results, conclusion
    ├── data/                  # scripts that generate the test data
    ├── scripts/               # experiment scripts (01_*, 02_*, ...)
    └── results/               # raw numbers, query profiles, notes
```

## Progress

| # | Technique | Status |
|---|---|---|
| 01 | [Clustering](techniques/01-clustering/) | ⬜ |
| 02 | [Multi-cluster Warehouse](techniques/02-multi-cluster-warehouse/) | ⬜ |
| 03 | [Query Acceleration Service](techniques/03-query-acceleration-service/) | ⬜ |
| 04 | [Search Optimization Service](techniques/04-search-optimization-service/) | ⬜ |
| 05 | [Warehouse Sizing](techniques/05-warehouse-sizing/) | ⬜ |
| 06 | [Materialized Views](techniques/06-materialized-views/) | ⬜ |

More ideas: caching (result / local disk), spilling, joins and pruning, dynamic tables, cloning, ...

## Adding a technique

```bash
cp -r techniques/_template techniques/07-technique-name
```

## Conventions

- Generate test data with SQL (`GENERATOR`) or use `SNOWFLAKE_SAMPLE_DATA`. **Do not commit large data files.**
- Use a dedicated database and warehouse for the lab (for example `PERF_LAB`) so cleanup and credit tracking stay simple.
- Disable the result cache when measuring: `ALTER SESSION SET USE_CACHED_RESULT = FALSE;`
- Record the `query_id` of every measured run in `results/` so you can match it to the Query Profile.
- Keep credentials in `.env` (git-ignored); see `.env.example`.
