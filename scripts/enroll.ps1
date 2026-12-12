param(
    [ValidatePattern('^[a-z0-9][a-z0-9-]*$')][string]$Profile,
    [string]$Repository = 'https://github.com/leopoldhub/mise-experiments.git',
    [switch]$AlreadyUpdated
)
$ErrorActionPreference = 'Stop'
if ($env:MISE_GLOBAL_CONFIG_FILE -or $env:MISE_CONFIG_FILE) {
    throw 'Single-file global config disables mise conf.d discovery. Enrollment has not modified that config.'
}
$configDir = if ($env:MISE_CONFIG_DIR) { $env:MISE_CONFIG_DIR }
             elseif ($env:XDG_CONFIG_HOME) { Join-Path $env:XDG_CONFIG_HOME 'mise' }
             else { Join-Path $HOME '.config/mise' }
$configDir = [IO.Path]::GetFullPath($configDir)
$checkout = Join-Path $configDir 'leohub'
$fragment = Join-Path $configDir 'conf.d/00-leohub-defaults.toml'
$header = '# Managed by LeoHub enrollment.'
if (Test-Path -LiteralPath $fragment) {
    $existing = [IO.File]::ReadAllText($fragment)
    if ($existing -notmatch '\A# Managed by LeoHub enrollment\.\r?\n# Profile: ([a-z0-9-]+)\r?\n') {
        throw "Refusing to overwrite an unrelated fragment: $fragment"
    }
    if (-not $Profile) { $Profile = $Matches[1] }
}
if (-not $Profile) { throw 'Specify -Profile for first enrollment.' }
if (Test-Path -LiteralPath $checkout) {
    if (-not (Test-Path -LiteralPath (Join-Path $checkout '.git'))) { throw "Not a LeoHub checkout: $checkout" }
    $origin = & git -C $checkout config --get remote.origin.url
    if ($LASTEXITCODE -ne 0 -or $origin -cne $Repository) { throw "Unexpected origin for $checkout" }
    if (-not $AlreadyUpdated) { & git -C $checkout pull --ff-only }
} else {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        & mise bootstrap packages apply winget:Git.Git --yes
        if ($LASTEXITCODE -ne 0) { throw 'Could not install Git.' }
        if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
            $env:Path += ';' + [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
        }
    }
    & git clone -- $Repository $checkout
}
if ($LASTEXITCODE -ne 0) { throw 'Could not fetch the LeoHub checkout.' }
$profileFile = Join-Path $checkout "profiles/$Profile.toml"
if (-not (Test-Path -LiteralPath $profileFile -PathType Leaf)) {
    throw "Unknown LeoHub profile: $Profile"
}
$template = [IO.File]::ReadAllText((Join-Path $checkout 'defaults.toml.in'))
$content = "$header`n# Profile: $Profile`n" + $template + "`n" + [IO.File]::ReadAllText($profileFile)
if ($content -cne $existing) {
    [IO.Directory]::CreateDirectory((Split-Path -Parent $fragment)) | Out-Null
    $temp = "$fragment.$([guid]::NewGuid()).tmp"
    try {
        [IO.File]::WriteAllText($temp, $content)
        if ([IO.File]::Exists($fragment)) { [IO.File]::Replace($temp, $fragment, [NullString]::Value) }
        else { [IO.File]::Move($temp, $fragment) }
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
Push-Location -LiteralPath $HOME
try {
    & mise bootstrap --yes
    if ($LASTEXITCODE -ne 0) { throw 'LeoHub bootstrap failed; rerun enrollment to retry.' }
} finally { Pop-Location }
