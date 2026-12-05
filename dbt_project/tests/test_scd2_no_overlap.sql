SELECT
    a.code_comtrade,
    a.valid_from AS a_from,
    a.valid_to AS a_to,
    b.valid_from AS b_from,
    b.valid_to AS b_to
FROM {{ ref('dim_partner') }} a
JOIN {{ ref('dim_partner') }} b
  ON a.code_comtrade = b.code_comtrade
 AND a.partner_key <> b.partner_key
 AND a.valid_from < COALESCE(b.valid_to, '9999-12-31'::TIMESTAMPTZ)
 AND b.valid_from < COALESCE(a.valid_to, '9999-12-31'::TIMESTAMPTZ)
