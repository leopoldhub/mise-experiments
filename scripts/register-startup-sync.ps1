param([Parameter(Mandatory)][string]$ConfigDir)
$ErrorActionPreference = 'Stop'
if ($env:LEOHUB_SKIP_STARTUP_SYNC -eq '1') { return }

function Register-StartupSync([string]$sid, [string]$user, [string]$ConfigDir) {
    $name = "LeoHub workstation sync ($sid)"
    $script = Join-Path $PSScriptRoot 'sync-workstation.ps1'
    $arguments = '-NoProfile -NonInteractive -WindowStyle Hidden -File "{0}" -ConfigDir "{1}"' -f $script, $ConfigDir
    $exe = Join-Path $PSHOME 'powershell.exe'
    # Enumerate only root tasks. A scheduler access error must not be mistaken for an absent task.
    $tasks = @(Get-ScheduledTask -TaskPath '\' | Where-Object { $_.TaskName -in $name, 'LeoHub workstation sync' })
    $current = $tasks | Where-Object TaskName -eq $name
    if (-not $current) {
        $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
        $principal = New-ScheduledTaskPrincipal -UserId $sid -LogonType Interactive -RunLevel Limited
        $action = New-ScheduledTaskAction -Execute $exe -Argument $arguments
        $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Principal $principal -Settings $settings | Out-Null
    } elseif ($current.Actions.Execute -ne $exe -or $current.Actions.Arguments -ne $arguments) {
        # Keep the action in sync if this account's enrollment moves.
        $action = New-ScheduledTaskAction -Execute $exe -Argument $arguments
        Set-ScheduledTask -TaskName $name -Action $action | Out-Null
    }

    # Remove only the previous documented repeating task for this account and checkout.
    $old = $tasks | Where-Object TaskName -eq 'LeoHub workstation sync'
    $oldArgs = '/d /c ""{0}""' -f (Join-Path $PSScriptRoot 'sync-workstation.cmd')
    if ($old -and $old.Principal.UserId -in $user, $sid -and
        $old.Actions.Count -eq 1 -and $old.Actions.Execute -eq $env:ComSpec -and
        $old.Actions.Arguments -eq $oldArgs -and $old.Triggers.Repetition.Interval -in 'PT1H', 'PT60M') {
        Unregister-ScheduledTask -TaskName $old.TaskName -Confirm:$false
    }
}

if ($MyInvocation.InvocationName -ne '.') {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    Register-StartupSync $identity.User.Value $identity.Name $ConfigDir
}
