{% macro convert_to_eur(amount, currency) %}
    {{ amount }} * (
        case {{ currency }}
            when 'EUR' then 1.0
            when 'GBP' then 1.17
            when 'USD' then 0.92
            else 1.0
        end
    )
{% endmacro %}
