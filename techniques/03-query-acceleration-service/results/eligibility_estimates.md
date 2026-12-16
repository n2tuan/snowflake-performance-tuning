# Eligibility estimates (`02_check_eligibility.sql`)

`SYSTEM$ESTIMATE_QUERY_ACCELERATION(LAST_QUERY_ID())` run right after each query on `PERF_LAB_QAS_WH` (XSMALL, QAS off).

| Query | Status | Original time (s) | Reason | Upper limit scale factor |
|---|---|---|---|---|
| `q1_comment_search` | not saved | | | |
| `q2_filter_aggregate` | not saved | | | |
| `q3_point_lookup` | ineligible | 14.049 | `OTHER` | 0 |

## q3_point_lookup

```json
{
  "estimatedQueryTimes": {},
  "ineligibleReason": "OTHER",
  "originalQueryTime": 14.049,
  "queryUUID": "01c91972-040e-1b5e-0033-ee630082e52e",
  "status": "ineligible",
  "upperLimitScaleFactor": 0
}
```

Note: the estimate says ineligible, yet in the `qas:sf2` phase the same query reports 7.669 GB scanned by QAS (see [`summary.csv`](summary.csv)). The estimate is made with QAS off and is only a prediction, so a query near the threshold can still be accelerated.
