-- Nettoyage des indicateurs de patientèle issus de la source CNAM.
-- Les codes régionaux et départementaux sont convertis en texte afin de préserver les zéros initiaux.
-- Le taux publié est conservé tel quel; sa version numérique sert aux calculs lorsqu'elle est disponible.

with source_professionnelle as (
    select
        annee,
        profession_sante,
        cast(region as string) as code_region,
        cast(departement as string) as code_departement,
        libelle_region,
        libelle_departement,
        nombre_patients_medecin_traitant as nombre_patients_medecin_traitant,
        taux_evolution_annuel,
        taux_evolution_annuel_integer as taux_evolution_annuel_valeur
    from {{ source('cnam', 'professionnelle') }}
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
from source_professionnelle
