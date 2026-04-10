{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (

    select * from {{ source('raw_bookings_inferred', 'users') }}

),

renamed as (

    select
        cast(user_id as bigint)                 as user_id,
        cast(company_id as bigint)              as company_id,
        trim(user_name)                         as user_name,
        lower(trim(email))                      as email,
        lower(trim(role))                       as user_role,
        cast(is_active as boolean)              as is_active,
        cast(created_at as timestamp)           as created_at,
        cast(updated_at as timestamp)           as updated_at

    from source

)

select * from renamed
