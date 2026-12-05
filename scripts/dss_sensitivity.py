from __future__ import annotations

import json
import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from ingestion.common import PROJECT_ROOT, get_pg_connection, load_config

BASE_SQL = """
SELECT
    calendar_year,
    partner_key,
    partner_name,
    attractiveness_score AS base_score,
    market_rank AS base_rank,
    total_trade_usd,
    yoy_growth_pct,
    fta_count,
    gdp_per_capita_usd
FROM mart.mart_market_attractiveness
WHERE calendar_year = 2023;
"""

SCENARIOS = {
    "Baseline (0.35, 0.25, 0.20, 0.20)": (0.35, 0.25, 0.20, 0.20),
    "Scale-Focused (0.50, 0.20, 0.15, 0.15)": (0.50, 0.20, 0.15, 0.15),
    "Growth-Focused (0.25, 0.40, 0.20, 0.15)": (0.25, 0.40, 0.20, 0.15),
    "FTA-Policy-Focused (0.25, 0.20, 0.40, 0.15)": (0.25, 0.20, 0.40, 0.15),
}


def run_sensitivity() -> dict:
    import numpy as np

    cfg = load_config()
    conn = get_pg_connection(cfg)
    try:
        df = pd.read_sql(BASE_SQL, conn)
    finally:
        conn.close()

    max_log_trade = np.log1p(df["total_trade_usd"].clip(lower=0)).max()
    max_gdp_pc = df["gdp_per_capita_usd"].fillna(0).max()

    df["s_scale"] = 100.0 * np.log1p(df["total_trade_usd"].clip(lower=0)) / max_log_trade
    df["s_growth"] = (50.0 + df["yoy_growth_pct"].fillna(0)).clip(0.0, 100.0)
    df["s_fta"] = np.where(df["fta_count"] > 0, (60.0 + df["fta_count"] * 10.0).clip(upper=100.0), 20.0)
    df["s_macro"] = np.where(df["gdp_per_capita_usd"].notna(), 100.0 * df["gdp_per_capita_usd"].fillna(0) / max_gdp_pc, 30.0)

    results = []
    for name, (w1, w2, w3, w4) in SCENARIOS.items():
        score = w1 * df["s_scale"] + w2 * df["s_growth"] + w3 * df["s_fta"] + w4 * df["s_macro"]
        spearman_r = float(score.corr(df["base_score"].astype(float), method="spearman"))
        top10 = set(df.assign(s=score).nlargest(10, "s")["partner_name"])
        base_top10 = set(df.nlargest(10, "base_score")["partner_name"])
        results.append({
            "scenario": name,
            "weights": {"scale": w1, "growth": w2, "fta": w3, "macro": w4},
            "spearman_corr_vs_baseline": round(spearman_r, 4),
            "top10_overlap_count": len(top10 & base_top10),
        })

    out = {"year": 2023, "partner_count": int(len(df)), "scenarios": results}
    out_path = PROJECT_ROOT / "results" / "dss_sensitivity_analysis.json"
    out_path.write_text(json.dumps(out, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(out, indent=2, ensure_ascii=False))
    return out


if __name__ == "__main__":
    run_sensitivity()
