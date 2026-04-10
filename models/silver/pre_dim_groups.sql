{{ config(materialized = 'table', schema = 'silver', table_type = 'iceberg') }}

WITH groups_source AS (
    SELECT
        group_id,
        group_name,
        is_active,
        created_at,
        updated_at
    FROM {{ ref('stg_groups') }}
)

SELECT
    CAST(group_id AS BIGINT) AS group_id,
    CAST(COALESCE(group_name, '{{ var("default_string") }}') AS VARCHAR) AS group_name,
    CAST(CASE WHEN is_active THEN 1 ELSE 0 END AS INTEGER) AS is_active,
    CAST(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS group_created_at,
    CAST(COALESCE(updated_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS group_last_updated_at,
    CAST(format_datetime(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)), 'yyyyMMdd') AS INTEGER) AS created_date_id
FROM groups_source