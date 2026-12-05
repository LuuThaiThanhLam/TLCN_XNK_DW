CREATE DATABASE IF NOT EXISTS olap_xnk;

-- 13 Dimensions
CREATE TABLE IF NOT EXISTS olap_xnk.dim_date (
    date_key                  Int32,
    calendar_year             Int16,
    quarter                   Nullable(UInt8),
    month                     Nullable(UInt8),
    granularity               LowCardinality(String),
    date_label                String,
    is_lunar_new_year_month   UInt8,
    lunar_new_year_date       Nullable(Date)
) ENGINE = MergeTree()
ORDER BY (date_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_partner (
    partner_key     Int32,
    code_comtrade   String,
    partner_name    String,
    iso3            Nullable(String),
    is_aggregate    UInt8,
    is_vietnam      UInt8,
    region          LowCardinality(Nullable(String)),
    sub_region      LowCardinality(Nullable(String)),
    income_group    LowCardinality(Nullable(String)),
    is_current      UInt8
) ENGINE = MergeTree()
ORDER BY (partner_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_reporter (
    reporter_key    Int32,
    code_comtrade   String,
    reporter_name   String,
    iso3            Nullable(String),
    is_aggregate    UInt8,
    is_vietnam      UInt8,
    region          LowCardinality(Nullable(String)),
    sub_region      LowCardinality(Nullable(String)),
    income_group    LowCardinality(Nullable(String)),
    is_current      UInt8
) ENGINE = MergeTree()
ORDER BY (reporter_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_commodity (
    commodity_key   Int32,
    hs6             FixedString(6),
    hs4             FixedString(4),
    hs2             FixedString(2),
    name_en         String,
    commodity_group LowCardinality(String),
    bridge_flag     UInt8,
    bridge_note     Nullable(String),
    is_current      UInt8
) ENGINE = MergeTree()
ORDER BY (commodity_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_flow (
    flow_key            UInt8,
    flow_code           FixedString(1),
    name_vi             String,
    vn_side_meaning     String,
    mirror_side_meaning String
) ENGINE = MergeTree()
ORDER BY (flow_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_perspective (
    perspective_key  UInt8,
    code             LowCardinality(String),
    label_vi         String,
    reliability_note String
) ENGINE = MergeTree()
ORDER BY (perspective_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_tariff_type (
    tariff_type_key UInt8,
    code            LowCardinality(String),
    label_vi        String,
    coverage_note   String
) ENGINE = MergeTree()
ORDER BY (tariff_type_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_indicator (
    indicator_key UInt8,
    code_wb       String,
    name_en       String,
    unit          String
) ENGINE = MergeTree()
ORDER BY (indicator_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_fta (
    fta_key         UInt8,
    fta_code        LowCardinality(String),
    fta_name_en     String,
    fta_name_vi     String,
    fta_type        LowCardinality(String),
    signed_date     Nullable(Date),
    effective_date  Nullable(Date),
    status          LowCardinality(String)
) ENGINE = MergeTree()
ORDER BY (fta_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_unit_of_measure (
    unit_key      Int16,
    unit_code     String,
    unit_abbr     String,
    unit_name_vi  String,
    unit_source   LowCardinality(String)
) ENGINE = MergeTree()
ORDER BY (unit_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_world_commodity (
    world_commodity_key   Int16,
    world_commodity_code  String,
    world_commodity_name  String,
    default_unit_label    String,
    commodity_category    LowCardinality(String)
) ENGINE = MergeTree()
ORDER BY (world_commodity_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_model (
    model_key             Int16,
    run_id                String,
    model_code            String,
    algorithm             String,
    silhouette_score      Nullable(Decimal(8, 4)),
    davies_bouldin_score  Nullable(Decimal(8, 4))
) ENGINE = MergeTree()
ORDER BY (model_key);

CREATE TABLE IF NOT EXISTS olap_xnk.dim_audit (
    audit_key     Int32,
    batch_id      String,
    source_system String,
    staging_file  String,
    extracted_at  Nullable(String),
    row_count     Int64
) ENGINE = MergeTree()
ORDER BY (audit_key);

-- 1 Bridge
CREATE TABLE IF NOT EXISTS olap_xnk.bridge_partner_fta (
    partner_key        Int32,
    fta_key            UInt8,
    effective_date     Nullable(Date),
    allocation_factor  Decimal(8, 6),
    partner_fta_count  UInt8
) ENGINE = MergeTree()
ORDER BY (partner_key, fta_key);

-- 5 Facts
CREATE TABLE IF NOT EXISTS olap_xnk.fact_trade (
    trade_key         Int64,
    date_key          Int32,
    calendar_year     Int16,
    month             UInt8,
    partner_key       Int32,
    reporter_key      Int32,
    commodity_key     Int32,
    flow_key          UInt8,
    perspective_key   UInt8,
    qty_unit_key      Int16,
    audit_key         Int32,
    primary_value_usd Decimal(18, 3),
    net_wgt_kg        Nullable(Decimal(18, 3)),
    qty               Nullable(Decimal(18, 3)),
    fob_value_usd     Nullable(Decimal(18, 3)),
    cif_value_usd     Nullable(Decimal(18, 3)),
    hs6_reported      FixedString(6)
) ENGINE = MergeTree()
PARTITION BY calendar_year
ORDER BY (perspective_key, flow_key, partner_key, commodity_key, date_key);

CREATE TABLE IF NOT EXISTS olap_xnk.fact_tariff_rate (
    tariff_key      Int64,
    date_key        Int32,
    calendar_year   Int16,
    partner_key     Int32,
    commodity_key   Int32,
    tariff_type_key UInt8,
    audit_key       Int32,
    combo_code      LowCardinality(String),
    ad_valorem_pct  Nullable(Decimal(9, 4)),
    measure_label   Nullable(String),
    min_rate        Nullable(Decimal(9, 4)),
    max_rate        Nullable(Decimal(9, 4)),
    total_lines     Nullable(Int32),
    mfn_lines       Nullable(Int32),
    pref_lines      Nullable(Int32),
    datatype        LowCardinality(Nullable(String))
) ENGINE = MergeTree()
ORDER BY (date_key, partner_key, commodity_key, tariff_type_key, combo_code);

CREATE TABLE IF NOT EXISTS olap_xnk.fact_macro_indicator (
    macro_key     Int64,
    date_key      Int32,
    calendar_year Int16,
    partner_key   Int32,
    indicator_key UInt8,
    audit_key     Int32,
    value         Nullable(Decimal(18, 2))
) ENGINE = MergeTree()
ORDER BY (date_key, partner_key, indicator_key);

CREATE TABLE IF NOT EXISTS olap_xnk.fact_commodity_price (
    price_key           Int64,
    date_key            Int32,
    calendar_year       Int16,
    month               UInt8,
    world_commodity_key Int16,
    unit_key            Int16,
    audit_key           Int32,
    price_usd           Decimal(18, 4)
) ENGINE = MergeTree()
ORDER BY (date_key, world_commodity_key);

CREATE TABLE IF NOT EXISTS olap_xnk.fact_partner_segment (
    segment_key    Int64,
    date_key       Int32,
    calendar_year  Int16,
    partner_key    Int32,
    model_key      Int16,
    audit_key      Int32,
    cluster_id     Int32,
    cluster_label  String
) ENGINE = MergeTree()
ORDER BY (calendar_year, partner_key, model_key);

-- 10 Marts
CREATE TABLE IF NOT EXISTS olap_xnk.mart_trade_reconciliation (
    date_key              Int32,
    calendar_year         Int16,
    date_label            String,
    partner_key           Int32,
    partner_name          String,
    region                LowCardinality(Nullable(String)),
    sub_region            LowCardinality(Nullable(String)),
    commodity_key         Int32,
    hs6                   FixedString(6),
    commodity_group       LowCardinality(String),
    flow_key              UInt8,
    flow_name             String,
    vn_value              Nullable(Decimal(18, 3)),
    mirror_value_raw      Nullable(Decimal(18, 3)),
    cif_fob_factor_pct    Decimal(5, 2),
    mirror_value_adjusted Nullable(Decimal(18, 3)),
    best_estimate_usd     Nullable(Decimal(18, 3)),
    abs_diff_usd          Nullable(Decimal(18, 3)),
    pct_diff_vs_vn        Nullable(Decimal(18, 4)),
    discrepancy_level     LowCardinality(String),
    data_source_flag      LowCardinality(String),
    reconciliation_note   Nullable(String)
) ENGINE = MergeTree()
PARTITION BY calendar_year
ORDER BY (discrepancy_level, partner_key, commodity_key, date_key);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_trade_summary_yearly (
    calendar_year        Int16,
    partner_key          Int32,
    partner_name         String,
    region               LowCardinality(Nullable(String)),
    sub_region           LowCardinality(Nullable(String)),
    has_fta_with_vn      UInt8,
    fta_name             Nullable(String),
    commodity_key        Int32,
    hs6                  FixedString(6),
    hs4                  FixedString(4),
    hs2                  FixedString(2),
    commodity_group      LowCardinality(String),
    commodity_name       String,
    flow_key             UInt8,
    flow_name            String,
    total_value_usd      Decimal(18, 3),
    total_net_wgt_kg     Decimal(18, 3),
    total_fob_usd        Decimal(18, 3),
    total_cif_usd        Decimal(18, 3),
    monthly_record_count Int32
) ENGINE = MergeTree()
PARTITION BY calendar_year
ORDER BY (flow_key, partner_key, commodity_key);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_trade_balance (
    calendar_year        Int16,
    partner_key          Int32,
    partner_name         String,
    region               LowCardinality(Nullable(String)),
    has_fta_with_vn      UInt8,
    fta_name             Nullable(String),
    export_value_usd     Decimal(18, 3),
    import_value_usd     Decimal(18, 3),
    trade_balance_usd    Decimal(18, 3),
    commodity_diversity  Int32
) ENGINE = MergeTree()
ORDER BY (calendar_year, partner_key);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_market_concentration (
    calendar_year        Int16,
    flow_key             UInt8,
    flow_name            String,
    hhi_index            Int32,
    cr4_pct              Decimal(6, 2),
    active_partner_count Int32
) ENGINE = MergeTree()
ORDER BY (calendar_year, flow_key);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_seasonality_monthly (
    month              UInt8,
    flow_key           UInt8,
    flow_name          String,
    avg_monthly_usd    Decimal(18, 0),
    min_monthly_usd    Decimal(18, 0),
    max_monthly_usd    Decimal(18, 0),
    year_count         Int32,
    seasonal_index_pct Decimal(6, 2),
    season_label       LowCardinality(String)
) ENGINE = MergeTree()
ORDER BY (flow_key, month);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_tariff_weighted (
    calendar_year           Int16,
    partner_key             Int32,
    partner_name            String,
    has_fta_with_vn         UInt8,
    fta_code                LowCardinality(String),
    allocation_factor       Decimal(8, 6),
    commodity_group         LowCardinality(String),
    tariff_type_code        LowCardinality(String),
    tariff_type_label       String,
    combo_code              LowCardinality(String),
    weighted_avg_tariff_pct Nullable(Decimal(9, 4)),
    total_tariff_lines      Int32
) ENGINE = MergeTree()
ORDER BY (calendar_year, partner_key, fta_code, commodity_group, tariff_type_code);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_trade_macro_yearly (
    calendar_year               Int16,
    partner_key                 Int32,
    partner_name                String,
    iso3                        Nullable(String),
    region                      LowCardinality(Nullable(String)),
    export_value_usd            Decimal(18, 3),
    import_value_usd            Decimal(18, 3),
    total_trade_usd             Decimal(18, 3),
    gdp_usd                     Nullable(Decimal(18, 2)),
    gdp_per_capita_usd          Nullable(Decimal(18, 2)),
    cpi_inflation_pct           Nullable(Decimal(10, 4)),
    exchange_rate_lcu_usd       Nullable(Decimal(14, 4)),
    trade_pct_of_gdp            Nullable(Decimal(10, 4)),
    vn_trade_to_partner_gdp_pct Nullable(Decimal(14, 4))
) ENGINE = MergeTree()
ORDER BY (calendar_year, partner_key);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_trade_indices (
    calendar_year       Int16,
    partner_key         Int32,
    partner_name        String,
    commodity_group     LowCardinality(String),
    export_usd          Decimal(18, 3),
    import_usd          Decimal(18, 3),
    total_trade_usd     Decimal(18, 3),
    grubel_lloyd_index  Nullable(Decimal(6, 4)),
    export_product_hhi  Nullable(Decimal(10, 2)),
    import_product_hhi  Nullable(Decimal(10, 2))
) ENGINE = MergeTree()
ORDER BY (calendar_year, partner_key, commodity_group);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_price_position (
    date_key                  Int32,
    calendar_year             Int16,
    month                     UInt8,
    hs6                       FixedString(6),
    hs_desc_vi                String,
    world_commodity_code      String,
    world_commodity_name      String,
    export_usd                Decimal(18, 2),
    net_wgt_kg                Decimal(18, 2),
    vn_unit_price_usd_per_kg  Nullable(Decimal(14, 4)),
    world_price_usd_per_kg    Nullable(Decimal(14, 4)),
    price_gap_pct             Nullable(Decimal(10, 2))
) ENGINE = MergeTree()
ORDER BY (date_key, hs6);

CREATE TABLE IF NOT EXISTS olap_xnk.mart_market_attractiveness (
    calendar_year         Int16,
    partner_key           Int32,
    partner_name          String,
    region                LowCardinality(Nullable(String)),
    export_usd            Decimal(18, 2),
    import_usd            Decimal(18, 2),
    total_trade_usd       Decimal(18, 2),
    yoy_growth_pct        Nullable(Decimal(10, 2)),
    fta_count             Int32,
    gdp_per_capita_usd    Nullable(Decimal(18, 2)),
    cluster_id            Int32,
    cluster_label         String,
    attractiveness_score  Decimal(6, 2),
    market_rank           Int32,
    early_warning_flag    LowCardinality(String)
) ENGINE = MergeTree()
ORDER BY (calendar_year, market_rank, partner_key);
