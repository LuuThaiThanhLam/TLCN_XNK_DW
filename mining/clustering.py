from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd
from sklearn.cluster import KMeans
from sklearn.metrics import davies_bouldin_score, silhouette_score
from sklearn.preprocessing import StandardScaler

FEATURE_COLS = [
    "log_export_usd",
    "log_import_usd",
    "trade_balance_ratio",
    "weighted_gl",
    "log_diversity",
    "fta_count",
]


def _assign_cluster_labels(df: pd.DataFrame, k: int) -> dict[int, str]:
    """Assign meaningful Vietnamese strategic labels based on cluster centroids."""
    summary = (
        df.groupby("raw_cluster_id")[
            ["total_trade_usd", "trade_balance_ratio", "weighted_gl", "commodity_diversity", "fta_count"]
        ]
        .mean()
        .sort_values("total_trade_usd", ascending=False)
    )
    ordered_ids = list(summary.index)
    label_map: dict[int, str] = {}

    if k == 4:
        # Rank 0 (largest trade) -> strategic core; remaining 3 by balance & GL
        label_map[ordered_ids[0]] = "Nhóm 1 · Đối tác chiến lược chủ lực"
        rest = summary.loc[ordered_ids[1:]]
        # Highest surplus ratio -> Export surplus market
        surplus_id = rest["trade_balance_ratio"].idxmax()
        label_map[surplus_id] = "Nhóm 2 · Thị trường xuất siêu trọng điểm"
        rem2 = [cid for cid in ordered_ids[1:] if cid != surplus_id]
        # Between remaining 2, lower diversity/scale -> Niche/Emerging
        rem2_sorted = summary.loc[rem2].sort_values("total_trade_usd", ascending=False).index.tolist()
        if len(rem2_sorted) >= 2:
            if summary.loc[rem2_sorted[0], "trade_balance_ratio"] < 0:
                label_map[rem2_sorted[0]] = "Nhóm 3 · Đối tác cung ứng (nhập siêu)"
            else:
                label_map[rem2_sorted[0]] = "Nhóm 3 · Đối tác thương mại cân bằng"
            label_map[rem2_sorted[1]] = "Nhóm 4 · Thị trường xuất khẩu tiềm năng"
        elif len(rem2_sorted) == 1:
            label_map[rem2_sorted[0]] = "Nhóm 3 · Thị trường xuất khẩu tiềm năng"
    else:
        for rank, cid in enumerate(ordered_ids, start=1):
            avg_trade = float(summary.loc[cid, "total_trade_usd"])
            bal = float(summary.loc[cid, "trade_balance_ratio"])
            fta = float(summary.loc[cid, "fta_count"])
            if rank == 1:
                desc = "Đối tác chiến lược chủ lực"
            elif fta >= 4.0:
                desc = "Đối tác hội nhập nhiều FTA"
            elif bal < -0.15:
                desc = "Đối tác cung ứng (nhập siêu)"
            elif abs(bal) <= 0.20:
                desc = "Đối tác thương mại cân bằng"
            elif avg_trade >= 1e9:
                desc = "Thị trường xuất siêu trọng điểm"
            else:
                desc = "Thị trường xuất khẩu tiềm năng"
            label_map[cid] = f"Nhóm {rank} · {desc}"
    return label_map


