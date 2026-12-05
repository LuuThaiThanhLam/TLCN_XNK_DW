{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['world_commodity_key'], 'unique': True},
            {'columns': ['world_commodity_code'], 'unique': True}
        ]
    )
}}

WITH distinct_wc AS (
    SELECT
        world_commodity_code,
        MAX(world_commodity_name) AS world_commodity_name,
        MAX(unit_label) AS default_unit_label
    FROM {{ ref('stg_wb__pinksheet') }}
    GROUP BY world_commodity_code
)
SELECT
    ROW_NUMBER() OVER (ORDER BY world_commodity_code)::SMALLINT AS world_commodity_key,
    world_commodity_code::VARCHAR(32) AS world_commodity_code,
    world_commodity_name::VARCHAR(120) AS world_commodity_name,
    default_unit_label::VARCHAR(32) AS default_unit_label,
    CASE
        WHEN world_commodity_code LIKE 'CRUDE%' OR world_commodity_code LIKE 'COAL%' OR world_commodity_code LIKE 'NGAS%' THEN 'Năng lượng'
        WHEN world_commodity_code IN ('GOLD', 'SILVER', 'PLATINUM', 'ALUMINUM', 'COPPER', 'IRON_ORE', 'LEAD', 'TIN', 'NICKEL', 'ZINC') THEN 'Kim loại & Khoáng sản'
        WHEN world_commodity_code IN ('PHOSROCK', 'DAP', 'TSP', 'UREA_EE_BULK', 'POTASH') THEN 'Phân bón'
        ELSE 'Nông sản & Nguyên liệu thô'
    END::VARCHAR(60) AS commodity_category
FROM distinct_wc
