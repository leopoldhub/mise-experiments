# Synchroniser un poste

Mettre à jour le dépôt et les outils, puis vérifier le profil actif :

```powershell
Set-Location $HOME
mise bootstrap --update --yes
mise exec -- leohub list
mise ls --current
```

Mise retrouve le dépôt et le profil dans le fragment d’inscription. Si le profil n’existe plus, le poste revient aux outils communs.

## Planifier une mise à jour toutes les heures

Enregistrer la tâche sous le compte inscrit. Le script suppose que le dépôt se trouve dans le sous-répertoire `leohub` de la configuration mise. Prérequis : `mise.exe` dans le `PATH`, accès Git en lecture sans invite et autorisation d’exécuter les scripts PowerShell du dépôt.

```powershell
$configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
$sync = (Resolve-Path (Join-Path $configDir 'leohub\scripts\sync-workstation.cmd')).Path
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument ('/d /c ""{0}""' -f $sync)
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Hours 1)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'LeoHub workstation sync' -Action $action -Trigger $trigger -Settings $settings
```

Vérifier la première exécution avec `Get-ScheduledTaskInfo -TaskName 'LeoHub workstation sync'`. Un résultat `LastTaskResult` égal à `0` indique un succès. Si une tâche existante appelle directement `mise bootstrap`, remplacer son action par l’appel à `sync-workstation.cmd`.

Le [script planifié](../../scripts/sync-workstation.ps1) met à jour mise avant de lancer la synchronisation : il utilise WinGet (`jdx.mise`) pour une installation WinGet et `mise self-update` pour un exécutable autonome. En cas d’échec ou d’absence de connexion, la tâche réessaie à l’échéance suivante.
