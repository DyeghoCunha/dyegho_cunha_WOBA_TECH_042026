/*
    Business rule: Cancelled bookings must not have a check-in recorded.
    
    If a booking is marked as cancelled (is_cancelled = true), it means the user
    did not attend. Any check-in timestamp on a cancelled booking indicates a 
    data quality issue — either the cancellation flag or the check-in is wrong.
    
    Severity: error (blocks pipeline if violated in production).
*/

select
    booking_id,
    is_cancelled,
    checked_in_at,
    booking_outcome,
    booking_created_at

from {{ ref('fact_bookings') }}

where is_cancelled = true
  and checked_in_at is not null
