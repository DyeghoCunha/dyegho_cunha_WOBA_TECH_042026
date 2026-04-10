{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (

    select * from {{ source('raw_bookings', 'plans') }}

),

renamed as (

    select
        cast(plan_id as bigint)                 as plan_id,
        trim(plan_name)                         as plan_name,
        lower(trim(plan_type))                  as plan_type,
        cast(monthly_credits as integer)        as monthly_credits,
        cast(plan_value as decimal(18,2))       as monthly_plan_value_brl,
        cast(is_active as boolean)              as is_active,
        cast(created_at as timestamp)           as created_at,
        cast(updated_at as timestamp)           as updated_at

    from source

)

select * from renamed
