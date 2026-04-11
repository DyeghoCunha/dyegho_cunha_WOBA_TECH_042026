{{ config(
    materialized = 'incremental',
    schema = 'silver',
    unique_key = 'space_performance_key',
    incremental_strategy = 'merge',
    table_type = 'iceberg',
    partition_by = ['reference_month']
) }}
/*
    mart_space_performance
    
    Supports the Operations Head dashboard (Part 3, Scenario A).
    Grain: one row per space × month.
    
    Metrics produced:
    ┌──────────────────────────────────────────────────────────────────────┐
    │ M11  total_bookings                — booking volume                 │
    │ M12  completed_bookings            — bookings that were fulfilled   │
    │ M13  cancelled_bookings            — cancelled count                │
    │ M14  no_show_bookings              — no-show count                  │
    │ M15  cancellation_rate             — M13 / M11                     │
    │ M16  no_show_rate                  — M14 / M11                     │
    │ M17  completion_rate               — M12 / M11                     │
    │ M18  unique_users                  — distinct users who booked      │
    │ M19  unique_companies              — distinct companies             │
    │ M20  total_credits_consumed        — sum of credits                 │
    │ M21  total_revenue_brl             — sum of credits_in_money        │
    │ M22  avg_revenue_per_booking       — M21 / M12                     │
    │ M23  avg_duration_minutes          — avg session length             │
    │ M24  occupancy_rate                — M12 / (total_seats × workdays)│
    │ M25  revenue_per_seat              — M21 / total_seats              │
    │ M26  avg_check_in_distance_km      — avg distance users travel      │
    │ M27  repeat_user_rate              — users with 2+ bookings / M18   │
    │ M28  peak_day_of_week              — most popular weekday           │
    │ M29  platform_mix_web_pct          — % bookings via web             │
    │ M30  platform_mix_mobile_pct       — % bookings via mobile          │
    └──────────────────────────────────────────────────────────────────────┘
*/
WITH bookings AS (

    SELECT
        f.*,
        s.space_name,
        s.city,
        s.neighborhood,
        s.tier,
        s.category,
        s.total_seats,
        s.group_id
    FROM
        {{ ref('fact_bookings') }}
        f
        INNER JOIN {{ ref('dim_spaces') }}
        s
        ON f.space_surrogate_key = s.space_surrogate_key
    WHERE
        NOT f.is_future_booking

{% if is_incremental() %}
AND f.booking_updated_at > (
    SELECT
        MAX(dbt_loaded_at)
    FROM
        {{ this }}
)
{% endif %}
),
monthly_agg AS (
    SELECT
        space_id,
        space_name,
        city,
        neighborhood,
        tier,
        category,
        total_seats,
        group_id,
        date_format(
            booking_created_at,
            '%Y-%m'
        ) AS reference_month,
        -- volume
        COUNT(*) AS total_bookings,
        COUNT(
            CASE
                WHEN booking_outcome = 'completed' THEN 1
            END
        ) AS completed_bookings,
        COUNT(
            CASE
                WHEN booking_outcome = 'cancelled' THEN 1
            END
        ) AS cancelled_bookings,
        COUNT(
            CASE
                WHEN booking_outcome = 'no_show' THEN 1
            END
        ) AS no_show_bookings,
        -- engagement
        COUNT(
            DISTINCT user_id
        ) AS unique_users,
        COUNT(
            DISTINCT company_id
        ) AS unique_companies,
        -- financials
        COALESCE(SUM(credits_consumed), 0) AS total_credits_consumed,
        COALESCE(SUM(credits_monetary_value), 0) AS total_revenue_brl,
        -- duration
        AVG(
            CASE
                WHEN duration_minutes > 0 THEN duration_minutes
            END
        ) AS avg_duration_minutes,
        -- distance
        AVG(check_in_distance_km) AS avg_check_in_distance_km,
        -- platform mix
        COUNT(
            CASE
                WHEN booking_platform = 'web' THEN 1
            END
        ) AS web_bookings,
        COUNT(
            CASE
                WHEN booking_platform IN (
                    'ios',
                    'android'
                ) THEN 1
            END
        ) AS mobile_bookings,
        -- repeat users (users with 2+ bookings in the month)
        COUNT(
            DISTINCT CASE
                WHEN user_id IN (
                    SELECT
                        user_id
                    FROM
                        {{ ref('fact_bookings') }}
                    WHERE
                        space_id = bookings.space_id
                        AND date_format(
                            booking_created_at,
                            '%Y-%m'
                        ) = date_format(
                            bookings.booking_created_at,
                            '%Y-%m'
                        )
                    GROUP BY
                        user_id
                    HAVING
                        COUNT(*) >= 2
                ) THEN user_id
            END
        ) AS repeat_users
    FROM
        bookings
    GROUP BY
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9
),
with_rates AS (
    SELECT
        *,
        -- rates
        {{ safe_divide(
            'cancelled_bookings',
            'total_bookings'
        ) }} AS cancellation_rate,
        {{ safe_divide(
            'no_show_bookings',
            'total_bookings'
        ) }} AS no_show_rate,
        {{ safe_divide(
            'completed_bookings',
            'total_bookings'
        ) }} AS completion_rate,
        {{ safe_divide(
            'repeat_users',
            'unique_users'
        ) }} AS repeat_user_rate,
        -- unit economics
        {{ safe_divide(
            'total_revenue_brl',
            'completed_bookings'
        ) }} AS avg_revenue_per_booking,
        {{ safe_divide(
            'total_revenue_brl',
            'total_seats'
        ) }} AS revenue_per_seat,
        -- occupancy proxy: completed bookings / (total_seats × 22 workdays)
        CASE
            WHEN total_seats > 0 THEN ROUND(
                CAST(
                    completed_bookings AS DOUBLE
                ) / (
                    total_seats * 22
                ),
                4
            )
            ELSE NULL
        END AS occupancy_rate,
        -- platform mix
        {{ safe_divide(
            'web_bookings',
            'total_bookings'
        ) }} AS platform_mix_web_pct,
        {{ safe_divide(
            'mobile_bookings',
            'total_bookings'
        ) }} AS platform_mix_mobile_pct
    FROM
        monthly_agg
),
FINAL AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([ 'space_id', 'reference_month' ]) }} AS space_performance_key,
        space_id,
        space_name,
        city,
        neighborhood,
        tier,
        category,
        total_seats,
        group_id,
        reference_month,
        total_bookings,
        completed_bookings,
        cancelled_bookings,
        no_show_bookings,
        ROUND(
            cancellation_rate,
            4
        ) AS cancellation_rate,
        ROUND(
            no_show_rate,
            4
        ) AS no_show_rate,
        ROUND(
            completion_rate,
            4
        ) AS completion_rate,
        unique_users,
        unique_companies,
        ROUND(
            repeat_user_rate,
            4
        ) AS repeat_user_rate,
        total_credits_consumed,
        ROUND(
            total_revenue_brl,
            2
        ) AS total_revenue_brl,
        ROUND(
            avg_revenue_per_booking,
            2
        ) AS avg_revenue_per_booking,
        ROUND(
            revenue_per_seat,
            2
        ) AS revenue_per_seat,
        ROUND(
            occupancy_rate,
            4
        ) AS occupancy_rate,
        ROUND(
            avg_duration_minutes,
            1
        ) AS avg_duration_minutes,
        ROUND(
            avg_check_in_distance_km,
            2
        ) AS avg_check_in_distance_km,
        ROUND(
            platform_mix_web_pct,
            4
        ) AS platform_mix_web_pct,
        ROUND(
            platform_mix_mobile_pct,
            4
        ) AS platform_mix_mobile_pct,
        CURRENT_TIMESTAMP AS dbt_loaded_at
    FROM
        with_rates
)
SELECT
    *
FROM
    FINAL
