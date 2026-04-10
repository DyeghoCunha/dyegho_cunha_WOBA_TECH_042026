{{ config(materialized = 'table', schema = 'silver', table_type = 'iceberg') }}

WITH status_source AS (
    SELECT
        status_id,
        status_name,
        status_description,
        is_terminal_status
    FROM {{ ref('stg_booking_statuses') }}
)

SELECT
    CAST(status_id AS INTEGER) AS status_id,
    CAST(COALESCE(status_name, '{{ var("default_string") }}') AS VARCHAR) AS status_name,
    CAST(COALESCE(status_description, '{{ var("default_string") }}') AS VARCHAR) AS status_description,
    CAST(CASE WHEN is_terminal_status THEN 1 ELSE 0 END AS INTEGER) AS is_terminal_status
FROM status_source