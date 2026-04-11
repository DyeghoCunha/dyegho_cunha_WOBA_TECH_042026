{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        status_id AS INTEGER
    ) AS status_id,
    TRIM(status_name) AS status_name,
    TRIM(status_description) AS status_description,
    CAST(
        is_terminal AS BOOLEAN
    ) AS is_terminal
FROM
    {{ source(
        'raw_bookings',
        'booking_statuses'
    ) }}
