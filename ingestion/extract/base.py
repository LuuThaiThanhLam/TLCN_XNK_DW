from __future__ import annotations

import csv
import json
import re
import threading
import time
from pathlib import Path
from typing import Any, Callable

import requests

COMTRADE_DATA_URL = "https://comtradeapi.un.org/data/v1/get/C/M/HS"
MAX_RECORDS_PER_CALL = 100000
SPLIT_THRESHOLD = 95000

HS2_CHAPTER_GROUPS = [
    ",".join(f"{c:02d}" for c in range(1, 25)),
    ",".join(f"{c:02d}" for c in range(25, 50)),
    ",".join(f"{c:02d}" for c in range(50, 75)),
    ",".join(f"{c:02d}" for c in range(75, 100)),
]


def clean_text(value: object, limit: int = 300) -> str:
    text = "" if value is None else str(value)
    return re.sub(r"\s+", " ", text).strip()[:limit]


def to_float(value: object) -> float | None:
    if value is None or value == "":
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def to_int_str(value: object) -> str:
    if value is None or value == "":
        return ""
    s = str(value).strip()
    if s.endswith(".0"):
        s = s[:-2]
    return s


class ComtradeKeyPool:
    """Thread-safe key pool supporting automatic rotation on rate-limit or quota exhaustion."""

    def __init__(self, keys: list[str], start_index: int = 0) -> None:
        valid = [k.strip() for k in keys if k and not k.strip().startswith("your_")]
        if not valid:
            raise RuntimeError("At least one valid UN Comtrade API key is required.")
        self._keys = valid
        self._idx = start_index % len(valid)
        self._exhausted: set[int] = set()
        self._lock = threading.Lock()

    def current_key(self) -> tuple[int, str]:
        with self._lock:
            if len(self._exhausted) >= len(self._keys):
                raise RuntimeError("All UN Comtrade API keys have reached quota/exhaustion.")
            while self._idx in self._exhausted:
                self._idx = (self._idx + 1) % len(self._keys)
            return self._idx, self._keys[self._idx]

    def rotate(self, failed_idx: int, mark_exhausted: bool = False) -> tuple[int, str]:
        with self._lock:
            if mark_exhausted:
                self._exhausted.add(failed_idx)
            if len(self._exhausted) >= len(self._keys):
                raise RuntimeError("All UN Comtrade API keys have reached quota/exhaustion.")
            self._idx = (failed_idx + 1) % len(self._keys)
            while self._idx in self._exhausted:
                self._idx = (self._idx + 1) % len(self._keys)
            return self._idx, self._keys[self._idx]


class CheckpointManager:
    """Persistent JSON checkpoint per extraction slice."""

    def __init__(self, path: Path) -> None:
        self.path = path
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self._lock = threading.Lock()
        self.state: dict[str, Any] = self._load()

    def _load(self) -> dict[str, Any]:
        if self.path.exists():
            try:
                return json.loads(self.path.read_text(encoding="utf-8"))
            except Exception:
                return {"done": {}, "audit": {}}
        return {"done": {}, "audit": {}}

    def save(self) -> None:
        with self._lock:
            tmp = self.path.with_suffix(".tmp")
            tmp.write_text(json.dumps(self.state, indent=2, ensure_ascii=False), encoding="utf-8")
            tmp.replace(self.path)

    def is_done(self, slice_key: str) -> bool:
        return slice_key in self.state.get("done", {})

    def mark_done(self, slice_key: str, row_count: int, part_file: str) -> None:
        with self._lock:
            self.state.setdefault("done", {})[slice_key] = {
                "rows": row_count,
                "part_file": part_file,
            }
        self.save()

    def record_audit(self, slice_key: str, audit_info: dict[str, Any]) -> None:
        with self._lock:
            self.state.setdefault("audit", {})[slice_key] = audit_info
        self.save()


