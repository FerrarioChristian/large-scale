-- depends_on: {{ ref('last_execution_times') }}

{{ config(
    materialized='incremental',
    unique_key=['sale_id', 'sale_item_id']
) }}

with sales_with_items as (
    select
        s.sale_id,
        si.sale_item_id,
        s.sale_date,
        si.item_id,
        si.sale_price,
        pi.unit_price as unit_cost,
        pi.product_id,
        s.customer_id,
        s.platform_id,
        sh.dest_country_code,
        s.fees,
        s.packaging_cost,
        s.sponsorship_cost,
        coalesce(sh.price, 0) as shipping_price,
        p.purchase_date,
        s.updated_at,
        -- Count items in sale for cost allocation
        count(*) over (partition by s.sale_id) as items_in_sale
    from {{ ref('sale') }} s
    join {{ ref('sale_item') }} si on s.sale_id = si.sale_id
    join {{ ref('purchase_item') }} pi on si.item_id = pi.item_id
    join {{ ref('purchase') }} p on pi.purchase_id = p.purchase_id
    left join {{ ref('shipping') }} sh on s.sale_id = sh.sale_id
    {% if is_incremental() %}
    where s.updated_at > (select coalesce(max(time), '1900-01-01 00:00:00') 
                          from {{ ref('last_execution_times') }} 
                          where target_table = '{{ this.identifier }}')
    {% endif %}
),

facts as (
    select
        -- Surrogate keys via lookups
        {{ date_to_sk('s.sale_date') }} as date_sk,
        dp.product_sk,
        dpl.platform_sk,
        coalesce(dg.geography_sk, -1) as geography_sk,

        -- Degenerate dimensions
        s.sale_id,
        s.sale_item_id,
        s.customer_id,

        -- Measures
        s.sale_price,
        coalesce(s.unit_cost, 0) as unit_cost,
        s.sale_price - coalesce(s.unit_cost, 0) as gross_profit,
        s.fees / s.items_in_sale as fees,
        s.packaging_cost / s.items_in_sale as packaging_cost,
        s.sponsorship_cost / s.items_in_sale as sponsorship_cost,
        s.shipping_price / s.items_in_sale as shipping_cost,

        -- Net profit calculation
        s.sale_price
            - coalesce(s.unit_cost, 0)
            - (s.fees / s.items_in_sale)
            - (s.packaging_cost / s.items_in_sale)
            - (s.sponsorship_cost / s.items_in_sale)
            - (s.shipping_price / s.items_in_sale) as net_profit,

        1 as quantity,

        -- Days in inventory
        case 
            when s.purchase_date is null then null 
            when s.sale_date is not null then date_diff('day', s.purchase_date::date, s.sale_date::date)
            else date_diff('day', s.purchase_date::date, current_date())
        end as days_in_inventory,
        
        s.updated_at

    from sales_with_items s
    left join {{ ref('dim_prodotto') }} dp on s.product_id = dp.product_id and dp.is_current = true
    left join {{ ref('dim_piattaforma') }} dpl on s.platform_id = dpl.platform_id
    left join {{ ref('dim_geografia') }} dg on s.dest_country_code = dg.country_code
)

select
    row_number() over () as sale_line_sk,
    date_sk,
    product_sk,
    platform_sk,
    geography_sk,
    sale_id,
    sale_item_id,
    customer_id,
    sale_price,
    unit_cost,
    gross_profit,
    fees,
    packaging_cost,
    sponsorship_cost,
    shipping_cost,
    net_profit,
    quantity,
    days_in_inventory,
    updated_at
from facts
where product_sk is not null
