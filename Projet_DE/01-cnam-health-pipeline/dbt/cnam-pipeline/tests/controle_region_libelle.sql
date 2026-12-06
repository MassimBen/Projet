-- Un code région doit avoir un seul libellé pour une même année.
select
    annee,
    code_region,
    count(distinct libelle_region) as nombre_libelle_region
from {{ ref('int_professionnelles') }}
where code_region is not null
group by annee, code_region
having count(distinct libelle_region) > 1
