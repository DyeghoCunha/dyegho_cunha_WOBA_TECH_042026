{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        group_id AS INTEGER
    ) AS group_id,
    TRIM(group_name) AS group_name,
    TRIM(group_description) AS group_description,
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
        'groups'
    ) }}
