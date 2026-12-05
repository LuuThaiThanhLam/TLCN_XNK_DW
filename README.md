# TLCN_DW_XNK — Kho Dữ Liệu Hỗ Trợ Phân Tích & Ra Quyết Định Xuất Nhập Khẩu Hàng Hóa Việt Nam (2015–2024)

Hệ thống Kho dữ liệu (Data Warehouse) và Hỗ trợ ra quyết định (DSS) mã nguồn mở hoàn chỉnh theo kiến trúc **Modern Data Stack 6 tầng**, đóng gói qua Docker Compose:

- **Tầng 1 — Điều phối (Orchestration):** Apache Airflow 2.10 (`dag_01` → `dag_04`)
- **Tầng 2 — Lưu trữ thô (Landing & Raw):** MinIO (S3-compatible + SHA-256 manifest) + PostgreSQL `raw.*` & `mining_raw`
- **Tầng 3 — Kho dữ liệu trung tâm (Core DWH & Marts):** PostgreSQL 16 + dbt Core 1.8 (**5 bảng sự kiện · 13 bảng chiều · 1 bảng cầu nối · 10 bảng mart**)
- **Tầng 4 — Phân hệ Mô hình & Vòng lặp khép kín:** Python + `scikit-learn` (K-Means CRISP-DM → `mining_raw.cluster_output` → dbt `fact_partner_segment` + `mart_market_attractiveness`)
- **Tầng 5 — Phân tích OLAP hướng cột:** ClickHouse 24.8 (`MergeTree`, đồng bộ 29/29 bảng) + Phần mở rộng SQL (`ROLLUP`, `CUBE`, `GROUPING SETS`, `PIVOT`, Window Functions)
- **Tầng 6 — Trực quan hóa BI (Serving Layer):** Metabase v0.55 (**5 Dashboard DB1–DB5** giải đáp CH1–CH10)

---

## Quy mô dữ liệu & Mô hình Đa chiều (P0)

| Thành phần | Quy mô thực tế | Ghi chú kiểm chứng |
| :--- | :--- | :--- |
| **Nguồn dữ liệu** | **6 nguồn** (5 API + tham chiếu) + **9 seeds** | UN Comtrade (toàn bộ 6.027 HS6 × 164 đối tác), WITS TRAINS, WB WDI, WB Pink Sheet, 17 FTA VN, Tổng cục Hải quan |
| **Dữ liệu thô (`raw.*`)** | **16.247.619 dòng** (~4,37 GB) | Xác thực SHA-256 100% từ MinIO |
| **`core_dwh.fact_trade`** | **16.226.955 dòng** | Nạp `incremental` 2015–2024 (`7.350.342` VN + `8.876.613` Mirror, gồm `1.032.574` dòng 2024) |
| **4 Bảng sự kiện còn lại** | `fact_commodity_price` (8.282), `fact_macro_indicator` (4.741), `fact_tariff_rate` (2.490), `fact_partner_segment` (873) | Đủ 5/5 Fact, có `audit_key` |
| **13 Chiều & 1 Cầu nối** | 13 `dim_*` + `bridge_partner_fta` (133 liên kết) | Sửa 4 lỗi mô hình hóa: `bridge_partner_fta` (`allocation_factor`), `dim_unit_of_measure`, `dim_reporter`, SCD2 thật (`1900-01-01`) |
| **10 Bảng Mart** | 7 mart nền tảng + `mart_trade_indices`, `mart_price_position`, `mart_market_attractiveness` | Phục vụ 5 Dashboard & CH1–CH10 |
| **Kiểm thử dbt** | **123/123 tests PASS** | Bao gồm kiểm thử chống đếm trùng bridge, SCD2 không chồng lấn, Anchor 2023/2024 |

---

## Khởi chạy nhanh

```powershell
docker compose up -d
```

- **Airflow UI:** `http://localhost:8080` (`admin` / `admin`) — `dag_01` → `dag_02` → `dag_03` → `dag_04`
- **Metabase BI:** `http://localhost:3000` — 5 Dashboard (`DB1`–`DB5`) trong collection `TLCN_DW_XNK`
- **ClickHouse Play:** `http://localhost:8123/play` (`olap_user` / `olap_secret_change_me`, DB `olap_xnk`)
- **MinIO Console:** `http://localhost:9001` (`minioadmin` / `minioadmin_change_me`)
