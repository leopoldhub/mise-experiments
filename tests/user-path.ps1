# No writes to the account environment. Exercise the same registry-key interface in memory.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../scripts/apply-user-environment.ps1')
class TestPathKey {
    [object]$Value
    [Microsoft.Win32.RegistryValueKind]$Kind
    [int]$Writes
    [object] GetValue($name, $fallback, $options) {
        if ($name -ne 'Path' -or $options -ne 'DoNotExpandEnvironmentNames') { throw 'Expected raw user Path' }
        return $this.Value
    }
    [Microsoft.Win32.RegistryValueKind] GetValueKind($name) { return $this.Kind }
    [void] SetValue($name, $value, $kind) {
        $this.Value = $value
        $this.Kind = $kind
        $this.Writes++
    }
}
$key = [TestPathKey]::new()
$shims = 'C:\mise test\shims'
if (-not (Add-ShimsToUserPath $key $shims) -or $key.Value -cne $shims -or $key.Kind -ne 'ExpandString') { throw 'Missing Path setup failed' }
$env:LEOHUB_PATH_TEST = 'C:\mise test'
foreach ($kind in 'ExpandString', 'String') {
    $key.Kind = $kind
    $original = ('%SystemRoot%\bin;' * 500) + 'C:\last'
    $key.Value = $original
    if (-not (Add-ShimsToUserPath $key $shims)) { throw 'Missing shims not added' }
    if ($key.Value -cne "$shims;$original" -or $key.Kind -ne $kind) { throw 'Changed or truncated unrelated entries' }
    $writes = $key.Writes
    if ((Add-ShimsToUserPath $key $shims) -or $writes -ne $key.Writes) { throw 'Repeated sync wrote to Path' }
}
$key.Kind = 'ExpandString'
$key.Value = 'C:\other;"%LEOHUB_PATH_TEST%/SHIMS/"'
if (Add-ShimsToUserPath $key $shims) { throw 'Duplicated expandable shim path' }
'User Path tests passed.'
