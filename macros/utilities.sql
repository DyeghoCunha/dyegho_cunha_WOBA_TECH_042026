{% macro log_model_timing() %}
{#
    Logs model execution metadata for observability.
    Can be called in post-hook to track execution patterns.
    
    Usage in dbt_project.yml:
    models:
      +post-hook: "{{ log_model_timing() }}"
#}

{{ log("Model " ~ this.name ~ " completed at " ~ run_started_at, info=True) }}

{% endmacro %}


{% macro union_relations(relations) %}
{#
    Unions a list of relations with matching schemas.
    Useful for combining data from multiple regional sources 
    if Woba expands to multiple country-specific databases.
    
    Usage: {{ union_relations([ref('stg_bookings_br'), ref('stg_bookings_mx')]) }}
#}

{% for relation in relations %}
    select * from {{ relation }}
    {% if not loop.last %} union all {% endif %}
{% endfor %}

{% endmacro %}


{% macro incremental_filter(timestamp_column, lookback_hours=24) %}
{#
    Standard incremental filter used across all incremental models.
    Provides a consistent lookback window to handle late-arriving data.
    
    Usage:
    {% if is_incremental() %}
    where {{ incremental_filter('updated_at', 48) }}
    {% endif %}
#}

{{ timestamp_column }} >= date_add('hour', -{{ lookback_hours }}, (select max(dbt_loaded_at) from {{ this }}))

{% endmacro %}
