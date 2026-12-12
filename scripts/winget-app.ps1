[CmdletBinding(PositionalBinding=$false)]
param(
    [Parameter(Mandatory)][string]$InstallPath,
    [Parameter(Mandatory)][string]$Id,
    [Parameter(Mandatory)][string]$Version,
    [ValidateSet('winget', 'msstore')][string]$Source = 'winget',
    [ValidateSet('user', 'machine', 'auto')][string]$Scope = 'user',
    [string]$OptionsJson = '{}'
)
$ErrorActionPreference = 'Stop'
$receipt = Join-Path $InstallPath 'winget.json'
$options = ConvertFrom-Json -InputObject $OptionsJson
if ($Id -notmatch '^[A-Za-z0-9][A-Za-z0-9._+-]*$' -or ($Version -ne 'latest' -and $Version -notmatch '^[0-9]+(?:\.[0-9]+){1,3}$')) {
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
$common = @('--id', $Id, '--exact', '--source', $Source, '--accept-source-agreements', '--disable-interactivity')
$notFound = [int]0x8A150014
$fastCacheMissing = [int]0x80071130
$sourceRefreshAttempted = $false
# The MSI's DisplayVersion can differ from its four-part release number. Its
# registered DisplayName contains the full version (including the build).
function Get-TortoiseSvnVersion([string]$DisplayName, [string]$QueryScope, [string]$Reported) {
    $namePattern = '^TortoiseSVN\s+([0-9]+(?:\.[0-9]+){3})\s+\((?:32|64) bit\)$'
    if ($DisplayName.Trim() -match $namePattern) { return $Matches[1] }

    # WinGet may truncate or omit the version from the name column. Check the
    # Windows registration in the same scope instead of guessing from the bound.
    $hive = if ($QueryScope -eq 'machine') { 'HKLM:' } else { 'HKCU:' }
    $versions = @(foreach ($software in 'SOFTWARE', 'SOFTWARE\WOW6432Node') {
        $root = "${hive}\$software\Microsoft\Windows\CurrentVersion\Uninstall"
        if (Test-Path -LiteralPath $root) {
            foreach ($app in (Get-ItemProperty -Path "$root\*")) {
                if ($app.PSObject.Properties['DisplayName'] -and $app.DisplayName -match $namePattern) { $Matches[1] }
            }
        }
    })
    $distinct = @($versions | Sort-Object -Unique)
    if ($distinct.Count -eq 1) { return $distinct[0] }
    throw "WinGet reports '$Reported' for $Id; could not verify a unique installed build in $hive. Leaving it unchanged."
}

function Get-InstalledVersion([string]$QueryScope) {
    $lines = & winget.exe list @common --scope $QueryScope
    if ($LASTEXITCODE -eq $fastCacheMissing -and $Source -eq 'winget' -and -not $script:sourceRefreshAttempted) {
        $script:sourceRefreshAttempted = $true
        Write-Warning "winget list $Id returned 0x80071130. Refreshing the winget source and retrying the lookup."
        $refresh = & winget.exe source update --name winget --disable-interactivity
        if ($LASTEXITCODE -ne 0) { throw "winget source update failed ($LASTEXITCODE): $refresh. Original lookup: $lines" }
        $lines = & winget.exe list @common --scope $QueryScope
    }
    if ($LASTEXITCODE -eq $fastCacheMissing) {
        throw "winget list $Id failed (0x80071130): $lines. Check WinGet outside mise: winget list --id $Id --exact --source $Source --scope $QueryScope --verbose-logs"
    }
    if ($LASTEXITCODE -eq $notFound) { return $null }
    if ($LASTEXITCODE -ne 0) { throw "winget list $Id failed ($LASTEXITCODE): $lines" }
    # Match the exact ID column, independent of display name and localized headers.
    $pattern = '(?:^|\s)' + [regex]::Escape($Id) + '\s+(?<version>(?:[<>]\s*)?\S+)'
    $versions = @(foreach ($line in $lines) {
        $row = [regex]::Match($line, $pattern, 'IgnoreCase')
        if (-not $row.Success) { continue }
        $reported = $row.Groups['version'].Value
        if ($Id -eq 'TortoiseSVN.TortoiseSVN' -and $reported -match '^[<>]') {
            Get-TortoiseSvnVersion $line.Substring(0, $row.Index) $QueryScope $reported
        } else {
            $reported
        }
    })
    if ($versions.Count -ne 1) { throw "Cannot identify one installed version of $Id; leaving it alone" }
    return $versions[0]
}

function Find-Installation {
    $scopes = if ($Scope -eq 'auto') { 'user', 'machine' } else { $Scope }
    foreach ($candidate in $scopes) {
        $found = Get-InstalledVersion $candidate
        if ($found) { return [pscustomobject]@{Version=$found; Scope=$candidate} }
    }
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
    $installation = Find-Installation
    $installed = if ($installation) { $installation.Version }
    $floating = $Version -eq 'latest'
    if (-not $installed -or $floating -or (Compare-AppVersion $installed $Version) -lt 0) {
        $operation = if ($installed) { 'upgrade' } else { 'install' }
        $extra = @()
        if ($options.$operation) { $extra = $options.$operation }
        $pin = @()
        if (-not $floating) { $pin = @('--version', $Version) }
        $installScope = if ($installation) { $installation.Scope } elseif ($Scope -eq 'auto') { 'user' } else { $Scope }
        & winget.exe $operation @common --scope $installScope @pin --silent --accept-package-agreements @extra | Out-Host
        $code = $LASTEXITCODE
        $upToDate = $floating -and $operation -eq 'upgrade' -and $code -eq [int]0x8A15002B
        if ($code -ne 0 -and -not $upToDate) { throw "winget $operation $Id failed ($code)" }
        $installation = Find-Installation
        if (-not $installation) { throw "WinGet could not verify $Id after $operation (scope policy: $Scope). Check: winget list --id $Id --exact" }
        if (-not $floating -and (Compare-AppVersion $installation.Version $Version) -lt 0) { throw "$Id $Version not found after $operation" }
    }
    [IO.Directory]::CreateDirectory($InstallPath) | Out-Null
    [IO.File]::WriteAllText($receipt, (@{id=$Id; version=$Version; installed_version=$installation.Version; scope=$installation.Scope} | ConvertTo-Json -Depth 4 -Compress))
} finally {
    if ($held) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
