# Hướng dẫn cấu hình & tài liệu 5 Dashboard Metabase BI (Tầng 6)

> **Vai trò trong đồ án `TLCN_DW_XNK`:** Metabase BI (`v0.55.12.2`) là tầng khai thác và trực quan hóa đầu-cuối, kết nối song song tới **PostgreSQL 16** (Serving Layer `mart.*`, `core_dwh.*`, `staging.*`) và **ClickHouse 24.8** (Columnar OLAP `olap_xnk.*`), giải quyết trọn vẹn **10 câu hỏi nghiệp vụ (CH1–CH10)** cùng **bài toán Hỗ trợ Ra quyết định (DSS)**.

---

## 1. Kết nối cơ sở dữ liệu trên Metabase (`http://127.0.0.1:3000` hoặc `http://localhost:3000`)

*(Vì Metabase chạy bên trong mạng Docker `dwh_net`, ô **Host** dùng tên service `postgres` và `clickhouse`, không dùng `localhost`. Trên Windows, nếu `localhost:3000` bị reset kết nối IPv6 sau khi khởi động lại Docker, truy cập bằng `http://127.0.0.1:3000`.)*

### Kết nối 1: PostgreSQL 16 (Serving Layer & Core DWH)
- **Database type:** `PostgreSQL`
- **Display name:** `TLCN DWH - PostgreSQL (Mart)`
- **Host:** `postgres`
- **Port:** `5432`
- **Database name:** `tlcn_dwh`
- **Username:** `dwh_admin`
- **Password:** giá trị `POSTGRES_PASSWORD` trong [.env](../.env)

### Kết nối 2: ClickHouse 24.8 (Columnar OLAP)
- **Database type:** `ClickHouse` (driver tích hợp sẵn trong Metabase `v0.55.12.2`)
- **Display name:** `TLCN DWH - ClickHouse (OLAP)`
- **Host:** `clickhouse`
- **Port:** `8123`
- **Database name:** `olap_xnk`
- **Username:** `olap_user`
- **Password:** giá trị `CLICKHOUSE_PASSWORD` trong [.env](../.env)

---

## 2. Tổng quan Collection `TLCN_DW_XNK` — 5 Dashboard & 19 Biểu đồ/Bảng

Tất cả **5 Dashboard** và **19 Question/Card** được lưu trong Collection **`TLCN_DW_XNK`**:

| Mã | Tên Dashboard trên Metabase | URL | Câu hỏi | Số biểu đồ |
|---|---|---|---|---:|
| **DB1** | `DB1: Tổng quan thương mại (CH1, CH2)` | `/dashboard/6` | CH1, CH2 | 3 |
| **DB2** | `DB2: Cơ cấu và năng lực cạnh tranh (CH3, CH4, CH6)` | `/dashboard/7` | CH3, CH4, CH6 | 5 |
| **DB3** | `DB3: Thuế quan và hiệp định thương mại (CH7)` | `/dashboard/8` | CH7 | 2 |
| **DB4** | `DB4: Đối chiếu số liệu và vị thế giá (CH5, CH8)` | `/dashboard/9` | CH5, CH8 | 5 |
| **DB5** | `DB5: Phân nhóm thị trường và bảng điểm (CH9, CH10)` | `/dashboard/10` | CH9, CH10 | 4 |

---

## 3. Chi tiết từng Dashboard và câu truy vấn SQL

### DB1: Tổng quan thương mại (CH1, CH2) — `/dashboard/6`

#### Card 1.1 — Kim ngạch Xuất khẩu & Nhập khẩu Việt Nam (2015–2023)
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `line`
```sql
SELECT
  calendar_year::text AS "Năm",
  ROUND(SUM(export_value_usd) / 1e9, 2) AS "Xuất khẩu (tỷ USD)",
  ROUND(SUM(import_value_usd) / 1e9, 2) AS "Nhập khẩu (tỷ USD)",
  ROUND(SUM(trade_balance_usd) / 1e9, 2) AS "Cán cân (tỷ USD)"
FROM mart.mart_trade_balance
WHERE calendar_year BETWEEN 2015 AND 2023
GROUP BY calendar_year
ORDER BY calendar_year;
```

#### Card 1.2 — Top 10 Đối tác Cán cân thương mại ròng lớn nhất năm 2023
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `row`
```sql
SELECT
  partner_name AS "Đối tác",
  ROUND(trade_balance_usd / 1e9, 2) AS "Cán cân ròng (tỷ USD)"
FROM mart.mart_trade_balance
WHERE calendar_year = 2023
  AND partner_name IS NOT NULL
ORDER BY trade_balance_usd DESC
LIMIT 10;
```

