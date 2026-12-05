from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path
from typing import BinaryIO

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from ingestion.common import get_minio_client, get_pg_connection, load_config

RAW_TARGETS = [
    ("vn_reported", "raw.vn_reported", "stg_comtrade_all_partners_monthly.csv"),
    ("partner_mirror", "raw.partner_mirror", "stg_comtrade_partner_mirror.csv"),
    ("wits_tariff", "raw.wits_tariff", "stg_wits_tariff.csv"),
    ("wb_macro", "raw.wb_macro", "stg_wb_macro.csv"),
    ("wb_pinksheet", "raw.wb_pinksheet", "stg_wb_pinksheet.csv"),
]


class _HashingStreamReader:
    """Streaming file-like wrapper that computes SHA-256 and strips UTF-8 BOM on the fly."""

    def __init__(self, raw_stream: BinaryIO) -> None:
        self._stream = raw_stream
        self._hasher = hashlib.sha256()
        self._first_chunk = True

    def read(self, size: int = -1) -> bytes:
        chunk = self._stream.read(size if size and size > 0 else 1048576)
        if not chunk:
            return b""
        self._hasher.update(chunk)
        if self._first_chunk:
            self._first_chunk = False
            if chunk.startswith(b"\xef\xbb\xbf"):
                return chunk[3:]
        return chunk

    @property
    def sha256(self) -> str:
        return self._hasher.hexdigest()


def ensure_raw_schemas(conn) -> None:
    """Ensure raw.* and mining_raw.* match the expanded Tier 1/2 schema even on existing volumes."""
    ddl = """
    CREATE SCHEMA IF NOT EXISTS raw;
    CREATE SCHEMA IF NOT EXISTS mining_raw;
    CREATE SCHEMA IF NOT EXISTS audit;

    DROP TABLE IF EXISTS raw.vn_reported CASCADE;
    CREATE TABLE raw.vn_reported (
        batch_id TEXT, period TEXT, year TEXT, month TEXT, flow_code TEXT,
        reporter_code TEXT, partner_code TEXT, partner_name TEXT,
        is_aggregate_partner TEXT, hs6 TEXT, commodity_desc TEXT,
        primary_value_usd TEXT, fob_value_usd TEXT, cif_value_usd TEXT,
        net_wgt_kg TEXT, qty TEXT, qty_unit_code TEXT, qty_unit_abbr TEXT,
        classification_code TEXT, source_system TEXT,
        reporting_perspective TEXT, extracted_at TEXT
    );

    DROP TABLE IF EXISTS raw.partner_mirror CASCADE;
    CREATE TABLE raw.partner_mirror (
        batch_id TEXT, period TEXT, year TEXT, month TEXT, flow_code TEXT,
        reporter_code TEXT, partner_code TEXT, partner_name TEXT,
        is_aggregate_partner TEXT, hs6 TEXT, commodity_desc TEXT,
        primary_value_usd TEXT, fob_value_usd TEXT, cif_value_usd TEXT,
        net_wgt_kg TEXT, qty TEXT, qty_unit_code TEXT, qty_unit_abbr TEXT,
        classification_code TEXT, is_reported TEXT, source_system TEXT,
        reporting_perspective TEXT, extracted_at TEXT
    );

    CREATE TABLE IF NOT EXISTS raw.wb_pinksheet (
        period TEXT, year TEXT, month TEXT, commodity_code TEXT,
        commodity_name TEXT, unit TEXT, price_usd TEXT,
        source_system TEXT, extracted_at TEXT
    );

    CREATE TABLE IF NOT EXISTS mining_raw.cluster_output (
        run_id VARCHAR(128) NOT NULL,
        model_code VARCHAR(64) NOT NULL,
        algorithm VARCHAR(64) NOT NULL,
        hyperparams_json TEXT NULL,
        silhouette_score NUMERIC(8,4) NULL,
        davies_bouldin_score NUMERIC(8,4) NULL,
        calendar_year INTEGER NOT NULL,
        partner_code_comtrade VARCHAR(10) NOT NULL,
        cluster_id INTEGER NOT NULL,
        cluster_label VARCHAR(128) NOT NULL,
        feature_vector_json TEXT NULL,
        scored_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    );
    """
    with conn:
        with conn.cursor() as cur:
            cur.execute(ddl)


