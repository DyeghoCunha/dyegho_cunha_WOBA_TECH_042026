{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (

    select * from {{ source('raw_bookings_inferred', 'booking_statuses') }}

),

renamed as (

    select
        cast(status_id as integer)              as status_id,
        lower(trim(status_name))                as status_name,
        trim(description)                       as status_description,
        cast(is_terminal as boolean)            as is_terminal_status

    from source

)

select * from renamed
