{% test positive_when(model, column_name, condition_column, condition_value) %}
{#
    Generic test: asserts that {{ column_name }} > 0 whenever 
    {{ condition_column }} = {{ condition_value }}.
    
    Example usage in schema.yml:
    - positive_when:
        condition_column: booking_outcome
        condition_value: "'completed'"
    
    This validates that completed bookings always consumed credits.
#}

select
    *
from {{ model }}
where {{ condition_column }} = {{ condition_value }}
  and ({{ column_name }} is null or {{ column_name }} <= 0)

{% endtest %}
