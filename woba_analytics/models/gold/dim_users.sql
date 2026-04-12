{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scdX']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: dimens õ es de refer ê ncia

SELECT
  {{ generate_surrogate_key(['usr_id_user']) }} AS usr_sk,
  CAST(
    usr_id_user AS bigint
  ) AS usr_id_user,
  CAST(
    usr_id_company AS bigint
  ) AS usr_id_company,
  usr_no_user,
  usr_ds_email,
  usr_no_role,
  CAST(
    usr_in_active AS bigint
  ) AS usr_in_active,
  usr_dh_creation,
  usr_dh_update
FROM
  {{ ref('pre_dim_users') }}
