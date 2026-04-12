{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scdX']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: dimens õ es de refer ê ncia

SELECT
  {{ generate_surrogate_key(['bks_id_status']) }} AS bks_sk,
  CAST(
    bks_id_status AS bigint
  ) AS bks_id_status,
  bks_no_status,
  bks_ds_status,
  CAST(
    bks_in_terminal AS bigint
  ) AS bks_in_terminal
FROM
  {{ ref('pre_dim_booking_statuses') }}
