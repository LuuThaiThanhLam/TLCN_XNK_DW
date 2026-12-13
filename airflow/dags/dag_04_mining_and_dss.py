from __future__ import annotations

from datetime import datetime, timedelta

from airflow import DAG
from airflow.operators.bash import BashOperator

DEFAULT_ARGS = {
    "owner": "dwh-team",
    "depends_on_past": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=1),
}

with DAG(
    dag_id="dag_04_mining_and_dss",
    description="Closed-loop CRISP-DM clustering -> mining_raw -> dbt (dim_model, fact_partner_segment, mart_market_attractiveness) -> ClickHouse sync.",
    default_args=DEFAULT_ARGS,
    start_date=datetime(2026, 9, 1),
    schedule=None,
    catchup=False,
    tags=["mining", "dss", "closed-loop", "open-source-dwh"],
) as dag:

    run_clustering_writeback = BashOperator(
        task_id="run_clustering_writeback",
        bash_command="python /opt/airflow/mining/writeback.py",
    )

    dbt_run_mining_and_dss = BashOperator(
        task_id="dbt_run_mining_and_dss",
        bash_command="cd /opt/airflow/dbt_project && dbt run --profiles-dir . --select dim_model dim_audit fact_partner_segment mart_market_attractiveness",
    )

    dbt_test_mining = BashOperator(
        task_id="dbt_test_mining",
        bash_command="cd /opt/airflow/dbt_project && dbt test --profiles-dir . --select dim_model fact_partner_segment mart_market_attractiveness",
    )

    dss_sensitivity_check = BashOperator(
        task_id="dss_sensitivity_check",
        bash_command="python /opt/airflow/scripts/dss_sensitivity.py",
    )

    sync_pg_to_clickhouse = BashOperator(
        task_id="sync_pg_to_clickhouse",
        bash_command="python /opt/airflow/ingestion/sync_pg_to_clickhouse.py --tables core_dwh.dim_model core_dwh.dim_audit core_dwh.fact_partner_segment mart.mart_market_attractiveness",
    )

    (
        run_clustering_writeback
        >> dbt_run_mining_and_dss
        >> dbt_test_mining
        >> dss_sensitivity_check
        >> sync_pg_to_clickhouse
    )
