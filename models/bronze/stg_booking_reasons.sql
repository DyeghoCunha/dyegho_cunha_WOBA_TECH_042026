{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (
    select * from {{ source('raw_bookings_inferred', 'booking_reasons') }}
),

renamed as (
    select
        cast(reason_id as integer)          as booking_reason_id,
        trim(reason_name)                   as booking_reason_name,
        cast(is_active as boolean)          as is_active
    from source
)

select * from renamed