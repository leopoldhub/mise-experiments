# No live scheduler calls. Run with pwsh -File tests/startup-sync.ps1.
$ErrorActionPreference = 'Stop'
$env:LEOHUB_SKIP_STARTUP_SYNC = ''
$config = 'C:\mise test'
. (Join-Path $PSScriptRoot '../scripts/register-startup-sync.ps1') -ConfigDir $config
$sid = 'S-1-5-21-1234'
$user = 'TEST\developer'
$env:ComSpec = 'C:\Windows\System32\cmd.exe'
$oldAction = '/d /c ""{0}""' -f (Join-Path $PSScriptRoot '../scripts/sync-workstation.cmd' | Resolve-Path)
$legacy = [pscustomobject]@{TaskName='LeoHub workstation sync'; Principal=@{UserId=$user}; Actions=@([pscustomobject]@{Execute=$env:ComSpec;Arguments=$oldAction}); Triggers=@([pscustomobject]@{Repetition=@{Interval='PT1H'}})}
$script:tasks = @($legacy)
$script:registrations = 0
function Get-ScheduledTask($TaskPath) { $script:tasks }
function New-ScheduledTaskTrigger([switch]$AtLogOn, $User) {
    if (-not $AtLogOn -or $User -ne 'TEST\developer') { throw 'Expected trigger at user logon' }
    @{User=$User}
}
function New-ScheduledTaskPrincipal($UserId, $LogonType, $RunLevel) {
    if ($UserId -ne $sid -or $LogonType -ne 'Interactive' -or $RunLevel -ne 'Limited') { throw 'Unexpected task principal' }
    @{UserId=$UserId}
}
function New-ScheduledTaskAction($Execute,$Argument) { [pscustomobject]@{Execute=$Execute; Arguments=$Argument} }
function New-ScheduledTaskSettingsSet([switch]$StartWhenAvailable,[switch]$AllowStartIfOnBatteries,[switch]$DontStopIfGoingOnBatteries,$MultipleInstances) { @{} }
function Register-ScheduledTask($TaskName,$Action,$Trigger,$Principal,$Settings) {
    if ($Action.Arguments -notlike '*sync-workstation.ps1" -ConfigDir "C:\mise test"') { throw 'Invalid update arguments' }
    $script:registrations++
    $script:tasks += [pscustomobject]@{TaskName=$TaskName; Actions=@($Action)}
}
function Unregister-ScheduledTask($TaskName,[switch]$Confirm) { $script:tasks = @($script:tasks | Where-Object TaskName -ne $TaskName) }
Register-StartupSync $sid $user $config
Register-StartupSync $sid $user $config
if ($script:registrations -ne 1 -or $script:tasks.Count -ne 1 -or $script:tasks[0].TaskName -ne "LeoHub workstation sync ($sid)") { throw 'Startup task was duplicated or legacy timer retained' }
'Logon registration passed.'
