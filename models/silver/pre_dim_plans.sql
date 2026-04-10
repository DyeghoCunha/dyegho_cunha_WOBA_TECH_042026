{{ config(
    materialized = 'incremental',
    schema = 'silver',
    unique_key = 'plan_id',
    incremental_strategy = 'merge',
    table_type = 'iceberg'
) }}

WITH plans_source AS (
    SELECT
        plan_id,
        plan_name,
        plan_type,
        monthly_credits,
        monthly_plan_value_brl,
        is_active,
        created_at,
        updated_at
    FROM {{ ref('stg_plans') }}

    {% if is_incremental() %}
    WHERE updated_at > (SELECT COALESCE(MAX(plan_last_updated_at), CAST('{{ var("default_date") }}' AS TIMESTAMP)) FROM {{ this }})
    {% endif %}
),

final_transformed AS (
    SELECT
        CAST(plan_id AS BIGINT) AS plan_id,
        CAST(COALESCE(plan_name, '{{ var("default_string") }}') AS VARCHAR) AS plan_name,
        CAST(COALESCE(plan_type, '{{ var("default_string") }}') AS VARCHAR) AS plan_type,
        CAST(COALESCE(monthly_credits, {{ var("default_number") }}) AS INTEGER) AS monthly_credits,
        CAST(COALESCE(monthly_plan_value_brl, 0) AS DECIMAL(18,2)) AS monthly_plan_value_brl,
        
        CAST(
            CASE 
                WHEN monthly_credits > 0 THEN ROUND(monthly_plan_value_brl / monthly_credits, 2) 
                ELSE 0 
            END AS DECIMAL(18,2)
        ) AS cost_per_credit_brl,

        CAST(CASE WHEN is_active THEN 1 ELSE 0 END AS INTEGER) AS is_active,
        CAST(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS plan_created_at,
        CAST(COALESCE(updated_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS plan_last_updated_at,
        
        CAST(format_datetime(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)), 'yyyyMMdd') AS INTEGER) AS created_date_id
    FROM plans_source
)

SELECT
    plan_id,
    plan_name,
    plan_type,
    monthly_credits,
    monthly_plan_value_brl,
    cost_per_credit_brl,
    is_active,
    plan_created_at,
    plan_last_updated_at,
    created_date_id
FROM final_transformed