def fetch_comtrade_once(
    session: requests.Session,
    key_pool: ComtradeKeyPool,
    base_params: dict[str, str],
    sleep_seconds: float = 0.8,
) -> list[dict[str, Any]]:
    """Call UN Comtrade v1 API with automatic key rotation and retry."""
    max_attempts = 6
    for attempt in range(1, max_attempts + 1):
        key_idx, key = key_pool.current_key()
        params = {**base_params, "subscription-key": key, "maxrecords": str(MAX_RECORDS_PER_CALL)}
        headers = {"Cache-Control": "no-cache", "Ocp-Apim-Subscription-Key": key}
        try:
            resp = session.get(COMTRADE_DATA_URL, params=params, headers=headers, timeout=60)
            if resp.status_code == 200:
                time.sleep(sleep_seconds)
                return resp.json().get("data") or []
            if resp.status_code == 429:
                body = resp.text.lower()
                quota_hit = "out of call volume" in body or "quota" in body
                key_pool.rotate(key_idx, mark_exhausted=quota_hit)
                time.sleep(2.0 * attempt)
                continue
            if resp.status_code in (401, 403):
                key_pool.rotate(key_idx, mark_exhausted=True)
                continue
            if resp.status_code >= 500:
                time.sleep(3.0 * attempt)
                continue
            raise RuntimeError(f"HTTP {resp.status_code}: {resp.text[:300]}")
        except requests.RequestException as exc:
            if attempt == max_attempts:
                raise RuntimeError(f"Network failure after {max_attempts} attempts: {exc}") from exc
            time.sleep(3.0 * attempt)
    raise RuntimeError("Exceeded max retry attempts calling UN Comtrade API.")


def fetch_slice_adaptive(
    session: requests.Session,
    key_pool: ComtradeKeyPool,
    base_params: dict[str, str],
    sleep_seconds: float = 0.8,
) -> list[dict[str, Any]]:
    """Fetch cmdCode=AG6; if result approaches 100k limit, split by HS2 chapter groups."""
    rows = fetch_comtrade_once(session, key_pool, base_params, sleep_seconds=sleep_seconds)
    if len(rows) < SPLIT_THRESHOLD:
        return rows

    # Adaptive split by HS2 chapters if near 100k cap
    split_rows: list[dict[str, Any]] = []
    for ch_group in HS2_CHAPTER_GROUPS:
        sub_params = {**base_params, "cmdCode": ch_group}
        sub_data = fetch_comtrade_once(session, key_pool, sub_params, sleep_seconds=sleep_seconds)
        if len(sub_data) >= SPLIT_THRESHOLD:
            raise RuntimeError(
                f"Split slice still hit {len(sub_data)} rows for params={sub_params}"
            )
        split_rows.extend(sub_data)
    return split_rows


def write_part_csv(path: Path, fieldnames: list[str], rows: list[dict[str, Any]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    with tmp.open("w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)
    tmp.replace(path)


def merge_part_csvs(parts_dir: Path, dest_path: Path, fieldnames: list[str]) -> int:
    """Stream-merge all sorted part CSVs into one final CSV without loading all rows into RAM."""
    dest_path.parent.mkdir(parents=True, exist_ok=True)
    part_files = sorted(parts_dir.glob("*.csv"))
    total_rows = 0
    tmp = dest_path.with_suffix(".tmp")
    with tmp.open("w", encoding="utf-8", newline="") as fout:
        writer = csv.writer(fout)
        writer.writerow(fieldnames)
        for pfile in part_files:
            with pfile.open("r", encoding="utf-8", newline="") as fin:
                reader = csv.reader(fin)
                header = next(reader, None)
                if header != fieldnames:
                    raise ValueError(f"Header mismatch in {pfile.name}: {header}")
                for row in reader:
                    writer.writerow(row)
                    total_rows += 1
    tmp.replace(dest_path)
    return total_rows


def audit_vn_slice(rows: list[dict[str, Any]]) -> dict[str, Any]:
    """Verify sum of bilateral partners vs World ('0') aggregate for completeness."""
    world_val = sum(float(r["primary_value_usd"] or 0.0) for r in rows if r.get("partner_code") == "0")
    bilateral_val = sum(float(r["primary_value_usd"] or 0.0) for r in rows if r.get("partner_code") != "0")
    diff_pct = (
        round(100.0 * abs(world_val - bilateral_val) / world_val, 3)
        if world_val > 0
        else None
    )
    return {
        "row_count": len(rows),
        "world_usd": round(world_val, 2),
        "bilateral_sum_usd": round(bilateral_val, 2),
        "diff_pct": diff_pct,
    }


def run_parallel_slices(
    tasks: list[Any],
    worker_fn: Callable[[Any], None],
    max_workers: int = 2,
) -> None:
    from concurrent.futures import ThreadPoolExecutor, as_completed

    with ThreadPoolExecutor(max_workers=max_workers) as executor:
        futures = [executor.submit(worker_fn, t) for t in tasks]
        for fut in as_completed(futures):
            fut.result()
