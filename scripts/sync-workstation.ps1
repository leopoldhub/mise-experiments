$ErrorActionPreference = 'Stop'
$checkout = Split-Path -Parent $PSScriptRoot
$env:MISE_CONFIG_DIR = Split-Path -Parent $checkout
Set-Location -LiteralPath $HOME

# Inspect the executable on PATH, not whether some other copy is in WinGet.
$mise = (Get-Command mise.exe -CommandType Application | Select-Object -First 1).Source
$item = Get-Item -LiteralPath $mise
$paths = @($item.FullName) + @($item.Target)
if ($paths -match '[\\/](Microsoft[\\/]WinGet|Program Files[\\/]WinGet)[\\/](Packages|Links)[\\/]') {
    & winget.exe upgrade --id jdx.mise --exact --source winget --silent --disable-interactivity --accept-source-agreements --accept-package-agreements
    # APPINSTALLER_CLI_ERROR_UPDATE_NOT_APPLICABLE = already current.
    if ($LASTEXITCODE -notin 0, [int]0x8A15002B) { exit $LASTEXITCODE }
} else {
    & $mise self-update --yes --no-plugins --minimum-release-age 0s
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

# Pull only the company checkout, then use its current enrollment code and saved profile.
$origin = & git -C $checkout config --get remote.origin.url
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& git -C $checkout pull --ff-only
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& (Join-Path $PSScriptRoot 'enroll.ps1') -Repository $origin -AlreadyUpdated
