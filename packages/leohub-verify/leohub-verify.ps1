param(
    [Parameter(Mandatory, Position = 0)][string]$Path,
    [Parameter(Mandatory, Position = 1)][string]$ExpectedDigest
)

$ErrorActionPreference = 'Stop'
# Windows needs the .cmd entry point; Unix uses the executable shell launcher.
$digestCommand = if ($env:OS -eq 'Windows_NT') { 'leohub-digest.cmd' } else { 'leohub-digest' }
$result = & mise exec leohub:digest@1.1.0 -- $digestCommand $Path
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$report = $result | ConvertFrom-Json
if ($report.digest -ne $ExpectedDigest) {
    [Console]::Error.WriteLine("$($report.algorithm) mismatch: $Path")
    exit 1
}
Write-Output "Verified $Path ($($report.algorithm))"
