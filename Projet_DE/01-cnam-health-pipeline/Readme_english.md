Voici une traduction anglaise complète et fidèle de votre `README.md`, prête à être enregistrée dans un fichier `README.en.md` à la racine de votre dépôt.

Pour une intégration optimale sur GitHub, je vous conseille d'ajouter simplement ce petit bandeau tout en haut de votre `README.md` français actuel :
```markdown
> 🇫🇷 **[Lire ce README en français](./README.md)**
```

Et voici le contenu complet de **`README.en.md`** :

```markdown
# Project Description — CNAM Data Pipeline

> 🇫🇷 **[Lire ce README en français](./README.md)**

## Overview

Automated ELT pipeline that retrieves public healthcare data (CNAM / Data ameli) to centralize and model it in BigQuery for analytics readiness.

```mermaid
flowchart LR
    A["Sources\nCNAM CSV + ameli API"] --> B["Ingestion\nBruin (Python / Seed)"]
    B --> C[("BigQuery (EU)\ndataset: cnam")]
    C --> D["Transformation\ndbt (staging → intermediate → marts)"]
    D --> E[("BigQuery (EU)\ndataset: cnam_marts")]
    TF["Terraform (Infrastructure)"] -.-> C
```

This project implements an ELT pipeline using Bruin and Google Cloud Platform. It loads into BigQuery:

- monthly CNAM healthcare expenditure data downloaded manually;
- comorbidity data fetched from the Data ameli API;
- annual general practitioner patient list (*patientèle*) data fetched from the Data ameli API.

The BigQuery destination is the `cnam` dataset within the `cnam-pipeline` GCP project.

## dbt Section

The dbt project is located in [`dbt/cnam-pipeline/`](./dbt/cnam-pipeline/). It transforms the tables loaded into BigQuery by Bruin. The profile used is `cnam-pipeline`, declared in `dbt_project.yml`.

### Model Organization

- [`models/staging/`](./dbt/cnam-pipeline/models/staging/) describes BigQuery sources and prepares their columns. Staging models are ephemeral and do not create BigQuery relations.
- [`models/intermediate/`](./dbt/cnam-pipeline/models/intermediate/) prepares data for analysis and preserves published indicators. Grain and aggregation rules must be validated before summing measures.
- [`models/marts/`](./dbt/cnam-pipeline/models/marts/) contains fact tables and analytical dimensions. Mart models are enabled and materialized as tables.
- [`tests/`](./dbt/cnam-pipeline/tests/) contains singular SQL tests; generic tests and column descriptions are declared in the model YAML files.

The currently defined facts are `fact_depenses`, `fact_professionnelles`, and `fact_comorbidites`. The dimensions include `dim_periode`, `dim_prestation`, `dim_professionnelles`, `dim_territoire_professionnelles`, `dim_pathologie`, and `dim_territoire_comorbidites`. Fact tables retain the columns from the intermediate models without aggregation. Dimensions exist separately; facts do not yet link to them with dbt foreign keys.

The staging and intermediate layers are configured with `ephemeral` materialization: dbt embeds them as CTEs in dependent models without creating BigQuery views or tables for these layers. Only the marts are materialized as tables.

### BigQuery Schemas

Bruin source tables reside in the `cnam` dataset. Staging/intermediate models are ephemeral and do not produce a dataset. The `+schema: marts` configuration on mart models uses the default dbt naming rule: with the target schema set to `cnam`, the output dataset is `cnam_marts`. The project's BigQuery location is `EU`.

### Running and Testing dbt

From the root of `01-cnam-health-pipeline`, in PowerShell:

```powershell
Set-Location .\dbt\cnam-pipeline
dbt debug
dbt deps
dbt parse
dbt compile
dbt build --profiles-dir "$HOME\.dbt"
```

- `dbt debug` verifies the profile configuration and connection.
- `dbt deps` installs packages declared by the project.
- `dbt parse` checks structure and configurations without executing models.
- `dbt compile` generates the rendered SQL in `target/compiled/` without building tables.
- `dbt build` runs the selected seeds, models, and tests. It writes to BigQuery: verify your profile and environment before running it.
- `dbt test` runs tests on already built relations without rebuilding models.

The profile must be available at `%USERPROFILE%\.dbt\profiles.yml`. Do not commit this file or any authentication keys to the repository.

After a build, generate the interactive documentation with `dbt docs generate`, then view it with `dbt docs serve`.

### Analytical Questions and Verification Queries

The examples below directly query the fact tables built in `cnam_marts`. They are designed to verify that the generated columns can answer business questions without mixing geographic levels.

#### Patient Lists by Profession and Territory

**Question:** For a given profession and year, does the published average patient list vary across regions or departments?

The `patientele-medecintraitant-generalistes-annuelle` dataset publishes an average number of patients who have declared a primary care physician (*médecin traitant*); it does not provide a count of professionals. The comparison describes an association with the territory, not proof that the territory causes the variation.

```sql
-- Regional rows: department code 999 represents the regional aggregate.
select
    annee,
    profession_sante,
    code_region,
    libelle_region,
    nombre_patients_medecin_traitant,
    taux_evolution_annuel,
    taux_evolution_annuel_valeur
