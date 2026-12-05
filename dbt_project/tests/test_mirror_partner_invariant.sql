SELECT
    f.trade_key,
    dr.code_comtrade AS reporter_code,
    dp2.code_comtrade AS partner_code
FROM {{ ref('fact_trade') }} f
JOIN {{ ref('dim_perspective') }} dp ON dp.perspective_key = f.perspective_key
JOIN {{ ref('dim_reporter') }} dr    ON dr.reporter_key = f.reporter_key
JOIN {{ ref('dim_partner') }} dp2    ON dp2.partner_key = f.partner_key
WHERE dp.code = 'PARTNER_MIRROR'
  AND (dr.code_comtrade = '704' OR dr.code_comtrade <> dp2.code_comtrade)
