# Multi-cluster Warehouse

> Trạng thái: ⬜ Chưa làm

Kiểm tra khả năng xử lý concurrency: queue time và số cluster khi nhiều query chạy đồng thời (MIN/MAX_CLUSTER_COUNT, scaling policy Standard vs Economy).

- **Yêu cầu edition:** Enterprise trở lên

## Mục tiêu

_Muốn kiểm chứng điều gì?_

## Giả thuyết

_Kỳ vọng kết quả thế nào, dựa trên cơ sở nào?_

## Cấu trúc

| Thư mục | Nội dung |
|---|---|
| [`data/`](data/) | Script/dữ liệu test (ưu tiên sinh bằng SQL `GENERATOR`, không commit file lớn) |
| [`scripts/`](scripts/) | Script chạy thử nghiệm, đánh số theo thứ tự chạy (`01_...`, `02_...`) |
| [`results/`](results/) | Kết quả: số liệu thô (csv/json), ảnh query profile, ghi chú |

## Cách chạy

_Điền khi triển khai._

## Kết quả

| Kịch bản | Elapsed (s) | Bytes scanned | Partitions scanned/total | Ghi chú |
|---|---|---|---|---|
| Baseline | | | | |
| Sau khi áp dụng | | | | |

## Kết luận

_Khi nào nên dùng, chi phí đi kèm, lưu ý._
