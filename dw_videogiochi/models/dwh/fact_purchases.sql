-- depends_on: {{ ref('last_execution_times') }}

{{ config(
    materialized='incremental',
    unique_key=['purchase_id', 'item_id']
) }}

with purchase_items_enriched as (
    select
        pi.item_id,
        pi.purchase_id,
        pi.product_id,
        pi.unit_price,
        pi.status as item_status,
        p.purchase_date,
        p.status as purchase_status,
        p.order_number,
        p.platform_id,
        p.expected_arrival,
        p.actual_arrival,
        p.source_geo_id,
        pi.updated_at
    from {{ ref('purchase_item') }} pi
    join {{ ref('purchase') }} p on pi.purchase_id = p.purchase_id
    {% if is_incremental() %}
    where pi.updated_at > (select coalesce(max(time), '1900-01-01 00:00:00') 
                           from {{ ref('last_execution_times') }} 
                           where target_table = '{{ this.identifier }}')
    {% endif %}
),

facts as (
    select
        -- Surrogate keys via lookups
        {{ date_to_sk('pi.purchase_date') }} as purchase_date_sk,
        case
            when pi.actual_arrival is not null
            then {{ date_to_sk('pi.actual_arrival') }}
            else null
        end as arrival_date_sk,
        dp.product_sk,
        dpl.platform_sk,
        coalesce(dg.geography_sk, -1) as supplier_geo_sk,

        -- Degenerate dimensions
        pi.purchase_id,
        pi.item_id,
        pi.order_number,

        -- Measures
        pi.unit_price,
        1 as quantity,

        -- Days to arrival
        case
            when pi.actual_arrival is not null
            then date_diff('day', pi.purchase_date::date, pi.actual_arrival::date)
            else null
        end as days_to_arrival,

        -- Arrival delay (negative = early, positive = late)
        case
            when pi.actual_arrival is not null and pi.expected_arrival is not null
            then date_diff('day', pi.expected_arrival, pi.actual_arrival)
            else null
        end as arrival_delay,

        -- Status attributes
        pi.purchase_status,
        pi.item_status,
        
        pi.updated_at

    from purchase_items_enriched pi
    left join {{ ref('dim_prodotto') }} dp on pi.product_id = dp.product_id and dp.is_current = true
    left join {{ ref('dim_piattaforma') }} dpl on pi.platform_id = dpl.platform_id
    left join {{ ref('dim_geografia') }} dg on pi.source_geo_id = dg.geo_id
)

select
    row_number() over () as purchase_line_sk,
    purchase_date_sk,
    arrival_date_sk,
    product_sk,
    platform_sk,
    supplier_geo_sk,
    purchase_id,
    item_id,
    order_number,
    unit_price,
    quantity,
    days_to_arrival,
    arrival_delay,
    purchase_status,
    item_status,
    updated_at
from facts
where product_sk is not null
