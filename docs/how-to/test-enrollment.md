# Tester une inscription séparée ou résoudre un conflit de dépôt

Pour isoler aussi les applications, les certificats et les paramètres Windows, utilisez un compte de test ou une machine virtuelle. Des répertoires mise séparés isolent le catalogue, les outils et leur configuration, mais les opérations portant sur le compte ou la machine restent effectives.

## Créer un deuxième environnement mise

Dans une nouvelle fenêtre PowerShell, redirigez les quatre répertoires vers un emplacement neuf avant d’exécuter mise :

```powershell
Set-Location $HOME
$env:MISE_CONFIG_DIR = Join-Path $env:LOCALAPPDATA 'LeoHub\mise-config-test'
$env:MISE_DATA_DIR   = Join-Path $env:MISE_CONFIG_DIR 'data'
$env:MISE_CACHE_DIR  = Join-Path $env:MISE_CONFIG_DIR 'cache'
$env:MISE_STATE_DIR  = Join-Path $env:MISE_CONFIG_DIR 'state'
mise bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path $env:MISE_CONFIG_DIR 'leohub') --update --yes
mise config ls
```

Redirigez aussi les éventuelles variables qui imposent un sous-répertoire, comme `MISE_PLUGINS_DIR`. Évitez `#` dans le chemin : mise l’interprète comme une référence Git dans l’adresse d’une extension. Vérifiez que `mise config ls` mentionne le fragment de test avant d’appliquer un profil. Réutilisez les mêmes variables pour rouvrir cet environnement. N’enregistrez pas de tâche planifiée pour cette copie du dépôt.

## Résoudre un conflit sur `config.toml`

Si `mise bootstrap --update` signale des modifications locales dans le `config.toml` à la racine, vérifiez si le répertoire de configuration globale est lui-même l’ancien dépôt de l’entreprise. Dans l’organisation actuelle, le dépôt se trouve dans son sous-répertoire `leohub/`. Une récupération Git réussie ne signifie pas que Git a pu appliquer les changements.

Conservez l’ancienne copie. Inscrivez le poste dans un répertoire voisin neuf en suivant les étapes ci-dessus. Examinez `git -C <ancien-répertoire> diff HEAD -- config.toml` et les fichiers `*.local.toml` ignorés par Git. Une fois la nouvelle inscription vérifiée, recopiez les sélections personnelles utiles, sans reprendre les anciens chemins d’extensions ni les commandes de démarrage de l’entreprise. Si la copie suit déjà l’organisation actuelle, réglez les modifications locales avant de retenter la mise à jour en avance rapide.
