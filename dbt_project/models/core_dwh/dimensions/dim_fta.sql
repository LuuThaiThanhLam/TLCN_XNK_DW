{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['fta_key'], 'unique': True},
            {'columns': ['fta_code'], 'unique': True}
        ]
    )
}}

SELECT
    ROW_NUMBER() OVER (ORDER BY effective_date, fta_code)::SMALLINT AS fta_key,
    fta_code,
    fta_name_en,
    fta_name_vi,
    fta_type,
    signed_date,
    effective_date,
    status,
    note
FROM {{ ref('ref_fta_catalog') }}
