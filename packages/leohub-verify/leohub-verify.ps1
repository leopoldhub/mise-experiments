param(
    [Parameter(Mandatory, Position = 0)][string]$Path,
    [Parameter(Mandatory, Position = 1)][string]$ExpectedDigest
)

$ErrorActionPreference = 'Stop'
$result = & leohub-digest $Path
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$report = $result | ConvertFrom-Json
if ($report.digest -ne $ExpectedDigest) {
    [Console]::Error.WriteLine("$($report.algorithm) mismatch: $Path")
    exit 1
}
Write-Output "Verified $Path ($($report.algorithm))"
