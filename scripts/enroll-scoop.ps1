$ErrorActionPreference = 'Stop'
$repo = 'https://github.com/leopoldhub/mise-experiments.git'

if (-not (Get-Command scoop.ps1 -ErrorAction SilentlyContinue)) {
    # Use a fixed revision of the official Scoop installer for this experiment.
    $url = 'https://raw.githubusercontent.com/ScoopInstaller/Install/e983215f03f87e63e341337fe106fb5fc9c35bd1/install.ps1'
    $installer = [ScriptBlock]::Create((Invoke-RestMethod $url))
    & $installer
}

$buckets = @(scoop.ps1 bucket list)
if ($LASTEXITCODE -notin 0, 2) { throw 'Could not list Scoop buckets' }
$company = $buckets | Where-Object Name -eq 'company'
if ($company) {
    if ($company.Source -ne $repo) { throw "The company bucket already points to $($company.Source)" }
} else {
    scoop.ps1 bucket add company $repo
    if ($LASTEXITCODE -ne 0) { throw 'Could not register the company Scoop bucket' }
}
