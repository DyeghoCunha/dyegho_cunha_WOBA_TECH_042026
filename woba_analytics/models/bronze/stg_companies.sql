{{ config(
    materialized = 'view',
    tags = ['bronze', 'staging']
) }}

SELECT
    CAST(
        company_id AS bigint
    ) AS company_id,
    TRIM(company_name) AS company_name,
    TRIM(industry) AS industry,
    CAST(
        employee_count AS bigint
    ) AS employee_count,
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
        'companies'
    ) }}
