{{ config(
    materialized='incremental',
    unique_key='country_code'
) }}

-- Raccoglie tutti i codici/nomi paese dalle sorgenti
with raw_destinations as (
    -- Vinted: usa codici ISO (IT, FR, DE...)
    select distinct
        shipping_country_code as raw_destination
    from {{ ref('stg_vinted_sales') }}
    where shipping_country_code is not null

    union

    -- eBay: mix di codici ISO e nomi completi (Italia, Francia, IT, IE...)
    select distinct
        destination as raw_destination
    from {{ ref('stg_ebay_shipping') }}
    where destination is not null
),

-- Risolve i nomi completi nei codici ISO usando il seed country_codes
-- Match per country_code (es. "IT") o per country_name (es. "Italia", case-insensitive)
resolved as (
    select
        rd.raw_destination,
        coalesce(
            cc_code.country_code,
            cc_name.country_code
        ) as country_code,
        coalesce(
            cc_code.country_name,
            cc_name.country_name,
            rd.raw_destination
        ) as country_name,
        coalesce(
            cc_code.shipping_zone,
            cc_name.shipping_zone,
            'EXTRA_EU'
        ) as shipping_zone
    from raw_destinations rd
    -- Match diretto per codice ISO
    left join {{ ref('country_codes') }} cc_code
        on upper(rd.raw_destination) = upper(cc_code.country_code)
    -- Match per nome completo (case insensitive)
    left join {{ ref('country_codes') }} cc_name
        on upper(rd.raw_destination) = upper(cc_name.country_name)
)

select distinct
    country_code,
    country_name,
    null::varchar as city,
    null::varchar as postal_code,
    shipping_zone,
    current_timestamp::timestamp as created_at
from resolved
where country_code is not null
{% if is_incremental() %}
    and country_code not in (select country_code from {{ this }})
{% endif %}
