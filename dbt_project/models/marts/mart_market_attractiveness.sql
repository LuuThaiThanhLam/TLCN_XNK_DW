{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['calendar_year', 'partner_key'], 'unique': True}
        ]
    )
}}

WITH partner_yearly AS (
    SELECT
        dd.calendar_year,
        dp.partner_key,
        dp.partner_name,
        dp.region,
        SUM(CASE WHEN f.flow_key = 1 THEN f.primary_value_usd ELSE 0 END) AS export_usd,
        SUM(CASE WHEN f.flow_key = 2 THEN f.primary_value_usd ELSE 0 END) AS import_usd,
        SUM(f.primary_value_usd) AS total_trade_usd
    FROM {{ ref('fact_trade') }} f
    JOIN {{ ref('dim_date') }} dd    ON dd.date_key    = f.date_key
    JOIN {{ ref('dim_partner') }} dp ON dp.partner_key = f.partner_key
    WHERE f.perspective_key = 1
      AND dp.is_aggregate = FALSE
      AND dp.is_vietnam = FALSE
      AND dd.granularity = 'MONTH'
    GROUP BY dd.calendar_year, dp.partner_key, dp.partner_name, dp.region
),
with_growth AS (
    SELECT
        *,
        ROUND(
            (100.0 * (total_trade_usd - LAG(total_trade_usd) OVER (PARTITION BY partner_key ORDER BY calendar_year))
            / NULLIF(LAG(total_trade_usd) OVER (PARTITION BY partner_key ORDER BY calendar_year), 0))::NUMERIC,
            2
        ) AS yoy_growth_pct
    FROM partner_yearly
),
fta_counts AS (
    SELECT partner_key, COUNT(*)::INTEGER AS fta_count
    FROM {{ ref('bridge_partner_fta') }}
    GROUP BY partner_key
),
macro AS (
    SELECT
        dd.calendar_year,
        fm.partner_key,
        MAX(CASE WHEN di.code_wb = 'NY.GDP.PCAP.CD' THEN fm.value END) AS gdp_per_capita_usd,
        MAX(CASE WHEN di.code_wb = 'FP.CPI.TOTL.ZG' THEN fm.value END) AS cpi_pct
    FROM {{ ref('fact_macro_indicator') }} fm
    JOIN {{ ref('dim_date') }} dd      ON dd.date_key      = fm.date_key
    JOIN {{ ref('dim_indicator') }} di ON di.indicator_key = fm.indicator_key
    WHERE dd.granularity = 'YEAR'
    GROUP BY dd.calendar_year, fm.partner_key
),
segments AS (
    SELECT
        calendar_year,
        partner_key,
        cluster_id,
        cluster_label
    FROM {{ ref('fact_partner_segment') }}
),
scored AS (
    SELECT
        g.calendar_year,
        g.partner_key,
        g.partner_name,
        g.region,
        g.export_usd::NUMERIC(18, 2) AS export_usd,
        g.import_usd::NUMERIC(18, 2) AS import_usd,
        g.total_trade_usd::NUMERIC(18, 2) AS total_trade_usd,
        g.yoy_growth_pct,
        COALESCE(fc.fta_count, 0) AS fta_count,
        m.gdp_per_capita_usd,
        COALESCE(s.cluster_id, -1) AS cluster_id,
        COALESCE(s.cluster_label, 'Chưa phân cụm (chờ DAG 04)') AS cluster_label,
        -- Min-max normalized components (0-100) per year
        COALESCE(100.0 * (LN(1 + GREATEST(g.total_trade_usd, 0)) / NULLIF(MAX(LN(1 + GREATEST(g.total_trade_usd, 0))) OVER (PARTITION BY g.calendar_year), 0)), 0) AS score_scale,
        LEAST(100.0, GREATEST(0.0, 50.0 + COALESCE(g.yoy_growth_pct, 0))) AS score_growth,
        CASE WHEN COALESCE(fc.fta_count, 0) > 0 THEN LEAST(100.0, 60.0 + fc.fta_count * 10.0) ELSE 20.0 END AS score_fta,
        COALESCE(100.0 * (COALESCE(m.gdp_per_capita_usd, 0) / NULLIF(MAX(COALESCE(m.gdp_per_capita_usd, 0)) OVER (PARTITION BY g.calendar_year), 0)), 30.0) AS score_macro
    FROM with_growth g
    LEFT JOIN fta_counts fc ON fc.partner_key = g.partner_key
    LEFT JOIN macro m       ON m.calendar_year = g.calendar_year AND m.partner_key = g.partner_key
    LEFT JOIN segments s    ON s.calendar_year = g.calendar_year AND s.partner_key = g.partner_key
    WHERE g.total_trade_usd > 0
)
SELECT
    calendar_year,
    partner_key,
    partner_name,
    region,
    export_usd,
    import_usd,
    total_trade_usd,
    yoy_growth_pct,
    fta_count,
    gdp_per_capita_usd,
    cluster_id,
    cluster_label,
    ROUND((0.35 * score_scale + 0.25 * score_growth + 0.20 * score_fta + 0.20 * score_macro)::NUMERIC, 2) AS attractiveness_score,
    RANK() OVER (PARTITION BY calendar_year ORDER BY (0.35 * score_scale + 0.25 * score_growth + 0.20 * score_fta + 0.20 * score_macro) DESC) AS market_rank,
    CASE
        WHEN yoy_growth_pct < -15.0 THEN 'CẢNH BÁO: Sụt giảm mạnh (>15%)'
        WHEN fta_count = 0 AND total_trade_usd > 1000000000 THEN 'CẢNH BÁO: Thị trường lớn chưa có FTA'
        WHEN import_usd > export_usd * 2.0 THEN 'CẢNH BÁO: Nhập siêu cao'
        ELSE 'ỔN ĐỊNH'
    END::VARCHAR(60) AS early_warning_flag
FROM scored
