{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (
    select * from {{ source('raw_hubspot', 'deals') }}
),

renamed as (
    select
        cast(deal_id as bigint)             as hubspot_deal_id,
        cast(company_id as bigint)          as company_id, 
        lower(trim(deal_stage))             as deal_stage,
        cast(amount as decimal(18,2))       as deal_amount,
        cast(closed_at as timestamp)        as closed_at
    from source
)

select * from renamed