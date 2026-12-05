-- ============================================================================
-- CHUONG 6: PHAN TICH DA CHIEU TREN KHO DU LIEU
-- 6.1 Phan mo rong SQL (ROLLUP, CUBE, GROUPING SETS, PIVOT, Window Functions)
-- 6.2 Minh hoa 6 thao tac OLAP (Roll-up, Drill-down, Slice, Dice, Pivot, Drill-across)
-- ============================================================================

-- [6.1.1] ROLLUP: Tong hop phan cap Nam -> Khu vuc -> Luong thuong mai
SELECT
    dd.calendar_year,
    dp.region,
    df.name_vi AS flow_name,
    ROUND(SUM(f.primary_value_usd) / 1e9, 2) AS total_billion_usd,
    GROUPING(dd.calendar_year, dp.region, df.name_vi) AS grouping_bitmask
FROM core_dwh.fact_trade f
JOIN core_dwh.dim_date dd    ON dd.date_key    = f.date_key
JOIN core_dwh.dim_partner dp ON dp.partner_key = f.partner_key
JOIN core_dwh.dim_flow df    ON df.flow_key    = f.flow_key
WHERE f.perspective_key = 1
  AND dp.is_aggregate = FALSE
  AND dd.granularity = 'MONTH'
GROUP BY ROLLUP (dd.calendar_year, dp.region, df.name_vi)
ORDER BY grouping_bitmask, dd.calendar_year, dp.region, df.name_vi;

-- [6.1.2] CUBE & GROUPING SETS: Tong hop da to hop (Nam x Nhom hang x Luong)
SELECT
    dd.calendar_year,
    dc.commodity_group,
    df.name_vi AS flow_name,
    ROUND(SUM(f.primary_value_usd) / 1e9, 2) AS total_billion_usd,
    GROUPING(dd.calendar_year, dc.commodity_group, df.name_vi) AS cube_level
FROM core_dwh.fact_trade f
JOIN core_dwh.dim_date dd      ON dd.date_key      = f.date_key
JOIN core_dwh.dim_partner dp   ON dp.partner_key   = f.partner_key
JOIN core_dwh.dim_commodity dc ON dc.commodity_key = f.commodity_key
JOIN core_dwh.dim_flow df      ON df.flow_key      = f.flow_key
WHERE f.perspective_key = 1
  AND dp.is_aggregate = FALSE
  AND dd.granularity = 'MONTH'
  AND dd.calendar_year BETWEEN 2021 AND 2023
GROUP BY CUBE (dd.calendar_year, dc.commodity_group, df.name_vi)
ORDER BY cube_level, dd.calendar_year, dc.commodity_group, df.name_vi;

-- [6.1.3] Bang tong hop cheo (Pivot Table): Top 10 doi tac xuat khau x Nam (ty USD)
SELECT
    partner_name,
    ROUND(SUM(export_value_usd) FILTER (WHERE calendar_year = 2019) / 1e9, 2) AS y2019,
    ROUND(SUM(export_value_usd) FILTER (WHERE calendar_year = 2020) / 1e9, 2) AS y2020,
    ROUND(SUM(export_value_usd) FILTER (WHERE calendar_year = 2021) / 1e9, 2) AS y2021,
    ROUND(SUM(export_value_usd) FILTER (WHERE calendar_year = 2022) / 1e9, 2) AS y2022,
    ROUND(SUM(export_value_usd) FILTER (WHERE calendar_year = 2023) / 1e9, 2) AS y2023,
    ROUND(SUM(export_value_usd) / 1e9, 2) AS total_2015_2023
FROM mart.mart_trade_balance
GROUP BY partner_name
ORDER BY total_2015_2023 DESC
LIMIT 10;

