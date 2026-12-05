-- Contrôle géographique départemental :
-- un département doit avoir un seul libellé et être associé à une seule région.
select
    annee,
    code_departement,
    count(distinct libelle_departement) as nombre_libelles,
    count(distinct code_region) as nombre_regions
from {{ ref('int_professionnelles') }}
where code_departement is not null
group by annee, code_departement
having count(distinct libelle_departement) > 1
    or count(distinct code_region) > 1