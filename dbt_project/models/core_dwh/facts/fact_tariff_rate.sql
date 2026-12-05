{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['tariff_key'], 'unique': True},
            {'columns': ['date_key', 'partner_key', 'commodity_key', 'tariff_type_key', 'combo_code'], 'unique': True},
            {'columns': ['calendar_year', 'partner_key']}
        ]
    )
}}

WITH src AS (
    SELECT
        s.*,
        make_date(s.calendar_year, 12, 31)::TIMESTAMPTZ AS event_ts
    FROM {{ ref('stg_wits__tariff') }} s
)
SELECT
    ROW_NUMBER() OVER (
        ORDER BY dd.date_key, dp.partner_key, dc.commodity_key, dt.tariff_type_key, src.combo_code
    )::BIGINT AS tariff_key,
    dd.date_key,
    dd.calendar_year,
    dp.partner_key,
    dc.commodity_key,
    dt.tariff_type_key,
    da.audit_key,
    src.combo_code,
    src.ad_valorem_pct,
    src.measure_label,
    src.min_rate,
    src.max_rate,
    src.total_lines,
    src.mfn_lines,
    src.pref_lines,
    src.datatype
FROM src
JOIN {{ ref('dim_date') }} dd
  ON dd.date_key = src.date_key
JOIN {{ ref('dim_partner') }} dp
  ON dp.code_comtrade = src.partner_code_comtrade
 AND src.event_ts >= dp.valid_from
 AND (src.event_ts < dp.valid_to OR dp.valid_to IS NULL)
JOIN {{ ref('dim_commodity') }} dc
  ON dc.hs6 = src.hs6_mapped
 AND src.event_ts >= dc.valid_from
 AND (src.event_ts < dc.valid_to OR dc.valid_to IS NULL)
JOIN {{ ref('dim_tariff_type') }} dt
  ON dt.code = src.tariff_type_code
JOIN {{ ref('dim_audit') }} da
  ON da.batch_id = 'wits_tariff_batch'
