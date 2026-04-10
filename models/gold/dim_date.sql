{{ config(
    materialized = 'table',
    schema = 'gold',
    table_type = 'iceberg'
) }}

WITH date_spine AS (
    {{ dbt_date.get_date_dimension(
        "2020-01-01",
        "2030-12-31"
    ) }}
)

SELECT
    cast(format_datetime(date_day, 'yyyyMMdd') as integer) as date_id,
    
    date_day                                               as full_date,
    day_of_month                                           as day_num,
    month_of_year                                          as month_num,
    year_number                                            as year_num,
    quarter_of_year                                        as quarter_num,
    
    month_name,
    month_name_short,
    day_name,
    
    case when day_of_week in (1, 7) then true else false end as is_weekend

FROM
    date_spine