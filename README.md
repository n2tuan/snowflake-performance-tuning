# Snowflake Performance Tuning Lab

Nơi thử nghiệm và ghi lại kết quả các kỹ thuật tuning hiệu năng trên Snowflake.
Mỗi kỹ thuật là một thư mục con độc lập, gồm **data test**, **script chạy** và **kết quả**.

## Cấu trúc

```
techniques/
├── 01-clustering/
├── 02-multi-cluster-warehouse/
├── 03-query-acceleration-service/
├── 04-search-optimization-service/
├── 05-warehouse-sizing/
├── 06-materialized-views/
└── _template/                 # copy để thêm kỹ thuật mới
    ├── README.md              # mục tiêu, giả thuyết, cách chạy, kết quả, kết luận
    ├── data/                  # script sinh / dữ liệu test
    ├── scripts/               # script chạy thử nghiệm (01_*, 02_*, ...)
    └── results/               # số liệu thô, query profile, ghi chú
```

## Tiến độ

| # | Kỹ thuật | Trạng thái |
|---|---|---|
| 01 | [Clustering](techniques/01-clustering/) | ⬜ |
| 02 | [Multi-cluster Warehouse](techniques/02-multi-cluster-warehouse/) | ⬜ |
| 03 | [Query Acceleration Service](techniques/03-query-acceleration-service/) | ⬜ |
| 04 | [Search Optimization Service](techniques/04-search-optimization-service/) | ⬜ |
| 05 | [Warehouse Sizing](techniques/05-warehouse-sizing/) | ⬜ |
| 06 | [Materialized Views](techniques/06-materialized-views/) | ⬜ |

Ý tưởng bổ sung: caching (result/local disk), spilling, join/pruning, dynamic tables, cloning, ...

## Thêm kỹ thuật mới

```bash
cp -r techniques/_template techniques/07-ten-ky-thuat
```

## Quy ước

- Dữ liệu test sinh bằng SQL (`GENERATOR`) hoặc `SNOWFLAKE_SAMPLE_DATA`, **không commit file dữ liệu lớn**.
- Dùng database/warehouse riêng cho lab (ví dụ `PERF_LAB`) để dễ dọn dẹp và theo dõi credit.
- Tắt result cache khi đo: `ALTER SESSION SET USE_CACHED_RESULT = FALSE;`
- Lưu `query_id` của mỗi lần đo vào `results/` để đối chiếu Query Profile.
- Credentials để trong `.env` (đã gitignore), xem `.env.example`.
