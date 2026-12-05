# dbt — Pipeline CNAM

Cette partie contient les transformations dbt des données chargées dans BigQuery par le pipeline Bruin.

## Sources

Le projet utilise les tables du dataset `cnam` :

- `cnam.depenses_2025`
- `cnam.comorbidites`
- `cnam.professionelle`

Les sources sont déclarées dans [`models/staging/__sources.yml`](./models/staging/__sources.yml).

## Organisation des modèles

- [`models/staging/`](./models/staging/) : première normalisation des sources.
- [`models/intermediaire/`](./models/intermediaire/) : transformations métier à compléter progressivement.
- [`models/marts/`](./models/marts/) : modèles d'analyse à compléter progressivement.
- [`models/test/`](./models/test/) : contrôles de cohérence géographique.

Les fichiers intermédiaires et marts actuels sont principalement des guides de développement : leur grain, leurs mesures et leurs agrégations doivent encore être validés avant utilisation.

## Commandes

Depuis ce dossier, après configuration du profil dbt :

```bash
dbt debug
dbt deps
dbt build
dbt docs generate
```
