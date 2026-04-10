{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (

    select * from {{ source('raw_bookings', 'spaces') }}

),

renamed as (

    select
        cast(space_id as bigint)                as space_id,
        trim(space_name)                        as space_name,
        lower(trim(vanity_name))                as vanity_name,
        trim(country)                           as country,
        trim(city)                              as city,
        trim(neighborhood)                      as neighborhood,
        trim(address)                           as full_address,
        cast(latitude as double)                as latitude,
        cast(longitude as double)               as longitude,
        trim(timezone)                          as timezone,
        lower(trim(space_type))                 as space_type,
        lower(trim(category))                   as category,
        lower(trim(level))                      as quality_level,
        lower(trim(tier))                       as tier,
        cast(total_seats as integer)            as total_seats,
        cast(available_seats as integer)        as available_seats,
        cast(total_private_rooms as integer)    as total_private_rooms,
        cast(is_active as boolean)              as is_active,
        cast(created_at as timestamp)           as created_at,
        cast(updated_at as timestamp)           as updated_at

    from source

)

select * from renamed
