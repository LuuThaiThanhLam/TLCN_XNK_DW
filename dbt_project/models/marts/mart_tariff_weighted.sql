{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['calendar_year', 'partner_key', 'fta_code', 'commodity_group', 'tariff_type_code', 'combo_code']}
        ]
    )
}}

WITH tariff_base AS (
    SELECT
        dd.calendar_year,
        dp.partner_key,
        dp.partner_name,
        dc.commodity_group,
        dtt.code AS tariff_type_code,
        dtt.label_vi AS tariff_type_label,
        ft.combo_code,
        CASE
            WHEN SUM(COALESCE(ft.total_lines, 0)) > 0
            THEN ROUND((SUM(ft.ad_valorem_pct * ft.total_lines) / SUM(ft.total_lines))::NUMERIC, 4)
            ELSE NULL
        END::NUMERIC(9, 4) AS weighted_avg_tariff_pct,
        SUM(COALESCE(ft.total_lines, 0))::INTEGER AS total_tariff_lines
    FROM {{ ref('fact_tariff_rate') }} ft
    JOIN {{ ref('dim_date') }} dd         ON dd.date_key        = ft.date_key
    JOIN {{ ref('dim_partner') }} dp      ON dp.partner_key     = ft.partner_key
    JOIN {{ ref('dim_commodity') }} dc    ON dc.commodity_key   = ft.commodity_key
    JOIN {{ ref('dim_tariff_type') }} dtt ON dtt.tariff_type_key = ft.tariff_type_key
    WHERE ft.ad_valorem_pct IS NOT NULL
      AND dd.granularity = 'YEAR'
    GROUP BY
        dd.calendar_year,
        dp.partner_key,
        dp.partner_name,
        dc.commodity_group,
        dtt.code,
        dtt.label_vi,
        ft.combo_code
)
SELECT
    tb.calendar_year,
    tb.partner_key,
    tb.partner_name,
    (b.fta_key IS NOT NULL) AS has_fta_with_vn,
    COALESCE(df.fta_code, 'NONE')::VARCHAR(20) AS fta_code,
    COALESCE(b.allocation_factor, 1.0)::NUMERIC(8, 6) AS allocation_factor,
    tb.commodity_group,
    tb.tariff_type_code,
    tb.tariff_type_label,
    tb.combo_code,
    tb.weighted_avg_tariff_pct,
    tb.total_tariff_lines
FROM tariff_base tb
LEFT JOIN {{ ref('bridge_partner_fta') }} b
  ON b.partner_key = tb.partner_key
LEFT JOIN {{ ref('dim_fta') }} df
  ON df.fta_key = b.fta_key
