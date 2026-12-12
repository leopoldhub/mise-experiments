---
status: accepted
date: 2026-12-12
---

# Charger les réglages du poste avant la configuration personnelle

## Problème

L’entreprise définit des outils communs et des profils. Chaque utilisateur doit pouvoir ajouter un outil ou remplacer une version sans modifier le dépôt partagé.

## Options envisagées

- Inclure les réglages communs dans la configuration globale existante.
- Remplacer la configuration globale par le dépôt de l’entreprise avec `--adopt`.
- Maintenir un dépôt ou une branche Git par profil.
- Limiter les sélections au répertoire du projet utilisé par `bootstrap --from`.

## Décision

`mise bootstrap --from` récupère le [projet d’inscription](../../mise.toml) dans sa propre copie de travail. À partir du [modèle](../../defaults.toml.tera), mise écrit `conf.d/00-leohub-defaults.toml`. Ce fragment inclut les réglages communs et le [profil](../../profiles/) choisi avec `-E`. Mise lit ensuite les fichiers personnels `config.toml` et `config.local.toml` : en cas de conflit, leurs déclarations l’emportent. `--adopt` remplacerait l’emplacement global au lieu d’y ajouter des réglages.

Le fragment mémorise le profil sans changer `miserc.local.toml`. Les nouvelles sélections globales vont par défaut dans `config.toml`. Un projet peut déclarer ses propres besoins dans `[tools]`.

## Conséquences

Un utilisateur peut choisir un paquet hors profil et retrouver son choix après une mise à jour. Son dépôt et ses fichiers de configuration restent à leur place. Retirer un outil du profil retire la sélection correspondante ; cela ne supprime pas les versions déjà installées.
