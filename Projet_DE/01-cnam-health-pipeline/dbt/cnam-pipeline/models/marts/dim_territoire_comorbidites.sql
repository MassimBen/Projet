select distinct
    code_region,
    code_departement
from {{ ref('int_comorbidites') }}