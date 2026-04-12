{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (
  ~ 200 registros
) WITH source AS (

  SELECT
    booking_type_id,
    type_name,
    type_description,
    is_active
  FROM
    {{ ref('stg_booking_types') }}
),
cleaned AS (
  SELECT
    CAST(
      booking_type_id AS bigint
    ) AS bkt_id_booking_type,
    COALESCE(TRIM(type_name), {{ var("nao_inf") }}) AS bkt_no_type,
    COALESCE(TRIM(type_description), {{ var("nao_inf") }}) AS bkt_ds_type,
    COALESCE(CAST(is_active AS bigint), 0) AS bkt_in_active
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY bkt_id_booking_type
      ORDER BY
        bkt_id_booking_type
    ) AS _rn
  FROM
    cleaned
)
SELECT
  bkt_id_booking_type,
  bkt_no_type,
  bkt_ds_type,
  bkt_in_active
FROM
  deduplicated
WHERE
  _rn = 1
