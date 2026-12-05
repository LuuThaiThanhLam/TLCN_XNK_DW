{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['calendar_year', 'partner_key'], 'unique': True}
        ]
    )
}}

WITH partner_fta AS (
    SELECT
        b.partner_key,
        TRUE AS has_fta_with_vn,
        STRING_AGG(df.fta_code, ', ' ORDER BY df.fta_code) AS fta_name
    FROM {{ ref('bridge_partner_fta') }} b
    JOIN {{ ref('dim_fta') }} df ON df.fta_key = b.fta_key
    GROUP BY b.partner_key
)
SELECT
    dd.calendar_year,
    dp.partner_key,
    dp.partner_name,
    dp.region,
    COALESCE(pf.has_fta_with_vn, FALSE) AS has_fta_with_vn,
    pf.fta_name,
    SUM(CASE WHEN f.flow_key = 1 THEN f.primary_value_usd ELSE 0 END)::NUMERIC(18, 3) AS export_value_usd,
    SUM(CASE WHEN f.flow_key = 2 THEN f.primary_value_usd ELSE 0 END)::NUMERIC(18, 3) AS import_value_usd,
    (
        SUM(CASE WHEN f.flow_key = 1 THEN f.primary_value_usd ELSE 0 END)
        - SUM(CASE WHEN f.flow_key = 2 THEN f.primary_value_usd ELSE 0 END)
    )::NUMERIC(18, 3) AS trade_balance_usd,
    COUNT(DISTINCT f.commodity_key)::INTEGER AS commodity_diversity,
    'Toàn bộ danh mục mã HS6 Việt Nam (cmdCode=AG6)'::VARCHAR(80) AS scope_note
FROM {{ ref('fact_trade') }} f
JOIN {{ ref('dim_date') }} dd    ON dd.date_key    = f.date_key
JOIN {{ ref('dim_partner') }} dp ON dp.partner_key = f.partner_key
LEFT JOIN partner_fta pf         ON pf.partner_key = dp.partner_key
WHERE f.perspective_key = 1
  AND dp.is_aggregate = FALSE
  AND dd.granularity = 'MONTH'
GROUP BY
    dd.calendar_year,
    dp.partner_key,
    dp.partner_name,
    dp.region,
    COALESCE(pf.has_fta_with_vn, FALSE),
    pf.fta_name