def run_kmeans_evaluation(
    df: pd.DataFrame,
    k_range: range = range(2, 8),
    selected_k: int | None = None,
    results_dir: Path | None = None,
) -> tuple[pd.DataFrame, dict[str, Any]]:
    scaler = StandardScaler()
    X = scaler.fit_transform(df[FEATURE_COLS].values)

    eval_rows: list[dict[str, Any]] = []
    models: dict[int, tuple[KMeans, np.ndarray]] = {}

    for k in k_range:
        km = KMeans(n_clusters=k, random_state=42, n_init=20, max_iter=500)
        labels = km.fit_predict(X)
        sil = float(silhouette_score(X, labels))
        dbi = float(davies_bouldin_score(X, labels))
        eval_rows.append({
            "k": k,
            "inertia": round(float(km.inertia_), 2),
            "silhouette_score": round(sil, 4),
            "davies_bouldin_score": round(dbi, 4),
        })
        models[k] = (km, labels)

    if selected_k is None:
        # Prefer best silhouette among k in [3..6] for actionable strategic segmentation
        candidates = [r for r in eval_rows if 3 <= r["k"] <= 6]
        best_row = max(candidates, key=lambda r: r["silhouette_score"])
        selected_k = int(best_row["k"])

    chosen_km, chosen_labels = models[selected_k]
    chosen_eval = next(r for r in eval_rows if r["k"] == selected_k)

    out_df = df.copy()
    out_df["raw_cluster_id"] = chosen_labels
    label_map = _assign_cluster_labels(out_df, selected_k)

    # Remap cluster_id 1..k ordered by average total_trade_usd descending
    order_rank = (
        out_df.groupby("raw_cluster_id")["total_trade_usd"]
        .mean()
        .sort_values(ascending=False)
        .index.tolist()
    )
    id_remap = {raw_id: idx + 1 for idx, raw_id in enumerate(order_rank)}
    out_df["cluster_id"] = out_df["raw_cluster_id"].map(id_remap)
    out_df["cluster_label"] = out_df["raw_cluster_id"].map(label_map)

    cluster_profiles = (
        out_df.groupby(["cluster_id", "cluster_label"])
        .agg(
            partner_year_count=("partner_code_comtrade", "count"),
            avg_export_musd=("export_usd", lambda s: round(float(s.mean()) / 1e6, 2)),
            avg_import_musd=("import_usd", lambda s: round(float(s.mean()) / 1e6, 2)),
            avg_balance_ratio=("trade_balance_ratio", lambda s: round(float(s.mean()), 4)),
            avg_grubel_lloyd=("weighted_gl", lambda s: round(float(s.mean()), 4)),
            avg_diversity=("commodity_diversity", lambda s: round(float(s.mean()), 1)),
            avg_fta_count=("fta_count", lambda s: round(float(s.mean()), 2)),
        )
        .reset_index()
        .to_dict(orient="records")
    )

    report = {
        "algorithm": "KMeans",
        "feature_columns": FEATURE_COLS,
        "sample_count": int(len(out_df)),
        "selected_k": selected_k,
        "selected_metrics": chosen_eval,
        "hyperparams": {"n_clusters": selected_k, "random_state": 42, "n_init": 20, "scaler": "StandardScaler"},
        "k_sweep_evaluation": eval_rows,
        "cluster_profiles": cluster_profiles,
    }

    if results_dir is not None:
        results_dir.mkdir(parents=True, exist_ok=True)
        (results_dir / "clustering_evaluation.json").write_text(
            json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8"
        )
        md_lines = [
            "# Đánh giá Mô hình Gom cụm Đối tác Thương mại (K-Means)",
            "",
            f"- **Số quan sát (đối tác × năm):** {report['sample_count']:,}",
            f"- **Đặc trưng:** `{', '.join(FEATURE_COLS)}`",
            f"- **Số cụm tối ưu chọn:** `k = {selected_k}` (Silhouette = **{chosen_eval['silhouette_score']}**, Davies-Bouldin = **{chosen_eval['davies_bouldin_score']}**)",
            "",
            "## 1. Bảng so sánh Elbow (Inertia), Silhouette & Davies–Bouldin theo k",
            "| k | Inertia (SSE) | Silhouette Score (↑ tốt) | Davies–Bouldin (↓ tốt) |",
            "|---:|---:|---:|---:|",
        ]
        for r in eval_rows:
            mark = " **" if r["k"] == selected_k else ""
            md_lines.append(
                f"| {r['k']}{mark} | {r['inertia']:,.2f} | {r['silhouette_score']} | {r['davies_bouldin_score']} |"
            )
        md_lines.extend([
            "",
            "## 2. Đặc trưng trung bình từng cụm",
            "| Cụm | Nhãn chiến lược | Số dòng | XK TB (M USD) | NK TB (M USD) | Tỷ số cán cân | GL TB | Số HS6 TB | Số FTA TB |",
            "|---:|---|---:|---:|---:|---:|---:|---:|---:|",
        ])
        for p in cluster_profiles:
            md_lines.append(
                f"| {p['cluster_id']} | {p['cluster_label']} | {p['partner_year_count']} | "
                f"{p['avg_export_musd']:,.2f} | {p['avg_import_musd']:,.2f} | {p['avg_balance_ratio']} | "
                f"{p['avg_grubel_lloyd']} | {p['avg_diversity']} | {p['avg_fta_count']} |"
            )
        (results_dir / "clustering_evaluation.md").write_text("\n".join(md_lines), encoding="utf-8")

    return out_df, report
