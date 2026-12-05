{{
    config(
        materialized='table',
        indexes=[
            {'columns': ['model_key'], 'unique': True},
            {'columns': ['model_code', 'run_id'], 'unique': True}
        ]
    )
}}

WITH models AS (
    SELECT
        run_id,
        model_code,
        MAX(algorithm) AS algorithm,
        MAX(hyperparams_json) AS hyperparams_json,
        MAX(silhouette_score) AS silhouette_score,
        MAX(davies_bouldin_score) AS davies_bouldin_score,
        MAX(scored_at) AS trained_at
    FROM {{ ref('stg_mining__cluster_output') }}
    GROUP BY run_id, model_code
)
SELECT
    ROW_NUMBER() OVER (ORDER BY trained_at, model_code, run_id)::SMALLINT AS model_key,
    run_id,
    model_code,
    algorithm,
    hyperparams_json,
    silhouette_score,
    davies_bouldin_score,
    trained_at
FROM models
