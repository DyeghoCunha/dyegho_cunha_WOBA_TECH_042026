{% macro scd2_effective_date_range(
    source_relation,
    unique_key,
    tracked_columns,
    updated_at_field = 'updated_at'
  ) %}
  WITH source_data AS (
    SELECT
      *,
      CAST(
        MD5(
          {%- for col in tracked_columns %}
            COALESCE(CAST({{ col }} AS VARCHAR), '_null_') {%- if not loop.last %}
              || '-' ||
            {% endif -%}
          {%- endfor %}
        ) AS VARCHAR
      ) AS _scd2_hash,
      {{ updated_at_field }} AS _scd2_valid_from
    FROM
      {{ source_relation }}
  ),
  deduplicated AS (
    SELECT
      *,
      LAG(_scd2_hash) over (
        PARTITION BY {{ unique_key }}
        ORDER BY
          _scd2_valid_from
      ) AS _prev_hash
    FROM
      source_data
  ),
  changes_only AS (
    SELECT
      *
    FROM
      deduplicated
    WHERE
      _prev_hash IS NULL
      OR _prev_hash != _scd2_hash
  ),
  with_validity AS (
    SELECT
      *,
      LEAD(_scd2_valid_from) over (
        PARTITION BY {{ unique_key }}
        ORDER BY
          _scd2_valid_from
      ) AS _scd2_valid_to,
      CASE
        WHEN LEAD(_scd2_valid_from) over (
          PARTITION BY {{ unique_key }}
          ORDER BY
            _scd2_valid_from
        ) IS NULL THEN TRUE
        ELSE FALSE
      END AS _scd2_is_current
    FROM
      changes_only
  )
SELECT
  *
FROM
  with_validity
{% endmacro %}
