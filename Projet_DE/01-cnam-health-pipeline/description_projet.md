# Description du projet — Pipeline de données CNAM

## Présentation


Pipeline ELT automatisé récupérant des données publiques de santé (CNAM / Data ameli) pour les centraliser et les modéliser dans BigQuery afin de les rendre prêtes à l'analyse.

```mermaid
flowchart LR
    A["Sources\nCSV CNAM + API ameli"] --> B["Ingestion\nBruin (Python / Seed)"]
    B --> C[("BigQuery (EU)\ndataset : cnam")]
    C --> D["Transformation\ndbt (staging → intermediate → marts)"]
    D --> E[("BigQuery (EU)\ndataset : cnam_marts")]
    TF["Terraform (Infrastructure)"] -.-> C
```

Ce projet met en place un pipeline ELT avec Bruin et Google Cloud Platform. Il charge dans BigQuery :

- des données mensuelles de dépenses de santé CNAM téléchargées manuellement ;
- des données de comorbidités récupérées depuis l'API Data ameli ;
- des données annuelles de patientèle des médecins traitants récupérées depuis l'API Data ameli.

La destination BigQuery est le dataset `cnam`, dans le projet GCP `cnam-pipeline`.

## Partie dbt

Le projet dbt est situé dans [`dbt/cnam-pipeline/`](./dbt/cnam-pipeline/). Il transforme les tables chargées dans BigQuery par Bruin. Le profil utilisé est `cnam-pipeline`, déclaré dans `dbt_project.yml`.

### Organisation des modèles

- [`models/staging/`](./dbt/cnam-pipeline/models/staging/) décrit les sources BigQuery et prépare leurs colonnes. Les modèles staging sont éphémères et ne créent pas de relations BigQuery.
- [`models/intermediate/`](./dbt/cnam-pipeline/models/intermediate/) prépare les données pour l'analyse et conserve les indicateurs publiés. Le grain et les règles d'agrégation doivent être validés avant de sommer les mesures.
- [`models/marts/`](./dbt/cnam-pipeline/models/marts/) contient les tables de faits et les dimensions d'analyse. Les modèles marts sont activés et matérialisés en tables.
- [`tests/`](./dbt/cnam-pipeline/tests/) contient les tests singuliers SQL ; les tests génériques et descriptions de colonnes sont déclarés dans les fichiers YAML des modèles.

Les faits actuellement définis sont `fact_depenses`, `fact_professionnelles` et `fact_comorbidites`. Les dimensions comprennent `dim_periode`, `dim_prestation`, `dim_professionnelles`, `dim_territoire_professionnelles`, `dim_pathologie` et `dim_territoire_comorbidites`. Les tables de faits conservent les colonnes des modèles intermédiaires sans agrégation. Les dimensions sont définies séparément et contiennent les colonnes nécessaires aux jointures. Toutefois, les relations entre les tables de faits et les dimensions ne sont pas encore explicitement définies à l'aide de clés étrangères.

Les couches staging et intermediate sont configurées en matérialisation `ephemeral` : dbt les incorpore comme CTE dans les modèles dépendants, sans créer de vues ou de tables BigQuery pour ces couches. Seuls les marts sont matérialisés en tables.

### Schémas BigQuery

Les tables sources Bruin se trouvent dans le dataset `cnam`. Les modèles staging/intermediate sont éphémères et ne produisent pas de dataset. La configuration `+schema: marts` des modèles marts utilise la règle de nommage dbt par défaut : avec le schéma cible `cnam`, le dataset de sortie est `cnam_marts`. La localisation BigQuery du projet est `EU`.

### Exécuter et tester dbt

Depuis la racine de `01-cnam-health-pipeline`, dans PowerShell :

```powershell
Set-Location .\dbt\cnam-pipeline
dbt debug
dbt deps
dbt parse
dbt compile
dbt build --profiles-dir "$HOME\.dbt"
```

- `dbt debug` vérifie la configuration du profil et la connexion.
- `dbt deps` installe les paquets déclarés par le projet.
- `dbt parse` vérifie la structure et les configurations, sans exécuter les modèles.
- `dbt compile` génère le SQL rendu dans `target/compiled/`, sans construire les tables.
- `dbt build` exécute les seeds, modèles et tests sélectionnés. Il écrit dans BigQuery : vérifier le profil et l'environnement avant de le lancer.
- `dbt test` exécute les tests des relations déjà construites, sans reconstruire les modèles.

