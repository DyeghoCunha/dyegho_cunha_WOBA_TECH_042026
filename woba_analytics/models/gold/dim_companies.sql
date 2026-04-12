{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension', 'scd2']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: scd2 baixo volume

SELECT
  {{ generate_surrogate_key(['comp_id_company', 'dbt_valid_from']) }} AS comp_sk,
  CAST(
    comp_id_company AS bigint
  ) AS comp_id_company,
  comp_no_company,
  comp_no_industry,
  CAST(
    comp_qt_employee AS bigint
  ) AS comp_qt_employee,
  CAST(
    comp_in_active AS bigint
  ) AS comp_in_active,
  comp_dh_creation,
  comp_dh_update,
  CAST(
    dbt_valid_from AS TIMESTAMP
  ) AS comp_dh_valid_from,
  CAST(
    dbt_valid_to AS TIMESTAMP
  ) AS comp_dh_valid_to,
  CASE
    WHEN dbt_valid_to IS NULL THEN 1
    ELSE 0
  END AS comp_in_current
FROM
  {{ ref('snp_dim_companies') }}
