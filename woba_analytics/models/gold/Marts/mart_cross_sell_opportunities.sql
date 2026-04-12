{{ config(
  materialized = 'table',
  tags = ['gold', 'mart']
) }}

WITH company_type_usage AS (

  SELECT
    dc.comp_id_company,
    dc.comp_no_company,
    dc.comp_no_industry,
    dc.comp_qt_employee,
    dbt_dim.bkt_no_type,
    COUNT(
      fb.fbk_id_booking
    ) AS mcs_qt_booking,
    SUM(
      fb.fbk_qt_credit
    ) AS mcs_qt_credit
  FROM
    {{ ref('fct_bookings') }} AS fb
    INNER JOIN {{ ref('dim_companies') }} AS dc
    ON fb.fbk_sk_company = dc.comp_sk
    AND dc.comp_in_current = 1
    INNER JOIN {{ ref('dim_booking_types') }} AS dbt_dim
    ON fb.fbk_sk_booking_type = dbt_dim.bkt_sk
  WHERE
    fb.fbk_in_cancelled = 0
    AND fb.fbk_in_future = 0
  GROUP BY
    dc.comp_id_company,
    dc.comp_no_company,
    dc.comp_no_industry,
    dc.comp_qt_employee,
    dbt_dim.bkt_no_type
),
company_summary AS (
  SELECT
    comp_id_company,
    comp_no_company,
    comp_no_industry,
    comp_qt_employee,
    COUNT(
      DISTINCT bkt_no_type
    ) AS mcs_qt_types_used,
    SUM(mcs_qt_booking) AS mcs_qt_total_booking,
    SUM(mcs_qt_credit) AS mcs_qt_total_credit,
    string_agg(
      DISTINCT bkt_no_type,
      ', '
      ORDER BY
        bkt_no_type
    ) AS mcs_ds_types_used
  FROM
    company_type_usage
  GROUP BY
    comp_id_company,
    comp_no_company,
    comp_no_industry,
    comp_qt_employee
),
all_types AS (
  SELECT
    DISTINCT bkt_no_type
  FROM
    {{ ref('dim_booking_types') }}
  WHERE
    bkt_in_active = 1
),
missing_types AS (
  SELECT
    cs.comp_id_company,
    cs.comp_no_company,
    at_types.bkt_no_type AS mcs_no_suggested_type
  FROM
    company_summary AS cs
    CROSS JOIN all_types AS at_types
  WHERE
    at_types.bkt_no_type NOT IN (
      SELECT
        DISTINCT ctu.bkt_no_type
      FROM
        company_type_usage AS ctu
      WHERE
        ctu.comp_id_company = cs.comp_id_company
    )
)
SELECT
  cs.comp_id_company,
  cs.comp_no_company,
  cs.comp_no_industry,
  cs.comp_qt_employee,
  cs.mcs_qt_types_used,
  cs.mcs_qt_total_booking,
  cs.mcs_qt_total_credit,
  cs.mcs_ds_types_used,
  string_agg(
    DISTINCT mt.mcs_no_suggested_type,
    ', '
    ORDER BY
      mt.mcs_no_suggested_type
  ) AS mcs_ds_suggested_types,
   6 - cs.mcs_qt_types_used AS mcs_qt_cross_sell_potential,
  CASE
    WHEN cs.mcs_qt_types_used <= 2
    AND cs.mcs_qt_total_booking >= 50 THEN 'High'
    WHEN cs.mcs_qt_types_used <= 3
    AND cs.mcs_qt_total_booking >= 20 THEN 'Medium'
    ELSE 'Low'
  END AS mcs_no_opportunity_score
FROM
  company_summary AS cs
  LEFT JOIN missing_types AS mt
  ON cs.comp_id_company = mt.comp_id_company
GROUP BY
  cs.comp_id_company,
  cs.comp_no_company,
  cs.comp_no_industry,
  cs.comp_qt_employee,
  cs.mcs_qt_types_used,
  cs.mcs_qt_total_booking,
  cs.mcs_qt_total_credit,
  cs.mcs_ds_types_used
ORDER BY
  mcs_qt_cross_sell_potential DESC,
  mcs_qt_total_booking DESC
