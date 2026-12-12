# Choisir un profil et des outils

Utilisez votre compte Windows inscrit. Les exemples passent par `mise exec --` pour fonctionner même si les commandes des paquets ne sont pas dans le `PATH` de PowerShell. Si mise est activé dans votre terminal, vous pouvez appeler `leohub` ou `kill-port` directement.

## Rejoindre ou quitter le profil de développement

Avant de rejoindre `dev`, consultez le [contenu du profil et les effets de la configuration HTTPS](../reference/catalog.md). **Lors de sa première exécution, la configuration HTTPS vide `C:\SSL` si `C:\SSL\.generated` est absent.** Déplacez d’abord tout fichier que vous souhaitez conserver ailleurs. Certaines installations couvrent toute la machine et peuvent demander une autorisation administrateur.

```powershell
mise exec -- leohub list
mise exec -- leohub join dev
mise exec -- leohub list
```

La dernière commande doit afficher `Current profile: dev`. Si un nouveau profil manque à la liste, [synchronisez le poste](sync.md). Sur un poste neuf, ajoutez `-E dev` avant `bootstrap` dans la [commande d’inscription](../tutorials/first-workstation.md) pour rejoindre le profil dès l’installation.

Pour revenir aux outils communs, lancez `mise exec -- leohub leave`. Vos sélections personnelles et celles de vos projets restent actives. Quitter le profil ne désinstalle pas les applications et n’annule pas les modifications déjà apportées à Windows.

## Installer un outil facultatif pour son compte

Depuis votre dossier personnel, lancez `mise search antenia:`. Pour choisir ShareX :

```powershell
mise use -g antenia:sharex
mise tool antenia:sharex
winget list --id ShareX.ShareX --exact
```

La deuxième commande indique la sélection de mise ; la troisième indique la version de l’application installée. Pour Bruno, utilisez `antenia:bruno` et `Bruno.Bruno`. Pour remplacer un réglage du profil, écrivez votre choix dans `config.local.toml` du répertoire de configuration de mise. Ne modifiez pas le fragment généré. Pour arrêter la synchronisation d’une application facultative, retirez votre déclaration du fichier indiqué par `mise tool`. Pour désinstaller l’application, utilisez ensuite **Applications installées** dans Windows.

## Fixer une version pour un projet

Depuis le projet, sélectionnez la version voulue :

```powershell
mise use --pin antenia:kill-port@1.0.0
```

Ajoutez le `mise.toml` obtenu à votre commit, ainsi que le fichier de verrouillage si votre projet en suit un. Un collègue dont le poste est inscrit peut lancer `mise install` dans ce répertoire, puis `mise exec -- kill-port --version`, sans sélection globale ni profil `dev`.
