{{ config(materialized = 'table') }}

-- ekstrakcja daty z timestampu dla kolumny updated_at
with base as (

    select *,
        date(updated_at) as reference_date
    from {{ source("landing", "customer_segments") }}

),

-- ustalenie ostatniej wersji kazdego rekordu dla danego dnia
last_version_per_day as (

    select *
    from base
    qualify row_number() over (
        partition by segment_id, reference_date
        order by updated_at desc, _loaded_at desc
    ) = 1

),

-- kolumny valid_from i valid_to, typowe dla SCD typu 2
version_bounds as (

    select
        segment_id,
        segment_name,
        discount_pct,
        reference_date as valid_from,
        date_sub(
            lead(reference_date) over (partition by segment_id order by reference_date),
            interval 1 day
        ) as valid_to
    from last_version_per_day

)

-- klucz zastepczy (surrogate key) i flaga aktywnej wersji
select
    to_hex(md5(concat(cast(segment_id as string), '|', cast(valid_from as string)))) as customer_segments_sk,
    segment_id,
    segment_name,
    discount_pct,
    valid_from,
    valid_to,
    valid_to is null as is_active
from version_bounds
