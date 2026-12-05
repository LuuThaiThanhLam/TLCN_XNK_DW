# Đánh giá Mô hình Gom cụm Đối tác Thương mại (K-Means)

- **Số quan sát (đối tác × năm):** 873
- **Đặc trưng:** `log_export_usd, log_import_usd, trade_balance_ratio, weighted_gl, log_diversity, fta_count`
- **Số cụm tối ưu chọn:** `k = 6` (Silhouette = **0.337**, Davies-Bouldin = **1.0218**)

## 1. Bảng so sánh Elbow (Inertia), Silhouette & Davies–Bouldin theo k
| k | Inertia (SSE) | Silhouette Score (↑ tốt) | Davies–Bouldin (↓ tốt) |
|---:|---:|---:|---:|
| 2 | 3,567.47 | 0.2999 | 1.3068 |
| 3 | 2,911.77 | 0.2728 | 1.3435 |
| 4 | 2,320.48 | 0.3 | 1.1809 |
| 5 | 1,898.01 | 0.3369 | 1.0844 |
| 6 ** | 1,634.00 | 0.337 | 1.0218 |
| 7 | 1,411.38 | 0.3508 | 0.8882 |

## 2. Đặc trưng trung bình từng cụm
| Cụm | Nhãn chiến lược | Số dòng | XK TB (M USD) | NK TB (M USD) | Tỷ số cán cân | GL TB | Số HS6 TB | Số FTA TB |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 1 | Cụm 1 · Nhóm đối tác quy mô bậc 1 (cân bằng) | 84 | 18,234.28 | 20,285.27 | -0.0118 | 0.4897 | 3283.5 | 1.64 |
| 2 | Cụm 2 · Nhóm đối tác quy mô bậc 2 (cân bằng) | 81 | 2,769.46 | 3,695.53 | -0.0333 | 0.4681 | 1907.2 | 8.33 |
| 3 | Cụm 3 · Nhóm đối tác quy mô bậc 3 (xuất siêu) | 190 | 2,722.77 | 710.97 | 0.5372 | 0.253 | 1418.3 | 0.97 |
| 4 | Cụm 4 · Nhóm đối tác quy mô bậc 4 (nhập siêu) | 144 | 125.22 | 773.21 | -0.5997 | 0.1092 | 316.2 | 0.15 |
| 5 | Cụm 5 · Nhóm đối tác quy mô bậc 5 (cân bằng) | 160 | 384.27 | 381.69 | 0.0758 | 0.5391 | 493.7 | 0.53 |
| 6 | Cụm 6 · Nhóm đối tác quy mô bậc 6 (xuất siêu) | 214 | 229.92 | 30.96 | 0.685 | 0.145 | 312.2 | 0.35 |