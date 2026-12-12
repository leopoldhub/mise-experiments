# Manifestes et fichiers de distribution

Le [script de publication](../../scripts/build-release.py) lit `packages/leohub-<nom>/package.toml`. L’identifiant dans le catalogue est `antenia:<nom>`. Le numéro de version LeoHub est indépendant des métadonnées Node, des versions des SDK et des versions des installateurs WinGet.

| Champ commun | Signification |
| --- | --- |
| `name` | Lettres minuscules et chiffres ; un tiret peut séparer deux composants. |
| `version` | Trois composants numériques pour une archive ; deux à quatre pour une recette WinGet. |
| `description` | Texte affiché par `mise search`. |

## Paquets distribués en archive

| Champ | Signification |
| --- | --- |
| `tools` | Outils et versions que `mise exec` utilise pour exécuter le paquet et sa commande de construction. |
| `run` | Commande de l’application, par exemple `python apply.py` ou `npm start`. Le script de publication génère `bin/leohub-<nom>.cmd`. |
| `short_launcher` | La valeur `true` ajoute `bin/<nom>.cmd` pour la même commande `run`. |
| `python_console` | Alternative à `run` : un seul fichier `.py` et une version de Python dans `tools`. Produit `bin/<nom>.exe` avec un lanceur distlib et un point d’entrée Python intégré. Incompatible avec `apply`. |
| `build` | Commande facultative exécutée dans une copie temporaire avant la collecte des fichiers. |
| `files` | Fichiers ou dossiers à inclure sous `app/`. La liste peut être vide pour une commande Python autonome. |
| `apply` | Champ absent : exécution manuelle. `install` : exécuter `apply` après installation ou réinstallation. `sync` : l’exécuter aussi après la mise à niveau des outils globaux pendant la synchronisation Windows. |

Le lanceur `.cmd` travaille depuis le `app/` installé, transmet les arguments et renvoie le code de sortie. `LEOHUB_CALLER_CWD` conserve le répertoire d’appel. Pour Node, `scripts.start` se déclare dans `package.json` ; le lanceur utilise `npm start --` sans la bannière npm. Le [manifeste de kill-port](../../packages/leohub-kill-port/package.toml) utilise `npm ci` avec un fichier de verrouillage suivi dans Git et inclut les dépendances dans le ZIP. Les postes ont besoin de Node, mais n’ont pas à télécharger ces dépendances depuis npm.

Les commandes `apply` s’exécutent sous le compte inscrit. Une première installation pendant la synchronisation peut lancer `apply` deux fois : la commande doit supporter les répétitions et les reprises après une modification partielle. Un échec pendant l’installation fait échouer celle-ci ; un échec pendant la synchronisation l’interrompt. Désinstaller le paquet n’annule pas ses modifications externes.

## Recettes WinGet

| Champ | Signification |
| --- | --- |
| `winget` | Identifiant WinGet exact ou identifiant produit du Microsoft Store. Un nom du catalogue correspond à un seul identifiant fournisseur et réciproquement. Aucun ZIP ni lanceur. |
| `winget_source` | `winget` (par défaut) ou `msstore`. |
| `winget_scope` | `user` (par défaut), `machine` ou `auto`. Une portée explicite s’applique aussi à la détection et aux mises à niveau. |
| `winget_version` | Champ absent : version de la recette. Valeur numérique : installer cette version, mettre à niveau une copie plus ancienne et conserver une copie égale ou plus récente. `latest` : laisser WinGet choisir lors de l’installation ou de la synchronisation globale. |
| `winget_options.install`, `winget_options.upgrade` | Listes d’arguments individuels autorisés par le [schéma des options](../../scripts/winget-options.json). Ces options ne peuvent remplacer l’identifiant, la source ou la portée. |

Mise indique la version de la recette ; `winget list --id <identifiant> --exact` indique celle de l’application. Si la comparaison avec une version imposée est impossible, LeoHub signale l’erreur et conserve l’installation.

## Fichiers produits

| Chemin | Contenu |
| --- | --- |
| `artifacts/catalog.json` | Descriptions et versions publiées. Pour une archive : `sha256` et éventuellement `apply`. Pour WinGet : paramètres d’installation du logiciel tiers. |
| `artifacts/releases/leohub-<nom>-<version>.zip` | Paquet Windows publié. Le module `antenia:` vérifie son empreinte avant extraction. |
| `dist/catalog.json`, `dist/releases/` | Résultat local de la construction à partir des manifestes de travail. Une construction complète liste tous les paquets actuels ; la construction d’un seul paquet actualise le catalogue local. |
| `dist/leohub-static.tar.gz` | Fichiers destinés aux postes : `mise.toml` d’inscription, modèle des réglages, configuration commune, profils, variables du compte, métadonnées et modules Lua, scripts Windows, options WinGet, `artifacts/catalog.json` et ZIP référencés. Les sources de construction, les tests et les métadonnées Git en sont exclus. |
