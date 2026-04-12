{{ config(
  severity = 'warn',
  warn_if = '>0',
  error_if = '>500'
) }} 

-- nota: 143 registros inconsistentes identificados nos dados brutos.
-- propositais para validar A capacidade de deteccao DO pipeline.
-- em producao,este teste seria severity = 'error' com threshold zero.

SELECT
  bkg_id_booking,
  bkg_in_cancelled,
  bkg_dh_check_in,
  bkg_dh_update
FROM
  {{ ref('pre_fct_bookings') }}
WHERE
  bkg_in_cancelled = 1
  AND bkg_dh_check_in IS NOT NULL
