# Choisir un profil et des outils

**Prérequis :** poste Windows inscrit.

## Rejoindre ou quitter le profil de développement

**La configuration HTTPS du profil `dev` vide `C:\SSL` si `C:\SSL\.generated` est absent.** Déplacer au préalable les fichiers à conserver. Certaines installations du [profil](../reference/catalog.md) demandent des droits administrateur.

```powershell
mise exec -- leohub list
mise exec -- leohub join dev
mise exec -- leohub list
```

Résultat attendu : `Current profile: dev`. Si un profil manque, [synchroniser le poste](sync.md). Pour rejoindre `dev` dès l’inscription, ajouter `-E dev` avant `bootstrap` dans la [commande d’inscription](../tutorials/first-workstation.md).

Pour revenir aux outils communs : `mise exec -- leohub leave`. Les sélections personnelles et celles des projets restent actives. Les applications installées et les réglages Windows restent en place.

## Installer un outil facultatif

Exemple pour ShareX, depuis le dossier personnel :

```powershell
mise search antenia:
mise use -g antenia:sharex
mise tool antenia:sharex
winget list --id ShareX.ShareX --exact
```

`mise tool` indique la sélection ; `winget list` indique la version installée. Pour Bruno, les identifiants sont `antenia:bruno` et `Bruno.Bruno`.

Pour remplacer un réglage du profil, utiliser `config.local.toml` dans le répertoire de configuration de mise. Pour arrêter la synchronisation d’un outil facultatif, retirer sa déclaration du fichier indiqué par `mise tool`. Pour désinstaller l’application, utiliser ensuite **Applications installées** dans Windows.

## Fixer une version pour un projet

Depuis le répertoire du projet :

```powershell
mise use --pin antenia:kill-port@1.0.0
```

Inclure `mise.toml` dans le commit, ainsi que le fichier de verrouillage si le projet en suit un. Sur un autre poste inscrit, lancer `mise install` dans ce projet, puis `mise exec -- kill-port --version`. Le profil `dev` n’est pas requis.

## Vérifier les shims si `leohub` est introuvable

Dans un nouveau terminal ouvert depuis le menu Démarrer :

```bat
where.exe leohub
mise doctor --json
```

Le premier résultat de `where.exe` doit se trouver dans le répertoire `dirs.shims`. Si `leohub.exe` manque dans ce répertoire, lancer `mise reshim`. Si le répertoire manque dans le `Path` utilisateur, [synchroniser le poste](sync.md), puis rouvrir le terminal.
