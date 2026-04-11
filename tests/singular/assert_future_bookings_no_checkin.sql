/*
    Business rule: Future bookings should not have check-in recorded.
    
    A booking flagged as is_future_booking = true hasn't occurred yet.
    Check-in data on future bookings indicates stale flags or pipeline lag.
*/

select
    booking_id,
    is_future_booking,
    checked_in_at,
    booking_created_at

from {{ ref('fact_bookings') }}

where is_future_booking = true
  and checked_in_at is not null
