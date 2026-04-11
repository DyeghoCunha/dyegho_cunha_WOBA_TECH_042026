{{ config(
  materialized = 'view',
  tags = ['bronze', 'staging']
) }}

SELECT
  CAST(
    booking_type_id AS INTEGER
  ) AS booking_type_id,
  TRIM(type_name) AS type_name,
  TRIM(type_description) AS type_description,
  CAST(
    is_active AS BOOLEAN
  ) AS is_active
FROM
  {{ source(
    'raw_bookings',
    'booking_types'
  ) }}
