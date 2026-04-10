{{ config(
    materialized = 'incremental',
    schema = 'silver',
    unique_key = 'user_id',
    incremental_strategy = 'merge',
    table_type = 'iceberg'
) }}

WITH users_source AS (
    SELECT
        user_id,
        company_id,
        user_name,
        email,
        user_role,
        is_active,
        created_at,
        updated_at
    FROM {{ ref('stg_users') }}

    {% if is_incremental() %}
    WHERE updated_at > (SELECT COALESCE(MAX(user_last_updated_at), CAST('{{ var("default_date") }}' AS TIMESTAMP)) FROM {{ this }})
    {% endif %}
),

final_transformed AS (
    SELECT
        CAST(user_id AS BIGINT) AS user_id,
        CAST(COALESCE(company_id, {{ var("default_number") }}) AS BIGINT) AS company_id,
        CAST(COALESCE(user_name, '{{ var("default_string") }}') AS VARCHAR) AS user_name,
        CAST(COALESCE(email, '{{ var("default_string") }}') AS VARCHAR) AS email,
        CAST(COALESCE(user_role, '{{ var("default_string") }}') AS VARCHAR) AS user_role,
        CAST(CASE WHEN is_active THEN 1 ELSE 0 END AS INTEGER) AS is_active,
        CAST(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS user_created_at,
        CAST(COALESCE(updated_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS user_last_updated_at,
        
        CAST(format_datetime(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)), 'yyyyMMdd') AS INTEGER) AS created_date_id
    FROM users_source
)

SELECT
    user_id,
    company_id,
    user_name,
    email,
    user_role,
    is_active,
    user_created_at,
    user_last_updated_at,
    created_date_id
FROM final_transformed