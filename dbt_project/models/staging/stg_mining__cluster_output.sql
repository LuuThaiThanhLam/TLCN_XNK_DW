SELECT
    run_id,
    model_code,
    algorithm,
    hyperparams_json,
    silhouette_score,
    davies_bouldin_score,
    calendar_year,
    (calendar_year * 100)::INTEGER AS date_key,
    CASE
        WHEN TRIM(partner_code_comtrade) IN ('000', '0') THEN '0'
        ELSE LTRIM(TRIM(partner_code_comtrade), '0')
    END AS partner_code_comtrade,
    cluster_id,
    cluster_label,
    feature_vector_json,
    scored_at
FROM {{ source('mining_raw', 'cluster_output') }}
