from __future__ import annotations

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from ingestion.common import PROJECT_ROOT, get_clickhouse_client, get_pg_connection, load_config

SYNC_SPECS = [
    # 13 Dimensions
    {
        "pg_table": "core_dwh.dim_date",
        "ch_table": "olap_xnk.dim_date",
        "cols": ["date_key", "calendar_year", "quarter", "month", "granularity", "date_label", "is_lunar_new_year_month", "lunar_new_year_date"],
        "bool_idx": [6],
    },
    {
        "pg_table": "core_dwh.dim_partner",
        "ch_table": "olap_xnk.dim_partner",
        "cols": ["partner_key", "code_comtrade", "partner_name", "iso3", "is_aggregate", "is_vietnam", "region", "sub_region", "income_group", "is_current"],
        "bool_idx": [4, 5, 9],
    },
    {
        "pg_table": "core_dwh.dim_reporter",
        "ch_table": "olap_xnk.dim_reporter",
        "cols": ["reporter_key", "code_comtrade", "reporter_name", "iso3", "is_aggregate", "is_vietnam", "region", "sub_region", "income_group", "is_current"],
        "bool_idx": [4, 5, 9],
    },
    {
        "pg_table": "core_dwh.dim_commodity",
        "ch_table": "olap_xnk.dim_commodity",
        "cols": ["commodity_key", "hs6", "hs4", "hs2", "name_en", "commodity_group", "bridge_flag", "bridge_note", "is_current"],
        "bool_idx": [6, 8],
    },
    {
        "pg_table": "core_dwh.dim_flow",
        "ch_table": "olap_xnk.dim_flow",
        "cols": ["flow_key", "flow_code", "name_vi", "vn_side_meaning", "mirror_side_meaning"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.dim_perspective",
        "ch_table": "olap_xnk.dim_perspective",
        "cols": ["perspective_key", "code", "label_vi", "reliability_note"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.dim_tariff_type",
        "ch_table": "olap_xnk.dim_tariff_type",
        "cols": ["tariff_type_key", "code", "label_vi", "coverage_note"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.dim_indicator",
        "ch_table": "olap_xnk.dim_indicator",
        "cols": ["indicator_key", "code_wb", "name_en", "unit"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.dim_fta",
        "ch_table": "olap_xnk.dim_fta",
        "cols": ["fta_key", "fta_code", "fta_name_en", "fta_name_vi", "fta_type", "signed_date", "effective_date", "status"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.dim_unit_of_measure",
        "ch_table": "olap_xnk.dim_unit_of_measure",
        "cols": ["unit_key", "unit_code", "unit_abbr", "unit_name_vi", "unit_source"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.dim_world_commodity",
        "ch_table": "olap_xnk.dim_world_commodity",
        "cols": ["world_commodity_key", "world_commodity_code", "world_commodity_name", "default_unit_label", "commodity_category"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.dim_model",
        "ch_table": "olap_xnk.dim_model",
        "cols": ["model_key", "run_id", "model_code", "algorithm", "silhouette_score", "davies_bouldin_score"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.dim_audit",
        "ch_table": "olap_xnk.dim_audit",
        "cols": ["audit_key", "batch_id", "source_system", "staging_file", "extracted_at", "row_count"],
        "bool_idx": [],
    },
    # 1 Bridge
    {
        "pg_table": "core_dwh.bridge_partner_fta",
        "ch_table": "olap_xnk.bridge_partner_fta",
        "cols": ["partner_key", "fta_key", "effective_date", "allocation_factor", "partner_fta_count"],
        "bool_idx": [],
    },
    # 5 Facts
    {
        "pg_table": "core_dwh.fact_trade",
        "ch_table": "olap_xnk.fact_trade",
        "cols": [
            "trade_key", "date_key", "calendar_year", "month", "partner_key",
            "reporter_key", "commodity_key", "flow_key", "perspective_key",
            "qty_unit_key", "audit_key", "primary_value_usd", "net_wgt_kg",
            "qty", "fob_value_usd", "cif_value_usd", "hs6_reported",
        ],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.fact_tariff_rate",
        "ch_table": "olap_xnk.fact_tariff_rate",
        "cols": [
            "tariff_key", "date_key", "calendar_year", "partner_key",
            "commodity_key", "tariff_type_key", "audit_key", "combo_code",
            "ad_valorem_pct", "measure_label", "min_rate", "max_rate",
            "total_lines", "mfn_lines", "pref_lines", "datatype",
        ],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.fact_macro_indicator",
        "ch_table": "olap_xnk.fact_macro_indicator",
        "cols": ["macro_key", "date_key", "calendar_year", "partner_key", "indicator_key", "audit_key", "value"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.fact_commodity_price",
        "ch_table": "olap_xnk.fact_commodity_price",
        "cols": ["price_key", "date_key", "calendar_year", "month", "world_commodity_key", "unit_key", "audit_key", "price_usd"],
        "bool_idx": [],
    },
    {
        "pg_table": "core_dwh.fact_partner_segment",
        "ch_table": "olap_xnk.fact_partner_segment",
        "cols": ["segment_key", "date_key", "calendar_year", "partner_key", "model_key", "audit_key", "cluster_id", "cluster_label"],
        "bool_idx": [],
    },
    # 10 Marts
    {
        "pg_table": "mart.mart_trade_reconciliation",
        "ch_table": "olap_xnk.mart_trade_reconciliation",
        "cols": [
            "date_key", "calendar_year", "date_label", "partner_key",
            "partner_name", "region", "sub_region", "commodity_key",
            "hs6", "commodity_group", "flow_key", "flow_name",
            "vn_value", "mirror_value_raw", "cif_fob_factor_pct",
            "mirror_value_adjusted", "best_estimate_usd", "abs_diff_usd",
            "pct_diff_vs_vn", "discrepancy_level", "data_source_flag",
            "reconciliation_note",
        ],
        "bool_idx": [],
    },
    {
        "pg_table": "mart.mart_trade_summary_yearly",
        "ch_table": "olap_xnk.mart_trade_summary_yearly",
        "cols": [
            "calendar_year", "partner_key", "partner_name", "region", "sub_region",
            "has_fta_with_vn", "fta_name", "commodity_key", "hs6", "hs4", "hs2",
            "commodity_group", "commodity_name", "flow_key", "flow_name",
            "total_value_usd", "total_net_wgt_kg", "total_fob_usd", "total_cif_usd",
            "monthly_record_count",
        ],
        "bool_idx": [5],
    },
    {
        "pg_table": "mart.mart_trade_balance",
        "ch_table": "olap_xnk.mart_trade_balance",
        "cols": [
            "calendar_year", "partner_key", "partner_name", "region",
            "has_fta_with_vn", "fta_name", "export_value_usd", "import_value_usd",
            "trade_balance_usd", "commodity_diversity",
        ],
        "bool_idx": [4],
    },
    {
        "pg_table": "mart.mart_market_concentration",
        "ch_table": "olap_xnk.mart_market_concentration",
        "cols": ["calendar_year", "flow_key", "flow_name", "hhi_index", "cr4_pct", "active_partner_count"],
        "bool_idx": [],
    },
    {
        "pg_table": "mart.mart_seasonality_monthly",
        "ch_table": "olap_xnk.mart_seasonality_monthly",
        "cols": ["month", "flow_key", "flow_name", "avg_monthly_usd", "min_monthly_usd", "max_monthly_usd", "year_count", "seasonal_index_pct", "season_label"],
        "bool_idx": [],
    },
    {
        "pg_table": "mart.mart_tariff_weighted",
        "ch_table": "olap_xnk.mart_tariff_weighted",
        "cols": [
            "calendar_year", "partner_key", "partner_name", "has_fta_with_vn",
            "fta_code", "allocation_factor", "commodity_group", "tariff_type_code",
            "tariff_type_label", "combo_code", "weighted_avg_tariff_pct", "total_tariff_lines",
        ],
        "bool_idx": [3],
    },
    {
        "pg_table": "mart.mart_trade_macro_yearly",
        "ch_table": "olap_xnk.mart_trade_macro_yearly",
        "cols": [
            "calendar_year", "partner_key", "partner_name", "iso3", "region",
            "export_value_usd", "import_value_usd", "total_trade_usd",
            "gdp_usd", "gdp_per_capita_usd", "cpi_inflation_pct",
            "exchange_rate_lcu_usd", "trade_pct_of_gdp", "vn_trade_to_partner_gdp_pct",
        ],
        "bool_idx": [],
    },
    {
        "pg_table": "mart.mart_trade_indices",
        "ch_table": "olap_xnk.mart_trade_indices",
        "cols": [
            "calendar_year", "partner_key", "partner_name", "commodity_group",
            "export_usd", "import_usd", "total_trade_usd", "grubel_lloyd_index",
            "export_product_hhi", "import_product_hhi",
        ],
        "bool_idx": [],
    },
    {
        "pg_table": "mart.mart_price_position",
        "ch_table": "olap_xnk.mart_price_position",
        "cols": [
            "date_key", "calendar_year", "month", "hs6", "hs_desc_vi",
            "world_commodity_code", "world_commodity_name", "export_usd",
            "net_wgt_kg", "vn_unit_price_usd_per_kg", "world_price_usd_per_kg", "price_gap_pct",
        ],
        "bool_idx": [],
    },
    {
        "pg_table": "mart.mart_market_attractiveness",
        "ch_table": "olap_xnk.mart_market_attractiveness",
        "cols": [
            "calendar_year", "partner_key", "partner_name", "region",
            "export_usd", "import_usd", "total_trade_usd", "yoy_growth_pct",
            "fta_count", "gdp_per_capita_usd", "cluster_id", "cluster_label",
            "attractiveness_score", "market_rank", "early_warning_flag",
        ],
        "bool_idx": [],
    },
]


def _normalize_row(row: tuple, bool_idx: list[int]) -> list:
    if not bool_idx:
        return list(row)
    items = list(row)
    for idx in bool_idx:
        if items[idx] is not None:
            items[idx] = 1 if bool(items[idx]) else 0
    return items


def _ensure_ch_schema(ch_client, reset: bool = False) -> None:
    if reset:
        ch_client.command("DROP DATABASE IF EXISTS olap_xnk")
    sql_path = PROJECT_ROOT / "sql" / "clickhouse" / "00_init_olap.sql"
    if not sql_path.exists():
        sql_path = PROJECT_ROOT / "docker" / "clickhouse" / "init_olap.sql"
    init_sql = sql_path.read_text(encoding="utf-8")
    for stmt in init_sql.split(";"):
        cleaned = stmt.strip()
        if cleaned:
            ch_client.command(cleaned)


def sync_all(
    batch_size: int = 50000,
    reset_schema: bool = False,
    only_tables: list[str] | None = None,
) -> dict[str, tuple[int, int]]:
    cfg = load_config()
    pg_conn = get_pg_connection(cfg)
    ch_client = get_clickhouse_client(cfg)
    summary: dict[str, tuple[int, int]] = {}

    try:
        _ensure_ch_schema(ch_client, reset=reset_schema)
        specs = (
            [s for s in SYNC_SPECS if s["pg_table"] in only_tables or s["ch_table"] in only_tables]
            if only_tables
            else SYNC_SPECS
        )
        for spec in specs:
            pg_table = spec["pg_table"]
            ch_table = spec["ch_table"]
            cols = spec["cols"]
            bool_idx = spec["bool_idx"]
            col_sql = ", ".join(cols)

            ch_client.command(f"TRUNCATE TABLE IF EXISTS {ch_table}")

            pg_total = 0
            with pg_conn.cursor(name=f"cur_{pg_table.replace('.', '_')}") as cur:
                cur.itersize = batch_size
                cur.execute(f"SELECT {col_sql} FROM {pg_table}")
                while True:
                    batch = cur.fetchmany(batch_size)
                    if not batch:
                        break
                    normalized = [_normalize_row(r, bool_idx) for r in batch]
                    ch_client.insert(ch_table, normalized, column_names=cols)
                    pg_total += len(normalized)

            ch_total = int(ch_client.query(f"SELECT count() FROM {ch_table}").first_row[0])
            if pg_total != ch_total:
                raise RuntimeError(
                    f"Row count mismatch after sync {pg_table} -> {ch_table}: PG={pg_total}, CH={ch_total}"
                )
            summary[ch_table] = (pg_total, ch_total)
            print(f"[CH SYNC] {pg_table} -> {ch_table}: {ch_total:,} rows verified")
    finally:
        pg_conn.close()
        ch_client.close()

    return summary


def main() -> int:
    parser = argparse.ArgumentParser(description="Sync PostgreSQL DWH tables to ClickHouse OLAP")
    parser.add_argument("--batch-size", type=int, default=50000)
    parser.add_argument("--reset-schema", action="store_true", help="Drop and recreate olap_xnk schema before sync")
    parser.add_argument("--tables", nargs="*", default=None, help="Optional subset of pg_table or ch_table names to sync")
    args = parser.parse_args()
    sync_all(batch_size=args.batch_size, reset_schema=args.reset_schema, only_tables=args.tables)
    return 0


if __name__ == "__main__":
    sys.exit(main())
