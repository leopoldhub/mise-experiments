# Read the raw account value; the process PATH also contains machine and shell entries.
function Add-ShimsToUserPath($key, [string]$shims) {
    $path = $key.GetValue('Path', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $kind = if ($null -eq $path) { [Microsoft.Win32.RegistryValueKind]::ExpandString } else { $key.GetValueKind('Path') }
    if ($kind -notin 'String', 'ExpandString') { throw 'Unexpected registry type for user Path.' }
    foreach ($entry in ([string]$path -split ';')) {
        $directory = $entry.Trim().Trim('"')
        if ($kind -eq 'ExpandString') { $directory = [Environment]::ExpandEnvironmentVariables($directory) }
        if ($directory.Replace('/', '\').TrimEnd('\') -ieq $shims.Replace('/', '\').TrimEnd('\')) { return $false }
    }
    $updated = if ($path) { "$shims;$path" } else { $shims }
    $key.SetValue('Path', $updated, $kind)
    return $true
}

if ($MyInvocation.InvocationName -eq '.') { return }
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

# Read mise's effective directory (including shims_dir, MISE_SHIMS_DIR and MISE_DATA_DIR).
# Windows PowerShell otherwise decodes native UTF-8 output using the console code page.
$encoding = [Console]::OutputEncoding
try {
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    $report = & mise.exe doctor --json
} finally {
    [Console]::OutputEncoding = $encoding
}
$shims = (($report -join "`n") | ConvertFrom-Json).dirs.shims
if (-not $shims -or -not [IO.Path]::IsPathRooted($shims) -or $shims.Contains(';')) {
    throw 'mise doctor did not return a usable shims directory.'
}

# Only serialize the account Path read/modify/write across LeoHub syncs.
$lock = [Threading.Mutex]::new($false, 'Local\LeoHub.UserPath')
$held = $false
try {
    try { $held = $lock.WaitOne([TimeSpan]::FromSeconds(30)) }
    catch [Threading.AbandonedMutexException] { $held = $true }
    if (-not $held) { throw 'Timed out updating the user Path.' }
    $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
    try { $changed = Add-ShimsToUserPath $key $shims } finally { $key.Dispose() }
} finally {
    if ($held) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
if (-not $changed) { return }

# Notify Explorer so applications launched from Start inherit the new account environment.
Add-Type -Namespace LeoHub -Name EnvironmentChange -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern System.IntPtr SendMessageTimeout(System.IntPtr window, uint message, System.UIntPtr wParam,
    string lParam, uint flags, uint timeout, out System.UIntPtr result);
'@
$result = [UIntPtr]::Zero
[void][LeoHub.EnvironmentChange]::SendMessageTimeout([IntPtr]0xffff, 0x001a, [UIntPtr]::Zero, 'Environment', 2, 1000, [ref]$result)
