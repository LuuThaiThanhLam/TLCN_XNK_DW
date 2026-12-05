{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['macro_key'], 'unique': True},
            {'columns': ['date_key', 'partner_key', 'indicator_key'], 'unique': True}
        ]
    )
}}

WITH src AS (
    SELECT
        s.*,
        make_date(s.calendar_year, 12, 31)::TIMESTAMPTZ AS event_ts
    FROM {{ ref('stg_wb__macro') }} s
)
SELECT
    ROW_NUMBER() OVER (
        ORDER BY dd.date_key, dp.partner_key, di.indicator_key
    )::BIGINT AS macro_key,
    dd.date_key,
    dd.calendar_year,
    dp.partner_key,
    di.indicator_key,
    da.audit_key,
    src.value
FROM src
JOIN {{ ref('dim_date') }} dd
  ON dd.date_key = src.date_key
JOIN {{ ref('dim_partner') }} dp
  ON dp.iso3 = src.country_iso3
 AND src.event_ts >= dp.valid_from
 AND (src.event_ts < dp.valid_to OR dp.valid_to IS NULL)
JOIN {{ ref('dim_indicator') }} di
  ON di.code_wb = src.code_wb
JOIN {{ ref('dim_audit') }} da
  ON da.batch_id = 'wb_macro_batch'
