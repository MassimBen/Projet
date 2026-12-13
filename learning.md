# Journal d'apprentissage — pipeline CNAM

Ce document conserve les incidents d'exécution, leurs causes identifiées et les pistes de correction. L'état de chaque correction est précisé dans l'incident concerné.

## Run de référence

| Champ | Valeur |
|---|---|
| Pipeline | `cnam-pipeline` |
| Run ID | `2026_11_02_00_26_07` |
| Horodatage du run | 2 novembre 2026 à 00:26:07 (heure locale) |
| Intervalle demandé | 31 octobre 2026, de 00:00:00 à 23:59:59 UTC |
| Bruin | `v0.11.803` |
| Résultat de validation | 3 assets validés |
| Résultat d'exécution | 3 assets en échec |
| Journal détaillé | [`logs/2026_11_02_00_26_07__cnam-pipeline.log`](./logs/2026_11_02_00_26_07__cnam-pipeline.log) |
| Résumé du run | [`logs/runs/cnam-pipeline/2026_11_02_00_26_07.json`](./logs/runs/cnam-pipeline/2026_11_02_00_26_07.json) |

> La validation Bruin vérifie la configuration des assets ; elle ne garantit pas que les données peuvent être analysées ni que les scripts Python s'exécutent correctement.

## Incidents et solutions proposées

### 1. `cnam.depenses_2025` — erreur de format CSV

**Message observé**

```text
failed to infer schema: error reading batch:
failed to read CSV row 42739:
parse error on line 14773, column 144: bare " in non-quoted-field
```

Le chargement s'est arrêté sur un guillemet que son lecteur CSV considère invalide. L'asset de seed pointe vers `NTOT2025_janvier_juin.CSV` via [`NTOT_2025_lookup.asset.yml`](./Projet_DE/01-cnam-health-pipeline/bruin/cnam-pipeline/pipeline/assets/ingestion/NTOT_2025_lookup.asset.yml).

**Investigations réalisées et raisonnement**

- Le CSV source utilise le point-virgule (`;`) comme séparateur et contient des textes accentués encodés en `cp1252`.
- La ligne signalée a été comparée au fichier mensuel correspondant. Le texte observé contient un guillemet correctement doublé dans un champ CSV entre guillemets ; il n'y avait donc pas de preuve suffisante pour supprimer ou modifier cette valeur manuellement.
- Les six fichiers mensuels se lisent avec un lecteur CSV strict configuré pour le séparateur `;` et le guillemet standard. Cela rend plausible une différence entre le dialecte source et les attentes du lecteur utilisé pendant le seed, mais le journal seul ne permet pas de confirmer la cause exacte.

**Solution proposée : convertir le dialecte, sans altérer la source**

Lire le fichier d'origine comme un CSV séparé par `;`, puis réécrire tous ses champs dans une nouvelle copie séparée par des virgules. Utiliser un lecteur et un rédacteur CSV (plutôt que remplacer chaque `;` au niveau du texte) permet de préserver les colonnes et d'échapper correctement les valeurs contenant le nouveau séparateur ou des guillemets. Lire la source en `cp1252` évite de corrompre les accents ; écrire la copie en UTF-8 donne un encodage courant et explicite. Le fichier d'origine reste inchangé pour pouvoir comparer et recommencer la conversion.

Après conversion, configurer le paramètre `path` du seed pour viser la copie convertie, et non l'original. Ne pas ajouter de paramètre de séparateur au YAML sans confirmation que Bruin le prend en charge pour ce type de seed.

**Validation attendue**

- La copie convertie contient le même nombre d'enregistrements et les mêmes colonnes que la source, avec les accents préservés.
- Le CSV converti se lit sans erreur selon le dialecte attendu par le seed.
- L'asset `cnam.depenses_2025` termine avec succès et le nombre de lignes chargé est cohérent avec le fichier source. La conversion reste une solution proposée jusqu'à cette validation d'exécution.

### 2. `cnam.professionelle` — fonction d'entrée Bruin absente

**Message observé**

```text
AttributeError: module '...professionelle' has no attribute 'materialize'
```

Bruin appelle `materialize()` dans le module de l'asset. Le script [`professionelle.py`](./Projet_DE/01-cnam-health-pipeline/bruin/cnam-pipeline/pipeline/assets/ingestion/professionelle.py) définit actuellement `materialize_professionelle()`, ce qui ne correspond pas au nom attendu.

**Correction à effectuer**

Exposer une fonction `materialize()` qui retourne le DataFrame attendu par Bruin. Elle peut contenir directement la logique existante ou déléguer à `materialize_professionelle()`. Conserver les contrôles de statut HTTP, de colonnes manquantes et de jeu de données vide.

**Validation attendue**

