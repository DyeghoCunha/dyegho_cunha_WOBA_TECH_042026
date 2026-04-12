{{ config(
  materialized = 'table',
  tags = ['gold', 'dimension']
) }} -- athena / iceberg (prod):-- table_type = 'iceberg',-- format = 'parquet',-- partitioned_by = ['dat_aa_year'] 

WITH date_spine AS (
  SELECT
    unnest(
      generate_series(CAST('2023-01-01' AS DATE), CAST('2027-12-31' AS DATE), INTERVAL '1 day')
    ) AS dat_dt_date
),
enriched AS (
  SELECT
    {{ generate_surrogate_key(['dat_dt_date']) }} AS dat_sk,
    CAST(strftime(dat_dt_date, '%Y%m%d') AS bigint) AS dat_id_date,
    dat_dt_date AS dat_dt_date,
    CAST(
      EXTRACT(
        YEAR
        FROM
          dat_dt_date
      ) AS bigint
    ) AS dat_aa_year,
    CAST(
      EXTRACT(
        MONTH
        FROM
          dat_dt_date
      ) AS bigint
    ) AS dat_mm_month,
    CAST(
      EXTRACT(
        DAY
        FROM
          dat_dt_date
      ) AS bigint
    ) AS dat_dd_day,
    CAST(
      EXTRACT(
        quarter
        FROM
          dat_dt_date
      ) AS bigint
    ) AS dat_qt_quarter,
    CAST(
      EXTRACT(
        dow
        FROM
          dat_dt_date
      ) AS bigint
    ) AS dat_qt_day_of_week,
    CAST(
      EXTRACT(
        week
        FROM
          dat_dt_date
      ) AS bigint
    ) AS dat_qt_week_of_year,
    CAST(
      EXTRACT(
        doy
        FROM
          dat_dt_date
      ) AS bigint
    ) AS dat_qt_day_of_year,
    strftime(
      dat_dt_date,
      '%B'
    ) AS dat_no_month_name,
    strftime(
      dat_dt_date,
      '%A'
    ) AS dat_no_day_name,
    strftime(
      dat_dt_date,
      '%Y-%m'
    ) AS dat_no_year_month,
    CASE
      WHEN EXTRACT(
        dow
        FROM
          dat_dt_date
      ) IN (
        0,
        6
      ) THEN 0
      ELSE 1
    END AS dat_in_weekday,
    CASE
      WHEN dat_dt_date = DATE_TRUNC(
        'month',
        dat_dt_date
      ) THEN 1
      ELSE 0
    END AS dat_in_first_day_month,
    CASE
      WHEN dat_dt_date = LAST_DAY(dat_dt_date) THEN 1
      ELSE 0
    END AS dat_in_last_day_month
  FROM
    date_spine
)
SELECT
  dat_sk,
  dat_id_date,
  dat_dt_date,
  dat_aa_year,
  dat_mm_month,
  dat_dd_day,
  dat_qt_quarter,
  dat_qt_day_of_week,
  dat_qt_week_of_year,
  dat_qt_day_of_year,
  dat_no_month_name,
  dat_no_day_name,
  dat_no_year_month,
  dat_in_weekday,
  dat_in_first_day_month,
  dat_in_last_day_month
FROM
  enriched
