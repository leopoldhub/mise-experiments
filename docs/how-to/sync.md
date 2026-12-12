# Synchroniser un poste

Depuis votre dossier personnel, récupérez les modifications du dépôt, appliquez les sélections globales, puis vérifiez le profil et les versions actives :

```powershell
Set-Location $HOME
mise bootstrap --update --yes
mise exec -- leohub list
mise ls --current
```

Le fragment d’inscription contient le dépôt, son chemin local et le profil. S’il date d’avant l’ajout de `[bootstrap.repos]`, reprenez une fois la [commande d’inscription](../tutorials/first-workstation.md) avec le profil voulu. Si le profil a été supprimé, le poste revient aux outils communs. Corrigez les versions retirées dans vos sélections personnelles si elles bloquent l’installation. Pour la réinitialisation du catalogue, suivez d’abord le [guide de migration vers la version 1.0.0](catalog-reset.md).

## Planifier une mise à jour toutes les heures

Enregistrez la tâche une fois avec le compte inscrit, pour un dépôt installé sous `leohub` dans le répertoire de configuration de mise. Ce compte doit trouver `mise.exe` dans son `PATH`, pouvoir lire le dépôt Git sans saisie interactive et avoir l’autorisation d’exécuter ses scripts PowerShell.

```powershell
$configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
$sync = (Resolve-Path (Join-Path $configDir 'leohub\scripts\sync-workstation.cmd')).Path
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument ('/d /c ""{0}""' -f $sync)
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Hours 1)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'LeoHub workstation sync' -Action $action -Trigger $trigger -Settings $settings
```

Après la première exécution, lancez `Get-ScheduledTaskInfo -TaskName 'LeoHub workstation sync'` : `LastTaskResult` doit valoir `0`. Si votre tâche appelle déjà `sync-workstation.cmd`, elle utilisera la nouvelle version du script lors des mises à jour du dépôt. Si elle appelle directement `mise bootstrap`, remplacez son action par celle indiquée ci-dessus.

Le [script planifié](../../scripts/sync-workstation.ps1) met à jour mise avant de lancer la synchronisation : il utilise WinGet (`jdx.mise`) pour une installation WinGet et `mise self-update` pour un exécutable autonome. En cas d’échec ou d’absence de connexion, la tâche réessaie à l’échéance suivante.
