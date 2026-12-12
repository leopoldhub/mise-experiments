# Construire, vérifier et publier un paquet

Depuis une copie de travail du dépôt avec mise installé et un accès aux dépendances de construction, lancez à la racine :

```sh
mise trust
mise install
mise run build
```

Vous trouverez le catalogue local, les ZIP et `leohub-static.tar.gz` dans `dist/`. La construction n’inscrit pas la machine. Pour reconstruire un seul paquet pendant vos modifications, lancez par exemple `mise run build packages/leohub-kill-port`.

## Publier une modification

1. Modifiez le manifeste `packages/leohub-<nom>/package.toml` et les sources du paquet. Pour créer un paquet, ajoutez un répertoire en suivant la [référence des manifestes](../reference/packages.md). Si une version existe déjà, choisissez un **nouveau numéro de recette**. Pour WinGet, indiquez la version du logiciel tiers dans `winget_version`. Si vous changez des dépendances Node, incluez `package-lock.json` dans le commit.
2. Construisez le paquet localement. Pour une archive, inspectez le ZIP dans `dist/releases/` et essayez sa commande sous Windows. Pour une recette WinGet, vérifiez dans `dist/catalog.json` l’identifiant exact, la source, la portée et la version demandée au fournisseur.
3. Publiez le paquet que vous venez de vérifier. Par exemple :

   ```sh
   mise exec -- python scripts/build-release.py packages/leohub-kill-port
   ```

4. Vérifiez les différences et incluez les sources, `artifacts/catalog.json` et le ZIP éventuel dans le même commit. Conservez les versions déjà publiées pour les projets qui les ont fixées. La réinitialisation à `1.0.0` était exceptionnelle ; le script refuse de remplacer une archive par un contenu différent sous le même numéro.
5. Poussez le commit. Les utilisateurs peuvent synchroniser leur poste et retrouver le paquet avec `mise search antenia:`. Pour en faire un outil par défaut, modifiez aussi le profil voulu ; une publication seule laisse le paquet facultatif.

## Préparer une archive pour un hébergement statique

Après la publication, lancez `mise run build` puis inspectez `tar -tzf dist/leohub-static.tar.gz`. Extrayez l’archive à la racine du site pour préserver les chemins. Elle contient le catalogue publié, les ZIP correspondants et les versions locales encore inédites. Reconstruire localement une version existante ne remplace pas son ZIP publié dans cette archive. Consultez la [liste des fichiers produits](../reference/packages.md#fichiers-produits). Mettre ces fichiers sur un serveur HTTP ne modifie pas les commandes d’inscription et de mise à jour, qui utilisent toujours Git.
