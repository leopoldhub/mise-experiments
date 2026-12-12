param([Parameter(Mandatory, Position = 0)][string]$Path)
$ErrorActionPreference = 'Stop'
& mise exec node@26 -- node (Join-Path $PSScriptRoot 'digest.js') $Path
exit $LASTEXITCODE
