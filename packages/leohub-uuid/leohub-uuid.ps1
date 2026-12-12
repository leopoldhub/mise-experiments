[CmdletBinding()]
param(
    [ValidateRange(1, 2147483647)]
    [int]$Count = 1
)

for ($i = 0; $i -lt $Count; $i++) {
    [Guid]::NewGuid().ToString('D')
}
