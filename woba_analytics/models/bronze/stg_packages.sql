{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        package_id AS INTEGER
    ) AS package_id,
    CAST(
        plan_id AS INTEGER
    ) AS plan_id,
    TRIM(package_name) AS package_name,
    CAST(
        credits_included AS INTEGER
    ) AS credits_included,
    CAST(price AS DECIMAL(12, 2)) AS price,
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
        'packages'
    ) }}