#### Card 1.3 — Cơ cấu kim ngạch theo 8 Nhóm hàng năm 2023
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `row`
```sql
SELECT
  commodity_group AS "Nhóm hàng",
  ROUND(SUM(total_value_usd) / 1e9, 2) AS "Kim ngạch (tỷ USD)"
FROM mart.mart_trade_summary_yearly
WHERE calendar_year = 2023
GROUP BY commodity_group
ORDER BY SUM(total_value_usd) DESC;
```

---

### DB2: Cơ cấu và năng lực cạnh tranh (CH3, CH4, CH6) — `/dashboard/7`

#### Card 2.1 — Chỉ số tập trung thị trường HHI & CR-4 theo năm
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `combo`
```sql
SELECT
  calendar_year::text AS "Năm",
  MAX(CASE WHEN flow_name = 'Xuất khẩu' THEN hhi_index END) AS "HHI Xuất khẩu",
  MAX(CASE WHEN flow_name = 'Nhập khẩu' THEN hhi_index END) AS "HHI Nhập khẩu",
  ROUND(MAX(CASE WHEN flow_name = 'Xuất khẩu' THEN cr4_pct END), 2) AS "CR-4 Xuất khẩu (%)",
  ROUND(MAX(CASE WHEN flow_name = 'Nhập khẩu' THEN cr4_pct END), 2) AS "CR-4 Nhập khẩu (%)"
FROM mart.mart_market_concentration
GROUP BY calendar_year
ORDER BY calendar_year;
```

#### Card 2.2 — Chỉ số thương mại nội ngành Grubel-Lloyd theo nhóm hàng (2023)
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `row`
```sql
SELECT
  commodity_group AS "Nhóm hàng",
  ROUND(AVG(grubel_lloyd_index)::numeric, 4) AS "Chỉ số Grubel-Lloyd (GL)"
FROM mart.mart_trade_indices
WHERE calendar_year = 2023
  AND grubel_lloyd_index IS NOT NULL
GROUP BY commodity_group
ORDER BY AVG(grubel_lloyd_index) DESC;
```

#### Card 2.3 — Chu kỳ mùa vụ 12 tháng Xuất khẩu & Nhập khẩu
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `line`
```sql
SELECT
  month AS "Tháng",
  ROUND(MAX(CASE WHEN flow_name = 'Xuất khẩu' THEN seasonal_index_pct END), 2) AS "Xuất khẩu (%)",
  ROUND(MAX(CASE WHEN flow_name = 'Nhập khẩu' THEN seasonal_index_pct END), 2) AS "Nhập khẩu (%)"
FROM mart.mart_seasonality_monthly
GROUP BY month
ORDER BY month;
```

#### Card 2.4 — Chỉ số tập trung Sản phẩm (HHI Sản phẩm XK vs NK)
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `line`
```sql
SELECT
  calendar_year AS "Năm",
  ROUND(AVG(export_product_hhi), 1) AS "HHI Sản phẩm XK",
  ROUND(AVG(import_product_hhi), 1) AS "HHI Sản phẩm NK"
FROM mart.mart_trade_indices
GROUP BY calendar_year
ORDER BY calendar_year;
```

#### Card 2.5 — Tác động Tết Nguyên đán đến kim ngạch tháng 1–2
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `bar`
```sql
SELECT
  CASE WHEN dd.is_lunar_new_year_month THEN 'Tháng có Tết Nguyên đán' ELSE 'Tháng 1-2 không Tết' END AS "Phân loại tháng",
  ROUND(AVG(m.monthly_val) / 1e9, 2) AS "Kim ngạch TB (Tỷ USD)"
FROM (
  SELECT f.date_key, SUM(f.primary_value_usd) AS monthly_val
  FROM core_dwh.fact_trade f
  JOIN core_dwh.dim_partner dp ON dp.partner_key = f.partner_key
  WHERE f.perspective_key = 1 AND dp.is_aggregate = FALSE
  GROUP BY f.date_key
) m
JOIN core_dwh.dim_date dd ON dd.date_key = m.date_key
WHERE dd.month IN (1, 2) AND dd.granularity = 'MONTH'
GROUP BY 1;
```

---

