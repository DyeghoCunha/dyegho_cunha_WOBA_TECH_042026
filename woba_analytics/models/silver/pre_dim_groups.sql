{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} 
-- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (~ 200 registros) 
  WITH source AS (

  SELECT
    group_id,
    group_name,
    group_description,
    is_active,
    created_at,
    updated_at
  FROM
    {{ ref('stg_groups') }}
),
cleaned AS (
  SELECT
    CAST(
      group_id AS bigint
    ) AS grp_id_group,
    COALESCE(TRIM(group_name), {{ var("nao_inf") }}) AS grp_no_group,
    COALESCE(TRIM(group_description), {{ var("nao_inf") }}) AS grp_ds_group,
    COALESCE(CAST(is_active AS bigint), 0) AS grp_in_active,
    CAST(
      created_at AS TIMESTAMP
    ) AS grp_dh_creation,
    CAST(
      updated_at AS TIMESTAMP
    ) AS grp_dh_update
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY grp_id_group
      ORDER BY
        grp_dh_update DESC
    ) AS _rn
  FROM
    cleaned
)
SELECT
  grp_id_group,
  grp_no_group,
  grp_ds_group,
  grp_in_active,
  grp_dh_creation,
  grp_dh_update
FROM
  deduplicated
WHERE
  _rn = 1
