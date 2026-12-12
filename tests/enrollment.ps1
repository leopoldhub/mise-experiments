# Integration test: requires mise, Git, Python 3.11+, and access to the Node distribution.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$temp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$repo = Join-Path $temp 'repo'
$homeDir = Join-Path $temp 'home'
$config = Join-Path $homeDir '.config/mise'
$env:MISE_CONFIG_DIR = $config
$env:MISE_DATA_DIR = Join-Path $temp 'data'
$env:MISE_STATE_DIR = Join-Path $temp 'state'
$env:MISE_CACHE_DIR = Join-Path $temp 'cache'
$env:LEOHUB_SKIP_STARTUP_SYNC = '1'
$env:HOME = $homeDir
$env:USERPROFILE = $homeDir
function Git-Checked { & git @args; if ($LASTEXITCODE) { throw 'Git failed' } }
function Enroll($profileName) {
    $activeConfig = (mise --no-config doctor --json | ConvertFrom-Json).dirs.config
    $checkout = Join-Path $activeConfig 'leohub'
    $envArgs = @()
    if ($profileName) { $envArgs = @('-E', $profileName) }
    & mise @envArgs bootstrap --from $repo --from-dir $checkout --update --yes
    if ($LASTEXITCODE) { throw 'Enrollment failed' }
}
function Update-Enrollment {
    & mise bootstrap --update --yes
    if ($LASTEXITCODE) { throw 'Profile update failed' }
}
try {
    [IO.Directory]::CreateDirectory($config) | Out-Null
    Git-Checked clone --quiet --no-local $root $repo
    # The test isolates mise's directories, but not the Windows account running it.
    [IO.File]::WriteAllText((Join-Path $repo 'scripts/apply-user-environment.ps1'), '# Skip account environment changes in this fixture.')
    # Keep shared-tool loading testable without installing real desktop apps.
    [IO.File]::WriteAllText((Join-Path $repo 'common.toml'), "[env]`nLEOHUB_COMMON_TEST = 'loaded'`n")
    Git-Checked -C $repo add scripts/apply-user-environment.ps1 common.toml
    Git-Checked -C $repo -c user.name=test -c user.email=test@example.com commit --allow-empty -qm 'Isolate account settings'
    Git-Checked -C $config init --quiet
    $personal = Join-Path $config 'config.toml'
    $settings = "[tools]`nnode = '22'`n[env]`nPERSONAL_TOOL_SETTING = 'kept'`n"
    [IO.File]::WriteAllText($personal, $settings)
    Git-Checked -C $config add config.toml
    Git-Checked -C $config -c user.name=test -c user.email=test@example.com commit -qm personal
    $commit = & git -C $config rev-parse HEAD
    Push-Location $homeDir
    try {
        # The reserved fragment path may already belong to the user on first enrollment.
        $baseline = Join-Path $config 'conf.d/00-leohub-defaults.toml'
        [IO.Directory]::CreateDirectory((Split-Path -Parent $baseline)) | Out-Null
        $unrelated = "# Personal fragment`n"
        [IO.File]::WriteAllText($baseline, $unrelated)
        $refused = $false
        try { Enroll 'test-profile' } catch { $refused = $true }
        if (-not $refused -or [IO.File]::ReadAllText($baseline) -cne $unrelated) { throw 'Overwrote a personal fragment' }
        [IO.File]::Delete($baseline)
        Enroll
        $baseText = Get-Content -Raw $baseline
        if ($baseText -notmatch 'common\.toml' -or $baseText -match '(?m)^# Profile:') { throw 'Base enrollment must load only common defaults' }
        if ((mise env --json | ConvertFrom-Json).LEOHUB_COMMON_TEST -ne 'loaded') { throw 'Common settings are missing' }
        Update-Enrollment
        # All package/profile fixtures live in this disposable repo, never in the published catalog.
        $fixture = Join-Path $repo 'packages/fixture'
        [IO.Directory]::CreateDirectory($fixture) | Out-Null
        [IO.File]::WriteAllText((Join-Path $fixture 'package.toml'), @'
name = "fixture"
version = "1.0.0"
description = "Enrollment test fixture"
run = "echo fixture"
files = ["input.txt"]
'@)
        [IO.File]::WriteAllText((Join-Path $fixture 'input.txt'), 'fixture')
        & python (Join-Path $repo 'scripts/build-release.py') $fixture
        if ($LASTEXITCODE) { throw 'Failed to publish test package' }
        [IO.File]::WriteAllText((Join-Path $repo 'profiles/test-profile.toml'), "[tools]`nnode = '26'`n")
        Git-Checked -C $repo add profiles packages artifacts
        Git-Checked -C $repo -c user.name=test -c user.email=test@example.com commit -qm fixtures
        Enroll 'test-profile'
        $first = [IO.File]::ReadAllText($baseline)
        if ((mise env --json | ConvertFrom-Json).LEOHUB_COMMON_TEST -ne 'loaded') { throw 'Profile enrollment lost common settings' }
        $refused = $false
        try { Enroll 'missing-profile' } catch { $refused = $true }
        if (-not $refused -or [IO.File]::ReadAllText($baseline) -cne $first) { throw 'Invalid profile changed enrollment' }
        $node = & mise exec -- node --version
        if ($LASTEXITCODE -or $node -notlike 'v22.*') { throw 'Company setting replaced the personal Node pin' }
        $tools = (& mise ls --current --json) -join "`n" | ConvertFrom-Json
        if ($tools.'antenia:fixture') { throw 'Publishing a package selected it without a profile declaration' }
        # Simulate the company publishing a changed profile default; sync must re-read it.
        Add-Content -LiteralPath (Join-Path $repo 'profiles/test-profile.toml') -Value '"antenia:fixture" = "1.0.0"'
        Add-Content -LiteralPath (Join-Path $repo 'defaults.toml.tera') -Value '# New shared defaults'
        Git-Checked -C $repo add profiles/test-profile.toml defaults.toml.tera
        Git-Checked -C $repo -c user.name=test -c user.email=test@example.com commit -qm update
        Update-Enrollment
        $tools = (& mise ls --current --json) -join "`n" | ConvertFrom-Json
        if (-not $tools.'antenia:fixture'[0].installed -or $tools.node[0].requested_version -ne '22') { throw 'Sync lost the profile update or local pin' }
        $updated = [IO.File]::ReadAllText($baseline)
        Update-Enrollment
        if ($updated -notmatch '# New shared defaults' -or $first -ceq $updated -or [IO.File]::ReadAllText($baseline) -cne $updated) { throw 'Fragment update is not idempotent' }
        # Exercise the shipped CLI against the custom checkout and personal config.
        & mise install antenia:leohub@1.0.0
        if ($LASTEXITCODE) { throw 'Profile wrapper failed to install' }
        $wrapper = Join-Path (mise where antenia:leohub@1.0.0) 'bin/leohub.exe'
        if ((& python $wrapper list | Out-String) -notmatch 'Current profile: test-profile') { throw 'Wrapper lost active profile' }
        & python $wrapper join missing-profile
        if (-not $LASTEXITCODE) { throw 'Wrapper accepted an unknown profile' }
        & python $wrapper leave
        if ($LASTEXITCODE -or (Select-String -Quiet -LiteralPath $baseline -Pattern '^# Profile:')) { throw 'Wrapper failed to leave profile' }
        & python $wrapper join test-profile
        if ($LASTEXITCODE -or [IO.File]::ReadAllText($baseline) -cne $updated) { throw 'Wrapper failed to rejoin profile' }
        # A second shell under the SAME home must use its own backend, artifacts and cache.
        $sideRepo = Join-Path $temp 'side repo'
        Git-Checked clone --quiet --no-local $repo $sideRepo
        $index = Join-Path $sideRepo 'artifacts/catalog.json'
        $catalog = Get-Content -Raw $index | ConvertFrom-Json
        $catalog.fixture.description = 'Distinct side catalog'
        [IO.File]::WriteAllText($index, ($catalog | ConvertTo-Json -Depth 10))
        Git-Checked -C $sideRepo add artifacts/catalog.json
        Git-Checked -C $sideRepo -c user.name=test -c user.email=test@example.com commit -qm side
        $mainRepo = $repo
        $repo = $sideRepo
        $env:MISE_CONFIG_DIR = Join-Path $temp 'LocalAppData/LeoHub/mise-config'
        $env:MISE_DATA_DIR = Join-Path $env:MISE_CONFIG_DIR 'data'
        $env:MISE_CACHE_DIR = Join-Path $env:MISE_CONFIG_DIR 'cache'
        $env:MISE_STATE_DIR = Join-Path $env:MISE_CONFIG_DIR 'state'
        Enroll
        if ((mise search antenia:fixture | Out-String) -notmatch 'Distinct side catalog') { throw 'Test catalog did not load' }
        if ((mise ls --current --json | ConvertFrom-Json).node) { throw 'Test inherited the main profile' }
        & mise use -g antenia:fixture@1.0.0
        if ($LASTEXITCODE) { throw 'Global tool selection failed' }
        $sideConfig = Join-Path $env:MISE_CONFIG_DIR 'config.toml'
        if ([IO.File]::ReadAllText($sideConfig) -notmatch 'antenia:fixture' -or (Test-Path (Join-Path $env:MISE_CONFIG_DIR 'config.local.toml'))) { throw 'Expected the new selection in the default global config.toml' }
        Update-Enrollment
        $sideInstall = & mise where antenia:fixture
        $repo = $mainRepo
        $env:MISE_CONFIG_DIR = $config
        $env:MISE_DATA_DIR = Join-Path $temp 'data'
        $env:MISE_CACHE_DIR = Join-Path $temp 'cache'
        $env:MISE_STATE_DIR = Join-Path $temp 'state'
        $mainCatalog = mise search antenia:fixture | Out-String
        $mainInstall = & mise where antenia:fixture
        if (-not $mainCatalog -or $mainCatalog -match 'Distinct side catalog' -or $mainInstall -eq $sideInstall) { throw 'Test enrollment affected the main backend or installs' }
        if ([IO.File]::ReadAllText($baseline) -cne $updated -or (Test-Path (Join-Path $config 'config.local.toml'))) { throw 'Test enrollment changed the main config' }
        Git-Checked -C $repo rm profiles/test-profile.toml
        Git-Checked -C $repo -c user.name=test -c user.email=test@example.com commit -qm retire
        Update-Enrollment
        $tools = (& mise ls --current --json) -join "`n" | ConvertFrom-Json
        if ($tools.'antenia:fixture' -or $tools.node[0].requested_version -ne '22') { throw 'Retired profile still selected or personal pin lost' }
        if ([IO.File]::ReadAllText($personal) -cne $settings -or (& git -C $config rev-parse HEAD) -ne $commit) { throw 'Personal checkout changed' }
    } finally { Pop-Location }
    Write-Output 'Enrollment, sync, local precedence and profile switching passed.'
} finally { if (Test-Path -LiteralPath $temp) { Remove-Item -Recurse -Force -LiteralPath $temp } }
