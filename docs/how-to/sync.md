# Synchroniser un poste

## À la demande

Dans CMD ou PowerShell :

```bat
leohub update
```

La commande met à jour mise, récupère le dépôt, puis applique le profil et les outils sélectionnés. Vérifier les versions actives avec `mise ls --current`.

## À l’ouverture de session Windows

L’inscription crée une tâche pour le compte inscrit si elle n’existe pas. Elle lance la même mise à jour à chaque ouverture de session. Le compte doit pouvoir lire le dépôt Git sans invite et exécuter les scripts PowerShell.

Pour vérifier le résultat de la dernière exécution depuis PowerShell :

```powershell
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
Get-ScheduledTaskInfo -TaskName "LeoHub workstation sync ($sid)"
```

Après une exécution réussie, `LastTaskResult` vaut `0`.
