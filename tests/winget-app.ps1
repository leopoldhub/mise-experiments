# Run with pwsh -File tests/winget-app.ps1; no Windows app is installed.
$ErrorActionPreference = 'Stop'
$adapter = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/winget-app.ps1'
$temp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$env:LOCALAPPDATA = $temp
$v1 = Join-Path $temp 'tool installs/1.0.0'
$v2 = Join-Path $temp 'tool installs/2.0.0'
$global:testApp = $null
$global:testFail = $null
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
    if ($args[$args.IndexOf('--scope') + 1] -ne 'user' -or $args -notcontains '--version') { throw 'Missing scope or version pin' }
    $global:testMutations += $verb
    if ($verb -eq 'uninstall') { $global:testApp = $null }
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
    $global:testFail = 'upgrade'
    Expect-Failure { Install-App $v2 '2.0.0' }
    $global:testFail = $null
    Install-App $v2 '2.0.0'
    & $adapter Uninstall -InstallPath $v1
    if ($global:testApp -ne '2.0.0') { throw 'Pruning the old release removed the current app' }
    $global:testFail = 'uninstall'
    Expect-Failure { & $adapter Uninstall -InstallPath $v2 }
    $global:testFail = $null
    & $adapter Uninstall -InstallPath $v2
    if ($global:testApp -or ($global:testMutations -join ',') -ne 'install,upgrade,uninstall') { throw 'Unexpected WinGet lifecycle' }

    $global:testApp = '1.0.0.0' # existing installation, with Windows trailing zero
    Install-App $v1 '1.0.0'
    & $adapter Uninstall -InstallPath $v1
    Expect-Failure { Install-App $v2 '2.0.0' }
    if ($global:testApp -ne '1.0.0.0') { throw 'Pre-existing install changed' }
    $global:testApp = $null
    $global:testFail = 'list'
    Expect-Failure { Install-App $v1 '1.0.0' }
    $global:testFail = $null
    Install-App $v1 '1.0.0'
    $global:testApp = '9.0.0'
    & $adapter Uninstall -InstallPath $v1
    if ($global:testApp -ne '9.0.0') { throw 'Externally upgraded app removed' }
    Write-Output 'WinGet adapter lifecycle passed.'
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -Recurse -LiteralPath $temp }
}
