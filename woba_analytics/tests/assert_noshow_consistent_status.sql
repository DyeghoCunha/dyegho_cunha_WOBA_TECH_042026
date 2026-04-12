SELECT
  bkg_id_booking,
  bkg_in_no_show,
  bkg_id_status,
  bkg_dh_update
FROM
  {{ ref('pre_fct_bookings') }}
WHERE
  bkg_in_no_show = 1
  AND bkg_id_status != 5
