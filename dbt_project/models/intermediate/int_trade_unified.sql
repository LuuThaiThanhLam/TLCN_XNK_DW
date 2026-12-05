WITH raw_union AS (
    SELECT
        batch_id,
        date_key,
        calendar_year,
        month,
        flow_code,
        reporter_code,
        partner_code                                                AS partner_code_comtrade,
        hs6_mapped,
        hs6_reported,
        qty_unit_code,
        primary_value_usd,
        fob_value_usd,
        cif_value_usd,
        net_wgt_kg,
        qty,
        'VN_REPORTED'::VARCHAR(20)                                  AS perspective_code,
        CAST(NULL AS BOOLEAN)                                       AS is_reported
    FROM {{ ref('stg_comtrade__vn') }}

    UNION ALL

    SELECT
        batch_id,
        date_key,
        calendar_year,
        month,
        flow_code,
        reporter_code,
        partner_code_comtrade,
        hs6_mapped,
        hs6_reported,
        qty_unit_code,
        primary_value_usd,
        fob_value_usd,
        cif_value_usd,
        net_wgt_kg,
        qty,
        'PARTNER_MIRROR'::VARCHAR(20)                               AS perspective_code,
        is_reported
    FROM {{ ref('stg_comtrade__mirror') }}
)
SELECT
    MAX(batch_id)                                                   AS batch_id,
    date_key,
    calendar_year,
    month,
    flow_code,
    reporter_code,
    partner_code_comtrade,
    hs6_mapped,
    MAX(hs6_reported)                                               AS hs6_reported,
    qty_unit_code,
    perspective_code,
    SUM(primary_value_usd)::NUMERIC(18, 3)                          AS primary_value_usd,
    SUM(fob_value_usd)::NUMERIC(18, 3)                              AS fob_value_usd,
    SUM(cif_value_usd)::NUMERIC(18, 3)                              AS cif_value_usd,
    SUM(net_wgt_kg)::NUMERIC(18, 3)                                 AS net_wgt_kg,
    SUM(qty)::NUMERIC(18, 3)                                        AS qty,
    BOOL_OR(COALESCE(is_reported, TRUE))                            AS is_reported
FROM raw_union
GROUP BY
    date_key,
    calendar_year,
    month,
    flow_code,
    reporter_code,
    partner_code_comtrade,
    hs6_mapped,
    qty_unit_code,
    perspective_code
