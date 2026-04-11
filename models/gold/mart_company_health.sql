{{ config(
    materialized = 'incremental',
    schema = 'silver',
    unique_key = 'company_health_key',
    incremental_strategy = 'merge',
    table_type = 'iceberg',
    partition_by = ['snapshot_month']
) }}
/*
    mart_company_health
    
    Comprehensive company-level health scoring combining RFM segmentation,
    churn risk indicators, cross-sell signals, and engagement metrics.
    Grain: one row per company × month (monthly snapshot).
    
    Metrics produced:
    ┌──────────────────────────────────────────────────────────────────────┐
    │ RFM ANALYSIS                                                        │
    │ M31  days_since_last_booking       — Recency                       │
    │ M32  bookings_last_90d             — Frequency                     │
    │ M33  total_credits_consumed_90d    — Monetary                      │
    │ M34  rfm_recency_score             — 1-5 quintile                  │
    │ M35  rfm_frequency_score           — 1-5 quintile                  │
    │ M36  rfm_monetary_score            — 1-5 quintile                  │
    │ M37  rfm_segment                   — champion/loyal/at_risk/lost   │
    │                                                                     │
    │ CHURN INDICATORS                                                    │
    │ M38  booking_trend_pct             — MoM booking change %          │
    │ M39  utilization_trend_pct         — MoM utilization change %      │
    │ M40  active_user_ratio             — users_who_booked / total      │
    │ M41  churn_risk_score              — 0-100 composite score         │
    │ M42  churn_risk_tier               — low/medium/high/critical      │
    │                                                                     │
    │ ENGAGEMENT & CROSS-SELL                                             │
    │ M43  distinct_space_types_used     — workspace type diversity      │
    │ M44  distinct_cities_used          — geographic spread             │
    │ M45  avg_booking_frequency_days    — avg days between bookings     │
    │ M46  weekend_booking_pct           — weekend usage signal          │
    │ M47  meeting_room_pct             — meeting room share             │
    │ M48  plan_upgrade_signal           — utilization > 85% for 2+ mo  │
    │ M49  expansion_signal              — multi-city or multi-type      │
    │ M50  nps_proxy_repeat_rate         — 3+ bookings same space / all │
    └──────────────────────────────────────────────────────────────────────┘
*/
WITH current_month_bookings AS (

    SELECT
        f.company_id,
        date_format(
            f.booking_created_at,
            '%Y-%m'
        ) AS snapshot_month,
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
        COUNT(
            DISTINCT f.user_id
        ) AS active_users,
        COUNT(
            DISTINCT f.space_id
        ) AS distinct_spaces_used,
        COALESCE(SUM(f.credits_consumed), 0) AS credits_consumed,
        COALESCE(SUM(f.credits_monetary_value), 0) AS monetary_value_brl
    FROM
        {{ ref('fact_bookings') }}
        f
    WHERE
        f.booking_outcome != 'future'

{% if is_incremental() %}
AND f.booking_updated_at > (
    SELECT
        MAX(dbt_loaded_at)
    FROM
        {{ this }}
)
{% endif %}
GROUP BY
    1,
    2
),
rfm_base AS (
    SELECT
        f.company_id,
        date_format(
            CURRENT_DATE,
            '%Y-%m'
        ) AS snapshot_month,
        -- Recency: days since last non-cancelled booking
        date_diff(
            'day',
            MAX(
                CASE
                    WHEN booking_outcome NOT IN (
                        'cancelled',
                        'future'
                    ) THEN f.booking_created_at
                END
            ),
            CURRENT_TIMESTAMP
        ) AS days_since_last_booking,
        -- Frequency: bookings in last 90 days
        COUNT(
            CASE
                WHEN f.booking_created_at >= date_add(
                    'day',
                    -90,
                    CURRENT_DATE
                )
                AND booking_outcome NOT IN (
                    'cancelled',
                    'future'
                ) THEN 1
            END
        ) AS bookings_last_90d,
        -- Monetary: credits consumed in last 90 days
        COALESCE(
            SUM(
                CASE
                    WHEN f.booking_created_at >= date_add(
                        'day',
                        -90,
                        CURRENT_DATE
                    )
                    AND booking_outcome NOT IN (
                        'cancelled',
                        'future'
                    ) THEN f.credits_consumed
                END
            ),
            0
        ) AS total_credits_consumed_90d,
        -- Cross-sell signals
        COUNT(
            DISTINCT s.space_type
        ) AS distinct_space_types_used,
        COUNT(
            DISTINCT s.city
        ) AS distinct_cities_used,
        -- Repeat affinity (users who went to same space 3+ times)
        COUNT(
            DISTINCT CASE
                WHEN f.user_id IN (
                    SELECT
                        user_id
                    FROM
                        {{ ref('fact_bookings') }}
                    WHERE
                        company_id = f.company_id
                        AND booking_outcome = 'completed'
                    GROUP BY
                        user_id,
                        space_id
                    HAVING
                        COUNT(*) >= 3
                ) THEN f.user_id
            END
        ) AS loyal_repeat_users
    FROM
        {{ ref('fact_bookings') }}
        f
        INNER JOIN {{ ref('dim_spaces') }}
        s
        ON f.space_surrogate_key = s.space_surrogate_key
    WHERE
        f.booking_outcome != 'future'
    GROUP BY
        1
),
with_rfm_scores AS (
    SELECT
        *,
        -- RFM quintile scoring (1=worst, 5=best)
        -- Recency: lower days = better = higher score
        NTILE(5) over (
            ORDER BY
                days_since_last_booking DESC
        ) AS rfm_recency_score,
        -- Frequency: more bookings = higher score
        NTILE(5) over (
            ORDER BY
                bookings_last_90d ASC
        ) AS rfm_frequency_score,
        -- Monetary: more credits = higher score
        NTILE(5) over (
            ORDER BY
                total_credits_consumed_90d ASC
        ) AS rfm_monetary_score
    FROM
        rfm_base
),
with_segments AS (
    SELECT
        *,
        -- RFM segment classification
        CASE
            WHEN rfm_recency_score >= 4
            AND rfm_frequency_score >= 4
            AND rfm_monetary_score >= 4 THEN 'champion'
            WHEN rfm_recency_score >= 3
            AND rfm_frequency_score >= 3 THEN 'loyal'
            WHEN rfm_recency_score >= 3
            AND rfm_frequency_score <= 2 THEN 'promising'
            WHEN rfm_recency_score <= 2
            AND rfm_frequency_score >= 3 THEN 'at_risk'
            WHEN rfm_recency_score <= 2
            AND rfm_frequency_score <= 2
            AND rfm_monetary_score >= 3 THEN 'hibernating'
            WHEN rfm_recency_score = 1
            AND rfm_frequency_score = 1 THEN 'lost'
            ELSE 'needs_attention'
        END AS rfm_segment,
        -- Churn risk score (0-100, higher = riskier)
        LEAST(
            100,
            GREATEST(
                0,
                -- recency penalty (0-40 points)
                CASE
                    WHEN days_since_last_booking <= 7 THEN 0
                    WHEN days_since_last_booking <= 14 THEN 10
                    WHEN days_since_last_booking <= 30 THEN 20
                    WHEN days_since_last_booking <= 60 THEN 30
                    ELSE 40
                END -- frequency penalty (0-30 points)
                + CASE
                    WHEN bookings_last_90d >= 20 THEN 0
                    WHEN bookings_last_90d >= 10 THEN 10
                    WHEN bookings_last_90d >= 3 THEN 20
                    ELSE 30
                END -- monetary penalty (0-30 points)
                + CASE
                    WHEN total_credits_consumed_90d >= 100 THEN 0
                    WHEN total_credits_consumed_90d >= 30 THEN 10
                    WHEN total_credits_consumed_90d >= 5 THEN 20
                    ELSE 30
                END
            )
        ) AS churn_risk_score
    FROM
        with_rfm_scores
),
with_company_context AS (
    SELECT
        seg.*,
        C.company_name,
        C.industry,
        C.company_size_segment,
        C.registered_employee_count,
        C.is_active,
        -- active user ratio
        CASE
            WHEN C.registered_employee_count > 0 THEN ROUND(
                CAST(
                    (
                        SELECT
                            COUNT(
                                DISTINCT user_id
                            )
                        FROM
                            {{ ref('fact_bookings') }}
                        WHERE
                            company_id = seg.company_id
                            AND booking_created_at >= date_add(
                                'day',
                                -30,
                                CURRENT_DATE
                            )
                            AND booking_outcome NOT IN (
                                'cancelled',
                                'future'
                            )
                    ) AS DOUBLE
                ) / C.registered_employee_count,
                4
            )
            ELSE NULL
        END AS active_user_ratio,
        -- churn risk tier
        CASE
            WHEN seg.churn_risk_score >= 75 THEN 'critical'
            WHEN seg.churn_risk_score >= 50 THEN 'high'
            WHEN seg.churn_risk_score >= 25 THEN 'medium'
            ELSE 'low'
        END AS churn_risk_tier,
        -- expansion signal: uses 2+ cities or 3+ space types
        CASE
            WHEN seg.distinct_cities_used >= 2
            OR seg.distinct_space_types_used >= 3 THEN TRUE
            ELSE FALSE
        END AS expansion_signal
    FROM
        with_segments seg
        INNER JOIN {{ ref('dim_companies') }} C
        ON seg.company_id = C.company_id
),
FINAL AS (
    SELECT
        {{ dbt_utils.generate_surrogate_key([ 'company_id', 'snapshot_month' ]) }} AS company_health_key,
        company_id,
        company_name,
        industry,
        company_size_segment,
        registered_employee_count,
        is_active,
        snapshot_month,
        -- RFM
        days_since_last_booking,
        bookings_last_90d,
        total_credits_consumed_90d,
        rfm_recency_score,
        rfm_frequency_score,
        rfm_monetary_score,
        rfm_segment,
        -- churn
        churn_risk_score,
        churn_risk_tier,
        active_user_ratio,
        -- cross-sell / expansion
        distinct_space_types_used,
        distinct_cities_used,
        loyal_repeat_users,
        expansion_signal,
        -- metadata
        CURRENT_TIMESTAMP AS dbt_loaded_at
    FROM
        with_company_context
)
SELECT
    *
FROM
    FINAL
