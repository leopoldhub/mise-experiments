param(
    [Parameter(Mandatory, Position = 0)][ValidateSet('Install', 'Uninstall')][string]$Action,
    [Parameter(Mandatory)][string]$InstallPath,
    [string]$Id,
    [string]$Version,
    [string]$OptionsJson = '{}',
    [string]$RemoveAppId
)
$ErrorActionPreference = 'Stop'
$receipt = Join-Path $InstallPath 'winget.json'
if ($Action -eq 'Uninstall') {
    if (-not (Test-Path -LiteralPath $receipt)) { return }
    $saved = Get-Content -Raw -Encoding UTF8 -LiteralPath $receipt | ConvertFrom-Json
    $Id = $saved.id
    $Version = $saved.version
    $options = $saved.options
} else {
    $options = ConvertFrom-Json -InputObject $OptionsJson
}
if ($Id -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$' -or ($Version -ne 'latest' -and $Version -notmatch '^[0-9]+(?:\.[0-9]+){1,3}$')) {
    throw 'Invalid WinGet package ID or version'
}

# Validate options from both catalog and saved receipts before passing argv to WinGet.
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
$common = @('--id', $Id, '--exact', '--source', 'winget', '--accept-source-agreements', '--disable-interactivity')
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

function Test-Version($Actual, $Expected) {
    # Some Windows installers register a trailing .0 in Add/Remove Programs.
    return $Actual -eq $Expected -or $Actual -eq "$Expected.0"
}

# Keep ownership outside version directories: mise deletes them during repair/prune.
$stateDir = Join-Path $env:LOCALAPPDATA 'LeoHub/winget'
[IO.Directory]::CreateDirectory($stateDir) | Out-Null
$owner = Join-Path $stateDir "$Id.owner"
$lock = [Threading.Mutex]::new($false, ('Local\LeoHub.WinGet.' + $Id.ToLowerInvariant()))
$held = $false
try {
    try { $held = $lock.WaitOne([TimeSpan]::FromMinutes(5)) }
    catch [Threading.AbandonedMutexException] { $held = $true }
    if (-not $held) { throw "Timed out waiting for $Id" }
    $ownerPath = if (Test-Path -LiteralPath $owner) { [IO.File]::ReadAllText($owner) }
    $parent = Split-Path -Parent $InstallPath
    $ownedHere = $ownerPath -and (Split-Path -Parent $ownerPath) -eq $parent
    if ($Action -eq 'Uninstall' -and $ownerPath -ne $InstallPath) { return }
    # Normal removal only detaches the receipt. No WinGet query or install history needed.
    if ($Action -eq 'Uninstall' -and $RemoveAppId -ne $Id) {
        Remove-Item -LiteralPath $owner
        return
    }
    $installed = Get-InstalledVersion

    if ($Action -eq 'Uninstall') {
        $expected = if ($saved.installed_version) { $saved.installed_version } else { $Version }
        if ($installed -and (Test-Version $installed $expected)) {
            $extra = @()
            if ($options.uninstall) { $extra = $options.uninstall }
            & winget.exe uninstall @common --scope user --version $installed --silent @extra | Out-Host
            if ($LASTEXITCODE -notin 0, $notFound) { throw "winget uninstall $Id failed ($LASTEXITCODE)" }
            if (Get-InstalledVersion) { throw "WinGet still reports $Id after uninstall" }
        }
        # If an external updater changed the version, relinquish ownership without removal.
        Remove-Item -LiteralPath $owner
        return
    }

    $floating = $Version -eq 'latest'
    $actual = $installed
    if ($installed -and -not $ownedHere -and -not $floating -and -not (Test-Version $installed $Version)) {
        throw "$Id $installed already exists outside this mise installation; requested $Version. Leaving it unchanged."
    }
    # For an external installation a floating request accepts the existing app,
    # but never takes ownership or updates it behind its owner's back.
    if (-not $installed -or ($ownedHere -and ($floating -or -not (Test-Version $installed $Version)))) {
        $operation = if ($installed) { 'upgrade' } else { 'install' }
        $extra = @()
        if ($options.$operation) { $extra = $options.$operation }
        $pin = @()
        if (-not $floating) { $pin = @('--version', $Version) }
        & winget.exe $operation @common --scope user @pin --silent --accept-package-agreements @extra | Out-Host
        $code = $LASTEXITCODE
        $upToDate = $floating -and $operation -eq 'upgrade' -and $code -eq [int]0x8A15002B
        if ($code -ne 0 -and -not $upToDate) { throw "winget $operation $Id failed ($code)" }
        $actual = Get-InstalledVersion
        if (-not $actual -or (-not $floating -and -not (Test-Version $actual $Version))) { throw "$Id $Version not found after $operation" }
    }
    if (-not $installed -or $ownedHere) {
        # Write by rename so a failed update cannot truncate the previous owner path.
        $temp = "$owner.tmp"
        [IO.File]::WriteAllText($temp, $InstallPath)
        if ([IO.File]::Exists($owner)) { [IO.File]::Replace($temp, $owner, "$owner.bak"); [IO.File]::Delete("$owner.bak") }
        else { [IO.File]::Move($temp, $owner) }
    }
    [IO.Directory]::CreateDirectory($InstallPath) | Out-Null
    [IO.File]::WriteAllText($receipt, (@{id=$Id; version=$Version; installed_version=$actual; options=$options} | ConvertTo-Json -Depth 4 -Compress))
} finally {
    if ($held) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
