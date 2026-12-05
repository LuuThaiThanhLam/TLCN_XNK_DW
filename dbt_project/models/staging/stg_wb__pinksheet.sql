WITH src AS (
    SELECT * FROM {{ source('raw', 'wb_pinksheet') }}
)
SELECT
    CAST(TRIM(period) AS INTEGER)                                   AS date_key,
    CAST(TRIM(year) AS SMALLINT)                                    AS calendar_year,
    CAST(TRIM(month) AS SMALLINT)                                   AS month,
    TRIM(commodity_code)                                            AS world_commodity_code,
    TRIM(commodity_name)                                            AS world_commodity_name,
    TRIM(unit)                                                      AS unit_label,
    NULLIF(TRIM(price_usd), '')::NUMERIC(18, 4)                     AS price_usd,
    TRIM(source_system)                                             AS source_system,
    TRIM(extracted_at)                                              AS extracted_at
FROM src
WHERE NULLIF(TRIM(period), '') IS NOT NULL
  AND NULLIF(TRIM(price_usd), '') IS NOT NULL
