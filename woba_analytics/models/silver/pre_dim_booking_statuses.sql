{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (
  ~ 200 registros
) WITH source AS (

  SELECT
    status_id,
    status_name,
    status_description,
    is_terminal
  FROM
    {{ ref('stg_booking_statuses') }}
),
cleaned AS (
  SELECT
    CAST(
      status_id AS bigint
    ) AS bks_id_status,
    COALESCE(TRIM(status_name), {{ var("nao_inf") }}) AS bks_no_status,
    COALESCE(TRIM(status_description), {{ var("nao_inf") }}) AS bks_ds_status,
    COALESCE(CAST(is_terminal AS bigint), 0) AS bks_in_terminal
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY bks_id_status
      ORDER BY
        bks_id_status
    ) AS _rn
  FROM
    cleaned
)
SELECT
  bks_id_status,
  bks_no_status,
  bks_ds_status,
  bks_in_terminal
FROM
  deduplicated
WHERE
  _rn = 1
