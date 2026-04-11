/*
    Business rule: Check-out must always occur after check-in.
    
    A booking where checked_out_at <= checked_in_at suggests either a 
    timezone conversion error, a system clock issue, or a data corruption event.
*/

select
    booking_id,
    checked_in_at,
    checked_out_at,
    duration_minutes

from {{ ref('fact_bookings') }}

where checked_in_at is not null
  and checked_out_at is not null
  and checked_out_at <= checked_in_at
