{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scdX']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: dimens õ es de refer ê ncia

SELECT
  {{ generate_surrogate_key(['bkt_id_booking_type']) }} AS bkt_sk,
  CAST(
    bkt_id_booking_type AS bigint
  ) AS bkt_id_booking_type,
  bkt_no_type,
  bkt_ds_type,
  CAST(
    bkt_in_active AS bigint
  ) AS bkt_in_active
FROM
  {{ ref('pre_dim_booking_types') }}
