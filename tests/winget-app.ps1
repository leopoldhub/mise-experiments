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
$global:testScope = 'user'
$global:testElevates = $false
$global:testUpstream = '2.0.0'
$global:lastArgs = @()
$global:testMutations = @()
function winget.exe {
    $verb = $args[0]
    $global:LASTEXITCODE = 0
    if ($args[$args.IndexOf('--id') + 1] -ne 'Test.VendorApp' -or
        $args[$args.IndexOf('--source') + 1] -ne 'winget' -or $args -notcontains '--exact') { throw 'Unexpected WinGet target' }
    if ($args -notcontains '--scope') { throw 'Missing WinGet scope' }
    $queryScope = $args[$args.IndexOf('--scope') + 1]
    if ($global:testElevates -and $verb -eq 'list' -and $queryScope -eq 'user') {
        $global:LASTEXITCODE = [int]0x8A150014
        return
    }
    $expectedScope = if ($global:testElevates -and $verb -eq 'install') { 'user' } else { $global:testScope }
    if ($queryScope -ne $expectedScope) { throw "Unexpected scope for ${verb}: $queryScope" }
    if ($global:testFail -eq $verb) { $global:LASTEXITCODE = 1; return }
    if ($verb -eq 'list') {
        if (!$global:testApp) { $global:LASTEXITCODE = [int]0x8A150014; return }
        "Fixture App Test.VendorApp $global:testApp winget"
        return
    }
    if ($verb -notin 'install', 'upgrade') { throw "Unexpected WinGet mutation: $verb" }
    $wantPin = -not $global:testFloating
    if (($args -contains '--version') -ne $wantPin) { throw 'Incorrect --version policy' }
    $global:lastArgs = $args
    if ($verb -eq 'upgrade' -and $global:testFloating -and $global:testApp -eq $global:testUpstream) {
        $global:LASTEXITCODE = [int]0x8A15002B
        return
    }
    $global:testMutations += $verb
    if ($global:testFloating) { $global:testApp = $global:testUpstream }
    else { $global:testApp = $args[$args.IndexOf('--version') + 1] }
}
function Install-App($path, $version) {
    & $adapter -InstallPath $path -Id Test.VendorApp -Version $version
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
    $legacy = Join-Path $temp 'LeoHub/winget/Test.VendorApp.owner'
    [IO.Directory]::CreateDirectory((Split-Path -Parent $legacy)) | Out-Null
    [IO.File]::WriteAllText($legacy, $v2)
    $global:testMutations = @()
    $global:testApp = '1.10.0'
    Install-App $v2 '1.9.9'
    if ($global:testMutations.Count -or (Test-Path -LiteralPath $legacy)) { throw 'Newer app changed or ownership marker retained' }
    $saved = Get-Content -Raw -LiteralPath (Join-Path $v2 'winget.json') | ConvertFrom-Json
    if ($saved.installed_version -ne '1.10.0') { throw 'Receipt lost the actual newer version' }
    & {
        # Catch out-of-range indexing even on pwsh versions that cast $null to zero.
        Set-StrictMode -Version 3.0
        Install-App $v2 '1.10.0.0'
        $global:testApp = '1.10.0.0'
        Install-App $v2 '1.10.0'
        $global:testApp = '1.10.0.1'
        Install-App $v2 '1.10.0'
        if ($global:testMutations.Count) { throw 'Equal or newer extra components must not trigger an upgrade' }
    }
    $global:testApp = '1.10.0'
    Install-App $v2 '1.10.0.1'
    if ($global:testApp -ne '1.10.0.1') { throw 'A nonzero fourth component must trigger an upgrade' }
    $global:testMutations = @()
    $global:testApp = 'Unknown'
    Expect-Failure { Install-App $v2 '1.2.0' }
    if ($global:testMutations.Count) { throw 'Tried to replace an unknown installed version' }
    $global:testApp = '1.9.9'
    Install-App $v2 '1.10.0'
    if ($global:testApp -ne '1.10.0' -or ($global:testMutations -join ',') -ne 'upgrade') { throw 'Older external app did not upgrade to the pin' }
    $global:testFloating = $true
    $global:testApp = $null
    $opts = @{install=@('--architecture','x64'); upgrade=@('--log','C:\work logs\upgrade.txt')} | ConvertTo-Json -Compress
    function Sync-Floating { & $adapter -InstallPath $v2 -Id Test.VendorApp -Version latest -OptionsJson $opts }
    Sync-Floating
    if ($global:testApp -ne '2.0.0' -or $global:lastArgs[-1] -ne 'x64') { throw 'Floating install failed' }
    $global:testUpstream = '3.0.0'
    Sync-Floating # already installed, without an ownership record
    Sync-Floating # already-current HRESULT must be a successful sync
    if ($global:testApp -ne '3.0.0' -or $global:lastArgs[-1] -ne 'C:\work logs\upgrade.txt') { throw 'Floating upgrade failed' }
    $opts = '{"install":["--scope","machine"]}'
    Expect-Failure { Sync-Floating }
    if (Test-Path -LiteralPath $legacy) { throw 'Unexpected ownership marker' }
    $opts = '{"uninstall":["--purge"]}'
    Expect-Failure { Sync-Floating }
    Expect-Failure { & $adapter Uninstall -InstallPath $v2 }
    if ($global:testApp -ne '3.0.0') { throw 'App must be removed manually' }
    $global:testFloating = $false
    $global:testScope = 'machine'
    $global:testApp = $null
    $options = @{install=@('--custom','ADDLOCAL=ALL'); upgrade=@('--custom','ADDLOCAL=ALL')} | ConvertTo-Json -Compress
    foreach ($pin in '1.0.0', '2.0.0') {
        & $adapter -InstallPath $v2 -Id Test.VendorApp -Version $pin -Scope machine -OptionsJson $options
        if ($global:testApp -ne $pin -or $global:lastArgs[-2] -ne '--custom' -or $global:lastArgs[-1] -ne 'ADDLOCAL=ALL') { throw 'Missing pinned version or MSI feature selection' }
    }
    $before = $global:testMutations.Count
    & $adapter -InstallPath $v2 -Id Test.VendorApp -Version '1.0.0' -Scope machine -OptionsJson $options
    if ($global:testMutations.Count -ne $before) { throw 'Machine-scope install attempted a downgrade' }
    # Simulate an installer that accepts --scope user but registers in machine scope.
    $global:testElevates = $true
    $global:testFloating = $true
    $global:testApp = $null
    $global:testMutations = @()
    & $adapter -InstallPath $v1 -Id Test.VendorApp -Version latest -Scope auto
    $receipt = Get-Content -Raw -LiteralPath (Join-Path $v1 'winget.json') | ConvertFrom-Json
    if ($receipt.scope -ne 'machine' -or $receipt.installed_version -ne $global:testUpstream) { throw 'Elevated install not verified' }
    $global:testUpstream = '4.0.0'
    & $adapter -InstallPath $v1 -Id Test.VendorApp -Version latest -Scope auto
    & $adapter -InstallPath $v1 -Id Test.VendorApp -Version latest -Scope auto
    if ($global:testApp -ne '4.0.0' -or ($global:testMutations -join ',') -ne 'install,upgrade') { throw 'Machine registration not reused' }
    Write-Output 'WinGet adapter lifecycle passed.'
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -Recurse -LiteralPath $temp }
}
