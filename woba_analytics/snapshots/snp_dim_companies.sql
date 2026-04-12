{% snapshot snp_dim_companies %}

{{
    config(
        target_schema='snapshots',
        unique_key='comp_id_company',
        strategy='check',
        check_cols=[
            'comp_no_industry',
            'comp_qt_employee',
            'comp_in_active'
        ]
    )
}}

select
    comp_id_company,
    comp_no_company,
    comp_no_industry,
    comp_qt_employee,
    comp_in_active,
    comp_dh_creation,
    comp_dh_update
from {{ ref('pre_dim_companies') }}

{% endsnapshot %}