# Đề Cương Báo Cáo Tiểu Luận Chuyên Ngành (8 Chương)

- **Phần mở đầu** *(5 trang)*: Tính cấp thiết, Mục tiêu, Đối tượng & Phạm vi, Phương pháp, Các công trình liên quan (kèm 2 khóa luận khoa CNTT HCMUTE), Bố cục.
- **Chương 1. Tổng quan về đề tài và nghiệp vụ xuất nhập khẩu** *(4 trang)*
- **Chương 2. Cơ sở lý thuyết về kho dữ liệu và khai thác kho dữ liệu** *(12 trang)*: Inmon vs. Kimball, Mô hình đa chiều & SCD2/Role-playing/Bridge, ETL/ELT, OLAP & Phần mở rộng SQL, Chỉ số thương mại (GL, HHI), Hệ hỗ trợ ra quyết định (3 phân hệ, Simon, CRISP-DM).
- **Chương 3. Khảo sát nguồn dữ liệu và phân tích yêu cầu** *(11 trang)*: 6 nguồn dữ liệu, chiến lược mở rộng toàn bộ HS6, 10 câu hỏi nghiệp vụ (`CH1`–`CH10`) & Ma trận truy vết.
- **Chương 4. Thiết kế kho dữ liệu đa chiều** *(24 trang — Chương trọng tâm)*: Kiến trúc 6 tầng, Vòng lặp khép kín, Ma trận Bus (`5 Fact × 13 Dim`), Thiết kế 13 Dim + `bridge_partner_fta` + 5 Fact, Phân loại tính cộng gộp & SCD2 thật.
- **Chương 5. Hiện thực hệ thống và quy trình tích hợp dữ liệu** *(12 trang)*: Trích xuất 6 nguồn (2 API key + checkpoint), Streaming MinIO → PostgreSQL `raw.*`, dbt Core, Điều phối 4 DAG Airflow.
- **Chương 6. Phân tích đa chiều trên kho dữ liệu** *(9 trang)*: Phần mở rộng SQL (`ROLLUP`, `CUBE`, `GROUPING SETS`, Pivot, Window), Minh họa 6 thao tác OLAP, Phân tích mô tả, Bộ chỉ số (GL, HHI, mùa vụ), Phân tích chẩn đoán (thuế MFN–AHS, Vị thế giá Pink Sheet, Đối chiếu gương & Hải quan).
- **Chương 7. Hỗ trợ ra quyết định trên kho dữ liệu** *(8 trang)*: 3 phân hệ DSS, Mô hình gom cụm K-Means (`k = 6`, ghi ngược qua `mining_raw`), Mô hình chấm điểm hấp dẫn thị trường & cảnh báo sớm, Ánh xạ 4 giai đoạn Simon, 5 Dashboard (`DB1`–`DB5`).
- **Chương 8. Kiểm thử, thực nghiệm và đánh giá hệ thống** *(11 trang)*: 123 kiểm thử dbt, Benchmark 3 phương án lưu trữ & đối chiếu tương đương kết quả, Đánh giá Silhouette/Davies–Bouldin & độ nhạy trọng số, Đối chiếu ma trận truy vết `CH1`–`CH10`, Hạn chế.
- **Kết luận và hướng phát triển · Tài liệu tham khảo · Phụ lục A–E**
