{% macro incremental_filter(timestamp_field, lookback_hours=24) %}

    {% if is_incremental() %}
        {{ timestamp_field }} >= coalesce(
            (select max({{ timestamp_field }}) from {{ this }}),
            cast('1900-01-01' as timestamp)
        ) - interval '{{ lookback_hours }}' hour
    {% endif %}

{% endmacro %}