{{ config(
    materialized='incremental',
    unique_key='purchase_id',
    on_schema_change='append_new_columns'
) }}

{% if is_incremental() %}
-- Pre-calculate the max updated_at to avoid aggregate in WHERE clause
with last_update as (
    select coalesce(max(updated_at), '0001-01-01 00:00:00'::timestamp) as max_updated_at
    from {{ this }}
),
{% else %}
with last_update as (
    select '0001-01-01 00:00:00'::timestamp as max_updated_at
),
{% endif %}

all_sale_dates as (
    -- Gather all sale dates from all channels linked by product_item_id
    select product_item_id, sold_at as sale_date from {{ ref('stg_vinted_sale_items') }}
    union all
    select product_item_id, sold_at as sale_date from {{ ref('stg_ebay_sale_items') }}
),

all_purchase_items as (
    -- Gather all purchase items to link item -> purchase_id
    select purchase_id, product_item_id, 'Vinted' as platform_name from {{ ref('stg_vinted_purchase_items') }}
    union all
    select mi.purchase_id, mi.product_item_id, mp.platform_name 
    from {{ ref('stg_manual_purchase_items') }} mi
    join {{ ref('stg_manual_purchases') }} mp on mi.purchase_id = mp.purchase_id
),

purchase_correction_map as (
    select 
        pi.purchase_id,
        pi.platform_name,
        min(asd.sale_date) as first_sale_date
    from all_purchase_items pi
    join all_sale_dates asd on pi.product_item_id = asd.product_item_id
    group by 1, 2
),

vinted_purchases as (
    select
        p.purchase_id as source_purchase_id,
        p.order_number,
        case 
            when pcm.first_sale_date < p.purchase_date then pcm.first_sale_date
            else p.purchase_date
        end as purchase_date,
        p.total_price as total_amount,
        p.purchase_status as status,
        p.tracking_code,
        p.expected_arrival,
        p.actual_arrival,
        p.platform_name,
        p.updated_at
    from {{ ref('stg_vinted_purchases') }} p
    left join purchase_correction_map pcm 
        on p.purchase_id = pcm.purchase_id and pcm.platform_name = 'Vinted'
    cross join last_update lu
    where p.purchase_id is not null
    and p.updated_at > lu.max_updated_at
),

manual_purchases as (
    select
        p.purchase_id as source_purchase_id,
        p.order_number,
        case 
            when pcm.first_sale_date < p.purchase_date then pcm.first_sale_date
            else p.purchase_date
        end as purchase_date,
        p.total_price as total_amount,
        p.purchase_status as status,
        p.tracking_code,
        p.expected_arrival,
        p.actual_arrival,
        p.platform_name,
        p.updated_at
    from {{ ref('stg_manual_purchases') }} p
    left join purchase_correction_map pcm 
        on p.purchase_id = pcm.purchase_id and pcm.platform_name = p.platform_name
    cross join last_update lu
    where p.purchase_id is not null
    and p.updated_at > lu.max_updated_at
),

all_purchases as (
    select * from vinted_purchases
    union all
    select * from manual_purchases
)

select
    {{ generate_surrogate_key(['p.platform_name', 'p.source_purchase_id']) }} as purchase_id,
    p.source_purchase_id,
    pl.platform_id,
    p.order_number,
    p.purchase_date,
    p.total_amount,
    p.status,
    p.tracking_code,
    p.expected_arrival,
    p.actual_arrival,
    current_timestamp::timestamp as created_at,
    p.updated_at::timestamp as updated_at
from all_purchases p
left join {{ ref('platform') }} pl on p.platform_name = pl.platform_name