from `cnam-pipeline.cnam_marts.fact_professionnelles`
where code_region != '99'
  and code_departement = '999'
order by annee, profession_sante, code_region;
```

```sql
-- Departmental rows: exclude national/regional aggregates.
select
    annee,
    profession_sante,
    code_region,
    code_departement,
    libelle_region,
    libelle_departement,
    nombre_patients_medecin_traitant,
    taux_evolution_annuel,
    taux_evolution_annuel_valeur
from `cnam-pipeline.cnam_marts.fact_professionnelles`
where code_region != '99'
  and code_departement != '999'
order by annee, profession_sante, code_region, code_departement;
```

National, regional, and departmental rows are nested: do not sum them together. The published measure can be compared or visualized at the desired geographic level without summing it as a headcount of professionals.

#### Comorbidity Proportions by Territory

**Question:** What published proportions of comorbidities are observed at the national level, preserving the available pathology levels?

The Data ameli API used by this project currently only returns rows with `region=99` and `dept=999`. These values represent national aggregates: they do not represent a single conventional region and cannot be used to produce a regional or departmental comparison with the current data.

```sql
select
    annee,
    code_region,
    code_departement,
    patho_niv1,
    patho_niv2,
    patho_niv3,
    top_pathologie,
    comorbidite,
    libelle_comorbidite,
    proportion_comorb_publiee
from `cnam-pipeline.cnam_marts.fact_comorbidites`
where code_region = '99'
  and code_departement = '999'
order by annee, proportion_comorb_publiee desc;
```

Levels 1, 2, and 3 are retained without filtering to inspect the full classification. As long as the source does not publish actual regional or departmental codes, filtering by `code_region != '99'` and `code_departement != '999'` returns no rows.

The proportion is displayed per row and must not be summed across comorbidities or levels: categories may overlap. Calculating an overall proportion of people with at least one comorbidity would require an explicit definition of the unique population and its denominator; summing published proportions does not yield this result.

#### Reimbursed Amounts by Period and Benefit Type

**Proposed question:** How does the published reimbursement amount vary by care month, reimbursement month, benefit type (*nature de prestation*), and self-employed worker status?

```sql
select
    periode_soins,
    periode_remboursement,
    code_nature_prestation,
    libelle_nature_prestation,
    indicateur_travailleur_independant,
    count(*) as nombre_lignes_source,
    countif(montant_remboursement is null) as montants_non_convertibles,
    sum(montant_remboursement) as montant_remboursement_total
from `cnam-pipeline.cnam_marts.fact_depenses`
group by
    periode_soins,
    periode_remboursement,
    code_nature_prestation,
    libelle_nature_prestation,
    indicateur_travailleur_independant
