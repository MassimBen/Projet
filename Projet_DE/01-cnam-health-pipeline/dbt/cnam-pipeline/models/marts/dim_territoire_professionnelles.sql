select distinct
        code_region,
        code_departement,
        libelle_region,
        libelle_departement
from {{ ref('int_professionnelles') }}