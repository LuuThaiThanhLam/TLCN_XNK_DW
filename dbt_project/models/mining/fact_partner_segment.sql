{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['segment_key'], 'unique': True},
            {'columns': ['date_key', 'partner_key', 'model_key'], 'unique': True}
        ]
    )
}}

WITH src AS (
    SELECT
        s.*,
        make_date(s.calendar_year, 12, 31)::TIMESTAMPTZ AS event_ts
    FROM {{ ref('stg_mining__cluster_output') }} s
)
SELECT
    ROW_NUMBER() OVER (
        ORDER BY dd.date_key, dp.partner_key, dm.model_key
    )::BIGINT AS segment_key,
    dd.date_key,
    dd.calendar_year,
    dp.partner_key,
    dm.model_key,
    da.audit_key,
    src.cluster_id,
    src.cluster_label,
    src.feature_vector_json
FROM src
JOIN {{ ref('dim_date') }} dd
  ON dd.date_key = src.date_key
JOIN {{ ref('dim_partner') }} dp
  ON dp.code_comtrade = src.partner_code_comtrade
 AND src.event_ts >= dp.valid_from
 AND (src.event_ts < dp.valid_to OR dp.valid_to IS NULL)
JOIN {{ ref('dim_model') }} dm
  ON dm.model_code = src.model_code
 AND dm.run_id = src.run_id
JOIN {{ ref('dim_audit') }} da
  ON da.batch_id = src.run_id::VARCHAR(50)