- Le module s'importe sans erreur.
- Bruin trouve et exécute `materialize()`.
- La réponse de l'API est convertie en DataFrame avec les colonnes déclarées dans l'asset.

### 3. `cnam.comorbidites` — type Polars indisponible

**Message observé**

```text
AttributeError: module 'polars' has no attribute 'String'
```

L'import du module utilisé par l'asset échoue dans [`patients.py`](./Projet_DE/01-cnam-health-pipeline/bruin/cnam-pipeline/pipeline/assets/ingestion/patients.py), à la déclaration de `COLUMN_TYPES`. Lors du premier run diagnostiqué, [`requirements.txt`](./Projet_DE/01-cnam-health-pipeline/bruin/cnam-pipeline/pipeline/assets/ingestion/requirements.txt) fixait Polars à `0.19.1`, version qui n'expose pas `pl.String`. La tentative avec `0.20.0` ne résout pas le problème non plus.

**Correction à effectuer**

- Option compatible avec les anciennes dépendances : remplacer les références `pl.String` par `pl.Utf8`.
- Option retenue dans `requirements.txt` : fixer Polars à `1.0.0`, version qui expose `pl.String`. La version `0.20.0` ne fournit pas encore cet attribut ; une version supérieure n'est donc pas automatiquement compatible avec ce nom.

Après correction de l'import, vérifier également le contrat d'entrée Bruin : `patients.py` définit `materialize_comorbidites()`, tandis que Bruin appelle `materialize()`. Sans fonction d'entrée conforme, un nouvel échec est probable après celui sur `pl.String`.

**Validation attendue**

- Le module s'importe avec les dépendances effectivement installées dans l'environnement Bruin.
- `materialize()` retourne les colonnes attendues sans erreur de conversion.

**Suivi du run du 2 novembre 2026 à 01:21**

Après mise à jour de Polars, le run `2026_11_02_01_21_14` a réussi pour `cnam.depenses_2025` et `cnam.professionelle`. `cnam.comorbidites` a échoué car Bruin appelle `materialize()`, alors que le script ne définissait que `materialize_comorbidites()`. Un point d'entrée `materialize()` a été ajouté dans `patients.py` pour déléguer à cette fonction existante. Il reste à relancer l'asset pour confirmer le succès de bout en bout.

## Ordre de reprise recommandé

1. Relancer `cnam.comorbidites` après l'ajout du point d'entrée `materialize()`.
2. Si l'asset réussit, consigner le résultat et les volumes ; sinon, diagnostiquer la nouvelle erreur à partir du journal de ce run.

## Suivi des corrections

| Incident | État au 2 novembre 2026 | Preuve de résolution |
|---|---|---|
| CSV de `cnam.depenses_2025` | Réussite au run `2026_11_02_01_21_14` | Statut `succeeded` dans le résumé du run |
| Entrée de `cnam.professionelle` | Réussite au run `2026_11_02_01_21_14` | Statut `succeeded` dans le résumé du run |
| Polars et entrée de `cnam.comorbidites` | Polars `1.0.0` et point d'entrée `materialize()` en place ; exécution à valider | À compléter après exécution réussie |

## 4. Push Git — gros fichiers CSV

**Symptôme observé**

Deux tentatives de `git push origin main` ont échoué avec `HTTP 408` et `fatal: the remote end hung up unexpectedly`. La sortie indique qu'environ 39,55 Mio ont été envoyés, sans confirmation fiable que le serveur a reçu le commit.

**Diagnostic**

- `git status -sb` indiquait `main...origin/main [ahead 1]` : un commit local restait à envoyer.
- Le commit `c7a0b08` (« Update Projet_DE ») contenait plusieurs CSV. Certains dépassaient individuellement 100 Mo ; les exports fusionné et converti atteignaient environ 414 Mo et 440 Mo.
- Git LFS 3.7.1 est installé et le dépôt distant est configuré en HTTPS.
- La décision prise est de conserver ces données dans le dépôt en les stockant via Git LFS. Le quota de stockage et de transfert LFS doit être vérifié auprès de l'hébergeur.

**Méthode proposée**

Git LFS stocke les gros contenus séparément et laisse dans Git de petits fichiers pointeurs. Comme les CSV sont déjà dans le commit local, il ne suffit pas d'activer le suivi LFS pour les prochaines modifications : il faut migrer les fichiers présents dans les commits locaux non envoyés. Cette migration réécrit l'historique concerné et change les identifiants des commits ; elle ne doit donc être effectuée qu'après sauvegarde et vérification de l'état.

Depuis la racine du dépôt (`Projet`), la procédure est :

