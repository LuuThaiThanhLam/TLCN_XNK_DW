from __future__ import annotations

import pandas as pd

from ingestion.common import get_pg_connection, load_config

FEATURE_SQL = """
WITH gl_weighted AS (
    SELECT
        calendar_year,
        partner_key,
        SUM(grubel_lloyd_index * total_trade_usd) / NULLIF(SUM(total_trade_usd), 0) AS weighted_gl
    FROM mart.mart_trade_indices
    GROUP BY calendar_year, partner_key
),
fta_cnt AS (
    SELECT partner_key, COUNT(*)::INTEGER AS fta_count
    FROM core_dwh.bridge_partner_fta
    GROUP BY partner_key
)
SELECT
    tb.calendar_year,
    dp.code_comtrade AS partner_code_comtrade,
    dp.partner_name,
    COALESCE(tb.export_value_usd, 0)::DOUBLE PRECISION AS export_usd,
    COALESCE(tb.import_value_usd, 0)::DOUBLE PRECISION AS import_usd,
    (COALESCE(tb.export_value_usd, 0) + COALESCE(tb.import_value_usd, 0))::DOUBLE PRECISION AS total_trade_usd,
    COALESCE(tb.commodity_diversity, 0)::INTEGER AS commodity_diversity,
    COALESCE(gl.weighted_gl, 0.0)::DOUBLE PRECISION AS weighted_gl,
    COALESCE(fc.fta_count, 0)::INTEGER AS fta_count
FROM mart.mart_trade_balance tb
JOIN core_dwh.dim_partner dp ON dp.partner_key = tb.partner_key
LEFT JOIN gl_weighted gl     ON gl.calendar_year = tb.calendar_year AND gl.partner_key = tb.partner_key
LEFT JOIN fta_cnt fc         ON fc.partner_key = tb.partner_key
WHERE dp.is_aggregate = FALSE
  AND dp.is_vietnam = FALSE
  AND (COALESCE(tb.export_value_usd, 0) + COALESCE(tb.import_value_usd, 0)) > 0
ORDER BY tb.calendar_year, dp.code_comtrade;
"""


def extract_partner_features() -> pd.DataFrame:
    import numpy as np

    cfg = load_config()
    conn = get_pg_connection(cfg)
    try:
        df = pd.read_sql(FEATURE_SQL, conn)
    finally:
        conn.close()

    df["log_export_usd"] = np.log1p(df["export_usd"].clip(lower=0.0))
    df["log_import_usd"] = np.log1p(df["import_usd"].clip(lower=0.0))
    df["trade_balance_ratio"] = (
        (df["export_usd"] - df["import_usd"])
        / df["total_trade_usd"].replace(0, np.nan)
    ).fillna(0.0)
    df["log_diversity"] = np.log1p(df["commodity_diversity"].clip(lower=0))
    return df
