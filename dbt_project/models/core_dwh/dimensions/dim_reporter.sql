{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['reporter_key'], 'unique': True},
            {'columns': ['code_comtrade', 'valid_from'], 'unique': True},
            {'columns': ['code_comtrade', 'is_current']}
        ]
    )
}}

/* Role-playing dimension built from dim_partner for reporting country */
SELECT
    partner_key AS reporter_key,
    code_comtrade,
    partner_name AS reporter_name,
    iso3,
    is_aggregate,
    is_vietnam,
    region,
    sub_region,
    income_group,
    valid_from,
    valid_to,
    is_current
FROM {{ ref('dim_partner') }}
