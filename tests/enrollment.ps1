# Integration test: requires mise, Git, and access to the Node distribution.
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
$env:HOME = $homeDir
$env:USERPROFILE = $homeDir
$checkout = Join-Path $config 'leohub'
function Git-Checked { & git @args; if ($LASTEXITCODE) { throw 'Git failed' } }
function Enroll($profileName) {
    & mise -E $profileName bootstrap --from $repo --from-dir $checkout --update --yes
    if ($LASTEXITCODE) { throw 'Enrollment failed' }
}
function Update-Enrollment {
    & mise bootstrap --update --yes
    if ($LASTEXITCODE) { throw 'Profile update failed' }
}
try {
    [IO.Directory]::CreateDirectory($config) | Out-Null
    Git-Checked clone --quiet --no-local $root $repo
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
        try { Enroll 'qa' } catch { $refused = $true }
        if (-not $refused -or [IO.File]::ReadAllText($baseline) -cne $unrelated) { throw 'Overwrote a personal fragment' }
        [IO.File]::Delete($baseline)
        Enroll 'qa'
        $first = [IO.File]::ReadAllText($baseline)
        $refused = $false
        try { Enroll 'missing-profile' } catch { $refused = $true }
        if (-not $refused -or [IO.File]::ReadAllText($baseline) -cne $first) { throw 'Invalid profile changed enrollment' }
        $node = & mise exec -- node --version
        if ($LASTEXITCODE -or $node -notlike 'v22.*') { throw 'Company setting replaced the personal Node pin' }
        $tools = (& mise ls --current --json) -join "`n" | ConvertFrom-Json
        if (-not $tools.'leohub:verify'[0].installed) { throw 'Missing QA default' }
        # Simulate the company publishing a changed QA default; sync must re-read it.
        Add-Content -LiteralPath (Join-Path $repo 'profiles/qa.toml') -Value '"leohub:uuid" = "1.2.1"'
        Add-Content -LiteralPath (Join-Path $repo 'defaults.toml.tera') -Value '# New shared defaults'
        Git-Checked -C $repo add profiles/qa.toml defaults.toml.tera
        Git-Checked -C $repo -c user.name=test -c user.email=test@example.com commit -qm update
        Update-Enrollment
        $tools = (& mise ls --current --json) -join "`n" | ConvertFrom-Json
        if (-not $tools.'leohub:uuid'[0].installed -or $tools.node[0].requested_version -ne '22') { throw 'Sync lost the profile update or local pin' }
        $updated = [IO.File]::ReadAllText($baseline)
        Update-Enrollment
        if ($updated -notmatch '# New shared defaults' -or $first -ceq $updated -or [IO.File]::ReadAllText($baseline) -cne $updated) { throw 'Fragment update is not idempotent' }
        Enroll 'po'
        $tools = (& mise ls --current --json) -join "`n" | ConvertFrom-Json
        if ($tools.'leohub:verify' -or $tools.node[0].requested_version -ne '22') { throw 'Profile switch failed' }
        if ([IO.File]::ReadAllText($personal) -cne $settings -or (& git -C $config rev-parse HEAD) -ne $commit) { throw 'Personal checkout changed' }
    } finally { Pop-Location }
    Write-Output 'Enrollment, sync, local precedence and profile switching passed.'
} finally { if (Test-Path -LiteralPath $temp) { Remove-Item -Recurse -Force -LiteralPath $temp } }
