---
status: accepted
date: 2026-12-12
---

# Distribuer les versions dans le dépôt Git

## Problème

Un projet qui fixe une version doit pouvoir l’installer après la parution de la suivante. L’entreprise dispose de Git et peut héberger des fichiers par HTTPS ; la distribution ne doit dépendre ni d’un registre public ni d’un service de paquets interne.

## Options envisagées

- Conserver les sources, le catalogue et les archives dans des répertoires distincts du dépôt.
- Versionner les déclarations dans Git et imposer un hébergement HTTPS séparé pour les archives.
- Distribuer uniquement la dernière archive ou installer depuis les dernières sources.

## Décision

Les [sources](../../packages/) servent à construire les paquets. Le [script de publication](../../scripts/build-release.py) écrit les [ZIP](../../artifacts/releases/) et enregistre leur empreinte SHA-256 dans le [catalogue](../../artifacts/catalog.json). Le module mise vérifie l’empreinte avant extraction. Pour publier une modification, l’auteur donne un nouveau numéro à la version et inclut sources, archive et catalogue dans le même commit.

Le dépôt suffit à distribuer les paquets internes. Les SDK et les [applications WinGet](0007-winget-desktop-apps.md) conservent leurs sources d’installation. La [réinitialisation à 1.0.0](../how-to/catalog-reset.md) constitue une exception à la conservation des versions précédentes ; elle ne change pas la règle de publication.

## Conséquences

On peut publier un paquet sans le déployer dans un profil. Conserver les ZIP augmente la taille du dépôt mais maintient les versions utilisées par les projets. Une empreinte détecte un écart entre un fichier et le catalogue de la copie Git de confiance ; elle ne constitue pas une signature indépendante de l’éditeur.
