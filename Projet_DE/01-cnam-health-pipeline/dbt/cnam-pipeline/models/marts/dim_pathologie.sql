with pathologie as (
    select distinct
        patho_niv1,
        patho_niv2,
        patho_niv3,
        top_pathologie,
        comorbidite,
        libelle_comorbidite,
        patho_niv1_comorb,
        patho_niv2_comorb,
        patho_niv3_comorb,
        niveau_prioritaire
    from {{ ref('int_comorbidites') }}
)
select * from pathologie