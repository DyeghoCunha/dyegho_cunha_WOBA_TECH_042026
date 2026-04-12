{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scdX']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: dimens õ es de refer ê ncia

SELECT
  {{ generate_surrogate_key(['pkg_id_package']) }} AS pkg_sk,
  CAST(
    pkg_id_package AS bigint
  ) AS pkg_id_package,
  CAST(
    pkg_id_plan AS bigint
  ) AS pkg_id_plan,
  pkg_no_package,
  CAST(
    pkg_qt_credit AS bigint
  ) AS pkg_qt_credit,
  pkg_vl_price,
  CAST(
    pkg_in_active AS bigint
  ) AS pkg_in_active,
  pkg_dh_creation,
  pkg_dh_update
FROM
  {{ ref('pre_dim_packages') }}
