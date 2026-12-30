
with depenses as (
    select *
 from {{ ref('stg_depenses') }}
)

select * from depenses
