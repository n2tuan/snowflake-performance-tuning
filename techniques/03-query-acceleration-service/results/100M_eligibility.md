# Eligibility check on the 100M-row table (SMALL warehouse, QAS off)

Table: `PERF_LAB.QAS.EVENTS`, 100,000,000 rows, 11.08 GB, 416 micro-partitions (both `user_id` and `event_ts`: average_depth 416, average_overlaps 415, i.e. no pruning possible).

## q1_point_lookup

Query id `01c91365-040e-24e0-0033-ee630083214a`. TableScan: 416 / 416 partitions, 1,678,593,568 bytes scanned.

```json
{
  "estimatedQueryTimes": {},
  "ineligibleReason": "NO_LARGE_ENOUGH_SCAN",
  "originalQueryTime": 1.589,
  "queryUUID": "01c91365-040e-24e0-0033-ee630083214a",
  "status": "ineligible",
  "upperLimitScaleFactor": 0
}
```

## q4_payload_search

```json
{
  "estimatedQueryTimes": {},
  "ineligibleReason": "NO_LARGE_ENOUGH_SCAN",
  "originalQueryTime": 2.626,
  "queryUUID": "01c91368-040e-2137-0033-ee63008272b6",
  "status": "ineligible",
  "upperLimitScaleFactor": 0
}
```

## Conclusion

Both queries scan the whole table but finish in under 3 seconds, which is too short for QAS. Repeat on a larger table (500M rows) with an XSMALL warehouse.
