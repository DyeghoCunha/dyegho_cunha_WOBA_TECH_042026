{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (
    select * from {{ source('raw_bookings_inferred', 'cities') }}
),

renamed as (
    select
        cast(city_id as integer)            as city_id,
        trim(city_name)                     as city_name,
        upper(trim(state_code))             as state_code,
        upper(trim(country_code))           as country_code
    from source
)

select * from renamed