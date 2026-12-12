# Keep a workstation in sync

From your home directory, update the enrolled checkout and apply your effective global selections:

```powershell
Set-Location $HOME
mise bootstrap --update --yes
mise exec -- leohub list
mise ls --current
```

The saved fragment supplies the repo, checkout and profile. If an older fragment lacks `[bootstrap.repos]`, repeat the [original enrollment](../tutorials/first-workstation.md) once with the intended profile. A retired profile falls back to common defaults. Remove personal pins for withdrawn versions if they block installation. For the release reset, use the [1.0.0 migration guide](catalog-reset.md) first.

## Run the update hourly

Register the task once as the enrolled user, after enrollment in the standard `<mise config directory>\leohub` layout. The job needs `mise.exe` on PATH, noninteractive Git read access and permission to run the checkout’s PowerShell scripts.

```powershell
$configDir = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
$sync = (Resolve-Path (Join-Path $configDir 'leohub\scripts\sync-workstation.cmd')).Path
$action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument ('/d /c ""{0}""' -f $sync)
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Hours 1)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName 'LeoHub workstation sync' -Action $action -Trigger $trigger -Settings $settings
```

Check `Get-ScheduledTaskInfo -TaskName 'LeoHub workstation sync'` after the first run; `LastTaskResult` should be `0`. If you already have a task that calls `mise bootstrap` directly, change its action to the script above. A task that already calls `sync-workstation.cmd` picks up changes on checkout updates.

The [scheduled updater](../../scripts/sync-workstation.ps1) updates WinGet installations of mise through `jdx.mise`, and standalone binaries through `mise self-update`, before launching bootstrap. If the updater fails, the next scheduled run retries. An offline workstation catches up on the next successful run.
