SELECT
  bkg_id_booking,
  bkg_dh_check_in,
  bkg_dh_check_out,
  bkg_qt_duration_hour
FROM
  {{ ref('pre_fct_bookings') }}
WHERE
  bkg_dh_check_in IS NOT NULL
  AND bkg_dh_check_out IS NOT NULL
  AND bkg_dh_check_out < bkg_dh_check_in
