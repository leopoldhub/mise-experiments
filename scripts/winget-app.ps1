[CmdletBinding(PositionalBinding=$false)]
param(
    [Parameter(Mandatory)][string]$InstallPath,
    [Parameter(Mandatory)][string]$Id,
    [Parameter(Mandatory)][string]$Version,
    [ValidateSet('user', 'machine')][string]$Scope = 'user',
    [string]$OptionsJson = '{}'
)
$ErrorActionPreference = 'Stop'
$receipt = Join-Path $InstallPath 'winget.json'
$options = ConvertFrom-Json -InputObject $OptionsJson
if ($Id -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$' -or ($Version -ne 'latest' -and $Version -notmatch '^[0-9]+(?:\.[0-9]+){1,3}$')) {
    throw 'Invalid WinGet package ID or version'
}

# Validate catalog options before passing argv to WinGet.
$schema = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'winget-options.json') | ConvertFrom-Json
foreach ($operation in $options.PSObject.Properties) {
    $allowed = $schema.PSObject.Properties[$operation.Name]
    $tokens = $operation.Value
    if (-not $allowed -or $tokens -isnot [array]) { throw "Invalid WinGet options for $($operation.Name)" }
    foreach ($token in $tokens) {
        if ($token -isnot [string] -or [string]::IsNullOrWhiteSpace($token) -or $token -match '[\x00\r\n]') { throw 'Invalid WinGet argument' }
    }
    for ($i = 0; $i -lt $tokens.Count; $i++) {
        $option = $allowed.Value.PSObject.Properties[$tokens[$i]]
        if (-not $option) { throw "Unsupported WinGet $($operation.Name) option: $($tokens[$i])" }
        $i += $option.Value
        if ($i -ge $tokens.Count) { throw "Missing WinGet option value for $($option.Name)" }
    }
}
$common = @('--id', $Id, '--exact', '--source', 'winget', '--scope', $Scope, '--accept-source-agreements', '--disable-interactivity')
$notFound = [int]0x8A150014
function Get-InstalledVersion {
    $lines = & winget.exe list @common
    if ($LASTEXITCODE -eq $notFound) { return $null }
    if ($LASTEXITCODE -ne 0) { throw "winget list $Id failed ($LASTEXITCODE): $lines" }
    # Match the exact ID column, independent of display name and localized headers.
    $pattern = '(?:^|\s)' + [regex]::Escape($Id) + '\s+(\S+)'
    $versions = @(foreach ($line in $lines) {
        if ($line -match $pattern) { $Matches[1] }
    })
    if ($versions.Count -ne 1) { throw "Cannot identify one installed version of $Id; leaving it alone" }
    return $versions[0]
}

function Compare-AppVersion([string]$Actual, [string]$Expected) {
    # Compare numeric components (1.10 > 1.9); missing components count as zero.
    if ($Actual -notmatch '^[0-9]+(?:\.[0-9]+)*$' -or $Expected -notmatch '^[0-9]+(?:\.[0-9]+)*$') {
        throw "Cannot compare $Id versions '$Actual' and '$Expected'; leaving the app unchanged"
    }
    $left = $Actual.Split('.')
    $right = $Expected.Split('.')
    for ($i = 0; $i -lt [Math]::Max($left.Length, $right.Length); $i++) {
        $actualPart = if ($i -lt $left.Length) { [bigint]::Parse($left[$i]) } else { [bigint]::Zero }
        $expectedPart = if ($i -lt $right.Length) { [bigint]::Parse($right[$i]) } else { [bigint]::Zero }
        $comparison = $actualPart.CompareTo($expectedPart)
        if ($comparison -ne 0) { return $comparison }
    }
    return 0
}

$lock = [Threading.Mutex]::new($false, ('Local\LeoHub.WinGet.' + $Id.ToLowerInvariant()))
$held = $false
try {
    try { $held = $lock.WaitOne([TimeSpan]::FromMinutes(5)) }
    catch [Threading.AbandonedMutexException] { $held = $true }
    if (-not $held) { throw "Timed out waiting for $Id" }
    # Forget any marker left by the former ownership policy. No new marker is written.
    $legacy = Join-Path $env:LOCALAPPDATA "LeoHub/winget/$Id.owner"
    if (Test-Path -LiteralPath $legacy) { Remove-Item -LiteralPath $legacy }
    $installed = Get-InstalledVersion
    $floating = $Version -eq 'latest'
    $actual = $installed
    if (-not $installed -or $floating -or (Compare-AppVersion $installed $Version) -lt 0) {
        $operation = if ($installed) { 'upgrade' } else { 'install' }
        $extra = @()
        if ($options.$operation) { $extra = $options.$operation }
        $pin = @()
        if (-not $floating) { $pin = @('--version', $Version) }
        & winget.exe $operation @common @pin --silent --accept-package-agreements @extra | Out-Host
        $code = $LASTEXITCODE
        $upToDate = $floating -and $operation -eq 'upgrade' -and $code -eq [int]0x8A15002B
        if ($code -ne 0 -and -not $upToDate) { throw "winget $operation $Id failed ($code)" }
        $actual = Get-InstalledVersion
        if (-not $actual -or (-not $floating -and (Compare-AppVersion $actual $Version) -lt 0)) { throw "$Id $Version not found after $operation" }
    }
    [IO.Directory]::CreateDirectory($InstallPath) | Out-Null
    [IO.File]::WriteAllText($receipt, (@{id=$Id; version=$Version; installed_version=$actual; scope=$Scope} | ConvertTo-Json -Depth 4 -Compress))
} finally {
    if ($held) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
