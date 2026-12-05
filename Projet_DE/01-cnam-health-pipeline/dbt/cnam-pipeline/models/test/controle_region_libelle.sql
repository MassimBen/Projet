
-- Contrôle de cohérence géographique : un code région doit avoir un seul libellé
-- pour une même année dans les indicateurs de patientèle.
select annee,
code_region,
count(distinct libelle_region) as nombre_libelle_region
from {{ ref('int_professionnelles')}}
where code_region  is not null
group by annee, code_region
having count(distinct libelle_region) > 1;

