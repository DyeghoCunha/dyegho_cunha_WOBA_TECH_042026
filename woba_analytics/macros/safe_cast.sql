{% macro safe_cast(
    field,
    type,
    default_value = 'null'
  ) %}
  CASE
    WHEN {{ field }} IS NOT NULL THEN CAST(
      {{ field }} AS {{ type }}
    )
    ELSE {{ default_value }}
  END
{% endmacro %}
