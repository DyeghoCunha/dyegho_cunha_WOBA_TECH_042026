{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        space_id AS INTEGER
    ) AS space_id,
    TRIM(space_name) AS space_name,
    TRIM(LOWER(vanity_name)) AS vanity_name,
    TRIM(country) AS country,
    TRIM(city) AS city,
    TRIM(state) AS state,
    TRIM(neighborhood) AS neighborhood,
    TRIM(address) AS address,
    CAST(latitude AS DECIMAL(10, 6)) AS latitude,
    CAST(longitude AS DECIMAL(10, 6)) AS longitude,
    TRIM(timezone) AS timezone,
    TRIM(space_type) AS space_type,
    TRIM(category) AS category,
    CAST(
        LEVEL AS INTEGER
    ) AS LEVEL,
    TRIM(tier) AS tier,
    CAST(
        total_seats AS INTEGER
    ) AS total_seats,
    CAST(
        available_seats AS INTEGER
    ) AS available_seats,
    CAST(
        total_private_rooms AS INTEGER
    ) AS total_private_rooms,
    CAST(
        group_id AS INTEGER
    ) AS group_id,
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
        'spaces'
    ) }}
