{{
    config(
        materialized = 'view',
        schema = 'bronze'
    )
}}

with source as (

    select * from {{ source('raw_bookings', 'bookings') }}

),

renamed as (

    select
        cast(booking_id as bigint)                          as booking_id,
        cast(date_id as integer)                            as date_id,
        cast(space_id as bigint)                            as space_id,
        cast(user_id as bigint)                             as user_id,
        cast(company_id as bigint)                          as company_id,
        cast(group_id as bigint)                            as group_id,
        cast(plan_id as bigint)                             as plan_id,
        cast(booking_type_id as integer)                    as booking_type_id,
        cast(status_id as integer)                          as status_id,

        cast(credits as decimal(18,4))                      as credits_consumed,
        cast(credits_in_money as decimal(18,2))             as credits_monetary_value,
        cast(check_in_datetime as timestamp)                as checked_in_at,
        cast(check_out_datetime as timestamp)               as checked_out_at,
        cast(check_in_latitude as double)                   as check_in_latitude,
        cast(check_in_longitude as double)                  as check_in_longitude,
        cast(is_cancelled as boolean)                       as is_cancelled,
        cast(is_no_show as boolean)                         as is_no_show,
        cast(is_future as boolean)                          as is_future_booking,
        lower(trim(app_type))                               as booking_platform,

        cast(created_at as timestamp)                       as created_at,
        cast(updated_at as timestamp)                       as updated_at

    from source

)

select * from renamed
