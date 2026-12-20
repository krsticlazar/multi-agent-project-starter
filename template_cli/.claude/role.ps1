# Keep Claude arguments out of PowerShell source and Terminal command syntax.
param([Parameter(Mandatory)][string]$Data)
$ErrorActionPreference = 'Stop'
$launch = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Data)) | ConvertFrom-Json
$arguments = $launch.arguments
$root = Split-Path -Parent $PSScriptRoot
if ($launch.root -ne $root) { throw 'Wrong project window.' }
Set-Location -LiteralPath $root
$path = Join-Path $root ".runtime\$($arguments[1]).launch"
$lease = [IO.File]::Open($path, 'Open', 'ReadWrite', 'Read')
try {
    $reader = [IO.StreamReader]::new($lease)
    if ($reader.ReadToEnd() -cne $launch.token) { throw 'Expired role launch.' }
    $env:STARTER_LAUNCH = $Data
    & claude @arguments
} finally {
    Remove-Item Env:STARTER_LAUNCH -ErrorAction SilentlyContinue
    $lease.Dispose()
}
# A crash leaves the reservation for the owner to check before retrying.
[IO.File]::Delete($path)
