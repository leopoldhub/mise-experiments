param([ValidateSet('apply')][string]$Action = 'apply')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'tomcat.ps1')
. (Join-Path $PSScriptRoot 'java-options.ps1')

function Assert-NoLink([IO.FileSystemInfo]$Item) {
    if ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Refusing to reset or write through a link in the SSL directory: $($Item.FullName)"
    }
}

function Assert-PlainTree([string]$Path) {
    foreach ($item in (Get-ChildItem -LiteralPath $Path -Force)) {
        Assert-NoLink $item
        if ($item.PSIsContainer) { Assert-PlainTree $item.FullName }
    }
}

function Set-PrivateDirectory([string]$Path) {
    $user = [Security.Principal.WindowsIdentity]::GetCurrent().User
    $acl = Get-Acl -LiteralPath $Path
    if ($acl.GetOwner([Security.Principal.SecurityIdentifier]) -ne $user) {
        throw "The enrolled user must own $Path before it can hold a trusted CA private key"
    }
    $previous = $acl.Sddl
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($rule in @($acl.Access)) { [void]$acl.RemoveAccessRuleSpecific($rule) }
    foreach ($sid in @($user, [Security.Principal.SecurityIdentifier]::new('S-1-5-18'), [Security.Principal.SecurityIdentifier]::new('S-1-5-32-544'))) {
        $rule = [Security.AccessControl.FileSystemAccessRule]::new($sid, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')
        $acl.AddAccessRule($rule)
    }
    if ($acl.Sddl -cne $previous) { Set-Acl -LiteralPath $Path -AclObject $acl }
}

$dir = 'C:\SSL'
$marker = Join-Path $dir '.generated'
$lock = [Threading.Mutex]::new($false, 'Local\LeoHub.DevelopmentHttps')
$held = $false
try {
    try { $held = $lock.WaitOne([TimeSpan]::FromMinutes(5)) }
    catch [Threading.AbandonedMutexException] { $held = $true }
    if (-not $held) { throw 'Timed out waiting for HTTPS setup' }
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    Assert-NoLink (Get-Item -Force -LiteralPath $dir)
    Set-PrivateDirectory $dir
    Assert-PlainTree $dir
    if (-not [IO.File]::Exists($marker)) {
        Get-ChildItem -LiteralPath $dir -Force | Remove-Item -Force -Recurse
    }
    & java (Join-Path $PSScriptRoot 'HttpsMaterials.java') $dir
    if ($LASTEXITCODE) { throw 'Could not prepare HTTPS certificates and keystores' }
    if (-not [IO.File]::Exists($marker)) { [IO.File]::WriteAllText($marker, '') }

    $pem = [IO.File]::ReadAllText((Join-Path $dir 'rootCA.pem'))
    $der = [Convert]::FromBase64String($pem.Replace('-----BEGIN CERTIFICATE-----', '').Replace('-----END CERTIFICATE-----', ''))
    $ca = [Security.Cryptography.X509Certificates.X509Certificate2]::new($der)
    $store = [Security.Cryptography.X509Certificates.X509Store]::new('Root', 'CurrentUser')
    try {
        $store.Open('ReadWrite')
        if (-not $store.Certificates.Find('FindByThumbprint', $ca.Thumbprint, $false).Count) { $store.Add($ca) }
    } finally { $store.Close(); $ca.Dispose() }
    $old = [Environment]::GetEnvironmentVariable('JAVA_TOOL_OPTIONS', 'User')
    $value = Merge-JavaTrustOptions $old
    if ($value -cne $old) { [Environment]::SetEnvironmentVariable('JAVA_TOOL_OPTIONS', $value, 'User') }
    foreach ($xml in (Get-TomcatConfigs)) { Set-TomcatConnectors $xml }
} finally {
    if ($held) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
