{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} 

-- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (~ 200 registros) 
  WITH source AS (

  SELECT
    package_id,
    plan_id,
    package_name,
    credits_included,
    price,
    is_active,
    created_at,
    updated_at
  FROM
    {{ ref('stg_packages') }}
),
cleaned AS (
  SELECT
    CAST(
      package_id AS bigint
    ) AS pkg_id_package,
    CAST(
      plan_id AS bigint
    ) AS pkg_id_plan,
    COALESCE(TRIM(package_name), {{ var("nao_inf") }}) AS pkg_no_package,
    COALESCE(CAST(credits_included AS bigint), 0) AS pkg_qt_credit,
    COALESCE(CAST(price AS DECIMAL(12, 2)), 0.00) AS pkg_vl_price,
    COALESCE(CAST(is_active AS bigint), 0) AS pkg_in_active,
    CAST(
      created_at AS TIMESTAMP
    ) AS pkg_dh_creation,
    CAST(
      updated_at AS TIMESTAMP
    ) AS pkg_dh_update
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY pkg_id_package
      ORDER BY
        pkg_dh_update DESC
    ) AS _rn
  FROM
    cleaned
)
SELECT
  pkg_id_package,
  pkg_id_plan,
  pkg_no_package,
  pkg_qt_credit,
  pkg_vl_price,
  pkg_in_active,
  pkg_dh_creation,
  pkg_dh_update
FROM
  deduplicated
WHERE
  _rn = 1
