# Tester une inscription séparée

Des répertoires mise distincts isolent la configuration, le catalogue et les outils de mise. Les installations WinGet et les réglages Windows gardent leur portée habituelle : la synchronisation ajoute aussi les shims de test au `Path` du compte. Utiliser un compte de test pour garder le `Path` habituel intact. Pour isoler aussi les modifications à l’échelle de la machine, utiliser une machine virtuelle.

Dans une nouvelle fenêtre PowerShell, définir les répertoires avant l’inscription :

```powershell
$env:LEOHUB_SKIP_STARTUP_SYNC = '1'
$env:MISE_CONFIG_DIR = Join-Path $env:LOCALAPPDATA 'LeoHub\mise-config-test'
$env:MISE_DATA_DIR   = Join-Path $env:MISE_CONFIG_DIR 'data'
$env:MISE_CACHE_DIR  = Join-Path $env:MISE_CONFIG_DIR 'cache'
$env:MISE_STATE_DIR  = Join-Path $env:MISE_CONFIG_DIR 'state'
mise -C $HOME bootstrap --from https://github.com/leopoldhub/mise-experiments.git --from-dir (Join-Path $env:MISE_CONFIG_DIR 'leohub') --update --yes
mise config ls
```

Rediriger aussi `MISE_PLUGINS_DIR` si cette variable est définie. Éviter `#` dans les chemins : mise l’interprète comme une référence Git dans l’adresse d’une extension. Avant d’appliquer un profil, vérifier que `mise config ls` mentionne le fragment du répertoire de test. Conserver les mêmes variables pour les sessions suivantes. Conserver aussi `LEOHUB_SKIP_STARTUP_SYNC=1` pour ne pas enregistrer cet environnement au démarrage.
