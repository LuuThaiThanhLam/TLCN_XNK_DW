{% snapshot snap_dim_commodity %}

{{
    config(
      target_schema='snapshots',
      unique_key='hs6',
      strategy='check',
      check_cols=['name_en', 'commodity_group', 'bridge_flag']
    )
}}

WITH targets AS (
    SELECT DISTINCT hs6_mapped AS hs6 FROM {{ ref('stg_comtrade__vn') }}
    UNION
    SELECT DISTINCT hs6_mapped AS hs6 FROM {{ ref('stg_comtrade__mirror') }}
    UNION
    SELECT DISTINCT hs6_mapped AS hs6 FROM {{ ref('stg_wits__tariff') }}
),
latest_desc AS (
    SELECT hs6, commodity_desc
    FROM (
        SELECT
            hs6,
            commodity_desc,
            ROW_NUMBER() OVER (PARTITION BY hs6 ORDER BY date_key DESC) AS rn
        FROM (
            SELECT hs6_mapped AS hs6, commodity_desc, date_key
            FROM {{ ref('stg_comtrade__vn') }}
            WHERE NULLIF(TRIM(commodity_desc), '') IS NOT NULL
            UNION ALL
            SELECT hs6_mapped AS hs6, commodity_desc, date_key
            FROM {{ ref('stg_comtrade__mirror') }}
            WHERE NULLIF(TRIM(commodity_desc), '') IS NOT NULL
        ) all_d
    ) ranked
    WHERE rn = 1
),
bridge AS (
    SELECT DISTINCT hs6_target, note FROM {{ ref('ref_hs_bridge') }}
)
SELECT
    t.hs6::CHAR(6) AS hs6,
    LEFT(t.hs6, 4)::CHAR(4) AS hs4,
    LEFT(t.hs6, 2)::CHAR(2) AS hs2,
    COALESCE(d.commodity_desc, t.hs6) AS name_en,
    CASE
        WHEN LEFT(t.hs6, 2) BETWEEN '84' AND '85' THEN 'Nhóm 1 · Điện tử – máy móc'
        WHEN LEFT(t.hs6, 2) BETWEEN '50' AND '67' THEN 'Nhóm 2 · Dệt may – giày dép'
        WHEN LEFT(t.hs6, 2) BETWEEN '01' AND '24' THEN 'Nhóm 3 · Nông sản – thực phẩm'
        WHEN LEFT(t.hs6, 2) BETWEEN '28' AND '40' THEN 'Nhóm 4 · Hóa chất – nhựa – cao su'
        WHEN LEFT(t.hs6, 2) BETWEEN '72' AND '83' THEN 'Nhóm 5 · Sắt thép – kim loại'
        WHEN LEFT(t.hs6, 2) BETWEEN '25' AND '27' THEN 'Nhóm 6 · Khoáng sản – nhiên liệu'
        WHEN LEFT(t.hs6, 2) BETWEEN '44' AND '49' THEN 'Nhóm 7 · Gỗ – giấy'
        ELSE 'Nhóm 8 · Hàng hóa khác'
    END AS commodity_group,
    (b.hs6_target IS NOT NULL) AS bridge_flag,
    b.note AS bridge_note
FROM targets t
LEFT JOIN latest_desc d ON d.hs6 = t.hs6
LEFT JOIN bridge b ON b.hs6_target = t.hs6

{% endsnapshot %}
