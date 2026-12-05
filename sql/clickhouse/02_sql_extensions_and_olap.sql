-- ClickHouse OLAP SQL Extensions (ROLLUP, CUBE, GROUPING SETS, Pivot, Window Functions)

-- 1. WITH ROLLUP: Kim ngach theo Nam -> Khu vuc -> Luong
SELECT
    dd.calendar_year,
    dp.region,
    df.name_vi AS flow_name,
    round(sum(f.primary_value_usd) / 1e9, 2) AS total_billion_usd
FROM olap_xnk.fact_trade AS f
INNER JOIN olap_xnk.dim_date AS dd    ON dd.date_key    = f.date_key
INNER JOIN olap_xnk.dim_partner AS dp ON dp.partner_key = f.partner_key
INNER JOIN olap_xnk.dim_flow AS df    ON df.flow_key    = f.flow_key
WHERE f.perspective_key = 1
  AND dp.is_aggregate = 0
  AND dd.granularity = 'MONTH'
GROUP BY dd.calendar_year, dp.region, df.name_vi WITH ROLLUP
ORDER BY dd.calendar_year, dp.region, df.name_vi;

-- 2. WITH CUBE: Da chieu Nam x Nhom hang x Luong (2021-2023)
SELECT
    dd.calendar_year,
    dc.commodity_group,
    df.name_vi AS flow_name,
    round(sum(f.primary_value_usd) / 1e9, 2) AS total_billion_usd
FROM olap_xnk.fact_trade AS f
INNER JOIN olap_xnk.dim_date AS dd      ON dd.date_key      = f.date_key
INNER JOIN olap_xnk.dim_partner AS dp   ON dp.partner_key   = f.partner_key
INNER JOIN olap_xnk.dim_commodity AS dc ON dc.commodity_key = f.commodity_key
INNER JOIN olap_xnk.dim_flow AS df      ON df.flow_key      = f.flow_key
WHERE f.perspective_key = 1
  AND dp.is_aggregate = 0
  AND dd.granularity = 'MONTH'
  AND dd.calendar_year BETWEEN 2021 AND 2023
GROUP BY dd.calendar_year, dc.commodity_group, df.name_vi WITH CUBE
ORDER BY dd.calendar_year, dc.commodity_group, df.name_vi;

-- 3. Pivot Table: Top 10 doi tac xuat khau x Nam (ty USD)
SELECT
    partner_name,
    round(sumIf(export_value_usd, calendar_year = 2019) / 1e9, 2) AS y2019,
    round(sumIf(export_value_usd, calendar_year = 2020) / 1e9, 2) AS y2020,
    round(sumIf(export_value_usd, calendar_year = 2021) / 1e9, 2) AS y2021,
    round(sumIf(export_value_usd, calendar_year = 2022) / 1e9, 2) AS y2022,
    round(sumIf(export_value_usd, calendar_year = 2023) / 1e9, 2) AS y2023,
    round(sum(export_value_usd) / 1e9, 2) AS total_2015_2023
FROM olap_xnk.mart_trade_balance
GROUP BY partner_name
ORDER BY total_2015_2023 DESC
LIMIT 10;
