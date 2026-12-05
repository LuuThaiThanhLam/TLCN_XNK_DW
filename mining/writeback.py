from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

from psycopg2.extras import execute_values

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from ingestion.common import PROJECT_ROOT, get_pg_connection, load_config
from mining.clustering import FEATURE_COLS, run_kmeans_evaluation
from mining.features import extract_partner_features


def run_closed_loop_clustering(selected_k: int | None = None) -> dict:
    df = extract_partner_features()
    out_df, report = run_kmeans_evaluation(
        df,
        selected_k=selected_k,
        results_dir=PROJECT_ROOT / "results",
    )

    run_id = f"kmeans_{datetime.now(timezone.utc).strftime('%Y%m%d_%H%M%S')}"
    model_code = f"KMEANS_PARTNER_K{report['selected_k']}"
    hyperparams_json = json.dumps(report["hyperparams"], ensure_ascii=False)
    sil = report["selected_metrics"]["silhouette_score"]
    dbi = report["selected_metrics"]["davies_bouldin_score"]

    records = []
    for row in out_df.itertuples(index=False):
        feat_dict = {col: round(float(getattr(row, col)), 4) for col in FEATURE_COLS}
        records.append((
            run_id,
            model_code,
            report["algorithm"],
            hyperparams_json,
            sil,
            dbi,
            int(row.calendar_year),
            str(row.partner_code_comtrade),
            int(row.cluster_id),
            str(row.cluster_label),
            json.dumps(feat_dict, ensure_ascii=False),
        ))

    cfg = load_config()
    conn = get_pg_connection(cfg)
    try:
        with conn:
            with conn.cursor() as cur:
                cur.execute("TRUNCATE TABLE mining_raw.cluster_output;")
                insert_sql = """
                    INSERT INTO mining_raw.cluster_output (
                        run_id, model_code, algorithm, hyperparams_json,
                        silhouette_score, davies_bouldin_score,
                        calendar_year, partner_code_comtrade,
                        cluster_id, cluster_label, feature_vector_json
                    ) VALUES %s
                """
                execute_values(cur, insert_sql, records, page_size=1000)
    finally:
        conn.close()

    print(
        f"[MINING WRITEBACK] run_id={run_id} | model={model_code} | "
        f"rows={len(records):,} -> mining_raw.cluster_output | "
        f"silhouette={sil} | dbi={dbi}"
    )
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description="Run K-Means partner clustering and write back to mining_raw")
    parser.add_argument("--k", type=int, default=None, help="Optional fixed number of clusters k")
    args = parser.parse_args()
    run_closed_loop_clustering(selected_k=args.k)
    return 0


if __name__ == "__main__":
    sys.exit(main())
