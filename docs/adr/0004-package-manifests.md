---
status: accepted
date: 2026-12-12
---

# Décrire la distribution dans `package.toml`

## Problème

L’auteur d’un paquet doit pouvoir choisir les fichiers, la version, les outils et la commande sans modifier le script central. Pour Node, le point d’entrée doit rester le même pendant le développement et après l’installation.

## Options envisagées

- Décrire chaque paquet dans `package.toml` et générer son lanceur.
- Ajouter les paramètres LeoHub et la commande mise à `package.json`.
- Maintenir les listes de fichiers dans le script central et demander un lanceur Windows à chaque auteur.

## Décision

`package.toml` décrit la distribution. Pour Node, `package.json` conserve les dépendances et `scripts.start` ; le manifeste indique `run = "npm start"`. Une modification du point d’entrée JavaScript ne nécessite donc pas de modifier le lanceur Windows.

Pour un paquet avec `run`, le script de publication place le lanceur `.cmd` sous `bin/` et les fichiers de l’application sous `app/`. Ce lanceur sélectionne l’environnement, transmet les arguments et le code de sortie. L’application peut retrouver le dossier d’appel pour résoudre un chemin relatif. Les [commandes Python autonomes](../reference/packages.md#paquets-distribués-en-archive) peuvent utiliser un lanceur natif sans script batch.

## Conséquences

La machine de construction peut lancer `npm ci` à partir d’un fichier de verrouillage et inclure les dépendances dans le ZIP. Les postes Windows n’ont alors pas besoin d’accéder au registre npm pour exécuter le paquet. L’auteur doit inclure tous les fichiers nécessaires et changer le numéro de version quand le contenu publié change.
