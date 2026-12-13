with prestation as (
    select
        distinct
        code_nature_prestation,
        libelle_nature_prestation
    from {{ ref('int_depenses') }}
)

select * from prestation