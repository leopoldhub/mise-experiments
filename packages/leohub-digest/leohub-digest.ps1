param([Parameter(Mandatory, Position = 0)][string]$Path)
$ErrorActionPreference = 'Stop'
& leohub-node26 (Join-Path $PSScriptRoot 'digest.js') $Path
exit $LASTEXITCODE
