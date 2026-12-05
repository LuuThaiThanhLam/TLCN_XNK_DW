{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['partner_key'], 'unique': True},
            {'columns': ['code_comtrade', 'valid_from'], 'unique': True},
            {'columns': ['code_comtrade', 'is_current']}
        ]
    )
}}

WITH ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (PARTITION BY code_comtrade ORDER BY dbt_valid_from ASC) AS version_seq
    FROM {{ ref('snap_dim_partner') }}
)
SELECT
    ROW_NUMBER() OVER (ORDER BY code_comtrade, dbt_valid_from)::INTEGER AS partner_key,
    code_comtrade,
    partner_name,
    iso3,
    is_aggregate,
    is_vietnam,
    region,
    sub_region,
    income_group,
    usage_note,
    CASE
        WHEN version_seq = 1 THEN '1900-01-01 00:00:00+00'::TIMESTAMPTZ
        ELSE dbt_valid_from
    END AS valid_from,
    dbt_valid_to AS valid_to,
    (dbt_valid_to IS NULL) AS is_current
FROM ranked
