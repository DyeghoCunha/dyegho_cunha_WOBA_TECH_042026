{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (
  ~ 200 registros
) WITH source AS (

  SELECT
    user_id,
    company_id,
    user_name,
    email,
    role,
    is_active,
    created_at,
    updated_at
  FROM
    {{ ref('stg_users') }}
),
cleaned AS (
  SELECT
    CAST(
      user_id AS bigint
    ) AS usr_id_user,
    CAST(
      company_id AS bigint
    ) AS usr_id_company,
    COALESCE(TRIM(user_name), {{ var("nao_inf") }}) AS usr_no_user,
    COALESCE({{ clean_string('email') }}, {{ var("nao_inf") }}) AS usr_ds_email,
    COALESCE(TRIM(role), {{ var("nao_inf") }}) AS usr_no_role,
    COALESCE(CAST(is_active AS bigint), 0) AS usr_in_active,
    CAST(
      created_at AS TIMESTAMP
    ) AS usr_dh_creation,
    CAST(
      updated_at AS TIMESTAMP
    ) AS usr_dh_update
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY usr_id_user
      ORDER BY
        usr_dh_update DESC
    ) AS _rn
  FROM
    cleaned
)
SELECT
  usr_id_user,
  usr_id_company,
  usr_no_user,
  usr_ds_email,
  usr_no_role,
  usr_in_active,
  usr_dh_creation,
  usr_dh_update
FROM
  deduplicated
WHERE
  _rn = 1