-- [6.1.4] Ham cua so (Window Functions): Xep hang, tang truong YoY & trung binh truot 3 nam
WITH yearly_partner AS (
    SELECT
        calendar_year,
        partner_name,
        export_value_usd
    FROM mart.mart_trade_balance
    WHERE partner_name IN ('USA', 'China', 'Rep. of Korea', 'Japan', 'Germany')
)
SELECT
    calendar_year,
    partner_name,
    ROUND(export_value_usd / 1e9, 2) AS export_busd,
    RANK() OVER (PARTITION BY calendar_year ORDER BY export_value_usd DESC) AS yearly_rank,
    ROUND(
        100.0 * (export_value_usd - LAG(export_value_usd) OVER (PARTITION BY partner_name ORDER BY calendar_year))
        / NULLIF(LAG(export_value_usd) OVER (PARTITION BY partner_name ORDER BY calendar_year), 0),
        2
    ) AS yoy_growth_pct,
    ROUND(
        AVG(export_value_usd) OVER (
            PARTITION BY partner_name
            ORDER BY calendar_year
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ) / 1e9,
        2
    ) AS ma3y_export_busd
FROM yearly_partner
ORDER BY partner_name, calendar_year;

-- [6.2.1] OLAP Roll-up (Thang -> Quy -> Nam) & Drill-down (Nhom hang -> HS2 -> HS6)
SELECT
    dd.calendar_year,
    dd.quarter,
    ROUND(SUM(f.primary_value_usd) / 1e9, 2) AS export_billion_usd
FROM core_dwh.fact_trade f
JOIN core_dwh.dim_date dd    ON dd.date_key    = f.date_key
JOIN core_dwh.dim_partner dp ON dp.partner_key = f.partner_key
WHERE f.perspective_key = 1 AND f.flow_key = 1 AND dp.is_aggregate = FALSE AND dd.granularity = 'MONTH'
GROUP BY ROLLUP (dd.calendar_year, dd.quarter)
ORDER BY dd.calendar_year, dd.quarter;

SELECT
    dc.commodity_group,
    dc.hs2,
    dc.hs6,
    ROUND(SUM(f.primary_value_usd) / 1e9, 3) AS export_billion_usd
FROM core_dwh.fact_trade f
JOIN core_dwh.dim_date dd      ON dd.date_key      = f.date_key
JOIN core_dwh.dim_partner dp   ON dp.partner_key   = f.partner_key
JOIN core_dwh.dim_commodity dc ON dc.commodity_key = f.commodity_key
WHERE f.perspective_key = 1 AND f.flow_key = 1 AND dp.is_aggregate = FALSE
  AND dd.calendar_year = 2023 AND dc.commodity_group = 'Nhóm 3 · Nông sản – thực phẩm'
GROUP BY dc.commodity_group, dc.hs2, dc.hs6
ORDER BY export_billion_usd DESC
LIMIT 15;

-- [6.2.2] OLAP Slice (Nam 2023) & Dice (2021-2023 x 5 doi tac lon x 2 nhom hang)
SELECT
    dp.partner_name,
    dc.commodity_group,
    ROUND(SUM(f.primary_value_usd) / 1e9, 2) AS export_billion_usd
FROM core_dwh.fact_trade f
JOIN core_dwh.dim_date dd      ON dd.date_key      = f.date_key
JOIN core_dwh.dim_partner dp   ON dp.partner_key   = f.partner_key
JOIN core_dwh.dim_commodity dc ON dc.commodity_key = f.commodity_key
WHERE f.perspective_key = 1 AND f.flow_key = 1 AND dp.is_aggregate = FALSE
  AND dd.calendar_year BETWEEN 2021 AND 2023
  AND dp.partner_name IN ('USA', 'China', 'Rep. of Korea', 'Japan', 'Germany')
  AND dc.commodity_group IN ('Nhóm 1 · Điện tử – máy móc', 'Nhóm 3 · Nông sản – thực phẩm')
GROUP BY dp.partner_name, dc.commodity_group
ORDER BY dp.partner_name, export_billion_usd DESC;

-- [6.2.4] OLAP Drill-across: fact_trade <-> fact_commodity_price (CH8)
SELECT
    calendar_year,
    hs6,
    hs_desc_vi,
    ROUND(AVG(vn_unit_price_usd_per_kg), 2) AS avg_vn_usd_kg,
    ROUND(AVG(world_price_usd_per_kg), 2) AS avg_world_usd_kg,
    ROUND(AVG(price_gap_pct), 2) AS avg_price_gap_pct
FROM mart.mart_price_position
WHERE calendar_year = 2023
GROUP BY calendar_year, hs6, hs_desc_vi
ORDER BY hs6;
