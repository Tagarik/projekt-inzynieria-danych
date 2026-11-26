{{ config(materialized = 'view') }}

-- SCD typu 1: tylko ostatnia wersja kazdego rekordu z warstwy landing
select *
from {{ source("landing", "addresses") }}
qualify row_number() over (
    partition by address_id
    order by updated_at desc, _loaded_at desc
) = 1
