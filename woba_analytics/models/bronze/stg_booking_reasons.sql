{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        reason_id AS INTEGER
    ) AS reason_id,
    TRIM(reason_name) AS reason_name,
    TRIM(reason_description) AS reason_description
FROM
    {{ source(
        'raw_bookings',
        'booking_reasons'
    ) }}
