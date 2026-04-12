{{ config(
  materialized = 'table',
  tags = ['silver', 'intermediate', 'dimension']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet' -- sem particionamento: volume baixo (
  ~ 500 registros
) WITH source AS (

  SELECT
    space_id,
    space_name,
    vanity_name,
    country,
    city,
    state,
    neighborhood,
    address,
    latitude,
    longitude,
    timezone,
    space_type,
    category,
    LEVEL,
    tier,
    total_seats,
    available_seats,
    total_private_rooms,
    group_id,
    is_active,
    created_at,
    updated_at
  FROM
    {{ ref('stg_spaces') }}
),
cleaned AS (
  SELECT
    CAST(
      space_id AS bigint
    ) AS spc_id_space,
    COALESCE(TRIM(space_name), {{ var("nao_inf") }}) AS spc_no_space,
    {{ clean_string('vanity_name') }} AS spc_no_vanity,
    COALESCE(TRIM(country), 'Brazil') AS spc_no_country,
    COALESCE(TRIM(city), {{ var("nao_inf") }}) AS spc_no_city,
    COALESCE(TRIM(state), {{ var("nao_inf") }}) AS spc_sg_state,
    COALESCE(TRIM(neighborhood), {{ var("nao_inf") }}) AS spc_no_neighborhood,
    COALESCE(TRIM(address), {{ var("nao_inf") }}) AS spc_ds_address,
    CAST(latitude AS DECIMAL(10, 6)) AS spc_vl_latitude,
    CAST(longitude AS DECIMAL(10, 6)) AS spc_vl_longitude,
    COALESCE(TRIM(timezone), 'America/Sao_Paulo') AS spc_no_timezone,
    COALESCE(TRIM(space_type), {{ var("nao_inf") }}) AS spc_no_type,
    COALESCE(TRIM(category), {{ var("nao_inf") }}) AS spc_no_category,
    COALESCE(CAST(LEVEL AS bigint), 1) AS spc_qt_level,
    COALESCE(TRIM(tier), {{ var("nao_inf") }}) AS spc_no_tier,
    COALESCE(CAST(total_seats AS bigint), 0) AS spc_qt_total_seat,
    COALESCE(CAST(available_seats AS bigint), 0) AS spc_qt_avail_seat,
    COALESCE(CAST(total_private_rooms AS bigint), 0) AS spc_qt_private_room,
    CAST(
      group_id AS bigint
    ) AS spc_id_group,
    COALESCE(CAST(is_active AS bigint), 0) AS spc_in_active,
    CAST(
      created_at AS TIMESTAMP
    ) AS spc_dh_creation,
    CAST(
      updated_at AS TIMESTAMP
    ) AS spc_dh_update,
  FROM
    source
),
deduplicated AS (
  SELECT
    *,
    ROW_NUMBER() over (
      PARTITION BY spc_id_space
      ORDER BY
        spc_dh_update DESC
    ) AS _rn
  FROM
    cleaned
)
SELECT
  spc_id_space,
  spc_no_space,
  spc_no_vanity,
  spc_no_country,
  spc_no_city,
  spc_sg_state,
  spc_no_neighborhood,
  spc_ds_address,
  spc_vl_latitude,
  spc_vl_longitude,
  spc_no_timezone,
  spc_no_type,
  spc_no_category,
  spc_qt_level,
  spc_no_tier,
  spc_qt_total_seat,
  spc_qt_avail_seat,
  spc_qt_private_room,
  spc_id_group,
  spc_in_active,
  spc_dh_creation,
  spc_dh_update
FROM
  deduplicated
WHERE
  _rn = 1
