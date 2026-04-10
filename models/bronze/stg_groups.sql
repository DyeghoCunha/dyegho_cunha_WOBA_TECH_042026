{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (

    select * from {{ source('raw_bookings_inferred', 'groups') }}

),

renamed as (

    select
        cast(group_id as bigint)                as group_id,
        trim(group_name)                        as group_name,
        cast(is_active as boolean)              as is_active,
        cast(created_at as timestamp)           as created_at,
        cast(updated_at as timestamp)           as updated_at

    from source

)

select * from renamed
