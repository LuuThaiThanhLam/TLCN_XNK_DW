# Thiết kế Kiến trúc Hệ thống 6 Tầng (`TLCN_DW_XNK`)

## 1. Tổng quan Kiến trúc
Hệ thống áp dụng kiến trúc **Modern Data Stack 6 tầng** mã nguồn mở kết hợp **vòng lặp khép kín (Closed-Loop DWH–Mining–DSS)**:

1. **Điều phối (Apache Airflow 2.10):** 4 DAG (`dag_01_ingest_raw_to_minio`, `dag_02_dwh_elt_pipeline`, `dag_03_benchmark_and_audit`, `dag_04_mining_and_dss`).
2. **Landing & Raw (MinIO + PostgreSQL `raw.*` / `mining_raw`):** Lưu trữ dữ liệu thô kèm kiểm tra toàn vẹn SHA-256 và stream nạp `COPY FROM STDIN`.
3. **Core DWH & Marts (PostgreSQL 16 + dbt Core 1.8):** Lược đồ Chòm sao (**5 Fact · 13 Dim · 1 Bridge · 10 Mart**).
4. **Phân hệ Mô hình (Python + `scikit-learn`):** Gom cụm K-Means (`k = 6`, `Silhouette = 0,337`, `Davies–Bouldin = 1,0218`) ghi ra `mining_raw.cluster_output` để dbt dựng `fact_partner_segment`.
5. **OLAP Hướng cột (ClickHouse 24.8):** Engine `MergeTree`, phân vùng theo năm, đồng bộ 29/29 bảng (`28.954.453` tổng dòng).
6. **Serving & BI (Metabase v0.55):** 5 Dashboard (`DB1`–`DB5`) ánh xạ 1-1 tới 10 câu hỏi nghiệp vụ `CH1`–`CH10`.

## 2. Năm Luật Bất Di Bất Dịch (Data Warehouse Rules)
1. Mọi bảng sự kiện phải có `audit_key` trỏ về `dim_audit`.
2. Mọi bảng chiều SCD Type 2 (`dim_partner`, `dim_commodity`) phải đủ `valid_from`, `valid_to`, `is_current` và nối theo thời điểm phát sinh sự kiện.
3. Không cột mô tả nào nằm trong bảng sự kiện (`reporter_code` chuyển thành `reporter_key` trỏ `dim_reporter`).
4. Truy vấn qua `bridge_partner_fta` phải nhân `allocation_factor` để tránh đếm trùng đối tác thuộc nhiều hiệp định.
5. Python không `INSERT` thẳng vào `core_dwh` — kết quả khai phá đi qua `mining_raw` rồi để dbt dựng thành `fact_partner_segment`.
