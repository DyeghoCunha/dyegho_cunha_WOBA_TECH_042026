/*
    Business rule: No-show bookings should not have a check-in recorded.
    
    If is_no_show = true, the user did not appear at the space.
    A check-in timestamp on a no-show is contradictory.
*/

select
    booking_id,
    is_no_show,
    checked_in_at,
    booking_outcome

from {{ ref('fact_bookings') }}

where is_no_show = true
  and checked_in_at is not null
