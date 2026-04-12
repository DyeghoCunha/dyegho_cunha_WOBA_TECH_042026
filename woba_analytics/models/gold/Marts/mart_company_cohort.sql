{{ config(
  materialized = 'table',
  tags = ['gold', 'mart']
) }}

WITH first_booking AS (

  SELECT
    dc.comp_id_company,
    dc.comp_no_company,
    dc.comp_no_industry,
    MIN(
      fb.fbk_dt_booking
    ) AS mcc_dt_first_booking
  FROM
    {{ ref('fct_bookings') }} AS fb
    INNER JOIN {{ ref('dim_companies') }} AS dc
    ON fb.fbk_sk_company = dc.comp_sk
  WHERE
    fb.fbk_in_cancelled = 0
  GROUP BY
    dc.comp_id_company,
    dc.comp_no_company,
    dc.comp_no_industry
),
cohort_base AS (
  SELECT
    fc.comp_id_company,
    fc.comp_no_company,
    fc.comp_no_industry,
    strftime(
      fc.mcc_dt_first_booking,
      '%Y-%m'
    ) AS mcc_no_cohort_month,
    dd.dat_no_year_month AS mcc_no_activity_month,
    CAST(
      (
        EXTRACT(
          YEAR
          FROM
            dd.dat_dt_date
        ) - EXTRACT(
          YEAR
          FROM
            fc.mcc_dt_first_booking
        )
      ) * 12 + (
        EXTRACT(
          MONTH
          FROM
            dd.dat_dt_date
        ) - EXTRACT(
          MONTH
          FROM
            fc.mcc_dt_first_booking
        )
      ) AS bigint
    ) AS mcc_qt_months_since_first,
    COUNT(
      fb.fbk_id_booking
    ) AS mcc_qt_booking,
    SUM(
      fb.fbk_qt_credit
    ) AS mcc_qt_credit_used,
    SUM(
      fb.fbk_vl_credit_money
    ) AS mcc_vl_credit_money
  FROM
    first_booking AS fc
    INNER JOIN {{ ref('fct_bookings') }} AS fb
    ON fc.comp_id_company = (
      SELECT
        dc2.comp_id_company
      FROM
        {{ ref('dim_companies') }} AS dc2
      WHERE
        dc2.comp_sk = fb.fbk_sk_company
        AND dc2.comp_in_current = 1
    )
    INNER JOIN {{ ref('dim_date') }} AS dd
    ON fb.fbk_sk_date = dd.dat_sk
  WHERE
    fb.fbk_in_cancelled = 0
  GROUP BY
    fc.comp_id_company,
    fc.comp_no_company,
    fc.comp_no_industry,
    strftime(
      fc.mcc_dt_first_booking,
      '%Y-%m'
    ),
    dd.dat_no_year_month,
    dd.dat_dt_date,
    fc.mcc_dt_first_booking
)
SELECT
  mcc_no_cohort_month,
  mcc_qt_months_since_first,
  COUNT(
    DISTINCT comp_id_company
  ) AS mcc_qt_company_active,
  SUM(mcc_qt_booking) AS mcc_qt_total_booking,
  SUM(mcc_qt_credit_used) AS mcc_qt_total_credit,
  ROUND(SUM(mcc_vl_credit_money), 2) AS mcc_vl_total_money,
  ROUND(AVG(mcc_qt_booking), 2) AS mcc_qt_avg_booking_per_company
FROM
  cohort_base
GROUP BY
  mcc_no_cohort_month,
  mcc_qt_months_since_first
ORDER BY
  mcc_no_cohort_month,
  mcc_qt_months_since_first
