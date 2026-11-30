{#
    Use a custom schema verbatim instead of prefixing it with the target
    schema. Seeds configured with +schema: raw land in `raw` for every
    target, so prod and CI read the same raw data. Models without a custom
    schema land in the target schema (prod or ci).
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}
