{% macro generate_surrogate_key(field_list) %}
    {%- set fields = [] -%}
    {%- for field in field_list -%}
        {%- do fields.append("coalesce(cast(" ~ field ~ " as varchar), '')") -%}
    {%- endfor -%}
    md5({{ fields | join(" || '-' || ") }})
{% endmacro %}

{% macro date_to_sk(date_field) %}
    cast(strftime({{ date_field }}, '%Y%m%d') as integer)
{% endmacro %}
