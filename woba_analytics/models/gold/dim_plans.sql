{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scdX']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: dimens õ es de refer ê ncia

SELECT
  {{ generate_surrogate_key(['pln_id_plan']) }} AS pln_sk,
  CAST(
    pln_id_plan AS bigint
  ) AS pln_id_plan,
  pln_no_plan,
  pln_no_type,
  CAST(
    pln_qt_monthly_credit AS bigint
  ) AS pln_qt_monthly_credit,
  pln_vl_plan,
  CAST(
    pln_in_active AS bigint
  ) AS pln_in_active,
  pln_dh_creation,
  pln_dh_update
FROM
  {{ ref('pre_dim_plans') }}
