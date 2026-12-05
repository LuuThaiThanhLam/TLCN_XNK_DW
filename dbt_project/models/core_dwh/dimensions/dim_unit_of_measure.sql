{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['unit_key'], 'unique': True},
            {'columns': ['unit_code'], 'unique': True}
        ]
    )
}}

WITH comtrade_units AS (
    SELECT
        qty_unit_code AS unit_code,
        MAX(COALESCE(qty_unit_abbr, 'N/A')) AS unit_abbr
    FROM (
        SELECT qty_unit_code, qty_unit_abbr FROM {{ ref('stg_comtrade__vn') }}
        UNION ALL
        SELECT qty_unit_code, qty_unit_abbr FROM {{ ref('stg_comtrade__mirror') }}
    ) u
    GROUP BY qty_unit_code
),
pinksheet_units AS (
    SELECT DISTINCT
        'PS_' || UPPER(REGEXP_REPLACE(unit_label, '[^A-Za-z0-9]+', '_', 'g')) AS unit_code,
        unit_label AS unit_abbr
    FROM {{ ref('stg_wb__pinksheet') }}
),
all_units AS (
    SELECT unit_code, unit_abbr, 'UN_COMTRADE'::VARCHAR(20) AS unit_source FROM comtrade_units
    UNION ALL
    SELECT unit_code, unit_abbr, 'WB_PINKSHEET'::VARCHAR(20) AS unit_source FROM pinksheet_units
)
SELECT
    ROW_NUMBER() OVER (ORDER BY unit_source, unit_code)::SMALLINT AS unit_key,
    unit_code::VARCHAR(32) AS unit_code,
    unit_abbr::VARCHAR(32) AS unit_abbr,
    CASE unit_code
        WHEN '-1' THEN 'Không xác định / Không áp dụng'
        WHEN '8'  THEN 'Kilogram (kg)'
        WHEN '5'  THEN 'Số lượng (u - cái/chiếc)'
        WHEN '11' THEN 'Đôi (2u)'
        WHEN '7'  THEN 'Lít (l)'
        WHEN '6'  THEN 'Mét vuông (m2)'
        WHEN '12' THEN 'Mét khối (m3)'
        ELSE unit_abbr
    END::VARCHAR(120) AS unit_name_vi,
    unit_source
FROM all_units
