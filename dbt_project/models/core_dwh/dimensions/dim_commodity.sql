{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['commodity_key'], 'unique': True},
            {'columns': ['hs6', 'valid_from'], 'unique': True},
            {'columns': ['hs6', 'is_current']}
        ]
    )
}}

WITH ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (PARTITION BY hs6 ORDER BY dbt_valid_from ASC) AS version_seq
    FROM {{ ref('snap_dim_commodity') }}
)
SELECT
    ROW_NUMBER() OVER (ORDER BY hs6, dbt_valid_from)::INTEGER AS commodity_key,
    hs6,
    hs4,
    hs2,
    name_en,
    commodity_group,
    bridge_flag,
    bridge_note,
    CASE
        WHEN version_seq = 1 THEN '1900-01-01 00:00:00+00'::TIMESTAMPTZ
        ELSE dbt_valid_from
    END AS valid_from,
    dbt_valid_to AS valid_to,
    (dbt_valid_to IS NULL) AS is_current
FROM ranked
