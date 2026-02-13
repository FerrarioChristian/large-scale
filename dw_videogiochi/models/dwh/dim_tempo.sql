{{ config(
    materialized='incremental',
    unique_key='date_sk'
) }}

-- Generate a date spine from 2020 to 2027
with date_spine as (
    select
        unnest(generate_series(
            date '2020-01-01',
            date '2027-12-31',
            interval '1 day'
        ))::date as date_day
),

dates as (
    select
        date_day,
        cast(strftime(date_day, '%Y%m%d') as integer) as date_sk,
        dayofweek(date_day) as day_of_week,
        dayname(date_day) as day_name,
        day(date_day) as day_of_month,
        weekofyear(date_day) as week_of_year,
        month(date_day) as month_number,
        monthname(date_day) as month_name,
        quarter(date_day) as quarter,
        year(date_day) as year,
        dayofweek(date_day) in (0, 6) as is_weekend
    from date_spine
)

select
    date_sk,
    date_day as full_date,
    day_of_week,
    day_name,
    day_of_month,
    week_of_year,
    month_number,
    month_name,
    quarter,
    year,
    is_weekend,
    false as is_holiday
from dates
{% if is_incremental() %}
  where date_sk > (select max(date_sk) from {{ this }})
{% endif %}
