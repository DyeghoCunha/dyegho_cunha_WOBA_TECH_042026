{% macro generate_schema_name(custom_schema_name, node) -%}
{#
    Override default dbt schema naming to use clean schema names in production.
    
    Behavior:
    - dev/ci target: <default_schema>_<custom_schema_name> (e.g., analytics_dev_staging)
    - prod target: <custom_schema_name> only (e.g., staging, analytics)
    
    This avoids polluting production with prefixed schema names while keeping 
    dev environments isolated.
#}

{%- set default_schema = target.schema -%}

{%- if target.name == 'prod' and custom_schema_name is not none -%}
    {{ custom_schema_name | trim }}
{%- elif custom_schema_name is not none -%}
    {{ default_schema }}_{{ custom_schema_name | trim }}
{%- else -%}
    {{ default_schema }}
{%- endif -%}

{%- endmacro %}
