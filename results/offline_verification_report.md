# Báo cáo Kiểm chứng Hệ thống — TLCN_DW_XNK (v2.0 — Đề cương P0)

- Thời điểm chạy: `2026-12-02T02:31:10+00:00`
- Kết luận tổng thể: **100% PASS**

## 1. Kiểm tra Tĩnh (Syntax, YAML, Thuật ngữ & Selftest)
- Python `py_compile`: **PASS** (0 lỗi)
- YAML / Docker Compose: **PASS** (0 lỗi)
- Quét sạch T-SQL / MSBI / lỗi thuật ngữ: **PASS** (0 phát hiện)
- CLI Extractors `--selftest`: **PASS** (0 lỗi)

## 2. Kiểm tra Cấu trúc Thành phần Hệ thống (5 Fact · 13 Dim · 1 Bridge · 10 Mart · 4 DAG)
| Mã | Hạng mục | Kỳ vọng | Thực tế | Kết quả |
|---|---|---:|---:|:---:|
| `S1_DIMS` | Số bảng chiều trong core_dwh/dimensions | 13 | 13 | **PASS** |
| `S2_BRIDGES` | Số bảng cầu nối trong core_dwh/bridges | 1 | 1 | **PASS** |
| `S3_FACTS` | Số bảng sự kiện (core_dwh/facts + mining) | 5 | 5 | **PASS** |
| `S4_MARTS` | Số bảng Mart trong models/marts | 10 | 10 | **PASS** |
| `S5_STAGING` | Số view Staging trong models/staging | 7 | 7 | **PASS** |
| `S6_SEEDS` | Số tập dữ liệu tham chiếu (seeds) | 9 | 9 | **PASS** |
| `S7_DAGS` | Số Airflow DAG điều phối | 4 | 4 | **PASS** |
