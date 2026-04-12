{{ config(
  materialized = 'table',
  tags = ['gold', 'mart']
) }}

WITH company_usage AS (

  SELECT
    dc.comp_id_company,
    dc.comp_no_company,
    dc.comp_no_industry,
    dc.comp_qt_employee,
    dp.pln_id_plan,
    dp.pln_no_plan,
    dp.pln_no_type,
    dp.pln_qt_monthly_credit,
    dd.dat_no_year_month,
    SUM(
      fb.fbk_qt_credit
    ) AS mcu_qt_credit_used,
    COUNT(
      fb.fbk_id_booking
    ) AS mcu_qt_booking
  FROM
    {{ ref('fct_bookings') }} AS fb
    INNER JOIN {{ ref('dim_companies') }} AS dc
    ON fb.fbk_sk_company = dc.comp_sk
    INNER JOIN {{ ref('dim_plans') }} AS dp
    ON fb.fbk_sk_plan = dp.pln_sk
    INNER JOIN {{ ref('dim_date') }} AS dd
    ON fb.fbk_sk_date = dd.dat_sk
  WHERE
    fb.fbk_in_cancelled = 0
    AND fb.fbk_in_future = 0
    AND dd.dat_dt_date >= CURRENT_DATE - INTERVAL '3' MONTH
  GROUP BY
    dc.comp_id_company,
    dc.comp_no_company,
    dc.comp_no_industry,
    dc.comp_qt_employee,
    dp.pln_id_plan,
    dp.pln_no_plan,
    dp.pln_no_type,
    dp.pln_qt_monthly_credit,
    dd.dat_no_year_month
),
with_utilization AS (
  SELECT
    comp_id_company,
    comp_no_company,
    comp_no_industry,
    comp_qt_employee,
    pln_id_plan,
    pln_no_plan,
    pln_no_type,
    pln_qt_monthly_credit,
    dat_no_year_month,
    mcu_qt_credit_used,
    mcu_qt_booking,
    CASE
      WHEN pln_qt_monthly_credit > 0 THEN ROUND(
        CAST(mcu_qt_credit_used AS DECIMAL(12, 2)) / CAST(pln_qt_monthly_credit AS DECIMAL(12, 2)) * 100,
        2
      )
      ELSE 0.00
    END AS mcu_pc_utilization
  FROM
    company_usage
),
general_avg AS (
  SELECT
    ROUND(AVG(mcu_pc_utilization), 2) AS mcu_pc_avg_general
  FROM
    with_utilization),
    avg_by_plan_type AS (
      SELECT
        pln_no_type,
        ROUND(AVG(mcu_pc_utilization), 2) AS mcu_pc_avg_plan_type
      FROM
        with_utilization
      GROUP BY
        pln_no_type)
      SELECT
        wu.comp_id_company,
        wu.comp_no_company,
        wu.comp_no_industry,
        wu.comp_qt_employee,
        wu.pln_id_plan,
        wu.pln_no_plan,
        wu.pln_no_type,
        wu.pln_qt_monthly_credit,
        wu.dat_no_year_month,
        wu.mcu_qt_credit_used,
        wu.mcu_qt_booking,
        wu.mcu_pc_utilization,
        ga.mcu_pc_avg_general,
        apt.mcu_pc_avg_plan_type,
        ROUND(
          wu.mcu_pc_utilization - ga.mcu_pc_avg_general,
          2
        ) AS mcu_vl_diff_vs_general,
        ROUND(
          wu.mcu_pc_utilization - apt.mcu_pc_avg_plan_type,
          2
        ) AS mcu_vl_diff_vs_plan_type,
        CASE
          WHEN wu.mcu_pc_utilization < 30 THEN 1
          ELSE 0
        END AS mcu_in_churn_risk
      FROM
        with_utilization AS wu
        CROSS JOIN general_avg AS ga
        LEFT JOIN avg_by_plan_type AS apt
        ON wu.pln_no_type = apt.pln_no_type
      ORDER BY
        wu.mcu_pc_utilization ASC
