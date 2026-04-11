{% macro clean_string(field) %}
  NULLIF(TRIM(LOWER({{ field }})), '')
{% endmacro %}