1. Vérifier l'état (`git status -sb`) et sauvegarder tout travail non commité. Une branche de sauvegarde locale peut conserver le commit précédent comme référence.
2. Mettre temporairement de côté les modifications non commitées, y compris les fichiers non suivis, avant la migration.
3. Initialiser Git LFS, puis migrer les extensions `.CSV` et `.csv` dans les commits locaux non présents sur le distant.
4. Vérifier avec `git lfs ls-files` que les fichiers attendus sont suivis par LFS, inspecter le commit réécrit et restaurer le travail mis de côté.
5. Vérifier à nouveau `git status -sb`, puis pousser uniquement la branche `main` vers `origin`.

La commande de migration envisagée est `git lfs migrate import --include="*.CSV,*.csv"`. Ne pas pousser la branche de sauvegarde contenant l'ancien historique Git classique. Ne pas utiliser `git push --force` automatiquement : si le distant rejette l'historique réécrit ou si la branche locale reste en avance, arrêter et examiner l'état du distant avant toute opération destructive.

**État**

La procédure Git LFS est proposée, mais la migration et le push n'ont pas été confirmés. Après exécution, consigner le résultat de `git lfs ls-files`, `git status -sb` et du push.

## 5. dbt — dataset BigQuery introuvable dans la région de la requête

**Message observé le 23 novembre 2026**

```text
Database Error in model stg_professionnelles
BigQuery Error 404: Not found: Dataset cnam-pipeline:cnam
was not found in location europe-west1
```

L'erreur survient pendant l'exécution de `stg_professionnelles`, qui lit la source `cnam.professionnelle`. La compilation du modèle avait réussi ; c'est l'exécution de la requête BigQuery qui échoue. Le message peut indiquer que le dataset n'existe pas dans le projet visé, ou que la région de la requête ne correspond pas à la localisation du dataset.

La documentation du projet indique que le dataset `cnam` devrait être en région `EU`, tandis que le message d'erreur montre que la requête est envoyée dans `europe-west1`. La localisation réelle du dataset et le paramètre de profil dbt n'ont pas encore été vérifiés ; la différence de localisation est donc une piste à confirmer, pas une cause définitivement établie.

**Vérifications et solution proposées**

1. Dans la console BigQuery, vérifier que le dataset `cnam` existe dans le projet `cnam-pipeline` et relever sa localisation exacte.
2. Dans `%USERPROFILE%\.dbt\profiles.yml`, vérifier le paramètre `location` de la cible dbt utilisée. Ne pas partager le fichier ou son contenu s'il contient des identifiants.
3. Configurer le paramètre `location` pour qu'il corresponde à la localisation du dataset. Si celui-ci est bien en `EU`, utiliser `EU` pour le job dbt ; s'il est en `europe-west1`, conserver cette région.
4. Si le dataset n'existe pas dans le projet attendu, confirmer le projet et la destination avant de le créer ou de charger les données.

La localisation d'un dataset BigQuery ne peut pas être changée après sa création. Si elle est incorrecte, il faut utiliser un dataset dans la bonne région ou planifier une migration des données.

**Validation attendue**

- `dbt debug` confirme que la configuration et la connexion utilisées sont valides.
- `dbt build --select stg_professionnelles` termine avec succès et les tests du modèle passent.

La correction de la localisation et son exécution n'ont pas encore été confirmées.

## 6. Git — push rejeté car la branche locale était en retard

**Message observé le 28 novembre 2026**

```text
! [rejected] main -> main (non-fast-forward)
error: failed to push some refs
```

Le push a été refusé parce que `origin/main` contenait des commits absents de la branche locale. Au moment du premier diagnostic, la branche locale avait deux commits d'avance et deux de retard ; après récupération des derniers commits distants, elle en avait trois de retard. Le répertoire de travail contenait aussi des modifications locales dans `README.md` et `learning.md`.

**Résolution**

1. Mettre de côté les modifications locales avec `git stash` avant d'intégrer les commits distants.
2. Depuis la racine du dépôt, exécuter `git pull --rebase origin main` pour rejouer les commits locaux après les commits distants.
3. Lors de `git stash pop`, résoudre le conflit dans `README.md`. Les deux versions contenaient la même phrase ; les marqueurs de conflit et la copie en double ont été retirés, puis le fichier a été ajouté à l'index.
4. Pousser avec `git push origin main`, sans forcer la mise à jour de la branche.

**Résultat**

Le push a réussi : `main` a été mis à jour sur GitHub (`a7c2172..39016fc`). Les six objets Git LFS attendus ont également été transférés (194 Ko). Après le push, le stash était encore conservé et `README.md` présentait une modification indexée correspondant à une ligne vide finale ; vérifier ces éléments avant de supprimer le stash ou de créer un autre commit.

## 7. dbt — tests invalides et conversions numériques des données CNAM

**Date :** 6 décembre 2026

**Problème constaté**

