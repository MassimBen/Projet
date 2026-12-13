with comorbidites as (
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
    from {{ ref('stg_comorbidites') }}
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
    proportion_comorb as proportion_comorb_publiee,
    safe_divide(ncomorb, ntop) as proportion_comorb_calculee,
    patho_niv1_comorb,
    patho_niv2_comorb,
    patho_niv3_comorb,
    niveau_prioritaire
from comorbidites