Le profil doit être disponible dans `%USERPROFILE%\.dbt\profiles.yml`. Ne pas ajouter ce fichier ni les clés d'authentification au dépôt.

Après un build, générer la documentation interactive avec `dbt docs generate`, puis la consulter avec `dbt docs serve`.

### Questions analytiques et requêtes de vérification

Les exemples ci-dessous interrogent directement les tables de faits construites dans `cnam_marts`. Ils visent à vérifier que les colonnes produites permettent de répondre aux questions, sans mélanger les niveaux géographiques.

#### Patientèle par profession et territoire

**Question :** pour une profession et une année données, la patientèle moyenne publiée varie-t-elle entre régions ou départements ?

Le jeu `patientele-medecintraitant-generalistes-annuelle` publie un nombre moyen de patients ayant déclaré un médecin traitant ; il ne fournit pas un décompte du nombre de professionnels. La comparaison décrit une association avec le territoire, pas une preuve que le territoire cause la variation.

```sql
-- Lignes régionales : le code département 999 représente l'agrégat régional.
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
-- Lignes départementales : exclure l'agrégat national/régional.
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

Les lignes nationales, régionales et départementales sont imbriquées : ne pas les additionner ensemble. La mesure publiée peut être comparée ou visualisée au niveau géographique voulu, sans la sommer comme un nombre de professionnels.

#### Proportion de comorbidités par territoire

**Question :** quelles proportions publiées de comorbidités observe-t-on au niveau national, en conservant les niveaux de pathologie disponibles ?

L'API Data ameli utilisée par ce projet ne fournit actuellement que des lignes avec `region=99` et `dept=999`. Ces valeurs sont les agrégats nationaux : elles ne représentent pas une unique région conventionnelle et ne permettent pas de produire une comparaison régionale ou départementale avec les données actuelles.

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

Les niveaux 1, 2 et 3 sont conservés sans filtre afin d'inspecter toute la classification. Tant que la source ne publie pas de codes régionaux ou départementaux réels, les filtres `code_region != '99'` et `code_departement != '999'` ne retournent aucune ligne.

La proportion est affichée par ligne et ne doit pas être additionnée entre comorbidités ou niveaux : les catégories peuvent se recouper. Pour calculer une proportion globale des personnes ayant au moins une comorbidité, il faudrait une définition explicite de la population unique et de son dénominateur ; la somme des proportions publiées ne permet pas de l'obtenir.

#### Montants remboursés selon période et nature de prestation

**Question proposée :** comment le montant de remboursement publié varie-t-il selon le mois de soins, le mois de remboursement, la nature de prestation et le statut de travailleur indépendant ?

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

Cette question correspond aux champs présents dans `fact_depenses` et aux dimensions `dim_periode` et `dim_prestation`. Le `SUM` est exploratoire : avant d'interpréter le total, confirmer dans le dictionnaire CNAM l'unité, le caractère additif du montant et le grain source. Le compteur de valeurs nulles permet de repérer des montants que `SAFE_CAST` n'a pas pu convertir.

## Sources de données

### Dépenses 2025 — fichiers CSV

Les fichiers de dépenses ne sont pas récupérés par une API dans ce projet : ils doivent être téléchargés depuis les pages officielles de l'Assurance Maladie.

- [Dépenses d'assurance maladie](https://www.assurance-maladie.ameli.fr/etudes-et-donnees/par-theme/depenses-assurance-maladie)
- [Catalogue des données en open data (Excel et CSV)](https://www.assurance-maladie.ameli.fr/etudes-et-donnees/donnees/liste-donnees-open-data)

Depuis le catalogue, choisir la série de données de dépenses correspondant au périmètre souhaité, puis télécharger les fichiers mensuels de 2025. Le pipeline actuellement configuré utilise les mois de janvier à avril : les fichiers attendus sont ceux correspondant aux mois `01` à `04` (`NTOT2025_01.CSV` à `NTOT2025_04.CSV`). Vérifier la période, le régime et le périmètre proposés par la page source avant le téléchargement, car les fichiers publiés peuvent évoluer.

Les fichiers doivent rester localement dans le dossier d'ingestion :

[`bruin/cnam-pipeline/pipeline/assets/ingestion/`](./bruin/cnam-pipeline/pipeline/assets/ingestion/)

Ils ne doivent pas être ajoutés au dépôt Git. Les motifs de fichiers de dépenses sont exclus des futurs ajouts par le `.gitignore` à la racine du dossier `Projet`. Cette règle n'enlève toutefois pas du suivi Git des fichiers déjà commités ou déjà suivis par Git LFS.

L'asset `cnam.depenses_2025` charge des lignes agrégées de dépenses de santé. Le périmètre actuel couvre janvier à avril 2025 ; les lignes ne représentent pas des patients individuels. Le détail des variables des dépenses et des deux jeux de données issus des API est décrit dans le [catalogue des données](./catalogue_donnees.md).

### Comorbidités — asset `cnam.comorbidites`

- Fiche du jeu de données : [Comorbidités associées aux pathologies](https://data.ameli.fr/explore/dataset/comorbidites/information/)
- API CSV utilisée par [`patients.py`](./bruin/cnam-pipeline/pipeline/assets/ingestion/patients.py) :
  [Exporter les données de comorbidités](https://data.ameli.fr/api/explore/v2.1/catalog/datasets/comorbidites/exports/csv?use_labels=false&delimiter=%3B)
- Le séparateur fourni par cette API est le point-virgule.
- Les colonnes et leur signification sont récapitulées dans le [catalogue des données](./catalogue_donnees.md).

### Patientèle des médecins traitants — asset `cnam.professionelle`

- Fiche du jeu de données : [Patientèle médecin traitant généralistes annuelle](https://data.ameli.fr/explore/dataset/patientele-medecintraitant-generalistes-annuelle/information/)
- API CSV utilisée par [`professionelle.py`](./bruin/cnam-pipeline/pipeline/assets/ingestion/professionelle.py) :
  [Exporter les données de patientèle](https://data.ameli.fr/api/explore/v2.1/catalog/datasets/patientele-medecintraitant-generalistes-annuelle/exports/csv?use_labels=false&delimiter=%3B)
- Le séparateur fourni par cette API est le point-virgule.
- Les colonnes et leur signification sont récapitulées dans le [catalogue des données](./catalogue_donnees.md).

Ces deux assets interrogent directement leur API lors de l'exécution ; il n'est pas nécessaire de télécharger ces jeux de données à l'avance.

## Préparation des dépenses CSV

1. Télécharger depuis le portail officiel les fichiers mensuels nécessaires pour 2025 et les placer dans le dossier d'ingestion indiqué ci-dessus.
2. Vérifier que les fichiers téléchargés sont complets, ont le bon mois et partagent le même format et les mêmes colonnes.
3. Fusionner les fichiers mensuels en conservant l'en-tête une seule fois.
4. Convertir le résultat vers le format CSV attendu par l'asset seed : les fichiers source utilisent des points-virgules, tandis que le fichier de seed doit être lisible par son chargeur avec le dialecte attendu. La conversion doit préserver les accents et l'échappement des guillemets. Conserver les sources mensuelles et le fichier fusionné comme données locales.
5. Vérifier que le fichier final existe sous le nom configuré dans [`NTOT_2025_lookup.asset.yml`](./bruin/cnam-pipeline/pipeline/assets/ingestion/NTOT_2025_lookup.asset.yml) : `NTOT2025_janvier_avril_seed.csv`.
6. Contrôler le fichier converti en entier et comparer son nombre de lignes avec les fichiers mensuels avant d'exécuter l'asset.

> **Cohérence des noms :** le périmètre actuel couvre janvier à avril. La fusion produit `NTOT2025_janvier_avril.CSV`, la conversion produit `NTOT2025_janvier_avril_seed.csv` et l'asset seed attend ce dernier nom. Conserver cette cohérence si le périmètre ou les noms de fichiers changent.

## Étapes du projet

### 1. Préparer l'environnement local

- Installer [Bruin CLI](https://getbruin.com/docs/bruin) avec [Git Bash](https://git-scm.com/download/win) sous Windows, en exécutant le script officiel :

  ```bash
  curl -LsSf https://getbruin.com/install/cli | sh
  ```

  Ouvrir un nouveau terminal et vérifier l'installation avec `bruin version`. Consulter la [documentation Bruin](https://getbruin.com/docs/bruin) pour les autres environnements.
- Installer [Terraform](https://developer.hashicorp.com/terraform/install). Sous Windows avec WinGet, exécuter `winget install Hashicorp.Terraform`, puis vérifier l'installation dans un nouveau terminal avec `terraform version`.
- Installer [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) et initialiser l'authentification locale (voir l'étape 2).
- Disposer de Python 3.11 pour les assets Python.
- Depuis le dossier `bruin/cnam-pipeline`, utiliser la configuration du pipeline et les dépendances Python déclarées dans le dossier d'ingestion.
- Les fichiers locaux de configuration et les journaux d'exécution ne doivent pas contenir ni exposer de secrets.

### 2. Configurer Google Cloud et BigQuery

Le projet GCP est `cnam-pipeline`. Le dataset BigQuery est `cnam`, avec une localisation `EU`.

La configuration Terraform du dossier [`terraform/`](./terraform/) déclare le dataset BigQuery. Depuis ce dossier, initialiser Terraform avec `terraform init`, puis examiner les changements avec `terraform plan` avant toute application. L'authentification locale repose sur les Application Default Credentials du Google Cloud SDK : exécuter `gcloud auth application-default login` et configurer le projet avec `gcloud config set project cnam-pipeline` avant l'exécution.

Le compte de service utilisé pour le pipeline doit avoir :

- le rôle **BigQuery Job User** (`roles/bigquery.jobUser`) au niveau du projet ;
- les droits de lecture et d'écriture sur le dataset `cnam`, notamment **BigQuery Data Editor** (`roles/bigquery.dataEditor`).

La configuration IAM décrite ici est actuellement faite manuellement dans la console GCP ; elle n'est pas créée par les fichiers Terraform présents dans le projet.

### 3. Préparer et vérifier les données

- Télécharger et préparer localement les CSV de dépenses, sans les commiter.
- Vérifier l'accès réseau aux API Data ameli des deux assets Python.
- Vérifier dans chaque asset la cohérence entre colonnes, types attendus et schéma de destination.

### 4. Valider et exécuter le pipeline

- Lancer la validation Bruin depuis le dossier du pipeline. La validation vérifie la configuration, mais ne garantit pas que le CSV complet peut être lu ni que les API répondent correctement.
- Exécuter d'abord un asset isolément pour diagnostiquer sa source et sa destination, puis lancer les assets nécessaires du pipeline.
- Consulter le journal Bruin et le résumé JSON de chaque exécution ; conserver les erreurs et résultats utiles dans [`learning.md`](../../learning.md).

Le seed de dépenses utilise une stratégie de remplacement de table. Vérifier l'asset ciblé et l'environnement avant de lancer une exécution qui écrit dans BigQuery.

### 5. Contrôler les résultats BigQuery

Après une exécution réussie, vérifier dans le dataset `cnam` la présence et le volume des tables :

| Asset Bruin | Table cible |
|---|---|
| `cnam.depenses_2025` | `cnam.depenses_2025` |
| `cnam.comorbidites` | `cnam.comorbidites` |
| `cnam.professionelle` | `cnam.professionelle` |

Comparer les nombres de lignes et les colonnes obtenus aux sources et aux schémas déclarés dans les assets.

## Organisation du dépôt

- [`bruin/cnam-pipeline/pipeline/pipeline.yml`](./bruin/cnam-pipeline/pipeline/pipeline.yml) : identité du pipeline et connexion GCP par défaut.
- [`bruin/cnam-pipeline/pipeline/assets/ingestion/`](./bruin/cnam-pipeline/pipeline/assets/ingestion/) : définitions d'assets, scripts d'ingestion et dépendances.
- [`terraform/`](./terraform/) : configuration du dataset BigQuery.
- [`logs/`](./logs/) : journaux et résumés des exécutions locales ; ces fichiers sont exclus du suivi Git.
- [`../../learning.md`](../../learning.md) : journal des incidents, diagnostics et solutions envisagées ou appliquées.

## Points de vigilance

- Ne pas ajouter les grands CSV de dépenses ni les exports générés au dépôt Git. Les récupérer depuis la source officielle et les garder localement.
- `.gitignore` ne désindexe pas les fichiers déjà suivis. Retirer des données déjà commitées ou suivies par Git LFS nécessite une opération Git distincte et une vérification de l'historique.
- Une erreur HTTP, une modification de schéma de l'API ou un changement du séparateur peut faire échouer les assets Python ; consulter le journal du run pour le message détaillé.
- Les fichiers mensuels peuvent être volumineux : prévoir suffisamment d'espace disque et vérifier les téléchargements avant fusion.
- Les pages et données sources officielles peuvent changer ; confirmer le millésime et les définitions de données au moment du téléchargement.

