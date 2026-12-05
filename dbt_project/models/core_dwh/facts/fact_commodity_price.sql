{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['price_key'], 'unique': True},
            {'columns': ['date_key', 'world_commodity_key'], 'unique': True}
        ]
    )
}}

SELECT
    ROW_NUMBER() OVER (
        ORDER BY dd.date_key, dwc.world_commodity_key
    )::BIGINT AS price_key,
    dd.date_key,
    dd.calendar_year,
    s.month,
    dwc.world_commodity_key,
    du.unit_key,
    da.audit_key,
    s.price_usd
FROM {{ ref('stg_wb__pinksheet') }} s
JOIN {{ ref('dim_date') }} dd
  ON dd.date_key = s.date_key
JOIN {{ ref('dim_world_commodity') }} dwc
  ON dwc.world_commodity_code = s.world_commodity_code
JOIN {{ ref('dim_unit_of_measure') }} du
  ON du.unit_code = ('PS_' || UPPER(REGEXP_REPLACE(s.unit_label, '[^A-Za-z0-9]+', '_', 'g')))
 AND du.unit_source = 'WB_PINKSHEET'
JOIN {{ ref('dim_audit') }} da
  ON da.batch_id = 'wb_pinksheet_batch'
