from __future__ import annotations

import argparse
import csv
import io
import re
import sys
from pathlib import Path

import openpyxl
import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from ingestion.common import load_config, now_iso, stage_seed_csv

PINK_SHEET_URL = (
    "https://thedocs.worldbank.org/en/doc/"
    "74e8be41ceb20fa0da750cda2f6b9e4e-0050012026/related/CMO-Historical-Data-Monthly.xlsx"
)
MIN_YEAR = 2015
MAX_YEAR = 2024
FILENAME = "stg_wb_pinksheet.csv"

EXPECTED_COLS = [
    "period", "year", "month", "commodity_code", "commodity_name",
    "unit", "price_usd", "source_system", "extracted_at",
]

COMMODITY_CODE_MAP = {
    "Crude oil, average": "CRUDE_AVG",
    "Crude oil, Brent": "CRUDE_BRENT",
    "Crude oil, Dubai": "CRUDE_DUBAI",
    "Crude oil, WTI": "CRUDE_WTI",
    "Coal, Australian": "COAL_AUS",
    "Coal, South African **": "COAL_SAFR",
    "Natural gas, US": "NGAS_US",
    "Natural gas, Europe": "NGAS_EUR",
    "Liquefied natural gas, Japan": "NGAS_JP",
    "Cocoa": "COCOA",
    "Coffee, Arabica": "COFFEE_ARABIC",
    "Coffee, Robusta": "COFFEE_ROBUS",
    "Tea, avg 3 auctions": "TEA_AVG",
    "Tea, Colombo": "TEA_COLOMBO",
    "Tea, Kolkata": "TEA_KOLKATA",
    "Tea, Mombasa": "TEA_MOMBASA",
    "Coconut oil": "COCONUT_OIL",
    "Groundnuts": "GROUNDNUTS",
    "Fish meal": "FISH_MEAL",
    "Groundnut oil **": "GROUNDNUT_OIL",
    "Palm oil": "PALM_OIL",
    "Palm kernel oil": "PALM_KERNEL_OIL",
    "Soybeans": "SOYBEANS",
    "Soybean oil": "SOYBEAN_OIL",
    "Soybean meal": "SOYBEAN_MEAL",
    "Rapeseed oil": "RAPESEED_OIL",
    "Sunflower oil": "SUNFLOWER_OIL",
    "Barley": "BARLEY",
    "Maize": "MAIZE",
    "Sorghum": "SORGHUM",
    "Rice, Thai 5%": "RICE_05",
    "Rice, Thai 25%": "RICE_25",
    "Rice, Thai A.1": "RICE_A1",
    "Rice, Viet Namese 5%": "RICE_VNM_05",
    "Wheat, US SRW": "WHEAT_US_SRW",
    "Wheat, US HRW": "WHEAT_US_HRW",
    "Banana, Europe": "BANANA_EUR",
    "Banana, US": "BANANA_US",
    "Orange": "ORANGE",
    "Beef **": "BEEF",
    "Chicken **": "CHICKEN",
    "Lamb **": "LAMB",
    "Shrimps, Mexican": "SHRIMP_MEX",
    "Sugar, EU": "SUGAR_EU",
    "Sugar, US": "SUGAR_US",
    "Sugar, world": "SUGAR_WLD",
    "Tobacco, US import u.v.": "TOBACCO",
    "Logs, Cameroon": "LOGS_CMR",
    "Logs, Malaysian": "LOGS_MYS",
    "Sawnwood, Cameroon": "SAWNWD_CMR",
    "Sawnwood, Malaysian": "SAWNWD_MYS",
    "Plywood": "PLYWOOD",
    "Cotton, A Index": "COTTON_A_INDX",
    "Rubber, TSR20 **": "RUBBER1_MYSG",
    "Rubber, RSS3": "RUBBER_RSS3",
    "Phosphate rock": "PHOSROCK",
    "DAP": "DAP",
    "TSP": "TSP",
    "Urea": "UREA_EE_BULK",
    "Potassium chloride **": "POTASH",
    "Aluminum": "ALUMINUM",
    "Iron ore, cfr spot": "IRON_ORE",
    "Copper": "COPPER",
    "Lead": "LEAD",
    "Tin": "TIN",
    "Nickel": "NICKEL",
    "Zinc": "ZINC",
    "Gold": "GOLD",
    "Platinum": "PLATINUM",
    "Silver": "SILVER",
}


