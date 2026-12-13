-- modèle intermédiaire des dépenses.
-- Source : stg_depenses.
--
-- Étapes à réaliser :
-- 1. Définir le grain métier à partir des périodes, prestations, natures, spécialités et statuts disponibles.
-- 2. Vérifier le format des périodes de soins et de remboursement et préparer, si utile, des dates/mois analysables.
-- 3. Contrôler les champs de codes et libellés associés sans supprimer les codes inconnus.
-- 4. Vérifier les types, valeurs manquantes et modalités du taux de remboursement.
-- 5. Contrôler les montants, nombres d'actes et coefficients sans supposer leurs unités.
-- 6. Ne pas agréger les mesures avant d'avoir confirmé leurs définitions et le grain des lignes dans le dictionnaire CNAM.
-- 7. Identifier les doublons au grain défini et documenter toute règle de dédoublonnage.
-- 8. Comparer les nombres de lignes et les totaux de contrôle au staging, par période.

with depenses as (
    select periode_soins,
           periode_remboursement,
           indicateur_travailleur_independant,
           code_nature_prestation,
           libelle_nature_prestation,
           taux_remboursement,
           montant_remboursement,
           montant_depassement,
           montant_base_remboursement,
           nombre_actes,
           coefficient_activite
 from {{ ref('stg_depenses') }}
)

select * from depenses