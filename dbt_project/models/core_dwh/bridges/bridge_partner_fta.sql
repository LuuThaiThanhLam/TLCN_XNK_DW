{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['partner_key', 'fta_key'], 'unique': True},
            {'columns': ['fta_key']}
        ]
    )
}}

WITH membership AS (
    SELECT
        CASE
            WHEN TRIM(code_comtrade) IN ('000', '0') THEN '0'
            ELSE LTRIM(TRIM(code_comtrade), '0')
        END AS code_norm,
        TRIM(fta_code) AS fta_code,
        effective_date
    FROM {{ ref('ref_fta_membership') }}
),
joined AS (
    SELECT
        dp.partner_key,
        df.fta_key,
        m.effective_date,
        COUNT(*) OVER (PARTITION BY dp.partner_key) AS fta_count
    FROM membership m
    JOIN {{ ref('dim_partner') }} dp
      ON dp.code_comtrade = m.code_norm
     AND dp.is_current = TRUE
    JOIN {{ ref('dim_fta') }} df
      ON df.fta_code = m.fta_code
)
SELECT
    partner_key,
    fta_key,
    effective_date,
    ROUND(1.0 / fta_count, 6)::NUMERIC(8, 6) AS allocation_factor,
    fta_count::SMALLINT AS partner_fta_count
FROM joined
