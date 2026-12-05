{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['date_key', 'hs6', 'world_commodity_code'], 'unique': True}
        ]
    )
}}

WITH hs_map AS (
    SELECT
        hs6,
        world_commodity_code,
        hs_desc_vi,
        unit_conversion_to_kg
    FROM {{ ref('ref_hs_world_commodity_map') }}
),
vn_export_monthly AS (
    SELECT
        f.date_key,
        dd.calendar_year,
        dd.month,
        dc.hs6,
        hm.hs_desc_vi,
        hm.world_commodity_code,
        hm.unit_conversion_to_kg,
        SUM(f.primary_value_usd) AS export_usd,
        SUM(f.net_wgt_kg)        AS net_wgt_kg
    FROM {{ ref('fact_trade') }} f
    JOIN {{ ref('dim_date') }} dd      ON dd.date_key      = f.date_key
    JOIN {{ ref('dim_partner') }} dp   ON dp.partner_key   = f.partner_key
    JOIN {{ ref('dim_commodity') }} dc ON dc.commodity_key = f.commodity_key
    JOIN hs_map hm                     ON hm.hs6           = dc.hs6
    WHERE f.perspective_key = 1
      AND f.flow_key = 1
      AND dp.is_aggregate = FALSE
      AND dd.granularity = 'MONTH'
      AND COALESCE(f.net_wgt_kg, 0) > 0
    GROUP BY
        f.date_key, dd.calendar_year, dd.month,
        dc.hs6, hm.hs_desc_vi, hm.world_commodity_code, hm.unit_conversion_to_kg
),
world_price_monthly AS (
    SELECT
        fp.date_key,
        dwc.world_commodity_code,
        dwc.world_commodity_name,
        fp.price_usd AS world_price_raw
    FROM {{ ref('fact_commodity_price') }} fp
    JOIN {{ ref('dim_world_commodity') }} dwc ON dwc.world_commodity_key = fp.world_commodity_key
)
SELECT
    v.date_key,
    v.calendar_year,
    v.month,
    v.hs6,
    v.hs_desc_vi,
    v.world_commodity_code,
    w.world_commodity_name,
    v.export_usd::NUMERIC(18, 2) AS export_usd,
    v.net_wgt_kg::NUMERIC(18, 2) AS net_wgt_kg,
    ROUND((v.export_usd / NULLIF(v.net_wgt_kg, 0))::NUMERIC, 4) AS vn_unit_price_usd_per_kg,
    ROUND((w.world_price_raw * v.unit_conversion_to_kg)::NUMERIC, 4) AS world_price_usd_per_kg,
    ROUND(
        (100.0 * ((v.export_usd / NULLIF(v.net_wgt_kg, 0)) - (w.world_price_raw * v.unit_conversion_to_kg))
        / NULLIF(w.world_price_raw * v.unit_conversion_to_kg, 0))::NUMERIC,
        2
    ) AS price_gap_pct
FROM vn_export_monthly v
JOIN world_price_monthly w
  ON w.date_key = v.date_key
 AND w.world_commodity_code = v.world_commodity_code
