# Keep Claude arguments out of PowerShell source and Terminal command syntax.
param([Parameter(Mandatory)][string]$Data)
$ErrorActionPreference = 'Stop'
$arguments = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Data)) | ConvertFrom-Json
& claude @arguments
