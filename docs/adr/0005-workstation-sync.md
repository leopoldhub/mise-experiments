---
status: accepted
date: 2026-12-12
---

# Planifier les mises à jour sous le compte inscrit

## Problème

Un commit dans le dépôt central ne met pas à jour un portable inactif. Même après récupération du catalogue, un outil peut conserver sa version installée si elle satisfait encore la demande. La façon de mettre à jour mise dépend en outre de son installation.

## Options envisagées

- Exécuter une tâche planifiée dans la session Windows de l’utilisateur.
- S’en tenir à l’inscription initiale ou demander à chacun de lancer les mises à niveau.
- Utiliser le mode `bootstrap pull` de mise, qui ne fournit pas de service Windows natif.

## Décision

Le Planificateur de tâches lance la [synchronisation](../../scripts/sync-workstation.ps1) à l’ouverture de session du compte inscrit. Le [script](../../scripts/sync-workstation.ps1) retrouve le répertoire de configuration, met à jour l’exécutable mise actif, puis lance `mise bootstrap --update --yes` dans un nouveau processus. Le fragment global indique le dépôt dans `[bootstrap.repos]`. Le script utilise WinGet pour une installation WinGet standard et `mise self-update --yes --no-plugins --minimum-release-age 0s` pour une installation autonome. Il ne force pas l’opération si le distributeur l’a désactivée.

Après la récupération du dépôt, mise régénère le fragment pour le profil enregistré et installe les outils manquants. Le [traitement après installation](../../defaults.toml.tera) lance `mise upgrade --global --yes`, puis applique les recettes Windows sélectionnées. L’absence de `--bump` préserve les versions exactes et les contraintes de version majeure.

## Conséquences

L’inscription enregistre la tâche si elle est absente. La commande `leohub update` utilise le même script. Un poste hors ligne reçoit les changements à sa prochaine synchronisation réussie. La tâche a besoin du `PATH` de l’utilisateur et d’un accès Git sans invite. Une erreur de mise à jour arrête la tâche ; elle peut réessayer ensuite. Les installations WinGet suivent le calendrier de publication de WinGet. La synchronisation globale ne réécrit pas les versions fixées dans les projets ; `mise ls --current` distingue la sélection active des anciennes copies locales.