order by periode_soins, periode_remboursement, code_nature_prestation;
```

This question corresponds to the fields present in `fact_depenses` and the `dim_periode` and `dim_prestation` dimensions. The `SUM` is exploratory: before interpreting the total, confirm the unit, the additive nature of the amount, and the source grain in the CNAM data dictionary. The null count helps identify amounts that `SAFE_CAST` could not convert.

## Data Sources

### 2025 Expenditures — CSV Files

Expenditure files are not fetched via an API in this project: they must be downloaded from the official French National Health Insurance (*Assurance Maladie*) pages.

- [Healthcare expenditure data](https://www.assurance-maladie.ameli.fr/etudes-et-donnees/par-theme/depenses-assurance-maladie)
- [Open data catalog (Excel and CSV)](https://www.assurance-maladie.ameli.fr/etudes-et-donnees/donnees/liste-donnees-open-data)

From the catalog, select the expenditure dataset series matching the desired scope, then download the monthly files for 2025. The currently configured pipeline uses January through April: expected files correspond to months `01` through `04` (`NTOT2025_01.CSV` to `NTOT2025_04.CSV`). Check the period, insurance scheme, and scope offered on the source page before downloading, as published files may change.

Files must remain locally in the ingestion directory:

[`bruin/cnam-pipeline/pipeline/assets/ingestion/`](./bruin/cnam-pipeline/pipeline/assets/ingestion/)

They must not be committed to the Git repository. Expenditure file patterns are excluded from future additions by the `.gitignore` at the root of the `Projet` folder. However, this rule does not untrack files that were already committed or tracked by Git LFS.

The `cnam.depenses_2025` asset loads aggregated healthcare expenditure rows. The current scope covers January to April 2025; rows do not represent individual patients. Details on expenditure variables and both API-sourced datasets are described in the [data catalog](./catalogue_donnees.md).

### Comorbidities — asset `cnam.comorbidites`

- Dataset page: [Comorbidities associated with pathologies](https://data.ameli.fr/explore/dataset/comorbidites/information/)
- CSV API used by [`patients.py`](./bruin/cnam-pipeline/pipeline/assets/ingestion/patients.py):
  [Export comorbidity data](https://data.ameli.fr/api/explore/v2.1/catalog/datasets/comorbidites/exports/csv?use_labels=false&delimiter=%3B)
- The delimiter provided by this API is a semicolon (`;`).
- Columns and their meanings are summarized in the [data catalog](./catalogue_donnees.md).

### Primary Care Physician Patient Lists — asset `cnam.professionelle`

- Dataset page: [Annual general practitioner patient list](https://data.ameli.fr/explore/dataset/patientele-medecintraitant-generalistes-annuelle/information/)
- CSV API used by [`professionelle.py`](./bruin/cnam-pipeline/pipeline/assets/ingestion/professionelle.py):
  [Export patient list data](https://data.ameli.fr/api/explore/v2.1/catalog/datasets/patientele-medecintraitant-generalistes-annuelle/exports/csv?use_labels=false&delimiter=%3B)
- The delimiter provided by this API is a semicolon (`;`).
- Columns and their meanings are summarized in the [data catalog](./catalogue_donnees.md).

Both assets query their respective APIs directly at runtime; there is no need to download these datasets in advance.

## Preparing Expenditure CSV Files

1. Download the required monthly files for 2025 from the official portal and place them in the ingestion directory indicated above.
2. Verify that the downloaded files are complete, cover the right months, and share the same format and columns.
3. Merge the monthly files while keeping the header row only once.
4. Convert the output to the CSV format expected by the seed asset: source files use semicolons, whereas the seed file must be readable by its loader with the expected dialect. Conversion must preserve accents and quote escaping. Keep the monthly sources and merged file as local data.
5. Verify that the final file exists under the name configured in [`NTOT_2025_lookup.asset.yml`](./bruin/cnam-pipeline/pipeline/assets/ingestion/NTOT_2025_lookup.asset.yml): `NTOT2025_janvier_avril_seed.csv`.
6. Inspect the entire converted file and compare its row count with the monthly files before running the asset.

> **Naming consistency:** The current scope covers January to April. Merging produces `NTOT2025_janvier_avril.CSV`, conversion produces `NTOT2025_janvier_avril_seed.csv`, and the seed asset expects the latter name. Maintain this consistency if the scope or filenames change.

## Project Steps

### 1. Set Up the Local Environment

- Install [Bruin CLI](https://getbruin.com/docs/bruin) using [Git Bash](https://git-scm.com/download/win) on Windows by running the official script:

  ```bash
  curl -LsSf [https://getbruin.com/install/cli](https://getbruin.com/install/cli) | sh
  ```

  Open a new terminal and verify the installation with `bruin version`. Refer to the [Bruin documentation](https://getbruin.com/docs/bruin) for other environments.
- Install [Terraform](https://developer.hashicorp.com/terraform/install). On Windows with WinGet, run `winget install Hashicorp.Terraform`, then verify the installation in a new terminal with `terraform version`.
- Install [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) and initialize local authentication (see step 2).
- Ensure Python 3.11 is available for the Python assets.
- From the `bruin/cnam-pipeline` directory, use the pipeline configuration and Python dependencies declared in the ingestion folder.
- Local configuration files and execution logs must not contain or expose secrets.

### 2. Configure Google Cloud and BigQuery

The GCP project is `cnam-pipeline`. The BigQuery dataset is `cnam`, located in `EU`.

The Terraform configuration in [`terraform/`](./terraform/) declares the BigQuery dataset. From this folder, initialize Terraform with `terraform init`, then review changes with `terraform plan` before applying. Local authentication relies on Google Cloud SDK Application Default Credentials: run `gcloud auth application-default login` and set the project with `gcloud config set project cnam-pipeline` before running.

The service account used for the pipeline must have:

- the **BigQuery Job User** role (`roles/bigquery.jobUser`) at the project level;
- read and write permissions on the `cnam` dataset, notably **BigQuery Data Editor** (`roles/bigquery.dataEditor`).

The IAM configuration described here is currently done manually in the GCP console; it is not created by the Terraform files present in the project.

### 3. Prepare and Verify Data

- Download and prepare expenditure CSV files locally without committing them.
- Verify network access to the Data ameli APIs for both Python assets.
- Check consistency between columns, expected types, and destination schema in each asset.

### 4. Validate and Run the Pipeline

- Run Bruin validation from the pipeline directory. Validation checks the configuration, but does not guarantee that the full CSV can be read or that APIs respond properly.
- First run a single asset in isolation to diagnose its source and destination, then run the required pipeline assets.
- Check the Bruin log and JSON summary for each run; record useful errors and findings in [`learning.md`](../../learning.md).

The expenditure seed uses a table replacement strategy. Verify the targeted asset and environment before launching a run that writes to BigQuery.

### 5. Verify BigQuery Results

After a successful run, verify the presence and row volume of the tables in the `cnam` dataset:

| Bruin Asset | Target Table |
|---|---|
| `cnam.depenses_2025` | `cnam.depenses_2025` |
| `cnam.comorbidites` | `cnam.comorbidites` |
| `cnam.professionelle` | `cnam.professionelle` |

Compare the resulting row counts and columns against the sources and the schemas declared in the assets.

## Repository Structure

- [`bruin/cnam-pipeline/pipeline/pipeline.yml`](./bruin/cnam-pipeline/pipeline/pipeline.yml): pipeline identity and default GCP connection.
- [`bruin/cnam-pipeline/pipeline/assets/ingestion/`](./bruin/cnam-pipeline/pipeline/assets/ingestion/): asset definitions, ingestion scripts, and dependencies.
- [`terraform/`](./terraform/): BigQuery dataset configuration.
- [`logs/`](./logs/): local execution logs and summaries; excluded from Git tracking.
- [`../../learning.md`](../../learning.md): log of incidents, diagnostics, and attempted or applied solutions.

## Caveats

- Do not commit large expenditure CSV files or generated exports to the Git repository. Download them from the official source and keep them locally.
- `.gitignore` does not untrack files that are already tracked. Removing already-committed data or files tracked by Git LFS requires a separate Git operation and history check.
- An HTTP error, an API schema change, or a delimiter change can cause Python assets to fail; check the run log for the detailed message.
- Monthly files can be large: ensure sufficient disk space and verify downloads before merging.
- Official source pages and data may change; confirm the vintage and data definitions at download time.
```
