{% macro parse_json_array(json_column) %}
    json({{ json_column }})
{% endmacro %}

{% macro extract_json_field(json_column, field_name) %}
    json_extract_string({{ json_column }}, '$.{{ field_name }}')
{% endmacro %}

{% macro extract_json_number(json_column, field_name) %}
    cast(json_extract({{ json_column }}, '$.{{ field_name }}') as decimal(10,2))
{% endmacro %}
