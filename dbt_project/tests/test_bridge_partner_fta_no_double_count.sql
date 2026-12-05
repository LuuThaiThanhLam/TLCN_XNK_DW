SELECT
    partner_key,
    SUM(allocation_factor) AS total_allocation
FROM {{ ref('bridge_partner_fta') }}
GROUP BY partner_key
HAVING ABS(SUM(allocation_factor) - 1.0) > 0.001
