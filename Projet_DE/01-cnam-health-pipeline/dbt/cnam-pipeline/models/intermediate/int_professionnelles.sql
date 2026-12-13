-- Modèle intermédiaire des indicateurs annuels de patientèle.
-- Grain : année, profession de santé, région et département.
-- La sélection conserve les indicateurs publiés sans agréger ni cumuler les territoires.
-- taux_evolution_annuel distingue les modalités NS/NC des valeurs exploitablement numériques.
--
-- Pour compléter le modèle :
-- 1. Confirmer le grain à partir de la source (année, profession et niveau géographique).
-- 2. Contrôler les doublons à ce grain; investiguer les doublons avant de les supprimer.
-- 3. Vérifier la cohérence des codes et libellés de région et de département.
-- 4. Conserver le taux publié tel quel, y compris les modalités textuelles comme NS ou NC.
-- 5. Contrôler les valeurs numériques disponibles et les cas où elles sont absentes.
-- 6. Valider les évolutions annuelles et leurs bornes selon la documentation CNAM.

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
    cast(taux_evolution_annuel as string) as taux_evolution_annuel,
    taux_evolution_annuel_valeur
from professionnelles
