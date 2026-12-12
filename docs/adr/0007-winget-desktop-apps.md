---
status: accepted
date: 2026-12-12
---

# Gérer les applications WinGet sans rétrogradation ni désinstallation automatique

## Problème

Une application Windows peut déjà être installée avant l’inscription ou recevoir une mise à jour indépendante. Mise peut conserver plusieurs versions d’une recette ; Windows utilise en général une seule installation de l’application dans une portée donnée.

## Options envisagées

- Publier une recette `antenia:` qui délègue à WinGet les installations et mises à niveau.
- Déclarer l’application dans `bootstrap.packages`, sans outil de catalogue utilisable hors profil.
- Mémoriser qui a installé l’application et la supprimer avec la recette. Une réinstallation indépendante de la même version rendrait cette attribution incertaine.

## Décision

Chaque recette associe un nom stable du catalogue à un identifiant WinGet exact, sans ZIP. Mise indique la version de recette ; WinGet indique la version installée. Une sélection autorise la gestion d’une installation existante dans la portée déclarée, quelle que soit son origine. Changer de projet ne fait pas basculer Windows entre plusieurs versions de l’application.

Dans mise, `latest` demande la dernière recette. Dans la recette, `winget_version` détermine la version du logiciel :

| Valeur de `winget_version` | Application absente | Application présente |
| --- | --- | --- |
| Numéro, ou champ absent (version de la recette) | Installer avec `--version` et le numéro voulu. | Mettre à niveau une copie plus ancienne. Conserver une copie égale ou plus récente. Si la comparaison échoue, signaler le problème sans modifier l’installation. |
| `latest` | Laisser WinGet choisir le dernier installateur compatible avec la portée. | Demander une mise à niveau sans numéro imposé. Si la version est déjà à jour, la synchronisation réussit. |

Les arguments `install` et `upgrade` doivent figurer dans le [schéma autorisé](../../scripts/winget-options.json). Le [script WinGet](../../scripts/winget-app.ps1) garde la maîtrise de l’identifiant, de la source, de la portée, de la version et des options non interactives. La comparaison est numérique : `1.10` est postérieur à `1.9` et `1.2.3.0` équivaut à `1.2.3`.

## Conséquences

La portée par défaut est `user`. `machine` peut demander des droits administrateur. Avec `auto`, la recette recherche d’abord l’installation utilisateur, puis celle de la machine ; pour une nouvelle installation, elle demande la portée utilisateur, vérifie le résultat et conserve la portée détectée lors des mises à niveau.

La suppression d’une sélection ou d’une installation dans mise ne désinstalle pas l’application Windows. Pour la retirer du poste, il faut supprimer sa déclaration active puis la désinstaller séparément. Les [tests du script WinGet](../../tests/winget-app.ps1) simulent installations, mises à niveau et erreurs sans lancer d’installateur tiers.
