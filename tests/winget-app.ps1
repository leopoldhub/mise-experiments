# Run with pwsh -File tests/winget-app.ps1; no Windows app is installed.
$ErrorActionPreference = 'Stop'
$adapter = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/winget-app.ps1'
$temp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$env:LOCALAPPDATA = $temp
$v1 = Join-Path $temp 'tool installs/1.0.0'
$v2 = Join-Path $temp 'tool installs/2.0.0'
$global:testApp = $null
$global:testFail = $null
$global:testFloating = $false
$global:testUpstream = '2.0.0'
$global:lastArgs = @()
$global:testMutations = @()
function winget.exe {
    $verb = $args[0]
    $global:LASTEXITCODE = 0
    if ($args[$args.IndexOf('--id') + 1] -ne 'Microsoft.PowerToys' -or
        $args[$args.IndexOf('--source') + 1] -ne 'winget' -or $args -notcontains '--exact') { throw 'Unexpected WinGet target' }
    if ($global:testFail -eq $verb) { $global:LASTEXITCODE = 1; return }
    if ($verb -eq 'list') {
        if (!$global:testApp) { $global:LASTEXITCODE = [int]0x8A150014; return }
        "PowerToys (Preview) Microsoft.PowerToys $global:testApp winget"
        return
    }
    if ($args[$args.IndexOf('--scope') + 1] -ne 'user') { throw 'Missing user scope' }
    $wantPin = -not $global:testFloating -or $verb -eq 'uninstall'
    if (($args -contains '--version') -ne $wantPin) { throw 'Incorrect --version policy' }
    $global:lastArgs = $args
    if ($verb -eq 'upgrade' -and $global:testFloating -and $global:testApp -eq $global:testUpstream) {
        $global:LASTEXITCODE = [int]0x8A15002B
        return
    }
    $global:testMutations += $verb
    if ($verb -eq 'uninstall') { $global:testApp = $null }
    elseif ($global:testFloating) { $global:testApp = $global:testUpstream }
    else { $global:testApp = $args[$args.IndexOf('--version') + 1] }
}
function Install-App($path, $version) {
    & $adapter Install -InstallPath $path -Id Microsoft.PowerToys -Version $version
}
function Expect-Failure([scriptblock]$command) {
    try { & $command } catch { return }
    throw 'Expected failure'
}
try {
    Install-App $v1 '1.0.0'
    Install-App $v1 '1.0.0'
    if (($global:testMutations -join ',') -ne 'install') { throw 'Matching vendor pin tried to upgrade' }
    $global:testFail = 'upgrade'
    Expect-Failure { Install-App $v2 '2.0.0' }
    $global:testFail = $null
    Install-App $v2 '2.0.0'
    & $adapter Uninstall -InstallPath $v1
    if ($global:testApp -ne '2.0.0') { throw 'Pruning the old release removed the current app' }
    # The current app survives default removal even when WinGet is unavailable.
    $owner = Join-Path $temp 'LeoHub/winget/Microsoft.PowerToys.owner'
    $global:testFail = 'list'
    & $adapter Uninstall -InstallPath $v2
    if ((Test-Path -LiteralPath $owner) -or $global:testApp -ne '2.0.0') { throw 'Default uninstall did not detach cleanly' }
    $global:testFail = $null
    $global:testApp = $null
    Install-App $v2 '2.0.0'
    # Pruning a superseded receipt must never remove the current app, even with opt-in.
    & $adapter Uninstall -InstallPath $v1 -RemoveAppId Microsoft.PowerToys
    if ((Get-Content -Raw -LiteralPath $owner) -ne $v2) { throw 'Old receipt cleared current ownership' }
    $global:testFail = 'uninstall'
    Expect-Failure { & $adapter Uninstall -InstallPath $v2 -RemoveAppId Microsoft.PowerToys }
    $global:testFail = $null
    & $adapter Uninstall -InstallPath $v2 -RemoveAppId Microsoft.PowerToys
    if ((Test-Path -LiteralPath $owner) -or $global:testApp -or ($global:testMutations -join ',') -ne 'install,upgrade,install,uninstall') { throw 'Unexpected WinGet lifecycle' }

    $global:testApp = '1.0.0.0' # existing installation, with Windows trailing zero
    Install-App $v1 '1.0.0'
    & $adapter Uninstall -InstallPath $v1 -RemoveAppId Microsoft.PowerToys
    Expect-Failure { Install-App $v2 '2.0.0' }
    if ($global:testApp -ne '1.0.0.0') { throw 'Pre-existing install changed' }
    $global:testApp = $null
    $global:testFail = 'list'
    Expect-Failure { Install-App $v1 '1.0.0' }
    $global:testFail = $null
    Install-App $v1 '1.0.0'
    $global:testApp = '9.0.0'
    & $adapter Uninstall -InstallPath $v1 -RemoveAppId Microsoft.PowerToys
    if ($global:testApp -ne '9.0.0') { throw 'Externally upgraded app removed' }
    $global:testFloating = $true
    $global:testApp = $null
    $opts = @{install=@('--architecture','x64'); upgrade=@('--log','C:\work logs\upgrade.txt'); uninstall=@('--preserve')} | ConvertTo-Json -Compress
    function Sync-Floating { & $adapter Install -InstallPath $v2 -Id Microsoft.PowerToys -Version latest -OptionsJson $opts }
    Sync-Floating
    if ($global:testApp -ne '2.0.0' -or $global:lastArgs[-1] -ne 'x64') { throw 'Floating install failed' }
    $global:testUpstream = '3.0.0'
    Sync-Floating
    Sync-Floating # already-current HRESULT must be a successful sync
    if ($global:testApp -ne '3.0.0' -or $global:lastArgs[-1] -ne 'C:\work logs\upgrade.txt') { throw 'Floating upgrade failed' }
    & $adapter Uninstall -InstallPath $v2 -RemoveAppId Microsoft.PowerToys
    if ((Test-Path -LiteralPath $owner) -or $global:testApp -or $global:lastArgs[-1] -ne '--preserve' -or $global:lastArgs -notcontains '3.0.0') { throw 'Uninstall did not use the installed version and saved options' }
    $global:testApp = '2.0.0'
    Sync-Floating
    & $adapter Uninstall -InstallPath $v2
    if ($global:testApp -ne '2.0.0') { throw 'Floating request changed an external installation' }
    $opts = '{"install":["--scope","machine"]}'
    Expect-Failure { Sync-Floating }
    $global:testApp = $null
    $global:testFloating = $false
    Install-App $v1 '1.0.0'
    & $adapter Uninstall -InstallPath $v1 -RemoveAppId Microsoft.VisualStudioCode
    if ($global:testApp -ne '1.0.0' -or (Test-Path -LiteralPath $owner)) { throw 'Wrong WinGet ID did not default to detach' }
    Write-Output 'WinGet adapter lifecycle passed.'
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -Recurse -LiteralPath $temp }
}
