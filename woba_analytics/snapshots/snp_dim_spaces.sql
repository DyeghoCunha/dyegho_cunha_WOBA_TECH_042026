{% snapshot snp_dim_spaces %}
  {{ config(
    target_schema = 'snapshots',
    unique_key = 'spc_id_space',
    strategy = 'check',
    check_cols = [ 'spc_no_tier', 'spc_no_category', 'spc_qt_total_seat', 'spc_qt_avail_seat', 'spc_qt_private_room', 'spc_qt_level', 'spc_in_active' ]
  ) }}

  SELECT
    spc_id_space,
    spc_no_space,
    spc_no_vanity,
    spc_no_country,
    spc_no_city,
    spc_sg_state,
    spc_no_neighborhood,
    spc_ds_address,
    spc_vl_latitude,
    spc_vl_longitude,
    spc_no_timezone,
    spc_no_type,
    spc_no_category,
    spc_qt_level,
    spc_no_tier,
    spc_qt_total_seat,
    spc_qt_avail_seat,
    spc_qt_private_room,
    spc_id_group,
    spc_in_active,
    spc_dh_creation,
    spc_dh_update
  FROM
    {{ ref('pre_dim_spaces') }}
{% endsnapshot %}
