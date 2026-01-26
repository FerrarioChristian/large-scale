{% macro get_shipping_zone(country_code) %}
    case
        when {{ country_code }} = 'IT' then 'NAZIONALE'
        when {{ country_code }} in ('FR', 'DE', 'ES', 'NL', 'BE', 'AT', 'PT', 'PL', 'IE', 'LU', 'GR', 'FI', 'SE', 'DK', 'CZ', 'SK', 'HU', 'RO', 'BG', 'HR', 'SI', 'EE', 'LV', 'LT', 'CY', 'MT') then 'EU'
        else 'EXTRA_EU'
    end
{% endmacro %}
