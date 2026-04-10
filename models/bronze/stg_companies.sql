{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (

    select * from {{ source('raw_bookings', 'companies') }}

),

renamed as (

    select
        cast(company_id as bigint)              as company_id,
        trim(company_name)                      as company_name,
        lower(trim(industry))                   as industry,
        cast(employee_count as integer)         as registered_employee_count,
        cast(is_active as boolean)              as is_active,
        cast(created_at as timestamp)           as created_at,
        cast(updated_at as timestamp)           as updated_at

    from source

)

select * from renamed
