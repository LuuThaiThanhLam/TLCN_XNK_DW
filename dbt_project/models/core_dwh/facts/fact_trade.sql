{{
    config(
        materialized='incremental',
        unique_key='trade_key',
        incremental_strategy='delete+insert',
        indexes=[
            {'columns': ['trade_key'], 'unique': True},
            {'columns': ['date_key', 'partner_key', 'commodity_key', 'flow_key', 'perspective_key', 'reporter_key', 'qty_unit_key'], 'unique': True},
            {'columns': ['commodity_key', 'date_key']},
            {'columns': ['partner_key', 'date_key']},
            {'columns': ['calendar_year', 'perspective_key']}
        ]
    )
}}

WITH src AS (
    SELECT
        u.*,
        make_date(u.calendar_year, u.month, 1)::TIMESTAMPTZ AS event_ts
    FROM {{ ref('int_trade_unified') }} u
    {% if is_incremental() %}
    WHERE u.date_key > (SELECT COALESCE(MAX(date_key), 0) FROM {{ this }})
    {% endif %}
    {% if var('target_year', none) is not none %}
    {{ 'AND' if is_incremental() else 'WHERE' }} u.calendar_year = {{ var('target_year') }}
    {% endif %}
)
SELECT
    ('x' || substr(md5(concat_ws('|',
        dd.date_key, dp.partner_key, dc.commodity_key,
        df.flow_key, dv.perspective_key, dr.reporter_key, du.unit_key
    )), 1, 15))::bit(60)::bigint AS trade_key,
    dd.date_key,
    dd.calendar_year,
    src.month,
    dp.partner_key,
    dr.reporter_key,
    dc.commodity_key,
    df.flow_key,
    dv.perspective_key,
    du.unit_key AS qty_unit_key,
    da.audit_key,
    src.primary_value_usd,
    src.net_wgt_kg,
    src.qty,
    src.fob_value_usd,
    src.cif_value_usd,
    src.hs6_reported::CHAR(6) AS hs6_reported
FROM src
JOIN {{ ref('dim_date') }} dd
  ON dd.date_key = src.date_key
JOIN {{ ref('dim_partner') }} dp
  ON dp.code_comtrade = src.partner_code_comtrade
 AND src.event_ts >= dp.valid_from
 AND (src.event_ts < dp.valid_to OR dp.valid_to IS NULL)
JOIN {{ ref('dim_reporter') }} dr
  ON dr.code_comtrade = src.reporter_code
 AND src.event_ts >= dr.valid_from
 AND (src.event_ts < dr.valid_to OR dr.valid_to IS NULL)
JOIN {{ ref('dim_commodity') }} dc
  ON dc.hs6 = src.hs6_mapped
 AND src.event_ts >= dc.valid_from
 AND (src.event_ts < dc.valid_to OR dc.valid_to IS NULL)
JOIN {{ ref('dim_flow') }} df
  ON df.flow_code = src.flow_code
JOIN {{ ref('dim_perspective') }} dv
  ON dv.code = src.perspective_code
JOIN {{ ref('dim_unit_of_measure') }} du
  ON du.unit_code = src.qty_unit_code
 AND du.unit_source = 'UN_COMTRADE'
JOIN {{ ref('dim_audit') }} da
  ON da.batch_id = src.batch_id
