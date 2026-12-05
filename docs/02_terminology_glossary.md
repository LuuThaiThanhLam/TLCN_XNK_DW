# Bảng Chuẩn Hóa Thuật Ngữ Chuyên Ngành Kho Dữ Liệu

| Thuật ngữ tiếng Việt chuẩn | Thuật ngữ tiếng Anh | Ghi chú áp dụng trong đồ án |
| :--- | :--- | :--- |
| Bảng sự kiện | Fact table | 5 bảng: `fact_trade`, `fact_tariff_rate`, `fact_macro_indicator`, `fact_commodity_price`, `fact_partner_segment` |
| Bảng chiều | Dimension table | 13 bảng chiều phù hợp (`dim_*`) |
| Mức độ chi tiết | Grain | Tháng × Đối tác × HS6 × Luồng × Góc nhìn × Quốc gia báo cáo × Đơn vị (`fact_trade`) |
| Chiều thay đổi chậm | Slowly Changing Dimension (SCD Type 2) | `dim_partner`, `dim_commodity` nối theo `valid_from <= event_ts < valid_to` |
| Chiều đóng vai | Role-playing dimension | `dim_reporter` dùng chung nguồn quốc gia với `dim_partner` |
| Bảng cầu nối / Hệ số phân bổ | Bridge table / Allocation factor | `bridge_partner_fta` giải quyết quan hệ N-N đối tác ↔ 17 FTA |
| Chiều phù hợp | Conformed dimension | Dùng chung để thực hiện `drill-across` giữa các bảng sự kiện |
| Luồng công việc tích hợp dữ liệu | Data integration workflow | 4 DAG trên Apache Airflow |
| Phần mở rộng SQL | SQL extensions | `ROLLUP`, `CUBE`, `GROUPING SETS`, `GROUPING()`, hàm cửa sổ |
| Bảng tổng hợp chéo | Pivot table | Ma trận đối tác × năm (`FILTER (WHERE ...)` / `sumIf`) |
| Hệ hỗ trợ ra quyết định | DSS (Decision Support System) | 3 phân hệ: Quản lý dữ liệu + Quản lý mô hình + Giao diện BI |
| Gom cụm | Clustering | K-Means đánh giá bằng Elbow, Silhouette, Davies–Bouldin |
| Kim ngạch | Trade value | Giá trị thương mại xuất nhập khẩu (USD) |
