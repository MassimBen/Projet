select distinct profession_sante
from {{ ref('int_professionnelles') }}