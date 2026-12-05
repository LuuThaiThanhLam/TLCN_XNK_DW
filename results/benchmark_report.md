# Báo cáo Benchmark kiến trúc Data Warehouse mã nguồn mở (3 tầng)

- Thời điểm đo: `2026-12-02T02:35:42+00:00`
- So sánh 3 tầng: **PostgreSQL 16 Core (Fact Constellation Schema)** vs **PostgreSQL Partitioned + Materialized Views** vs **ClickHouse 24.8 Columnar OLAP**.

| Mã | Kịch bản | PG Core Warm (ms) | PG Part/MV Warm (ms) | ClickHouse Warm (ms) | Số dòng |
|:---:|---|---:|---:|---:|---:|
| **B1** | Annual Trade Rollup (Year x Region x Flow) | 9334.05 | 511.86 | 1397.32 | 108 |
| **B2** | Bilateral Trade Balance (All HS6 Scope) | 3684.63 | 1.68 | 834.83 | 873 |
| **B3** | Market Concentration Index (HHI & CR-4) | 2921.82 | 0.53 | 511.72 | 18 |
| **B4** | Partition Pruning Slice (Year = 2023 x Commodity) | 417.13 | 598.37 | 53.17 | 9344 |
| **B5** | 2024 Mirror Reconciliation & Coverage Aggregation | 109071.90 | 4391.23 | 167.70 | 1 |