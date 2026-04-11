{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        user_id AS INTEGER
    ) AS user_id,
    CAST(
        company_id AS INTEGER
    ) AS company_id,
    TRIM(user_name) AS user_name,
    TRIM(LOWER(email)) AS email,
    TRIM(role) AS role,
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
        'users'
    ) }}
