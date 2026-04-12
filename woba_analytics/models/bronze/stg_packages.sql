{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        package_id AS bigint
    ) AS package_id,
    CAST(
        plan_id AS bigint
    ) AS plan_id,
    TRIM(package_name) AS package_name,
    CAST(
        credits_included AS bigint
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
