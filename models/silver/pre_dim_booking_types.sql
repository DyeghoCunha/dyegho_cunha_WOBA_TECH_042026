{{ config(materialized = 'table', schema = 'silver', table_type = 'iceberg') }}

WITH type_source AS (
    SELECT
        booking_type_id,
        booking_type_name,
        booking_type_description,
        is_active
    FROM {{ ref('stg_booking_types') }}
)

SELECT
    CAST(booking_type_id AS INTEGER) AS booking_type_id,
    CAST(COALESCE(booking_type_name, '{{ var("default_string") }}') AS VARCHAR) AS booking_type_name,
    CAST(COALESCE(booking_type_description, '{{ var("default_string") }}') AS VARCHAR) AS booking_type_description,
    CAST(CASE WHEN is_active THEN 1 ELSE 0 END AS INTEGER) AS is_active
FROM type_source