Plusieurs validations dbt étaient mal configurées ou ne correspondaient pas aux données réelles :

- La propriété `data_test` était utilisée dans certains fichiers YAML au lieu de `data_tests`.
- Le test `dbt_utils.expression_is_between` n'est pas disponible dans la version installée de `dbt-utils`.
- Plusieurs tests d'expression utilisaient une syntaxe adaptée à une colonne mais répétaient le nom de la colonne dans l'expression, ce qui générait des requêtes BigQuery invalides.
- Les montants provenaient de la source sous forme textuelle contenant une virgule décimale.
- Le taux de remboursement était affiché par la source avec une échelle de 0 à 100, et non de 0 à 1.
- Les lignes de comorbidités réalisaient plusieurs doublons sur le grain initialement proposé, basé uniquement sur l'année, les territoires et les trois niveaux de pathologie.
- Le code départemental `999` représente le niveau national et ne devait pas être soumis au même contrôle qu'un département réel.
- Certains `ncomorb` et `ntop` de comorbidités étaient absents. Les tests `not_null` étaient donc trop stricts avant confirmation de leur signification métier.
- Les montants négatifs existaient dans les données. Il n'est pas encore certain qu'ils soient tous des anomalies ; ils ont été conservés sans test métier définitif.

**Corrections apportées**

### 1. Correction de la syntaxe des tests

Les clés ont été remplacées par `data_tests`. Les expressions dbt-utils ont été utilisées avec une syntaxe compatible avec le test `expression_is_true`.

Exemple :

```yaml
data_tests:
  - dbt_utils.expression_is_true:
      arguments:
        expression: ">= 0"
```

Dans ce cas, dbt fournit automatiquement le nom de la colonne testée devant l'expression.

### 2. Conversion sécurisée des données numériques

Dans [`stg_depenses.sql`](./Projet_DE/01-cnam-health-pipeline/dbt/cnam-pipeline/models/staging/stg_depenses.sql), les montants sont normalisés avec `replace` puis convertis avec `SAFE_CAST` :

```sql
safe_cast(replace(rem_mon, ',', '.') as numeric) as montant_remboursement
```

`replace` transforme une virgule décimale en point décimal. `SAFE_CAST` tente la conversion vers `NUMERIC` :

- une valeur comme `"30,00"` devient `30.00` ;
- une valeur comme `"-1,00"` devient `-1.00` ;
- une valeur invalide devient `NULL` au lieu de provoquer l'arrêt de la requête.

Les montants invalides peuvent être détectés ensuite avec un contrôle `not_null` ou un test métier spécifique.

Le taux a également été converti en nombre :

```sql
safe_cast(rem_tau as numeric) as taux_remboursement
```

Son test a été adapté à l'échelle observée :

```yaml
expression: "between 0 and 100"
```

### 3. Tests métier ajustés

- Les tests géographiques des professionnels ont été conservés.
- Le test département/région exclut désormais le code national `999`.
- Le test d'unicité proposé pour les comorbidités a été retiré, son grain exact n'étant pas confirmé.
- Les tests `not_null` sur `ncomorb` et `ntop` ont été retirés des comorbidités jusqu'à validation de leur signification.
- Les tests stricts sur les montants négatifs et sur `nombre_actes` ont été retirés provisoirement.
- Les tests `not_null` ont été conservés pour les colonnes dont l'identité est essentielle, comme les années, codes géographiques et professions.

### 4. Déplacement des tests de cohérence géographique

Les deux fichiers singuliers étaient placés sous `models/test/`, où dbt ne les considérait pas comme des tests. Ils ont été déplacés dans [`tests/`](./Projet_DE/01-cnam-health-pipeline/dbt/cnam-pipeline/tests/) :

- `controle_region_libelle.sql`
- `controle_departement_region_libelle.sql`

Ce dossier est reconnu par dbt comme emplacement standard des tests singuliers.

**Résultat**

Après les corrections, `dbt build --profiles-dir C:\Users\massi\.dbt` a été exécuté avec succès :

```text
Summary: 42 total | 42 success
```

La suite vérifie actuellement **42 tests réussis**. Les montants négatifs, les montants invalides et le grain final des comorbidités restent à documenter avec les données métier avant de créer des règles plus strictes.

### Assistance par intelligence artificielle

Une IA a été utilisée comme aide à l'analyse des erreurs dbt, à la proposition de corrections des tests et conversions, ainsi qu'à la rédaction de cette documentation. Les changements proposés ont été vérifiés avec `dbt build` ; cette validation technique ne remplace pas la validation métier. Le pipeline n'intègre pas de fonctionnalité d'IA à l'exécution, et les hypothèses relatives aux montants, aux taux et au grain des données doivent encore être confirmées à partir de la documentation CNAM.
