{#
    Convert an integer amount in cents to rand with two decimals.
    Written in ANSI SQL so it compiles the same on DuckDB and Snowflake.
#}
{% macro cents_to_rand(column_name) -%}
    round(cast({{ column_name }} as decimal(14, 4)) / 100, 2)
{%- endmacro %}
