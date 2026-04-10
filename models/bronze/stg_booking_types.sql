{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (

    select * from {{ source('raw_bookings_inferred', 'booking_types') }}

),

renamed as (

    select
        cast(booking_type_id as integer)        as booking_type_id,
        trim(booking_type_name)                 as booking_type_name,
        trim(description)                       as booking_type_description,
        cast(is_active as boolean)              as is_active

    from source

)

select * from renamed
