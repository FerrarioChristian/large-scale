{{ config(materialized='table') }}

-- Table to track last execution times for incremental loading
-- Used by DWH models to determine which records to process

select
    'fact_sales' as target_table,
    '1900-01-01 00:00:00'::timestamp as time,
    current_timestamp as updated_at
union all
select 'fact_purchases', '1900-01-01 00:00:00'::timestamp, current_timestamp
union all
select 'dim_prodotto', '1900-01-01 00:00:00'::timestamp, current_timestamp
union all
select 'dim_piattaforma', '1900-01-01 00:00:00'::timestamp, current_timestamp
union all
select 'dim_geografia', '1900-01-01 00:00:00'::timestamp, current_timestamp
union all
select 'dim_tempo', '1900-01-01 00:00:00'::timestamp, current_timestamp
