# Eligibility probes: when does QAS accept a query?

`SYSTEM$ESTIMATE_QUERY_ACCELERATION` on an XSMALL warehouse (SMALL for the first two rows), QAS off, cold start.
Snowflake does not publish the threshold for a "large enough" scan, so this was found by trying. Conclusion:
queries that run for about 15-40 s are not eligible; one that ran 105 s was.

| # | Table | Query | Run time | Result |
|---|---|---|---|---|
| 1 | `EVENTS` 100M rows (11 GB, 416 partitions), SMALL | `q1` point lookup on `session_id` | 1.6 s | ineligible, `NO_LARGE_ENOUGH_SCAN` |
| 2 | same | `q4` `LIKE` on `payload` | 2.6 s | ineligible, `NO_LARGE_ENOUGH_SCAN` |
| 3 | `EVENTS` 500M rows (~55 GB, 1984 partitions), XSMALL | `q4` `LIKE` on `payload` | 36.8 s | ineligible, `NO_LARGE_ENOUGH_SCAN` |
| 4 | same | `q2`, `q3` | not recorded | ineligible, `NO_LARGE_ENOUGH_SCAN` (JSON not saved) |
| 5 | `TPCH_SF100.LINEITEM` ~600M rows | `WHERE l_partkey = 1234567` | not recorded | ineligible, scan not large enough (JSON not saved) |
| 6 | `TPCH_SF1000.LINEITEM` ~6B rows | `WHERE l_partkey = 1234567` | 15.1 s | ineligible, `OTHER` |
| 7 | `TPCH_SF1000.LINEITEM` ~6B rows | `WHERE l_comment LIKE '%zqx%'` | 105.4 s | **eligible** |

`EVENTS` was a self-generated table with random, unclustered columns (`average_depth` equal to the partition count
for both `event_ts` and `user_id`, so no pruning was possible). Even a full 55 GB scan was not enough.
The experiment therefore moved to the shared sample data and the `EVENTS` generation scripts were removed.

## Row 6: `TPCH_SF1000`, `l_partkey` lookup

```json
{
  "estimatedQueryTimes": {},
  "ineligibleReason": "OTHER",
  "originalQueryTime": 15.123,
  "queryUUID": "01c91371-040e-1b5e-0033-ee630082e212",
  "status": "ineligible",
  "upperLimitScaleFactor": 0
}
```

## Row 7: `TPCH_SF1000`, `l_comment` search

```json
{
  "estimatedQueryTimes": {
    "1": 58,
    "10": 16,
    "2": 41,
    "4": 27,
    "8": 18
  },
  "ineligibleReason": null,
  "originalQueryTime": 105.444,
  "queryUUID": "01c91373-040e-24e0-0033-ee6300832196",
  "status": "eligible",
  "upperLimitScaleFactor": 10
}
```

Estimated speedup at scale factor 10: 105 s to 16 s (about 6.5x). These are Snowflake's estimates, to be compared
with the measured times from `scripts/03_qas_enabled.sql`.

## Row 3: `EVENTS` 500M rows, `q4`

```json
{
  "estimatedQueryTimes": {},
  "ineligibleReason": "NO_LARGE_ENOUGH_SCAN",
  "originalQueryTime": 36.796,
  "queryUUID": "01c9136c-040e-26fe-0033-ee630083d0e2",
  "status": "ineligible",
  "upperLimitScaleFactor": 0
}
```
