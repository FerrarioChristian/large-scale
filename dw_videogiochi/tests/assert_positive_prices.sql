-- Test: All prices should be non-negative
select
    sale_line_sk,
    sale_price,
    unit_cost
from {{ ref('fact_sales') }}
where sale_price < 0 or unit_cost < 0
