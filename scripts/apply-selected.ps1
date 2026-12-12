$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$catalog = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $root 'artifacts/catalog.json') | ConvertFrom-Json
$output = & mise ls --global --current --json
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$selected = ($output -join "`n") | ConvertFrom-Json

foreach ($package in $catalog.PSObject.Properties) {
    $name = $package.Name
    $tool = $selected.PSObject.Properties["antenia:$name"]
    if (-not $tool) { continue }
    foreach ($entry in $tool.Value) {
        $release = $package.Value.releases | Where-Object { $_.version -eq $entry.version }
        if ($release.winget) {
            if (@($tool.Value).Count -gt 1) { throw "Select one version of WinGet package antenia:$name" }
            $target = if ($release.winget_version) { $release.winget_version } else { $release.version }
            $source = if ($release.winget_source) { $release.winget_source } else { 'winget' }
            $scope = if ($release.winget_scope) { $release.winget_scope } else { 'user' }
            $options = if ($release.winget_options) { $release.winget_options | ConvertTo-Json -Depth 4 -Compress } else { '{}' }
            & (Join-Path $PSScriptRoot 'winget-app.ps1') -Id $release.winget -Version $target -Source $source -Scope $scope -OptionsJson $options -InstallPath $entry.install_path
            continue
        }
        if ($release.apply -ne 'sync') { continue }
        if (@($tool.Value).Count -gt 1) { throw "Select one version of configuration package antenia:$name" }
        if (-not $entry.installed) { throw "Configured package antenia:$name@$($entry.version) is missing" }
        $launcher = Join-Path $entry.install_path "bin/leohub-$name.cmd"
        & $launcher apply
        if ($LASTEXITCODE -ne 0) { throw "antenia:$name@$($entry.version) apply failed (exit $LASTEXITCODE)" }
    }
}