def _slugify(name: str) -> str:
    cleaned = re.sub(r"[^A-Za-z0-9]+", "_", name.strip()).strip("_").upper()
    return cleaned[:24]


def extract_api(dest_path: Path) -> int:
    resp = requests.get(PINK_SHEET_URL, timeout=90)
    resp.raise_for_status()
    wb = openpyxl.load_workbook(io.BytesIO(resp.content), read_only=True, data_only=True)
    ws = wb["Monthly Prices"]

    rows_iter = ws.iter_rows(values_only=True)
    headers: tuple | None = None
    units: tuple | None = None
    for idx, row in enumerate(rows_iter):
        if idx == 4:
            headers = row
        elif idx == 5:
            units = row
            break

    if not headers or not units:
        raise RuntimeError("Could not locate Pink Sheet header/unit rows.")

    col_meta: list[tuple[int, str, str, str]] = []
    for col_idx in range(1, len(headers)):
        raw_name = headers[col_idx]
        if not raw_name:
            continue
        name_clean = str(raw_name).strip()
        if "index" in name_clean.lower() and name_clean != "Cotton, A Index":
            continue
        code = COMMODITY_CODE_MAP.get(name_clean) or _slugify(name_clean)
        unit_raw = str(units[col_idx] or "").strip().strip("()")
        col_meta.append((col_idx, code, name_clean.replace(" **", ""), unit_raw))

    extracted_ts = now_iso()
    out_rows: list[dict] = []
    for row in rows_iter:
        period_raw = str(row[0] or "").strip()
        m = re.fullmatch(r"(\d{4})M(\d{2})", period_raw)
        if not m:
            continue
        year, month = int(m.group(1)), int(m.group(2))
        if year < MIN_YEAR or year > MAX_YEAR:
            continue
        period = f"{year}{month:02d}"
        for col_idx, code, cname, unit in col_meta:
            val = row[col_idx] if col_idx < len(row) else None
            if val is None or isinstance(val, str):
                try:
                    val_f = float(val) if val not in (None, "", "…", "..", "...") else None
                except ValueError:
                    val_f = None
            else:
                val_f = float(val)
            if val_f is None:
                continue
            out_rows.append({
                "period": period,
                "year": year,
                "month": month,
                "commodity_code": code,
                "commodity_name": cname,
                "unit": unit,
                "price_usd": round(val_f, 4),
                "source_system": "World Bank Pink Sheet (CMO Monthly)",
                "extracted_at": extracted_ts,
            })

    dest_path.parent.mkdir(parents=True, exist_ok=True)
    with dest_path.open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=EXPECTED_COLS)
        writer.writeheader()
        writer.writerows(out_rows)
    return len(out_rows)


def main() -> int:
    cfg = load_config()
    parser = argparse.ArgumentParser(description="Extract World Bank Pink Sheet monthly commodity prices")
    parser.add_argument("--mode", choices=["seed", "api"], default=cfg.ingestion_mode)
    parser.add_argument("--output-dir", type=Path, default=cfg.runtime_staging_dir)
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()

    if args.selftest:
        assert len(EXPECTED_COLS) == 9
        print("[PASS] extract_wb_pinksheet selftest")
        return 0

    dest_path = args.output_dir / FILENAME
    if args.mode == "seed":
        rows = stage_seed_csv(cfg.seed_dir / FILENAME, dest_path, EXPECTED_COLS)
        print(f"[SEED] {FILENAME}: {rows:,} rows staged to {dest_path}")
    else:
        rows = extract_api(dest_path)
        print(f"[API] {FILENAME}: {rows:,} rows extracted to {dest_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
