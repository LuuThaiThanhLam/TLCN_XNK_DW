{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['calendar_year', 'partner_key', 'commodity_group'], 'unique': True}
        ]
    )
}}

WITH bilateral AS (
    SELECT
        dd.calendar_year,
        dp.partner_key,
        dp.partner_name,
        dc.commodity_group,
        SUM(CASE WHEN f.flow_key = 1 THEN f.primary_value_usd ELSE 0 END)::NUMERIC(18, 3) AS export_usd,
        SUM(CASE WHEN f.flow_key = 2 THEN f.primary_value_usd ELSE 0 END)::NUMERIC(18, 3) AS import_usd
    FROM {{ ref('fact_trade') }} f
    JOIN {{ ref('dim_date') }} dd      ON dd.date_key      = f.date_key
    JOIN {{ ref('dim_partner') }} dp   ON dp.partner_key   = f.partner_key
    JOIN {{ ref('dim_commodity') }} dc ON dc.commodity_key = f.commodity_key
    WHERE f.perspective_key = 1
      AND dp.is_aggregate = FALSE
      AND dd.granularity = 'MONTH'
    GROUP BY dd.calendar_year, dp.partner_key, dp.partner_name, dc.commodity_group
),
product_shares AS (
    SELECT
        dd.calendar_year,
        f.flow_key,
        f.commodity_key,
        SUM(f.primary_value_usd) AS prod_val
    FROM {{ ref('fact_trade') }} f
    JOIN {{ ref('dim_date') }} dd    ON dd.date_key    = f.date_key
    JOIN {{ ref('dim_partner') }} dp ON dp.partner_key = f.partner_key
    WHERE f.perspective_key = 1
      AND dp.is_aggregate = FALSE
      AND dd.granularity = 'MONTH'
    GROUP BY dd.calendar_year, f.flow_key, f.commodity_key
),
product_with_totals AS (
    SELECT
        calendar_year,
        flow_key,
        prod_val,
        SUM(prod_val) OVER (PARTITION BY calendar_year, flow_key) AS flow_total_val
    FROM product_shares
),
product_hhi AS (
    SELECT
        calendar_year,
        MAX(CASE WHEN flow_key = 1 THEN hhi END)::NUMERIC(10, 2) AS export_product_hhi,
        MAX(CASE WHEN flow_key = 2 THEN hhi END)::NUMERIC(10, 2) AS import_product_hhi
    FROM (
        SELECT
            calendar_year,
            flow_key,
            SUM(POWER(100.0 * prod_val / NULLIF(flow_total_val, 0), 2)) AS hhi
        FROM product_with_totals
        GROUP BY calendar_year, flow_key
    ) s
    GROUP BY calendar_year
)
SELECT
    b.calendar_year,
    b.partner_key,
    b.partner_name,
    b.commodity_group,
    b.export_usd,
    b.import_usd,
    (b.export_usd + b.import_usd)::NUMERIC(18, 3) AS total_trade_usd,
    CASE
        WHEN (b.export_usd + b.import_usd) > 0
        THEN ROUND((1.0 - ABS(b.export_usd - b.import_usd) / (b.export_usd + b.import_usd))::NUMERIC, 4)
        ELSE NULL
    END::NUMERIC(6, 4) AS grubel_lloyd_index,
    ph.export_product_hhi,
    ph.import_product_hhi
FROM bilateral b
LEFT JOIN product_hhi ph ON ph.calendar_year = b.calendar_year
WHERE (b.export_usd + b.import_usd) > 0
