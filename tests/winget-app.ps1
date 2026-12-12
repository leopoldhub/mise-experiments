# Run with pwsh -File tests/winget-app.ps1; no Windows app is installed.
$ErrorActionPreference = 'Stop'
$adapter = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/winget-app.ps1'
$temp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$env:LOCALAPPDATA = $temp
$v1 = Join-Path $temp 'tool installs/1.0.0'
$v2 = Join-Path $temp 'tool installs/2.0.0'
$global:testApp = $null
$global:testFail = $null
$global:testCacheFailures = 0
$global:testRefreshes = 0
$global:testRefreshCode = 0
$global:testFloating = $false
$global:testScope = 'user'
$global:testSource = 'winget'
$global:testId = 'Test.VendorApp'
$global:testDisplayName = 'Fixture App'
$global:testReportedVersion = $null
$global:testElevates = $false
$global:testUpstream = '2.0.0'
$global:lastArgs = @()
$global:testMutations = @()
function winget.exe {
    $verb = $args[0]
    $global:LASTEXITCODE = 0
    if ($verb -eq 'source') {
        if (($args -join ' ') -ne 'source update --name winget --disable-interactivity') { throw 'Unexpected source operation' }
        $global:testRefreshes++
        $global:LASTEXITCODE = $global:testRefreshCode
        return
    }
    if ($args[$args.IndexOf('--id') + 1] -ne $global:testId -or
        $args[$args.IndexOf('--source') + 1] -ne $global:testSource -or $args -notcontains '--exact') { throw 'Unexpected WinGet target' }
    if ($args -notcontains '--scope') { throw 'Missing WinGet scope' }
    $queryScope = $args[$args.IndexOf('--scope') + 1]
    if ($verb -eq 'list' -and $global:testCacheFailures -gt 0) {
        $global:testCacheFailures--
        $global:LASTEXITCODE = [int]0x80071130
        return 'Fast Cache data not found.'
    }
    if ($global:testElevates -and $verb -eq 'list' -and $queryScope -eq 'user') {
        $global:LASTEXITCODE = [int]0x8A150014
        return
    }
    $expectedScope = if ($global:testElevates -and $verb -eq 'install') { 'user' } else { $global:testScope }
    if ($queryScope -ne $expectedScope) { throw "Unexpected scope for ${verb}: $queryScope" }
    if ($global:testFail -eq $verb) { $global:LASTEXITCODE = 1; return }
    if ($verb -eq 'list') {
        if (!$global:testApp) { $global:LASTEXITCODE = [int]0x8A150014; return }
        $reported = if ($global:testReportedVersion) { $global:testReportedVersion } else { $global:testApp }
        "$global:testDisplayName  $global:testId  $reported  $global:testSource"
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
    $global:testCacheFailures = 2
    Expect-Failure { Install-App $v1 '1.0.0' }
    if ($global:testRefreshes -ne 1 -or $global:testMutations.Count -or (Test-Path $v1)) { throw 'Persistent lookup error treated as absent app' }
    $global:testCacheFailures = 1
    $global:testRefreshCode = 1
    Expect-Failure { Install-App $v1 '1.0.0' }
    if ($global:testRefreshes -ne 2 -or $global:testMutations.Count -or (Test-Path $v1)) { throw 'Ignored failed source update' }
    $global:testRefreshCode = 0
    $global:testCacheFailures = 1
    Install-App $v1 '1.0.0'
    if ($global:testRefreshes -ne 3) { throw 'Expected a source update before successful install' }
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
    # WinGet can show a mapped bound and an available update, even immediately
    # after installing the exact MSI we asked for. Neither is the installed build.
    $global:testElevates = $false
    $global:testFloating = $false
    $global:testId = 'TortoiseSVN.TortoiseSVN'
    $global:testApp = $null
    $global:testMutations = @()
    $global:testReportedVersion = '< 1.15.0.29830  1.15.0.29830'
    $global:testDisplayName = 'TortoiseSVN 1.14.9.29743 (64 bit)'
    function Sync-Svn { & $adapter -InstallPath $v2 -Id $global:testId -Version '1.14.9.29743' -Scope machine }
    Sync-Svn
    Sync-Svn
    $receipt = Get-Content -Raw -LiteralPath (Join-Path $v2 'winget.json') | ConvertFrom-Json
    if ($receipt.installed_version -ne '1.14.9.29743' -or ($global:testMutations -join ',') -ne 'install') { throw 'MSI build was not verified after install' }
    $global:testReportedVersion = '> 1.15.0.29830'
    $global:testDisplayName = 'TortoiseSVN 1.15.1.30000 (64 bit)'
    Sync-Svn
    if (($global:testMutations -join ',') -ne 'install') { throw 'Newer MSI was changed' }
    & {
        # Exercise the registry fallback without touching a Windows registry.
        function Test-Path([string]$LiteralPath) {
            if ($LiteralPath -like 'HKLM:*') { return $true }
            return Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath
        }
        function Get-ItemProperty([string]$Path) {
            if ($Path -notlike 'HKLM:*\Uninstall\*') { throw "Unexpected registry lookup: $Path" }
            foreach ($name in $global:testRegistrations) { [pscustomobject]@{DisplayName=$name} }
        }
        $global:testDisplayName = 'TortoiseSVN'
        $global:testRegistrations = @('Unrelated app', 'TortoiseSVN 1.14.9.29743 (64 bit)')
        Sync-Svn
        $receipt = Get-Content -Raw -LiteralPath (Join-Path $v2 'winget.json') | ConvertFrom-Json
        if ($receipt.installed_version -ne '1.14.9.29743') { throw 'Incorrect registry fallback' }
        $global:testRegistrations += 'TortoiseSVN 1.14.8.29723 (32 bit)'
        Expect-Failure { Sync-Svn }
        $global:testRegistrations = @()
        Expect-Failure { Sync-Svn }
        if (($global:testMutations -join ',') -ne 'install') { throw 'Ambiguous registration triggered a mutation' }
    }
    # Verify both ID validation and literal matching of '+' in the WinGet list output.
    $global:testId = 'Notepad++.Notepad++'
    $global:testApp = $null
    $global:testReportedVersion = $null
    $global:testFloating = $true
    & $adapter -InstallPath $v2 -Id $global:testId -Version latest -Scope machine
    $receipt = Get-Content -Raw -LiteralPath (Join-Path $v2 'winget.json') | ConvertFrom-Json
    if ($receipt.id -ne $global:testId -or $receipt.installed_version -ne $global:testUpstream) { throw 'Notepad++ exact ID was not verified' }
    # A Store product must be listed, installed and upgraded using its own source.
    $global:testSource = 'msstore'
    $global:testId = '9P6K58THS811'
    $global:testScope = 'user'
    $global:testDisplayName = 'Claude'
    $global:testReportedVersion = $null
    $global:testFloating = $true
    $global:testApp = $null
    $global:testMutations = @()
    function Sync-Store { & $adapter -InstallPath $v1 -Id $global:testId -Version latest -Source msstore }
    Sync-Store
    $global:testUpstream = '5.0.0'
    Sync-Store
    Sync-Store
    if (($global:testMutations -join ',') -ne 'install,upgrade' -or $global:testApp -ne '5.0.0') { throw 'Store update failed' }
    Write-Output 'WinGet adapter lifecycle passed.'
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -Recurse -LiteralPath $temp }
}
