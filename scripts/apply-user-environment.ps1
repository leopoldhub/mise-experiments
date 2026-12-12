$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$variables = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $root 'user-environment.json') | ConvertFrom-Json
$scope = [EnvironmentVariableTarget]::User

foreach ($variable in $variables.PSObject.Properties) {
    $current = [Environment]::GetEnvironmentVariable($variable.Name, $scope)
    if (-not [string]::Equals($current, $variable.Value, [StringComparison]::Ordinal)) {
        [Environment]::SetEnvironmentVariable($variable.Name, $variable.Value, $scope)
    }
}