### DB3: Thuế quan và hiệp định thương mại (CH7) — `/dashboard/8`

*(Lưu ý quy tắc mô hình hóa: khi tổng hợp theo `mart_tariff_weighted` có liên kết `bridge_partner_fta`, bắt buộc nhân `allocation_factor` để chống đếm trùng đối tác tham gia nhiều FTA.)*

#### Card 3.1 — Thuế suất bình quân gia quyền MFN vs. Ưu đãi AHS theo năm
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `bar`
```sql
SELECT
  calendar_year::text AS "Năm",
  ROUND(SUM(CASE WHEN tariff_type_code = 'MFN' THEN weighted_avg_tariff_pct * allocation_factor * total_tariff_lines END)
      / NULLIF(SUM(CASE WHEN tariff_type_code = 'MFN' THEN allocation_factor * total_tariff_lines END), 0), 2) AS "Thuế MFN (%)",
  ROUND(SUM(CASE WHEN tariff_type_code = 'PREF' THEN weighted_avg_tariff_pct * allocation_factor * total_tariff_lines END)
      / NULLIF(SUM(CASE WHEN tariff_type_code = 'PREF' THEN allocation_factor * total_tariff_lines END), 0), 2) AS "Thuế Ưu đãi AHS (%)"
FROM mart.mart_tariff_weighted
GROUP BY calendar_year
ORDER BY calendar_year;
```

#### Card 3.2 — Chênh lệch thuế MFN vs. PREF theo Hiệp định FTA
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `bar`
```sql
SELECT
  fta_code AS "Hiệp định FTA",
  ROUND(SUM(CASE WHEN tariff_type_code = 'MFN' THEN weighted_avg_tariff_pct * allocation_factor * total_tariff_lines END)
      / NULLIF(SUM(CASE WHEN tariff_type_code = 'MFN' THEN allocation_factor * total_tariff_lines END), 0), 2) AS "Thuế MFN (%)",
  ROUND(SUM(CASE WHEN tariff_type_code = 'PREF' THEN weighted_avg_tariff_pct * allocation_factor * total_tariff_lines END)
      / NULLIF(SUM(CASE WHEN tariff_type_code = 'PREF' THEN allocation_factor * total_tariff_lines END), 0), 2) AS "Thuế Ưu đãi PREF (%)"
FROM mart.mart_tariff_weighted
WHERE fta_code != 'NONE'
GROUP BY fta_code
HAVING SUM(CASE WHEN tariff_type_code = 'PREF' THEN allocation_factor * total_tariff_lines END) > 0
ORDER BY "Thuế MFN (%)" DESC;
```

---

### DB4: Đối chiếu số liệu và vị thế giá (CH5, CH8) — `/dashboard/9`

#### Card 4.1 — Phục hồi dữ liệu gương theo năm (2015–2024)
- **Nguồn:** `TLCN DWH - ClickHouse (OLAP)` · **Loại biểu đồ:** `bar` (Stacked)
```sql
SELECT
  toString(calendar_year) AS "Năm",
  data_source_flag AS "Nguồn dữ liệu",
  count() AS "Số dòng dữ liệu"
FROM olap_xnk.mart_trade_reconciliation
WHERE calendar_year BETWEEN 2015 AND 2024
GROUP BY calendar_year, data_source_flag
ORDER BY calendar_year, data_source_flag;
```

#### Card 4.2 — So sánh Đơn giá XK VN vs. Giá thế giới Pink Sheet (2023)
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `bar`
```sql
SELECT
  hs_desc_vi AS "Mặt hàng",
  ROUND(AVG(vn_unit_price_usd_per_kg), 2) AS "Đơn giá XK VN (USD/kg)",
  ROUND(AVG(world_price_usd_per_kg), 2) AS "Giá thế giới Pink Sheet (USD/kg)"
FROM mart.mart_price_position
WHERE calendar_year = 2023
GROUP BY hs_desc_vi
ORDER BY AVG(vn_unit_price_usd_per_kg) DESC
LIMIT 12;
```

#### Card 4.3 — Đối chiếu XNK Việt Nam & Vĩ mô GDP Đối tác (Top 12 năm 2023)
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `combo`
```sql
SELECT
  partner_name AS "Đối tác",
  ROUND(total_trade_usd / 1e9, 2) AS "Kim ngạch XNK VN (tỷ USD)",
  ROUND(vn_trade_to_partner_gdp_pct, 2) AS "Tỷ trọng XNK / GDP đối tác (%)"
FROM mart.mart_trade_macro_yearly
WHERE calendar_year = 2023
  AND gdp_usd > 0
ORDER BY total_trade_usd DESC
LIMIT 12;
```

