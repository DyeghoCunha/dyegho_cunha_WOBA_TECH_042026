{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (
  ~ 200 registros
) WITH source AS (

  SELECT
    reason_id,
    reason_name,
    reason_description
  FROM
    {{ ref('stg_booking_reasons') }}
),
cleaned AS (
  SELECT
    CAST(
      reason_id AS bigint
    ) AS bkr_id_reason,
    COALESCE(TRIM(reason_name), {{ var("nao_inf") }}) AS bkr_no_reason,
    COALESCE(TRIM(reason_description), {{ var("nao_inf") }}) AS bkr_ds_reason
  FROM
    source),
    deduplicated AS (
      SELECT
        *,
        ROW_NUMBER() over (
          PARTITION BY bkr_id_reason
          ORDER BY
            bkr_id_reason
        ) AS _rn
      FROM
        cleaned
    )
  SELECT
    bkr_id_reason,
    bkr_no_reason,
    bkr_ds_reason
  FROM
    deduplicated
  WHERE
    _rn = 1
