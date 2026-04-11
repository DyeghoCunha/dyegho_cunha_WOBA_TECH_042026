{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        plan_id AS INTEGER
    ) AS plan_id,
    TRIM(plan_name) AS plan_name,
    TRIM(plan_type) AS plan_type,
    CAST(
        monthly_credits AS INTEGER
    ) AS monthly_credits,
    CAST(plan_value AS DECIMAL(12, 2)) AS plan_value,
    CAST(
        is_active AS BOOLEAN
    ) AS is_active,
    CAST(
        created_at AS TIMESTAMP
    ) AS created_at,
    CAST(
        updated_at AS TIMESTAMP
    ) AS updated_at
FROM
    {{ source(
        'raw_bookings',
        'plans'
    ) }}
