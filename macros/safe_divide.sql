{% macro safe_divide(numerator, denominator, decimal_places=4) %}
/*
    Safely divides two columns, returning null instead of division-by-zero errors.
    Used extensively across analytics marts for rate calculations.
    
    Usage: {{ safe_divide('cancelled_bookings', 'total_bookings') }}
*/
case
    when {{ denominator }} is not null and {{ denominator }} != 0
    then round(cast({{ numerator }} as double) / {{ denominator }}, {{ decimal_places }})
    else null
end
{% endmacro %}
