{% snapshot snap_spaces %}

{{
    config(
        target_schema='snapshots',
        unique_key='space_id',
        strategy='timestamp',
        updated_at='updated_at',
        invalidate_hard_deletes=True
    )
}}

select * from {{ ref('stg_spaces') }}

{% endsnapshot %}
