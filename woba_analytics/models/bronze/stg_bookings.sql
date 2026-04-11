{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        booking_id AS INTEGER
    ) AS booking_id,
    CAST(
        date_id AS INTEGER
    ) AS date_id,
    CAST(
        space_id AS INTEGER
    ) AS space_id,
    CAST(
        user_id AS INTEGER
    ) AS user_id,
    CAST(
        company_id AS INTEGER
    ) AS company_id,
    CAST(
        group_id AS INTEGER
    ) AS group_id,
    CAST(
        plan_id AS INTEGER
    ) AS plan_id,
    CAST(
        booking_type_id AS INTEGER
    ) AS booking_type_id,
    CAST(
        status_id AS INTEGER
    ) AS status_id,
    CAST(
        reason_id AS INTEGER
    ) AS reason_id,
    CAST(
        credits AS INTEGER
    ) AS credits,
    CAST(credits_in_money AS DECIMAL(12, 2)) AS credits_in_money,
    CAST(
        check_in_datetime AS TIMESTAMP
    ) AS check_in_datetime,
    CAST(
        check_out_datetime AS TIMESTAMP
    ) AS check_out_datetime,
    CAST(check_in_latitude AS DECIMAL(10, 6)) AS check_in_latitude,
    CAST(check_in_longitude AS DECIMAL(10, 6)) AS check_in_longitude,
    CAST(
        is_cancelled AS BOOLEAN
    ) AS is_cancelled,
    CAST(
        is_no_show AS BOOLEAN
    ) AS is_no_show,
    CAST(
        is_future AS BOOLEAN
    ) AS is_future,
    TRIM(LOWER(app_type)) AS app_type,
    CAST(
        created_at AS TIMESTAMP
    ) AS created_at,
    CAST(
        updated_at AS TIMESTAMP
    ) AS updated_at
FROM
    {{ source(
        'raw_bookings',
        'bookings'
    ) }}
