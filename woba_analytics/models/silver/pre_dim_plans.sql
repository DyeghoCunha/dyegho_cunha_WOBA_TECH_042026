{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} 
-- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (~ 200 registros) 
  WITH source AS (

  SELECT
    plan_id,
    plan_name,
    plan_type,
    monthly_credits,
    plan_value,
    is_active,
    created_at,
    updated_at
  FROM
    {{ ref('stg_plans') }}
),
cleaned AS (
  SELECT
    CAST(
      plan_id AS bigint
    ) AS pln_id_plan,
    COALESCE(TRIM(plan_name), {{ var("nao_inf") }}) AS pln_no_plan,
    COALESCE(TRIM(plan_type), {{ var("nao_inf") }}) AS pln_no_type,
    COALESCE(CAST(monthly_credits AS bigint), 0) AS pln_qt_monthly_credit,
    COALESCE(CAST(plan_value AS DECIMAL(12, 2)), 0.00) AS pln_vl_plan,
    COALESCE(CAST(is_active AS bigint), 0) AS pln_in_active,
    CAST(
      created_at AS TIMESTAMP
    ) AS pln_dh_creation,
    CAST(
      updated_at AS TIMESTAMP
    ) AS pln_dh_update
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY pln_id_plan
      ORDER BY
        pln_dh_update DESC
    ) AS _rn
  FROM
    cleaned
)
SELECT
  pln_id_plan,
  pln_no_plan,
  pln_no_type,
  pln_qt_monthly_credit,
  pln_vl_plan,
  pln_in_active,
  pln_dh_creation,
  pln_dh_update
FROM
  deduplicated
WHERE
  _rn = 1
