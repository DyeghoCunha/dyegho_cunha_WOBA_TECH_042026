{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scdX']
) }} -- athena / iceberg (prod),-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: dimens õ es de refer ê ncia

SELECT
  {{ generate_surrogate_key(['bkr_id_reason']) }} AS bkr_sk,
  CAST(
    bkr_id_reason AS bigint
  ) AS bkr_id_reason,
  bkr_no_reason,
  bkr_ds_reason
FROM
  {{ ref('pre_dim_booking_reasons') }}
