{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['date_key'], 'unique': True},
            {'columns': ['calendar_year', 'granularity']}
        ]
    )
}}

WITH months AS (
    SELECT DISTINCT date_key FROM {{ ref('stg_comtrade__vn') }}
    UNION
    SELECT DISTINCT date_key FROM {{ ref('stg_comtrade__mirror') }}
    UNION
    SELECT DISTINCT date_key FROM {{ ref('stg_wb__pinksheet') }}
),
years AS (
    SELECT DISTINCT (calendar_year::INTEGER * 100) AS date_key FROM {{ ref('stg_comtrade__vn') }}
    UNION
    SELECT DISTINCT (calendar_year::INTEGER * 100) AS date_key FROM {{ ref('stg_comtrade__mirror') }}
    UNION
    SELECT DISTINCT date_key FROM {{ ref('stg_wits__tariff') }}
    UNION
    SELECT DISTINCT date_key FROM {{ ref('stg_wb__macro') }}
    UNION
    SELECT DISTINCT (calendar_year::INTEGER * 100) AS date_key FROM {{ ref('stg_wb__pinksheet') }}
),
combined AS (
    SELECT date_key, 'MONTH'::VARCHAR(5) AS granularity FROM months
    UNION
    SELECT date_key, 'YEAR'::VARCHAR(5)  AS granularity FROM years
),
lunar AS (
    SELECT date_key, lunar_new_year_date, note
    FROM {{ ref('ref_lunar_new_year') }}
)
SELECT
    c.date_key,
    (c.date_key / 100)::SMALLINT AS calendar_year,
    CASE WHEN c.granularity = 'MONTH'
         THEN (((c.date_key % 100) - 1) / 3 + 1)::SMALLINT
         ELSE NULL
    END AS quarter,
    CASE WHEN c.granularity = 'MONTH'
         THEN (c.date_key % 100)::SMALLINT
         ELSE NULL
    END AS month,
    c.granularity,
    CASE WHEN c.granularity = 'MONTH'
         THEN (c.date_key / 100)::TEXT || '-' || LPAD((c.date_key % 100)::TEXT, 2, '0')
         ELSE (c.date_key / 100)::TEXT
    END::VARCHAR(7) AS date_label,
    (l.date_key IS NOT NULL) AS is_lunar_new_year_month,
    l.lunar_new_year_date
FROM combined c
LEFT JOIN lunar l ON l.date_key = c.date_key
ORDER BY c.date_key
