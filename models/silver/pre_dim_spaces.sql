{{ config(
    materialized = 'incremental',
    schema = 'silver',
    unique_key = 'space_surrogate_key',
    incremental_strategy = 'merge',
    table_type = 'iceberg',
    on_schema_change = 'append_new_columns'
) }}

/*
SCD2 -
O teste deixa claro que mudam de tier, categoria e capacidade ao longo do tempo logo um coworking era "Basic" em janeiro 
e virou "Premium" em março, uma reserva feita em janeiro precisa estar vinculada a foto de janeiro. 
Uma SCD1 iria subscrever os relatorios nhistoricos. 

Preferi manter a dim_users e a dim_companies como SCD1 para deixar o modelo mais leve e focado no que 
 importa para os KPIs de Bookings e não gerando uma linha nova a cada uma destas alterações. 
*/

WITH snapshot_source AS (
    SELECT
        space_id,
        space_name,
        vanity_name,
        country,
        city,
        neighborhood,
        full_address,
        latitude,
        longitude,
        timezone,
        space_type,
        category,
        quality_level,
        tier,
        total_seats,
        available_seats,
        total_private_rooms,
        is_active,
        created_at,
        updated_at,
        dbt_valid_from,
        dbt_valid_to
    FROM {{ ref('snap_spaces') }}

    {% if is_incremental() %}
    -- Filtrando apenas as novas versões geradas pelo snapshot
    WHERE updated_at > (SELECT COALESCE(MAX(space_last_updated_at), CAST('{{ var("default_date") }}' AS TIMESTAMP)) FROM {{ this }})
    {% endif %}
),

final_transformed AS (
    SELECT
        CAST({{ dbt_utils.generate_surrogate_key(['space_id', 'dbt_valid_from']) }} AS VARCHAR) AS space_surrogate_key,
        CAST(space_id AS BIGINT) AS space_id,
        CAST(COALESCE(space_name, '{{ var("default_string") }}') AS VARCHAR) AS space_name,
        CAST(COALESCE(city, '{{ var("default_string") }}') AS VARCHAR) AS city,
        CAST(COALESCE(neighborhood, '{{ var("default_string") }}') AS VARCHAR) AS neighborhood,
        CAST(COALESCE(tier, '{{ var("default_string") }}') AS VARCHAR) AS tier,
        CAST(COALESCE(category, '{{ var("default_string") }}') AS VARCHAR) AS category,
        CAST(COALESCE(latitude, 0) AS DOUBLE) AS latitude,
        CAST(COALESCE(longitude, 0) AS DOUBLE) AS longitude,
        
        -- Boolean
        CAST(CASE WHEN is_active THEN 1 ELSE 0 END AS INTEGER) AS is_active,
        
        -- SCD2 Boundaries
        CAST(COALESCE(dbt_valid_from, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS valid_from,
        CAST(dbt_valid_to AS TIMESTAMP) AS valid_to,
        CAST(CASE WHEN dbt_valid_to IS NULL THEN 1 ELSE 0 END AS INTEGER) AS is_current_version,
        
        -- Metadata
        CAST(COALESCE(created_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS space_created_at,
        CAST(COALESCE(updated_at, CAST('{{ var("default_date") }}' AS TIMESTAMP)) AS TIMESTAMP) AS space_last_updated_at,
        CAST(format_datetime(COALESCE(dbt_valid_from, CAST('{{ var("default_date") }}' AS TIMESTAMP)), 'yyyyMMdd') AS INTEGER) AS valid_from_date_id
    FROM snapshot_source
)

SELECT
    space_surrogate_key,
    space_id,
    space_name,
    city,
    neighborhood,
    tier,
    category,
    latitude,
    longitude,
    is_active,
    valid_from,
    valid_to,
    is_current_version,
    space_created_at,
    space_last_updated_at,
    valid_from_date_id
FROM final_transformed