#### Card 4.4 — Đối chiếu Tổng cục Hải quan VN vs. UN Comtrade (2015–2024)
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `bar` (Grouped)
```sql
WITH com AS (
  SELECT calendar_year, ROUND(SUM(export_value_usd) / 1e9, 2) AS comtrade_exp_busd
  FROM mart.mart_trade_balance
  GROUP BY calendar_year
)
SELECT
  c.year AS "Năm",
  c.export_billion_usd AS "Tổng cục Hải quan XK (Tỷ USD)",
  COALESCE(com.comtrade_exp_busd, 0) AS "UN Comtrade VN XK (Tỷ USD)"
FROM staging.ref_vn_customs_annual c
LEFT JOIN com ON com.calendar_year = c.year
ORDER BY c.year;
```

#### Card 4.5 — Phân bố 5 mức độ lệch dữ liệu gương (`discrepancy_level`)
- **Nguồn:** `TLCN DWH - ClickHouse (OLAP)` · **Loại biểu đồ:** `bar`
```sql
SELECT
  discrepancy_level AS "Mức độ lệch",
  count() AS "Số ô dữ liệu"
FROM olap_xnk.mart_trade_reconciliation
GROUP BY discrepancy_level
ORDER BY count() DESC;
```

---

### DB5: Phân nhóm thị trường và bảng điểm (CH9, CH10) — `/dashboard/10`

#### Card 5.1 — Phân bố 6 cụm đối tác chiến lược K-Means năm 2023
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `combo`
```sql
SELECT
  s.cluster_label AS "Cụm chiến lược",
  COUNT(*) AS "Số lượng đối tác",
  ROUND(AVG(COALESCE(b.export_value_usd, 0) + COALESCE(b.import_value_usd, 0)) / 1e9, 2) AS "Kim ngạch TB (tỷ USD)"
FROM core_dwh.fact_partner_segment s
LEFT JOIN mart.mart_trade_balance b
  ON s.partner_key = b.partner_key AND s.calendar_year = b.calendar_year
WHERE s.calendar_year = 2023
GROUP BY s.cluster_label
ORDER BY "Số lượng đối tác" DESC;
```

#### Card 5.2 — Top 15 Thị trường hấp dẫn nhất năm 2023
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `table`
```sql
SELECT
  market_rank AS "Hạng",
  partner_name AS "Đối tác",
  ROUND(attractiveness_score, 2) AS "Điểm hấp dẫn",
  cluster_label AS "Phân cụm K-Means",
  early_warning_flag AS "Cảnh báo sớm",
  ROUND(total_trade_usd / 1e9, 2) AS "Kim ngạch 2023 (tỷ USD)"
FROM mart.mart_market_attractiveness
WHERE calendar_year = 2023
ORDER BY market_rank ASC
LIMIT 15;
```

#### Card 5.3 — Phân bố Cảnh báo sớm Rủi ro Thị trường (2023)
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `bar`
```sql
SELECT
  early_warning_flag AS "Loại cảnh báo",
  COUNT(*) AS "Số thị trường",
  ROUND(SUM(total_trade_usd) / 1e9, 2) AS "Tổng kim ngạch (Tỷ USD)"
FROM mart.mart_market_attractiveness
WHERE calendar_year = 2023
GROUP BY early_warning_flag
ORDER BY COUNT(*) DESC;
```

#### Card 5.4 — Danh sách Thị trường đang bị Cảnh báo rủi ro (2023)
- **Nguồn:** `TLCN DWH - PostgreSQL (Mart)` · **Loại biểu đồ:** `table`
```sql
SELECT
  market_rank AS "Hạng",
  partner_name AS "Đối tác",
  ROUND(total_trade_usd / 1e9, 2) AS "Kim ngạch (Tỷ USD)",
  yoy_growth_pct AS "Tăng trưởng YoY (%)",
  fta_count AS "Số FTA",
  attractiveness_score AS "Điểm",
  early_warning_flag AS "Cảnh báo sớm"
FROM mart.mart_market_attractiveness
WHERE calendar_year = 2023 AND early_warning_flag <> 'ỔN ĐỊNH'
ORDER BY total_trade_usd DESC
LIMIT 15;
```
