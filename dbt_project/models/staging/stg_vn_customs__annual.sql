SELECT
    (year::INTEGER * 100)::INTEGER AS date_key,
    year AS calendar_year,
    (export_billion_usd * 1000000000.0)::NUMERIC(18, 2) AS export_usd,
    (import_billion_usd * 1000000000.0)::NUMERIC(18, 2) AS import_usd,
    (total_billion_usd * 1000000000.0)::NUMERIC(18, 2)  AS total_usd,
    (balance_billion_usd * 1000000000.0)::NUMERIC(18, 2) AS balance_usd,
    source_reference
FROM {{ ref('ref_vn_customs_annual') }}
