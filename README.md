
# CNAM Health Pipeline

Pipeline ELT de données publiques de santé issues de l'Assurance Maladie, permettant leur ingestion, leur transformation et leur modélisation dans Google BigQuery.

## Technologies

- Google Cloud Platform (GCP)
- BigQuery
- Bruin
- Python / Polars
- SQL / dbt
- Terraform
- Git / GitHub

## Architecture

```mermaid
flowchart LR
    A["CSV CNAM"] --> C["Bruin"]
    B["API Data ameli"] --> C
    C --> D["BigQuery - Raw"]
    D --> E["dbt - Staging"]
    E --> F["dbt - Intermediate"]
    F --> G["BigQuery - Data Marts"]
    H["Terraform"] -.-> D
```

## Jeux de données

- Dépenses de santé : janvier à avril 2025.
- Comorbidités associées aux pathologies.
- Patientèle des médecins traitants.

La table source des dépenses contient environ 1,37 million de lignes.

## Modélisation

Trois tables de faits :

- `fact_depenses`
- `fact_professionnelles`
- `fact_comorbidites`

Six tables de dimensions complètent les modèles analytiques.

## Qualité des données

- Tests dbt de non-nullité.
- Tests d'unicité sur les faits professionnels et les comorbidités.
- Contrôles de cohérence des données géographiques.
- Validation des types et des conversions.

## Limites actuelles

- Téléchargement manuel des CSV de dépenses.
- Grain métier des dépenses restant à confirmer.
- Relations faits-dimensions à formaliser.
- Exécution des tests après les dernières modifications à confirmer.

## Documentation

- [Documentation détaillée en français](./Projet_DE/01-cnam-health-pipeline/description_projet.md)
- [English documentation](./Projet_DE/01-cnam-health-pipeline/project_description_english.md)
- [Catalogue des jeux de données](./Projet_DE/01-cnam-health-pipeline/catalogue_donnees.md)
- [Journal d'apprentissage](./learning.md)
