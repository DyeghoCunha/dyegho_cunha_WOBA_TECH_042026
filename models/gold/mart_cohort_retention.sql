{{ config(
    materialized = 'table',
    schema = 'silver',
    table_type = 'iceberg'
) }}
/*
    mart_cohort_retention
    
    Company-level cohort retention analysis.
    Grain: one row per cohort_month × months_since_signup.
    
    Cohort = month in which the company made its first booking.
    Retention = did the company make at least one booking N months later?
*/
WITH first_booking AS (

    SELECT
        company_id,
        date_format(MIN(booking_created_at), '%Y-%m') AS cohort_month
    FROM
        {{ ref('fact_bookings') }}
    WHERE
        booking_outcome NOT IN (
            'cancelled',
            'future'
        )
    GROUP BY
        1
),
monthly_activity AS (
    SELECT
        DISTINCT company_id,
        date_format(
            booking_created_at,
            '%Y-%m'
        ) AS activity_month
    FROM
        {{ ref('fact_bookings') }}
    WHERE
        booking_outcome NOT IN (
            'cancelled',
            'future'
        )
),
cohort_grid AS (
    SELECT
        fb.company_id,
        fb.cohort_month,
        ma.activity_month,
        date_diff(
            'month',
            date_parse(
                fb.cohort_month || '-01',
                '%Y-%m-%d'
            ),
            date_parse(
                ma.activity_month || '-01',
                '%Y-%m-%d'
            )
        ) AS months_since_signup
    FROM
        first_booking fb
        INNER JOIN monthly_activity ma
        ON fb.company_id = ma.company_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(
            DISTINCT company_id
        ) AS cohort_size
    FROM
        first_booking
    GROUP BY
        1
),
retention AS (
    SELECT
        cg.cohort_month,
        cg.months_since_signup,
        cs.cohort_size,
        COUNT(
            DISTINCT cg.company_id
        ) AS retained_companies,
        ROUND(
            CAST(COUNT(DISTINCT cg.company_id) AS DOUBLE) / cs.cohort_size,
            4
        ) AS retention_rate
    FROM
        cohort_grid cg
        INNER JOIN cohort_sizes cs
        ON cg.cohort_month = cs.cohort_month
    WHERE
        cg.months_since_signup >= 0
        AND cg.months_since_signup <= 12
    GROUP BY
        1,
        2,
        3
)
SELECT
    {{ dbt_utils.generate_surrogate_key([ 'cohort_month', 'months_since_signup' ]) }} AS cohort_key,
    cohort_month,
    months_since_signup,
    cohort_size,
    retained_companies,
    retention_rate,
    CURRENT_TIMESTAMP AS dbt_loaded_at
FROM
    retention
ORDER BY
    cohort_month,
    months_since_signup
