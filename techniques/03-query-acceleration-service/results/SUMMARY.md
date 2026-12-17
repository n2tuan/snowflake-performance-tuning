# QAS experiment: summary of results

Measured 2026-12-15 to 2026-12-17 on Snowflake Gen2 warehouses.

**Bottom line: for large scan-bound queries, XSMALL with QAS at scale factor 8 was the fastest setting tested, at practically the lowest cost. It beat MEDIUM without QAS on both time and credits.**

## Setup

- Data: `SNOWFLAKE_SAMPLE_DATA.TPCH_SF1000.LINEITEM` (about 6B rows, shared and read-only).
- `q1_comment_search`: `l_comment LIKE '%zqx%'`, `COUNT` and `SUM`.
- `q2_filter_aggregate`: `l_comment LIKE '%furiously%express%'` plus two numeric filters, grouped by `l_shipmode`.
- Result cache off.

## 1. When does QAS accept a query?

From [`eligibility_probes.md`](eligibility_probes.md):

| Probe | Run time | Result |
|---|---|---|
| Self-generated table, 100M rows (11 GB) | 1.6-2.6 s | ineligible, `NO_LARGE_ENOUGH_SCAN` |
| Self-generated table, 500M rows (55 GB) | about 37 s | ineligible, `NO_LARGE_ENOUGH_SCAN` |
| `TPCH_SF1000` point lookup | 15 s | ineligible, `OTHER` |
| `TPCH_SF1000` `LIKE` search | 105 s | **eligible**, estimated 41 / 27 / 18 s at SF 2 / 4 / 8 |

Snowflake does not publish the threshold.

## 2. Time per query (XSMALL)

Median of the warm runs, in seconds. Source: [`summary.csv`](summary.csv).

| Query | QAS off | SF 2 | SF 4 | SF 8 |
|---|---|---|---|---|
| q1 | 95.2 | 38.9 | 26.6 | 20.4 |
| q2 | 90.5 | 35.5 | 27.6 | 19.3 |

Data scanned by the warehouse fell from 59 GB to 12 GB (q1) and from 86 GB to 15 GB (q2) at SF 8.

## 3. Credits per query, suspend/resume before every query

From `QUERY_ATTRIBUTION_HISTORY`. Source: [`cost_per_query.csv`](cost_per_query.csv).

| Query | QAS off | SF 2 | SF 4 | SF 8 |
|---|---|---|---|---|
| q1 | 0.0452 | 0.0451 | 0.0408 | 0.0395 |
| q2 | 0.0362 | 0.0352 | 0.0343 | 0.0350 |

## 4. Billed credits, QAS against bigger warehouses

The main comparison: 6 queries (q1 and q2, three rounds) back to back, one warehouse per setting, credits from the metering views. Source: [`busy_warehouse_cost.csv`](busy_warehouse_cost.csv).

| Setting | Time (s) | Speedup | Warehouse credits | QAS credits | Total credits |
|---|---|---|---|---|---|
| XSMALL, QAS off | 572.0 | 1.0x | 0.2419 | 0 | 0.2419 |
| SMALL, QAS off | 291.4 | 2.0x | 0.2408 | 0 | 0.2408 |
| XSMALL, SF 2 | 255.8 | 2.2x | 0.1028 | 0.1347 | 0.2375 |
| XSMALL, SF 4 | 157.8 | 3.6x | 0.0623 | 0.1557 | 0.2179 |
| MEDIUM, QAS off | 146.3 | 3.9x | 0.2550 | 0 | 0.2550 |
| XSMALL, SF 8 | 104.8 | 5.5x | 0.0428 | 0.1775 | 0.2203 |

XSMALL with QAS against the bigger warehouses (time / credits, negative is better):

| XSMALL setting | vs SMALL | vs MEDIUM |
|---|---|---|
| SF 2 | -12% / -1% | +75% / -7% |
| SF 4 | -46% / -10% | +8% / -15% |
| SF 8 | -64% / -9% | -28% / -14% |

## 5. Verdicts

| Verdict | Setting | Numbers |
|---|---|---|
| Fastest | XSMALL, SF 8 | 105 s |
| Cheapest | XSMALL, SF 4 | 0.2179 credits (SF 8 is 1% above: effectively a tie) |
| Most efficient (lowest credits × seconds) | XSMALL, SF 8 | 23 (SF 4: 34, MEDIUM: 37, QAS off: 138) |
| Best balance | XSMALL, SF 8 | 105 s, 0.2203 credits |
| Best without QAS | SMALL for cost, MEDIUM for speed | 291 s / 0.2408, 146 s / 0.2550 |
| Worst | XSMALL, QAS off | 572 s, no cheaper than SMALL |

## 6. When to use QAS

- **Use it** for occasional heavy queries that scan a lot and keep little, when you do not want a bigger warehouse for everything.
- **Do not rely on it** for short queries, or to speed up a whole mixed workload. A bigger warehouse speeds up every query; QAS only the eligible ones.
- **How to apply:** check `SYSTEM$ESTIMATE_QUERY_ACCELERATION`, enable QAS at scale factor 4 or 8, then measure billed credits on your own workload. The scale factor is a ceiling, not a fixed charge.

## 7. Measurement lessons

- `query_acceleration_bytes_scanned` was 0 for q1 although QAS credits were charged. Check credits, not only bytes.
- The eligibility estimate is a prediction: a point lookup reported ineligible was still charged QAS credits.
- Suspending before every query distorts the credits attributed to each query. Compare billed credits from the metering views, with one warehouse per setting.
- Do not convert run time to credits at 1 credit/hour on Gen2: billed warehouse credits were 1.4-1.5 times that.

## Limits

- One run per setting in the billed test, one account, two queries. Differences of a few percent in credits are not conclusive.
- Gen2 only. Gen1 has a different rate and speed.
- Not tested: LARGE, scale factors above 8, concurrent queries.
