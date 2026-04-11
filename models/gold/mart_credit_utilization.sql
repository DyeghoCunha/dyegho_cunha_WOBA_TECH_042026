{{ config(
    materialized = 'incremental',
    schema = 'silver',
    unique_key = 'utilization_key',
    incremental_strategy = 'merge',
    table_type = 'iceberg',
    partition_by = ['reference_month']
) }}
/*
    mart_credit_utilization
    
    Answers the core analytical question from the test:
    "What is the credit utilization rate per company over the last 3 months,
     segmented by plan type, compared to the overall average?"
    
    Grain: one row per company × plan × month.
    
    Credit utilization = credits_consumed / credits_available.
    Credits available = plan.monthly_credits × active_users_on_plan.
    
    Metrics produced:
    ┌──────────────────────────────────────────────────────────────────────┐
    │ M01  credits_consumed_total        — sum of credits used            │
    │ M02  credits_available_total       — theoretical monthly allowance  │
    │ M03  credit_utilization_rate       — M01 / M02                     │
    │ M04  credits_monetary_total        — BRL equivalent of consumed    │
    │ M05  avg_credits_per_booking       — M01 / booking_count           │
    │ M06  booking_count                 — total bookings in the month   │
    │ M07  active_users_count            — distinct users who booked     │
    │ M08  overall_avg_utilization       — benchmark: global average     │
    │ M09  utilization_vs_average        — M03 - M08                     │
    │ M10  utilization_percentile_rank   — percentile within the month   │
    └──────────────────────────────────────────────────────────────────────┘
*/
WITH booking_aggregates AS (

    SELECT
        f.company_id,
        f.plan_id,
        date_format(
            f.booking_created_at,
            '%Y-%m'
        ) AS reference_month,
        COUNT(*) AS booking_count,
        COUNT(
            DISTINCT f.user_id
        ) AS active_users_count,
        COALESCE(SUM(f.credits_consumed), 0) AS credits_consumed_total,
        COALESCE(SUM(f.credits_monetary_value), 0) AS credits_monetary_total
    FROM
        {{ ref('fact_bookings') }}
        f
    WHERE
        f.booking_outcome NOT IN (
            'cancelled',
            'future'
        )
        AND f.booking_created_at >= {{ var('three_months_ago') }}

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
    2,
    3
),
with_plan_context AS (
    SELECT
        ba.*,
        p.plan_name,
        p.plan_type,
        p.monthly_credits,
        p.monthly_plan_value_brl,
        p.cost_per_credit_brl,
        C.company_name,
        C.industry,
        C.company_size_segment,
        -- credits available = monthly_credits × active users
        -- (proxy: users who actually booked in the period represent the active base)
        p.monthly_credits * ba.active_users_count AS credits_available_total
    FROM
        booking_aggregates ba
        INNER JOIN {{ ref('dim_plans') }}
        p
        ON ba.plan_id = p.plan_id
        INNER JOIN {{ ref('dim_companies') }} C
        ON ba.company_id = C.company_id
),
with_utilization AS (
    SELECT
        *,
        -- M03: credit utilization rate
        CASE
            WHEN credits_available_total > 0 THEN ROUND(
                CAST(
                    credits_consumed_total AS DOUBLE
                ) / credits_available_total,
                4
            )
            ELSE NULL
        END AS credit_utilization_rate,
        -- M05: average credits per booking
        CASE
            WHEN booking_count > 0 THEN ROUND(
                CAST(
                    credits_consumed_total AS DOUBLE
                ) / booking_count,
                2
            )
            ELSE NULL
        END AS avg_credits_per_booking
    FROM
        with_plan_context
),
with_benchmarks AS (
    SELECT
        *,
        -- M08: overall average utilization (within the same month)
        AVG(credit_utilization_rate) over (
            PARTITION BY reference_month
        ) AS overall_avg_utilization,
        -- M10: percentile rank within the month
        PERCENT_RANK() over (
            PARTITION BY reference_month
            ORDER BY
                credit_utilization_rate
        ) AS utilization_percentile_rank
    FROM
        with_utilization
),
FINAL AS (
    SELECT
        -- surrogate key
        {{ dbt_utils.generate_surrogate_key([ 'company_id', 'plan_id', 'reference_month' ]) }} AS utilization_key,
        -- dimensions
        company_id,
        company_name,
        industry,
        company_size_segment,
        plan_id,
        plan_name,
        plan_type,
        reference_month,
        -- plan context
        monthly_credits,
        monthly_plan_value_brl,
        cost_per_credit_brl,
        -- measures
        booking_count,
        active_users_count,
        credits_consumed_total,
        credits_available_total,
        credits_monetary_total,
        credit_utilization_rate,
        avg_credits_per_booking,
        -- benchmarks
        ROUND(
            overall_avg_utilization,
            4
        ) AS overall_avg_utilization,
        ROUND(
            credit_utilization_rate - overall_avg_utilization,
            4
        ) AS utilization_vs_average,
        ROUND(
            utilization_percentile_rank,
            4
        ) AS utilization_percentile_rank,
        -- flags
        CASE
            WHEN credit_utilization_rate < 0.30 THEN TRUE
            ELSE FALSE
        END AS is_low_utilization,
        CASE
            WHEN credit_utilization_rate > 0.90 THEN TRUE
            ELSE FALSE
        END AS is_high_utilization,
        -- metadata
        CURRENT_TIMESTAMP AS dbt_loaded_at
    FROM
        with_benchmarks
)
SELECT
    *
FROM
    FINAL
