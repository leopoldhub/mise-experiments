param(
    [Parameter(Mandatory, Position = 0)][ValidateSet('Install', 'Uninstall')][string]$Action,
    [Parameter(Mandatory)][string]$InstallPath,
    [string]$Id,
    [string]$Version
)
$ErrorActionPreference = 'Stop'
$receipt = Join-Path $InstallPath 'winget.json'
if ($Action -eq 'Uninstall') {
    if (-not (Test-Path -LiteralPath $receipt)) { return }
    $saved = Get-Content -Raw -LiteralPath $receipt | ConvertFrom-Json
    $Id = $saved.id
    $Version = $saved.version
}
if ($Id -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$' -or $Version -notmatch '^[0-9]+(?:\.[0-9]+){1,3}$') {
    throw 'Invalid WinGet package ID or version'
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
    $installed = Get-InstalledVersion

    if ($Action -eq 'Uninstall') {
        if (Test-Version $installed $Version) {
            & winget.exe uninstall @common --scope user --version $installed --silent | Out-Host
            if ($LASTEXITCODE -notin 0, $notFound) { throw "winget uninstall $Id failed ($LASTEXITCODE)" }
            if (Get-InstalledVersion) { throw "WinGet still reports $Id after uninstall" }
        }
        # If an external updater changed the version, relinquish ownership without removal.
        Remove-Item -LiteralPath $owner
        return
    }

    if ($installed -and -not (Test-Version $installed $Version) -and -not $ownedHere) {
        throw "$Id $installed already exists outside this mise installation; requested $Version. Leaving it unchanged."
    }
    if (-not (Test-Version $installed $Version)) {
        $operation = if ($installed) { 'upgrade' } else { 'install' }
        & winget.exe $operation @common --scope user --version $Version --silent --accept-package-agreements | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "winget $operation $Id failed ($LASTEXITCODE)" }
        if (-not (Test-Version (Get-InstalledVersion) $Version)) { throw "$Id $Version not found after $operation" }
    }
    if (-not $installed -or $ownedHere) {
        # Write by rename so a failed update cannot truncate the previous owner path.
        $temp = "$owner.tmp"
        [IO.File]::WriteAllText($temp, $InstallPath)
        if ([IO.File]::Exists($owner)) { [IO.File]::Replace($temp, $owner, "$owner.bak"); [IO.File]::Delete("$owner.bak") }
        else { [IO.File]::Move($temp, $owner) }
    }
    [IO.Directory]::CreateDirectory($InstallPath) | Out-Null
    [IO.File]::WriteAllText($receipt, (@{id=$Id; version=$Version} | ConvertTo-Json -Compress))
} finally {
    if ($held) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
