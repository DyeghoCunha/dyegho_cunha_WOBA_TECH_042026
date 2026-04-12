{{ config(
  materialized = 'table',
  tags = ['gold', 'mart']
) }} 



WITH company_metrics AS (

  SELECT
    dc.comp_id_company,
    dc.comp_no_company,
    dc.comp_no_industry,
    dc.comp_qt_employee,
    dp.pln_no_type,
    CAST(
      date_diff('day', MAX(fb.fbk_dt_booking), CURRENT_DATE) AS bigint
    ) AS mrf_qt_days_since_last,
    COUNT(
      fb.fbk_id_booking
    ) AS mrf_qt_frequency,
    ROUND(SUM(fb.fbk_vl_credit_money), 2) AS mrf_vl_monetary,
    SUM(
      fb.fbk_qt_credit
    ) AS mrf_qt_total_credit,
    MIN(
      fb.fbk_dt_booking
    ) AS mrf_dt_first_booking,
    MAX(
      fb.fbk_dt_booking
    ) AS mrf_dt_last_booking,
    COUNT(
      DISTINCT dd.dat_no_year_month
    ) AS mrf_qt_active_months,
    ROUND(AVG(fb.fbk_qt_duration_hour), 2) AS mrf_qt_avg_duration_hour
  FROM
    {{ ref('fct_bookings') }} AS fb
    INNER JOIN {{ ref('dim_companies') }} AS dc
    ON fb.fbk_sk_company = dc.comp_sk
    AND dc.comp_in_current = 1
    INNER JOIN {{ ref('dim_plans') }} AS dp
    ON fb.fbk_sk_plan = dp.pln_sk
    INNER JOIN {{ ref('dim_date') }} AS dd
    ON fb.fbk_sk_date = dd.dat_sk
  WHERE
    fb.fbk_in_cancelled = 0
    AND fb.fbk_in_future = 0
    AND dd.dat_dt_date >= CURRENT_DATE - INTERVAL '12' MONTH
  GROUP BY
    dc.comp_id_company,
    dc.comp_no_company,
    dc.comp_no_industry,
    dc.comp_qt_employee,
    dp.pln_no_type
),
rfm_scores AS (
  SELECT
    *,
    NTILE(5) over (
      ORDER BY
        mrf_qt_days_since_last DESC
    ) AS mrf_qt_recency_score,
    NTILE(5) over (
      ORDER BY
        mrf_qt_frequency ASC
    ) AS mrf_qt_frequency_score,
    NTILE(5) over (
      ORDER BY
        mrf_vl_monetary ASC
    ) AS mrf_qt_monetary_score
  FROM
    company_metrics
),
rfm_final AS (
  SELECT
    *,
    mrf_qt_recency_score + mrf_qt_frequency_score + mrf_qt_monetary_score AS mrf_qt_rfm_total,
    CAST(
      mrf_qt_recency_score AS VARCHAR
    ) || CAST(
      mrf_qt_frequency_score AS VARCHAR
    ) || CAST(
      mrf_qt_monetary_score AS VARCHAR
    ) AS mrf_cd_rfm_segment,
    CASE
      WHEN mrf_qt_recency_score >= 4
      AND mrf_qt_frequency_score >= 4
      AND mrf_qt_monetary_score >= 4 THEN 'Champions'
      WHEN mrf_qt_recency_score >= 4
      AND mrf_qt_frequency_score >= 3 THEN 'Loyal Customers'
      WHEN mrf_qt_recency_score >= 4
      AND mrf_qt_frequency_score <= 2 THEN 'New Customers'
      WHEN mrf_qt_recency_score >= 3
      AND mrf_qt_frequency_score >= 3 THEN 'Potential Loyalists'
      WHEN mrf_qt_recency_score >= 3
      AND mrf_qt_frequency_score <= 2
      AND mrf_qt_monetary_score >= 3 THEN 'Promising'
      WHEN mrf_qt_recency_score = 2
      AND mrf_qt_frequency_score >= 3 THEN 'At Risk'
      WHEN mrf_qt_recency_score = 2
      AND mrf_qt_frequency_score <= 2 THEN 'About to Sleep'
      WHEN mrf_qt_recency_score = 1
      AND mrf_qt_frequency_score >= 4 THEN 'Cant Lose Them'
      WHEN mrf_qt_recency_score = 1
      AND mrf_qt_frequency_score >= 2 THEN 'Hibernating'
      WHEN mrf_qt_recency_score = 1
      AND mrf_qt_frequency_score = 1 THEN 'Lost'
      ELSE 'Other'
    END AS mrf_no_segment_label
  FROM
    rfm_scores
)
SELECT
  comp_id_company,
  comp_no_company,
  comp_no_industry,
  comp_qt_employee,
  pln_no_type,
  mrf_qt_days_since_last,
  mrf_qt_frequency,
  mrf_vl_monetary,
  mrf_qt_total_credit,
  mrf_dt_first_booking,
  mrf_dt_last_booking,
  mrf_qt_active_months,
  mrf_qt_avg_duration_hour,
  mrf_qt_recency_score,
  mrf_qt_frequency_score,
  mrf_qt_monetary_score,
  mrf_qt_rfm_total,
  mrf_cd_rfm_segment,
  mrf_no_segment_label
FROM
  rfm_final
ORDER BY
  mrf_qt_rfm_total DESC,
  mrf_vl_monetary DESC
