with periode as (
    select distinct periode_soins,
                    periode_remboursement
    from {{ ref('int_depenses') }}
)

select * from periode