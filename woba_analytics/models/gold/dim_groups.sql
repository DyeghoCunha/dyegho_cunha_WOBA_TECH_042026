{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scdX']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: dimens õ es de refer ê ncia

SELECT
  {{ generate_surrogate_key(['grp_id_group']) }} AS grp_sk,
  CAST(
    grp_id_group AS bigint
  ) AS grp_id_group,
  grp_no_group,
  grp_ds_group,
  CAST(
    grp_in_active AS bigint
  ) AS grp_in_active,
  grp_dh_creation,
  grp_dh_update
FROM
  {{ ref('pre_dim_groups') }}
