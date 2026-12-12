# Construire, vérifier et publier un paquet

Depuis la racine du dépôt, avec mise installé et un accès aux dépendances de construction :

```sh
mise trust
mise install
mise run build
```

Le catalogue local, les ZIP et `leohub-static.tar.gz` se trouvent dans `dist/`. La construction n’inscrit pas le poste. Pour un seul paquet : `mise run build packages/leohub-kill-port`.

## Publier une modification

1. Modifier les sources et le [manifeste](../reference/packages.md) dans `packages/leohub-<nom>/`. Attribuer une nouvelle version à toute recette modifiée. Pour WinGet, indiquer la version du logiciel tiers dans `winget_version`. Pour Node, mettre à jour `package-lock.json` si les dépendances changent.
2. Construire le paquet. Pour une archive, vérifier le ZIP de `dist/releases/` et tester la commande sous Windows. Pour WinGet, vérifier l’identifiant, la source, la portée et la version du logiciel dans `dist/catalog.json`.
3. Générer les fichiers de distribution. Exemple pour kill-port :

   ```sh
   mise exec -- python scripts/build-release.py packages/leohub-kill-port
   ```

4. Vérifier les différences. Inclure les sources, `artifacts/catalog.json` et le ZIP éventuel dans le même commit. Le script refuse de remplacer une archive par un contenu différent sous le même numéro.
5. Pousser le commit. Après synchronisation, `mise search antenia:` affiche le paquet. Pour le sélectionner par défaut, l’ajouter au profil concerné.

## Préparer une archive pour un hébergement statique

Lancer `mise run build`, puis vérifier le contenu avec `tar -tzf dist/leohub-static.tar.gz`. Extraire l’archive à la racine du site sans modifier les chemins. Elle contient les versions publiées et les versions locales inédites ; une reconstruction locale ne remplace pas un ZIP déjà publié. L’inscription et la mise à jour des postes utilisent toujours Git.

[Liste des fichiers produits](../reference/packages.md#fichiers-produits)
