# Tester une inscription séparée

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
