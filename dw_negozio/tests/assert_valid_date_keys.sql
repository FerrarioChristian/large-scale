-- Test: All date keys should exist in dim_tempo
select
    fs.sale_line_sk,
    fs.date_sk
from {{ ref('fact_sales') }} fs
left join {{ ref('dim_tempo') }} dt on fs.date_sk = dt.date_sk
where dt.date_sk is null
