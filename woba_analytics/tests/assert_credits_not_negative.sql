SELECT
  bkg_id_booking,
  bkg_qt_credit,
  bkg_vl_credit_money,
  bkg_dh_update
FROM
  {{ ref('pre_fct_bookings') }}
WHERE
  bkg_qt_credit < 0
  OR bkg_vl_credit_money < 0
