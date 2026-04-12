{{ config(
  materialized = 'table',
  tags = ['gold', 'mart']
) }}
/*
    Cenário A — Dashboard de performance dos espaços parceiros.
    Métricas: bookings, créditos, receita, ocupação, no-show, cancelamento, NPS proxy.
*/
WITH space_metrics AS (

  SELECT
    ds.spc_id_space,
    ds.spc_no_space,
    ds.spc_no_city,
    ds.spc_sg_state,
    ds.spc_no_neighborhood,
    ds.spc_no_type,
    ds.spc_no_category,
    ds.spc_no_tier,
    ds.spc_qt_total_seat,
    ds.spc_qt_private_room,
    dg.grp_no_group,
    dd.dat_no_year_month,
    COUNT(
      fb.fbk_id_booking
    ) AS msp_qt_total_booking,
    SUM(
      fb.fbk_qt_credit
    ) AS msp_qt_total_credit,
    ROUND(SUM(fb.fbk_vl_credit_money), 2) AS msp_vl_total_revenue,
    SUM(
      CASE
        WHEN dbs.bks_no_status = 'Completed' THEN 1
        ELSE 0
      END
    ) AS msp_qt_completed,
    SUM(
      fb.fbk_in_no_show
    ) AS msp_qt_no_show,
    SUM(
      fb.fbk_in_cancelled
    ) AS msp_qt_cancelled,
    ROUND(AVG(fb.fbk_qt_duration_hour), 2) AS msp_qt_avg_duration_hour,
    COUNT(
      DISTINCT dc.comp_id_company
    ) AS msp_qt_unique_company,
    COUNT(
      DISTINCT du.usr_id_user
    ) AS msp_qt_unique_user,
    COUNT(
      DISTINCT dbt_dim.bkt_no_type
    ) AS msp_qt_booking_type_variety
  FROM
    {{ ref('fct_bookings') }} AS fb
    INNER JOIN {{ ref('dim_spaces') }} AS ds
    ON fb.fbk_sk_space = ds.spc_sk
    INNER JOIN {{ ref('dim_date') }} AS dd
    ON fb.fbk_sk_date = dd.dat_sk
    INNER JOIN {{ ref('dim_booking_statuses') }} AS dbs
    ON fb.fbk_sk_status = dbs.bks_sk
    INNER JOIN {{ ref('dim_companies') }} AS dc
    ON fb.fbk_sk_company = dc.comp_sk
    INNER JOIN {{ ref('dim_users') }} AS du
    ON fb.fbk_sk_user = du.usr_sk
    INNER JOIN {{ ref('dim_groups') }} AS dg
    ON fb.fbk_sk_group = dg.grp_sk
    INNER JOIN {{ ref('dim_booking_types') }} AS dbt_dim
    ON fb.fbk_sk_booking_type = dbt_dim.bkt_sk
  GROUP BY
    ds.spc_id_space,
    ds.spc_no_space,
    ds.spc_no_city,
    ds.spc_sg_state,
    ds.spc_no_neighborhood,
    ds.spc_no_type,
    ds.spc_no_category,
    ds.spc_no_tier,
    ds.spc_qt_total_seat,
    ds.spc_qt_private_room,
    dg.grp_no_group,
    dd.dat_no_year_month
)
SELECT
  spc_id_space,
  spc_no_space,
  spc_no_city,
  spc_sg_state,
  spc_no_neighborhood,
  spc_no_type,
  spc_no_category,
  spc_no_tier,
  spc_qt_total_seat,
  spc_qt_private_room,
  grp_no_group,
  dat_no_year_month,
  msp_qt_total_booking,
  msp_qt_total_credit,
  msp_vl_total_revenue,
  msp_qt_completed,
  msp_qt_no_show,
  msp_qt_cancelled,
  msp_qt_avg_duration_hour,
  msp_qt_unique_company,
  msp_qt_unique_user,
  msp_qt_booking_type_variety,
  CASE
    WHEN msp_qt_total_booking > 0 THEN ROUND(CAST(msp_qt_no_show AS DECIMAL(10, 2)) / CAST(msp_qt_total_booking AS DECIMAL(10, 2)) * 100, 2)
    ELSE 0.00
  END AS msp_pc_no_show_rate,
  CASE
    WHEN msp_qt_total_booking > 0 THEN ROUND(CAST(msp_qt_cancelled AS DECIMAL(10, 2)) / CAST(msp_qt_total_booking AS DECIMAL(10, 2)) * 100, 2)
    ELSE 0.00
  END AS msp_pc_cancellation_rate,
  CASE
    WHEN msp_qt_total_booking > 0 THEN ROUND(CAST(msp_qt_completed AS DECIMAL(10, 2)) / CAST(msp_qt_total_booking AS DECIMAL(10, 2)) * 100, 2)
    ELSE 0.00
  END AS msp_pc_completion_rate,
  CASE
    WHEN spc_qt_total_seat > 0 THEN ROUND(
      msp_vl_total_revenue / CAST(spc_qt_total_seat AS DECIMAL(10, 2)),
      2
    )
    ELSE 0.00
  END AS msp_vl_revenue_per_seat
FROM
  space_metrics
ORDER BY
  msp_vl_total_revenue DESC
