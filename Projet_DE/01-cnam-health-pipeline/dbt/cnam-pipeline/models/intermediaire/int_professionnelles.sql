-- Modèle intermédiaire de patientèle construit à partir de stg_professionnelles.
-- Le staging renomme déjà les colonnes et convertit les codes géographiques en texte.
-- Cette sélection conserve les mesures et les libellés sans agréger les données.
--
-- Pour compléter le modèle :
-- 1. Confirmer le grain à partir de la source (année, profession et niveau géographique).
-- 2. Contrôler les doublons à ce grain; investiguer les doublons avant de les supprimer.
-- 3. Vérifier la cohérence des codes et libellés de région et de département.
-- 4. Conserver le taux publié tel quel, y compris les modalités textuelles comme NS ou NC.
-- 5. Contrôler les valeurs numériques disponibles et les cas où elles sont absentes.
-- 6. Valider les évolutions annuelles et leurs bornes selon la documentation CNAM.
-- 7. Ajouter seulement les filtres ou calculs justifiés par les besoins métier.
-- 8. Comparer le nombre de lignes et les valeurs avec stg_professionnelles avant validation.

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
