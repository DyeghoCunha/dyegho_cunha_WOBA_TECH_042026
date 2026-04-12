{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scd2']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: scd2 baixo volume

SELECT
  {{ generate_surrogate_key(['spc_id_space', 'dbt_valid_from']) }} AS spc_sk,
  CAST(
    spc_id_space AS bigint
  ) AS spc_id_space,
  spc_no_space,
  spc_no_vanity,
  spc_no_country,
  spc_no_city,
  spc_sg_state,
  spc_no_neighborhood,
  spc_ds_address,
  spc_vl_latitude,
  spc_vl_longitude,
  spc_no_timezone,
  spc_no_type,
  spc_no_category,
  CAST(
    spc_qt_level AS bigint
  ) AS spc_qt_level,
  spc_no_tier,
  CAST(
    spc_qt_total_seat AS bigint
  ) AS spc_qt_total_seat,
  CAST(
    spc_qt_avail_seat AS bigint
  ) AS spc_qt_avail_seat,
  CAST(
    spc_qt_private_room AS bigint
  ) AS spc_qt_private_room,
  CAST(
    spc_id_group AS bigint
  ) AS spc_id_group,
  CAST(
    spc_in_active AS bigint
  ) AS spc_in_active,
  spc_dh_creation,
  spc_dh_update,
  CAST(
    dbt_valid_from AS TIMESTAMP
  ) AS spc_dh_valid_from,
  CAST(
    dbt_valid_to AS TIMESTAMP
  ) AS spc_dh_valid_to,
  CASE
    WHEN dbt_valid_to IS NULL THEN 1
    ELSE 0
  END AS spc_in_current
FROM
  {{ ref('snp_dim_spaces') }}
