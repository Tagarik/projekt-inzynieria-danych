{{ config(materialized = 'view') }}

-- SCD typu 1: tylko ostatnia wersja kazdego rekordu z warstwy landing
select *
from {{ source("landing", "customer_segments") }}
qualify row_number() over (
    partition by segment_id
    order by updated_at desc, _loaded_at desc
) = 1
