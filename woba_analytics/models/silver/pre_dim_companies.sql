{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} 
-- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (~ 200 registros) 
  WITH source AS (

  SELECT
    company_id,
    company_name,
    industry,
    employee_count,
    is_active,
    created_at,
    updated_at
  FROM
    {{ ref('stg_companies') }}
),
cleaned AS (
  SELECT
    CAST(
      company_id AS bigint
    ) AS comp_id_company,
    COALESCE(TRIM(company_name), {{ var("nao_inf") }}) AS comp_no_company,
    COALESCE(TRIM(industry), {{ var("nao_inf") }}) AS comp_no_industry,
    COALESCE(CAST(employee_count AS bigint), 0) AS comp_qt_employee,
    COALESCE(CAST(is_active AS bigint), 0) AS comp_in_active,
    CAST(
      created_at AS TIMESTAMP
    ) AS comp_dh_creation,
    CAST(
      updated_at AS TIMESTAMP
    ) AS comp_dh_update,
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY comp_id_company
      ORDER BY
        comp_dh_update DESC
    ) AS _rn
  FROM
    cleaned
)
SELECT
  comp_id_company,
  comp_no_company,
  comp_no_industry,
  comp_qt_employee,
  comp_in_active,
  comp_dh_creation,
  comp_dh_update
FROM
  deduplicated
WHERE
  _rn = 1
