with source_comorbidite as (
    select
        annee,
        cast(region as string) as code_region,
        cast(dept as string) as code_departement,
        patho_niv1,
        patho_niv2,
        patho_niv3,
        `top` as top_pathologie,
        comorbidite,
        libelle_comorbidite,
        ncomorb,
        ntop,
        proportion_comorb,
        patho_niv1_comorb,
        patho_niv2_comorb,
        patho_niv3_comorb,
        niveau_prioritaire
    from {{ source('cnam', 'comorbidites') }}
)

select
    annee,
    code_region,
    code_departement,
    patho_niv1,
    patho_niv2,
    patho_niv3,
    top_pathologie,
    comorbidite,
    libelle_comorbidite,
    ncomorb,
    ntop,
    proportion_comorb,
    patho_niv1_comorb,
    patho_niv2_comorb,
    patho_niv3_comorb,
    niveau_prioritaire
from source_comorbidite
