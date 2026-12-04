

with professionnelles as (
    select
        annee,
        profession_sante,
        code_region,
        code_departement,
        libelle_region,
        libelle_departement,
        nombre_patients_medecin_traitant,
        taux_evolution_annuel,
        taux_evolution_annuel_valeur
    from {{ ref('stg_professionnelles') }}
)

select
    annee,
    profession_sante,
    code_region,
    code_departement,
    libelle_region,
    libelle_departement,
    nombre_patients_medecin_traitant,
    taux_evolution_annuel,
    taux_evolution_annuel_valeur
from professionnelles
