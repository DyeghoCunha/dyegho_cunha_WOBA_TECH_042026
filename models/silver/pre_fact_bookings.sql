{{ config(
    materialized = 'incremental',
    schema = 'silver',
    unique_key = 'booking_id',
    incremental_strategy = 'merge',
    table_type = 'iceberg',
    on_schema_change = 'append_new_columns',
    partition_by = ['booking_month']
) }}

WITH bookings_source AS (
    SELECT
        booking_id,
        date_id,
        space_id,
        user_id,
        company_id,
        group_id,
        plan_id,
        booking_type_id,
        status_id,
        booking_platform,
        is_cancelled,
        is_no_show,
        is_future_booking,
        credits_consumed,
        credits_monetary_value,
        checked_in_at,
        checked_out_at,
        check_in_latitude,
        check_in_longitude,
        created_at,
        updated_at
    FROM {{ ref('stg_bookings') }}

    {% if is_incremental() %}
    WHERE updated_at > (SELECT COALESCE(MAX(booking_updated_at), CAST('{{ var("default_date") }}' AS TIMESTAMP)) FROM {{ this }})
    {% endif %}
),

spaces_ref AS (
    SELECT
        space_id,
        space_surrogate_key,
        latitude,
        longitude,
        valid_from,
        valid_to
    FROM {{ ref('dim_spaces') }}
),

enriched AS (
    SELECT
        CAST(b.booking_id AS BIGINT) AS booking_id,
        CAST(COALESCE(b.date_id, CAST(format_datetime(b.created_at, 'yyyyMMdd') AS INTEGER)) AS INTEGER) AS date_id,
        CAST(COALESCE(b.space_id, {{ var("default_number") }}) AS BIGINT) AS space_id,
        CAST(COALESCE(s.space_surrogate_key, '{{ var("default_string") }}') AS VARCHAR) AS space_surrogate_key,
        CAST(COALESCE(b.user_id, {{ var("default_number") }}) AS BIGINT) AS user_id,
        CAST(COALESCE(b.company_id, {{ var("default_number") }}) AS BIGINT) AS company_id,
        CAST(COALESCE(b.group_id, {{ var("default_number") }}) AS BIGINT) AS group_id,
        CAST(COALESCE(b.plan_id, {{ var("default_number") }}) AS BIGINT) AS plan_id,
        CAST(COALESCE(b.booking_type_id, {{ var("default_number") }}) AS INTEGER) AS booking_type_id,
        CAST(COALESCE(b.status_id, {{ var("default_number") }}) AS INTEGER) AS status_id,

        CAST(COALESCE(b.booking_platform, '{{ var("default_string") }}') AS VARCHAR) AS booking_platform,
        CAST(CASE WHEN b.is_cancelled THEN 1 ELSE 0 END AS INTEGER) AS is_cancelled,
        CAST(CASE WHEN b.is_no_show THEN 1 ELSE 0 END AS INTEGER) AS is_no_show,
        CAST(CASE WHEN b.is_future_booking THEN 1 ELSE 0 END AS INTEGER) AS is_future_booking,

        CAST(COALESCE(b.credits_consumed, 0) AS DECIMAL(18,4)) AS credits_consumed,
        CAST(COALESCE(b.credits_monetary_value, 0) AS DECIMAL(18,2)) AS credits_monetary_value,
        CAST(COALESCE(date_diff('minute', b.checked_in_at, b.checked_out_at), 0) AS INTEGER) AS duration_minutes,

        CAST(
            CASE
                WHEN b.check_in_latitude IS NOT NULL AND s.latitude IS NOT NULL 
                THEN ROUND(
                    6371 * ACOS(
                        LEAST(1.0,
                            COS(RADIANS(b.check_in_latitude)) * COS(RADIANS(s.latitude))
                            * COS(RADIANS(s.longitude) - RADIANS(b.check_in_longitude))
                            + SIN(RADIANS(b.check_in_latitude)) * SIN(RADIANS(s.latitude))
                        )
                    ), 2
                )
                ELSE 0
            END AS DOUBLE
        ) AS check_in_distance_km,

        CAST(
            CASE
                WHEN b.is_cancelled THEN 'cancelled'
                WHEN b.is_no_show THEN 'no_show'
                WHEN b.is_future_booking THEN 'future'
                WHEN b.checked_in_at IS NOT NULL AND b.checked_out_at IS NOT NULL THEN 'completed'
                WHEN b.checked_in_at IS NOT NULL THEN 'in_progress'
                ELSE 'confirmed'
            END AS VARCHAR
        ) AS booking_outcome,

        CAST(COALESCE(date_format(b.created_at, '%Y-%m'), '{{ var("default_string") }}') AS VARCHAR) AS booking_month,
        CAST(COALESCE(b.created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS booking_created_at,
        CAST(COALESCE(b.updated_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS booking_updated_at,
        CAST(CURRENT_TIMESTAMP AS TIMESTAMP) AS dbt_loaded_at

    FROM bookings_source b
    LEFT JOIN spaces_ref s
        ON b.space_id = s.space_id
        AND b.created_at >= s.valid_from
        AND (b.created_at < s.valid_to OR s.valid_to IS NULL)
)

SELECT
    booking_id,
    date_id,
    space_id,
    space_surrogate_key,
    user_id,
    company_id,
    group_id,
    plan_id,
    booking_type_id,
    status_id,
    booking_platform,
    is_cancelled,
    is_no_show,
    is_future_booking,
    credits_consumed,
    credits_monetary_value,
    duration_minutes,
    check_in_distance_km,
    booking_outcome,
    booking_month,
    booking_created_at,
    booking_updated_at,
    dbt_loaded_at
FROM enriched