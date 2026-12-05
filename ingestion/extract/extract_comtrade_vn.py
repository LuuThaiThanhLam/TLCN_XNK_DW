from __future__ import annotations

import argparse
import re
import sys
import threading
from pathlib import Path

import requests

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from ingestion.common import load_config, now_iso, stage_seed_csv
from ingestion.extract.base import (
    CheckpointManager,
    ComtradeKeyPool,
    audit_vn_slice,
    clean_text,
    fetch_slice_adaptive,
    merge_part_csvs,
    run_parallel_slices,
    to_float,
    to_int_str,
    write_part_csv,
)

VIETNAM_CODE = "704"
DEFAULT_YEARS = list(range(2015, 2025))
FLOWS = ("X", "M")
FILENAME = "stg_comtrade_all_partners_monthly.csv"

EXPECTED_COLS = [
    "batch_id", "period", "year", "month", "flow_code", "reporter_code",
    "partner_code", "partner_name", "is_aggregate_partner", "hs6",
    "commodity_desc", "primary_value_usd", "fob_value_usd", "cif_value_usd",
    "net_wgt_kg", "qty", "qty_unit_code", "qty_unit_abbr",
    "classification_code", "source_system", "reporting_perspective", "extracted_at",
]

_thread_local = threading.local()


def _get_session() -> requests.Session:
    if not hasattr(_thread_local, "session"):
        _thread_local.session = requests.Session()
    return _thread_local.session


def _normalize_rows(batch_rows: list[dict], batch_id: str) -> list[dict]:
    out: list[dict] = []
    extracted_ts = now_iso()
    for d in batch_rows:
        period = str(d.get("period") or "").strip()
        cmd_code = str(d.get("cmdCode") or "").strip().zfill(6)
        partner_code = to_int_str(d.get("partnerCode"))
        flow_code = str(d.get("flowCode") or "").strip()
        if not re.fullmatch(r"\d{6}", period) or not re.fullmatch(r"\d{6}", cmd_code):
            continue
        if flow_code not in ("M", "X") or not partner_code:
            continue
        if d.get("motCode") not in (None, 0, "0"):
            continue
        if d.get("partner2Code") not in (None, 0, "0"):
            continue
        if d.get("customsCode") not in (None, "C00", ""):
            continue

        out.append({
            "batch_id": batch_id,
            "period": period,
            "year": int(period[:4]),
            "month": int(period[4:6]),
            "flow_code": flow_code,
            "reporter_code": to_int_str(d.get("reporterCode")) or VIETNAM_CODE,
            "partner_code": partner_code,
            "partner_name": clean_text(d.get("partnerDesc"), 120),
            "is_aggregate_partner": partner_code == "0",
            "hs6": cmd_code,
            "commodity_desc": clean_text(d.get("cmdDesc"), 200),
            "primary_value_usd": to_float(d.get("primaryValue")),
            "fob_value_usd": to_float(d.get("fobvalue")),
            "cif_value_usd": to_float(d.get("cifvalue")),
            "net_wgt_kg": to_float(d.get("netWgt")),
            "qty": to_float(d.get("qty")),
            "qty_unit_code": to_int_str(d.get("qtyUnitCode")) or "-1",
            "qty_unit_abbr": clean_text(d.get("qtyUnitAbbr"), 32),
            "classification_code": clean_text(d.get("classificationCode"), 16),
            "source_system": "UN_COMTRADE_ALL_HS6_MONTHLY",
            "reporting_perspective": "VN_REPORTED",
            "extracted_at": extracted_ts,
        })
    return out


def extract_api(keys: list[str], dest_path: Path, years: list[int]) -> int:
    key_pool = ComtradeKeyPool(keys, start_index=0)
    parts_dir = dest_path.parent / "parts_comtrade_vn"
    ckpt = CheckpointManager(dest_path.parent / "_checkpoints" / "comtrade_vn.json")

    slices = [(y, m, f) for y in years for m in range(1, 13) for f in FLOWS]
    pending = [(y, m, f) for (y, m, f) in slices if not ckpt.is_done(f"{y}{m:02d}_{f}")]
    print(f"[VN API] Total slices={len(slices)}, pending={len(pending)}, keys={len(keys)}")

    def _worker(item: tuple[int, int, str]) -> None:
        year, month, flow = item
        period = f"{year}{month:02d}"
        slice_key = f"{period}_{flow}"
        part_path = parts_dir / f"{slice_key}.csv"
        params = {
            "reporterCode": VIETNAM_CODE,
            "cmdCode": "AG6",
            "flowCode": flow,
            "period": period,
            "partner2Code": "0",
            "customsCode": "C00",
            "motCode": "0",
            "includeDesc": "true",
        }
        raw_rows = fetch_slice_adaptive(_get_session(), key_pool, params, sleep_seconds=0.8)
        norm_rows = _normalize_rows(raw_rows, batch_id=f"VN_{slice_key}")
        write_part_csv(part_path, EXPECTED_COLS, norm_rows)
        audit_info = audit_vn_slice(norm_rows)
        ckpt.record_audit(slice_key, audit_info)
        ckpt.mark_done(slice_key, len(norm_rows), part_path.name)
        print(
            f"  [VN] {slice_key}: {len(norm_rows):,} rows | "
            f"world=${audit_info['world_usd']:,.0f} | diff={audit_info['diff_pct']}%"
        )

    if pending:
        run_parallel_slices(pending, _worker, max_workers=min(2, len(keys)))

    total_rows = merge_part_csvs(parts_dir, dest_path, EXPECTED_COLS)
    return total_rows


def main() -> int:
    cfg = load_config()
    parser = argparse.ArgumentParser(description="Extract UN Comtrade VN-Reported monthly (ALL HS6 x ALL Partners)")
    parser.add_argument("--mode", choices=["seed", "api"], default=cfg.ingestion_mode)
    parser.add_argument("--output-dir", type=Path, default=cfg.runtime_staging_dir)
    parser.add_argument("--years", nargs="+", type=int, default=DEFAULT_YEARS)
    parser.add_argument("--selftest", action="store_true")
    args = parser.parse_args()

    if args.selftest:
        assert len(EXPECTED_COLS) == 22
        print("[PASS] extract_comtrade_vn selftest")
        return 0

    dest_path = args.output_dir / FILENAME
    if args.mode == "seed":
        rows = stage_seed_csv(cfg.seed_dir / FILENAME, dest_path, EXPECTED_COLS)
        print(f"[SEED] {FILENAME}: {rows:,} rows staged to {dest_path}")
    else:
        rows = extract_api(cfg.comtrade_keys, dest_path, sorted(args.years))
        print(f"[API] {FILENAME}: {rows:,} total rows merged to {dest_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
