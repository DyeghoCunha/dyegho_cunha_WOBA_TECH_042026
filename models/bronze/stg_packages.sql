{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (
    select * from {{ source('raw_bookings_inferred', 'packages') }}
),

renamed as (
    select
        cast(package_id as bigint)          as package_id,
        cast(company_id as bigint)          as company_id,
        cast(credits_amount as decimal(18,4)) as package_credits,
        cast(purchase_date as timestamp)    as purchased_at,
        cast(expiration_date as timestamp)  as expires_at
    from source
)

select * from renamed