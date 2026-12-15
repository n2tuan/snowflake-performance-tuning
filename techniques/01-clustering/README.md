# Clustering (Clustering Key / Automatic Clustering)

> Status: ⬜ Not started

Measure how much partition pruning improves when a large table is clustered on the columns that queries filter by.

- **Edition required:** Standard (Automatic Clustering consumes serverless credits)

## Goal

_What do we want to verify?_

## Hypothesis

_What result do we expect, and why?_

## Layout

| Folder | Contents |
|---|---|
| [`data/`](data/) | Test data scripts (prefer generating with SQL `GENERATOR`; do not commit large files) |
| [`scripts/`](scripts/) | Experiment scripts, numbered in run order (`01_...`, `02_...`) |
| [`results/`](results/) | Results: raw numbers (csv/json), query profile screenshots, notes |

## How to run

_Fill in when the experiment is implemented._

## Results

| Scenario | Elapsed (s) | Bytes scanned | Partitions scanned/total | Notes |
|---|---|---|---|---|
| Baseline | | | | |
| After applying the technique | | | | |

## Conclusion

_When to use it, what it costs, caveats._
