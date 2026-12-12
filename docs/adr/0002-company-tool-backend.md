---
status: accepted
date: 2026-12-12
---

# Exposer les paquets internes via `antenia:`

## Problème

Un outil hors profil doit rester accessible par son nom, y compris dans le `mise.toml` d’un projet. Les commandes internes peuvent utiliser différents langages et avoir besoin de SDK que mise gère déjà.

## Options envisagées

- Écrire un module de distribution pour mise.
- Déclarer les URL `http:` dans chaque environnement et ajouter des tâches pour les outils facultatifs.
- Distribuer commandes et dépendances via un dépôt Scoop privé.

## Décision

L’inscription enregistre le module Lua `antenia:`, même en l’absence de profil. Ses [points d’entrée](../../hooks/) listent les paquets et leurs versions, installent une version et ajoutent son dossier d’exécutables au `PATH`. Ainsi, `mise search`, `mise use` et la table `[tools]` utilisent le même identifiant. Avec `http:`, chaque poste aurait déjà besoin de la configuration de téléchargement. Scoop introduirait un second gestionnaire pour l’installation et la sélection des versions.

Les SDK restent des outils mise. `depends` ordonne les installations ; il ne sélectionne pas une dépendance absente. Un profil doit donc déclarer les dépendances dont il a besoin dès l’inscription. Un paquet facultatif doit aussi pouvoir trouver son environnement d’exécution lorsqu’on le lance seul.

## Conséquences

Publier un outil le rend disponible sans l’ajouter à un profil. Quand l’installation automatique de `mise exec` est activée, un environnement manquant peut être installé au premier lancement ; sinon, l’utilisateur doit l’installer au préalable. Le projet maintient la recherche dans le catalogue et la [vérification des archives](0003-git-release-catalog.md).
