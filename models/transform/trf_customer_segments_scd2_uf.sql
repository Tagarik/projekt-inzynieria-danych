{{ config(materialized = 'view') }}

-- SCD2 rozszerzony o zakres dat: jeden wiersz na rekord na dzien
with base as (

    select * except (customer_segments_sk)
    from {{ ref('trf_customer_segments_scd2') }}

),

-- kalendarz od najwczesniejszej wersji do dzisiaj
dates as (

    select day
    from unnest((
        select generate_date_array(min(valid_from), current_date())
        from base
    )) as day

)

-- aktualna wersja ma valid_to = NULL, wiec obowiazuje do dzisiaj
select base.*, dates.day as reference_date
from base
    join dates
        on dates.day between base.valid_from and coalesce(base.valid_to, current_date())
