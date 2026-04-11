/*
    Data integrity rule: Each space should have exactly one current version 
    and no overlapping validity windows in dim_spaces (SCD Type 2).
    
    If a space_id has more than one row where is_current_version = true,
    the snapshot logic has a defect.
*/

select
    space_id,
    count(*) as current_version_count

from {{ ref('dim_spaces') }}

where is_current_version = true

group by space_id

having count(*) > 1