def load_raw_tables(run_id: str, dag_id: str, local_fallback: bool = False) -> dict[str, int]:
    cfg = load_config()
    manifest = {}
    minio_client = None

    if not local_fallback:
        minio_client = get_minio_client(cfg)
        obj = minio_client.get_object(Bucket=cfg.minio_bucket, Key="manifests/latest_manifest.json")
        manifest = json.loads(obj["Body"].read().decode("utf-8"))

    counts: dict[str, int] = {}
    conn = get_pg_connection(cfg)
    try:
        ensure_raw_schemas(conn)
        with conn:
            with conn.cursor() as cur:
                for source_name, table_name, default_filename in RAW_TARGETS:
                    object_key = None
                    expected_sha = None
                    stream_ctx = None

                    if not local_fallback and minio_client is not None:
                        meta = manifest.get("datasets", {}).get(source_name)
                        if not meta:
                            raise KeyError(f"Missing '{source_name}' in MinIO latest_manifest.json")
                        object_key = meta["object_key"]
                        expected_sha = meta["sha256"]
                        resp = minio_client.get_object(Bucket=cfg.minio_bucket, Key=object_key)
                        raw_stream = resp["Body"]
                    else:
                        local_path = cfg.runtime_staging_dir / default_filename
                        if not local_path.exists():
                            local_path = cfg.seed_dir / default_filename
                        object_key = f"local://{local_path.name}"
                        stream_ctx = local_path.open("rb")
                        raw_stream = stream_ctx

                    try:
                        reader = _HashingStreamReader(raw_stream)
                        cur.execute(f"TRUNCATE TABLE {table_name};")
                        copy_sql = (
                            f"COPY {table_name} FROM STDIN "
                            "WITH (FORMAT CSV, HEADER TRUE, ENCODING 'UTF8')"
                        )
                        cur.copy_expert(copy_sql, reader, size=1048576)
                        actual_sha = reader.sha256
                    finally:
                        if stream_ctx is not None:
                            stream_ctx.close()
                        elif hasattr(raw_stream, "close"):
                            raw_stream.close()

                    if expected_sha and actual_sha != expected_sha:
                        raise ValueError(
                            f"SHA-256 mismatch for {object_key}: expected {expected_sha}, got {actual_sha}"
                        )

                    cur.execute(f"SELECT COUNT(*) FROM {table_name};")
                    row_count = int(cur.fetchone()[0])
                    counts[table_name] = row_count

                    cur.execute(
                        """
                        INSERT INTO audit.etl_batch_log
                            (run_id, dag_id, source_table, minio_object_key, file_sha256, row_count, status, notes)
                        VALUES (%s, %s, %s, %s, %s, %s, %s, %s);
                        """,
                        (
                            run_id,
                            dag_id,
                            table_name,
                            object_key,
                            actual_sha,
                            row_count,
                            "SUCCESS",
                            "Streaming TRUNCATE + COPY FROM STDIN",
                        ),
                    )
                    print(f"[PG RAW] {table_name}: {row_count:,} rows loaded (sha256={actual_sha[:12]}...)")
    finally:
        conn.close()
    return counts


def main() -> int:
    parser = argparse.ArgumentParser(description="Stream raw CSV objects from MinIO to PostgreSQL raw.*")
    parser.add_argument("--run-id", default="manual_run")
    parser.add_argument("--dag-id", default="manual_cli")
    parser.add_argument("--local", action="store_true", help="Load from local staging/seed instead of MinIO")
    args = parser.parse_args()
    load_raw_tables(run_id=args.run_id, dag_id=args.dag_id, local_fallback=args.local)
    return 0


if __name__ == "__main__":
    sys.exit(main())
