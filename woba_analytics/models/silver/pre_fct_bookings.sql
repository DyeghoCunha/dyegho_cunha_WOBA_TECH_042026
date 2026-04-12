{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'fact']
) }} 
-- athena / iceberg (prod):-- materialized = 'incremental',
-- incremental_strategy = 'merge',
-- unique_key = 'bkg_id_booking',
-- table_type = 'iceberg',
-- format = 'parquet',-- partitioned_by = ['month(bkg_dt_booking)'],
-- table_properties ={ 'optimize_rewrite_delete_file_threshold': '2' } 

WITH source AS (

  SELECT
    booking_id,
    date_id,
    space_id,
    user_id,
    company_id,
    group_id,
    plan_id,
    booking_type_id,
    status_id,
    reason_id,
    credits,
    credits_in_money,
    check_in_datetime,
    check_out_datetime,
    check_in_latitude,
    check_in_longitude,
    is_cancelled,
    is_no_show,
    is_future,
    app_type,
    created_at,
    updated_at
  FROM
    {{ ref('stg_bookings') }}
),
cleaned AS (
  SELECT
    CAST(
      booking_id AS bigint
    ) AS bkg_id_booking,
    CAST(
      date_id AS bigint
    ) AS bkg_id_date,
    CAST(
      space_id AS bigint
    ) AS bkg_id_space,
    CAST(
      user_id AS bigint
    ) AS bkg_id_user,
    CAST(
      company_id AS bigint
    ) AS bkg_id_company,
    CAST(
      group_id AS bigint
    ) AS bkg_id_group,
    CAST(
      plan_id AS bigint
    ) AS bkg_id_plan,
    CAST(
      booking_type_id AS bigint
    ) AS bkg_id_booking_type,
    CAST(
      status_id AS bigint
    ) AS bkg_id_status,
    CAST(
      reason_id AS bigint
    ) AS bkg_id_reason,
    COALESCE(CAST(credits AS bigint), 0) AS bkg_qt_credit,
    COALESCE(CAST(credits_in_money AS DECIMAL(12, 2)), 0.00) AS bkg_vl_credit_money,
    CAST(
      check_in_datetime AS TIMESTAMP
    ) AS bkg_dh_check_in,
    CAST(
      check_out_datetime AS TIMESTAMP
    ) AS bkg_dh_check_out,
    CAST(check_in_latitude AS DECIMAL(10, 6)) AS bkg_vl_check_in_lat,
    CAST(check_in_longitude AS DECIMAL(10, 6)) AS bkg_vl_check_in_lon,
    COALESCE(CAST(is_cancelled AS bigint), 0) AS bkg_in_cancelled,
    COALESCE(CAST(is_no_show AS bigint), 0) AS bkg_in_no_show,
    COALESCE(CAST(is_future AS bigint), 0) AS bkg_in_future,
    COALESCE({{ clean_string('app_type') }}, 'unknown') AS bkg_no_app_type,
    CAST(
      created_at AS TIMESTAMP
    ) AS bkg_dh_creation,
    CAST(
      updated_at AS TIMESTAMP
    ) AS bkg_dh_update,
    CASE
      WHEN check_in_datetime IS NOT NULL
      AND check_out_datetime IS NOT NULL THEN ROUND(
        EXTRACT(
          epoch
          FROM
            (CAST(check_out_datetime AS TIMESTAMP) - CAST(check_in_datetime AS TIMESTAMP))
        ) / 3600.0,
        2
      )
      ELSE NULL
    END AS bkg_qt_duration_hour,
    strptime(CAST(date_id AS VARCHAR), '%Y%m%d') :: DATE AS bkg_dt_booking
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY bkg_id_booking
      ORDER BY
        bkg_dh_update DESC
    ) AS _rn
  FROM
    cleaned
)
SELECT
  bkg_id_booking,
  bkg_id_date,
  bkg_id_space,
  bkg_id_user,
  bkg_id_company,
  bkg_id_group,
  bkg_id_plan,
  bkg_id_booking_type,
  bkg_id_status,
  bkg_id_reason,
  bkg_qt_credit,
  bkg_vl_credit_money,
  bkg_dh_check_in,
  bkg_dh_check_out,
  bkg_vl_check_in_lat,
  bkg_vl_check_in_lon,
  bkg_in_cancelled,
  bkg_in_no_show,
  bkg_in_future,
  bkg_no_app_type,
  bkg_dh_creation,
  bkg_dh_update,
  bkg_qt_duration_hour,
  bkg_dt_booking
FROM
  deduplicated
WHERE
  _rn = 1
