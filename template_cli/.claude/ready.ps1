# SessionStart can precede the first transcript write. The launcher checks both.
if (!$env:STARTER_LAUNCH) { return }
$ErrorActionPreference = 'Stop'
$launch = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($env:STARTER_LAUNCH)) | ConvertFrom-Json
$root = Split-Path -Parent $PSScriptRoot
$id = $launch.arguments[1]
$source = if ($launch.arguments[0] -eq '--resume') { 'resume' } else { 'startup' }
# Read hook bytes as UTF-8 even on Windows PowerShell with a legacy console code page.
$reader = [IO.StreamReader]::new([Console]::OpenStandardInput(), [Text.Encoding]::UTF8)
try { $event = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
if ($event.hook_event_name -cne 'SessionStart' -or $event.source -cne $source -or
    $event.session_id -ne $id -or $root -ne $launch.root -or [IO.Path]::GetFullPath($event.cwd) -ne $root) { return }
$path = [IO.Path]::GetFullPath($event.transcript_path)
if ([IO.Path]::GetFileName($path) -ne "$id.jsonl" -or ($launch.transcript -and $launch.transcript -ne $path)) { return }
$receipt = Join-Path $root ".runtime\$id.ready.json"
$json = @{root=$root; name=$launch.name; token=$launch.token; transcript=$path} | ConvertTo-Json
$temp = "$receipt.$($launch.token).tmp"
try {
    [IO.File]::WriteAllText($temp, $json)
    if ([IO.File]::Exists($receipt)) { [IO.File]::Replace($temp, $receipt, [NullString]::Value) }
    else { [IO.File]::Move($temp, $receipt) }
} finally {
    [IO.File]::Delete($temp)
}
