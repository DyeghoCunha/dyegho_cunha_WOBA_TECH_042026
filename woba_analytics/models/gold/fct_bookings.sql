{{ config(
  materialized = 'incremental',
  unique_key = 'fbk_id_booking',
  incremental_strategy = 'merge',
  on_schema_change = 'append_new_columns',
  tags = ['gold', 'fact']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet',-- partitioned_by = ['month(fbk_dt_booking)'],-- table_properties ={-- 'optimize_rewrite_delete_file_threshold': '2',-- 'vacuum_max_snapshot_age_seconds': '259200' --} 

WITH bookings AS (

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
    {{ ref('pre_fct_bookings') }}

{% if is_incremental() %}
WHERE
  bkg_dh_update >= (
    SELECT
      COALESCE(
        MAX(fbk_dh_update),
        CAST('1900-01-01' AS TIMESTAMP)
      ) - INTERVAL '24' HOUR
    FROM
      {{ this }}
  )
{% endif %}
),
with_sks AS (
  SELECT
    {{ generate_surrogate_key(['b.bkg_id_booking']) }} AS fbk_sk,
    CAST(
      b.bkg_id_booking AS bigint
    ) AS fbk_id_booking,
    COALESCE(
      dd.dat_sk,
      '-1'
    ) AS fbk_sk_date,
    COALESCE(
      ds.spc_sk,
      '-1'
    ) AS fbk_sk_space,
    COALESCE(
      du.usr_sk,
      '-1'
    ) AS fbk_sk_user,
    COALESCE(
      dc.comp_sk,
      '-1'
    ) AS fbk_sk_company,
    COALESCE(
      dg.grp_sk,
      '-1'
    ) AS fbk_sk_group,
    COALESCE(
      dp.pln_sk,
      '-1'
    ) AS fbk_sk_plan,
    COALESCE(
      dbt.bkt_sk,
      '-1'
    ) AS fbk_sk_booking_type,
    COALESCE(
      dbs.bks_sk,
      '-1'
    ) AS fbk_sk_status,
    COALESCE(
      dbr.bkr_sk,
      '-1'
    ) AS fbk_sk_reason,
    b.bkg_no_app_type AS fbk_no_app_type,
    CAST(
      b.bkg_qt_credit AS bigint
    ) AS fbk_qt_credit,
    b.bkg_vl_credit_money AS fbk_vl_credit_money,
    b.bkg_qt_duration_hour AS fbk_qt_duration_hour,
    b.bkg_dh_check_in AS fbk_dh_check_in,
    b.bkg_dh_check_out AS fbk_dh_check_out,
    b.bkg_dt_booking AS fbk_dt_booking,
    b.bkg_vl_check_in_lat AS fbk_vl_check_in_lat,
    b.bkg_vl_check_in_lon AS fbk_vl_check_in_lon,
    CAST(
      b.bkg_in_cancelled AS bigint
    ) AS fbk_in_cancelled,
    CAST(
      b.bkg_in_no_show AS bigint
    ) AS fbk_in_no_show,
    CAST(
      b.bkg_in_future AS bigint
    ) AS fbk_in_future,
    b.bkg_dh_creation AS fbk_dh_creation,
    b.bkg_dh_update AS fbk_dh_update
  FROM
    bookings AS b
    LEFT JOIN {{ ref('dim_date') }} AS dd
    ON b.bkg_id_date = dd.dat_id_date
    LEFT JOIN {{ ref('dim_spaces') }} AS ds
    ON b.bkg_id_space = ds.spc_id_space
    AND ds.spc_in_current = 1
    LEFT JOIN {{ ref('dim_users') }} AS du
    ON b.bkg_id_user = du.usr_id_user
    LEFT JOIN {{ ref('dim_companies') }} AS dc
    ON b.bkg_id_company = dc.comp_id_company
    AND dc.comp_in_current = 1
    LEFT JOIN {{ ref('dim_groups') }} AS dg
    ON b.bkg_id_group = dg.grp_id_group
    LEFT JOIN {{ ref('dim_plans') }} AS dp
    ON b.bkg_id_plan = dp.pln_id_plan
    LEFT JOIN {{ ref('dim_booking_types') }} AS dbt
    ON b.bkg_id_booking_type = dbt.bkt_id_booking_type
    LEFT JOIN {{ ref('dim_booking_statuses') }} AS dbs
    ON b.bkg_id_status = dbs.bks_id_status
    LEFT JOIN {{ ref('dim_booking_reasons') }} AS dbr
    ON b.bkg_id_reason = dbr.bkr_id_reason
)
SELECT
  fbk_sk,
  fbk_id_booking,
  fbk_sk_date,
  fbk_sk_space,
  fbk_sk_user,
  fbk_sk_company,
  fbk_sk_group,
  fbk_sk_plan,
  fbk_sk_booking_type,
  fbk_sk_status,
  fbk_sk_reason,
  fbk_no_app_type,
  fbk_qt_credit,
  fbk_vl_credit_money,
  fbk_qt_duration_hour,
  fbk_dh_check_in,
  fbk_dh_check_out,
  fbk_dt_booking,
  fbk_vl_check_in_lat,
  fbk_vl_check_in_lon,
  fbk_in_cancelled,
  fbk_in_no_show,
  fbk_in_future,
  fbk_dh_creation,
  fbk_dh_update
FROM
  with_sks
