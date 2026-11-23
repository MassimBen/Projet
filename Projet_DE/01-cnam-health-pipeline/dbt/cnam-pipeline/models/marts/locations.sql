with

locations as (

    select * from {{ ref('stg_comorbidité') }}

)

select * from locations
