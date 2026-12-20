# Opens the four role sessions in .runtime/sessions.json, each in its own Windows Terminal window,
# or in a PowerShell window when wt.exe is missing.
# Default (START_AGENTS.cmd): resumes each recorded session with no prompt. It never creates a session.
# -Create (Bootstrap only): gives each role without an ID a new one and starts the sessions that do not exist yet with their role prompt.
param([switch]$Create)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$registry = Join-Path $root '.runtime\sessions.json'
$config = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
# Validate the complete input before allocating IDs or starting any role.
$raw = Get-Content -Raw -LiteralPath $registry
$record = $raw | ConvertFrom-Json
$sessions = $record.sessions
$roles = 'Director', 'Planner', 'Orchestrator', 'Reviewer'
if ($raw -notmatch '^\s*\{' -or $sessions -isnot [array] -or $sessions.Count -ne 4) {
    throw 'Expected a registry object with four sessions.'
}
$seen = @{}
$slug = $null
foreach ($s in $sessions) {
    if ($s -isnot [pscustomobject]) { throw 'Expected a session object.' }
    foreach ($key in 'role','name','model','effort','permissionMode') {
        if ($s.$key -isnot [string]) { throw "Missing or invalid $key." }
    }
    if ($s.role -cnotin $roles -or $seen.ContainsKey($s.role)) { throw 'Unexpected or repeated role.' }
    $seen[$s.role] = $true
    $suffix = $s.role.ToLowerInvariant()
    if ($s.name -cnotmatch "\A([a-z0-9]+(?:-[a-z0-9]+)*)-$suffix\z") { throw "Invalid $suffix name." }
    if ($slug -and $slug -cne $Matches[1]) { throw 'Project names differ.' }
    $slug = $Matches[1]
    if ($s.model -cnotin 'sonnet','opus','haiku','fable' -or $s.effort -cnotin 'low','medium','high','xhigh','max') {
        throw "Invalid $suffix model or effort."
    }
    $allowed = switch ($s.role) {
        Planner { 'plan' }
        Reviewer { 'plan','default','bypassPermissions' } # Legacy values are forced to plan.
        default { 'default','bypassPermissions' }
    }
    if ($s.permissionMode -cnotin $allowed) { throw "Invalid $suffix permission mode." }
    foreach ($key in 'isolatedBypass','unattendedMessaging') {
        if ($s.PSObject.Properties[$key] -and $s.$key -isnot [bool]) { throw "Invalid $key." }
    }
    if ($s.PSObject.Properties['advisor'] -and ![object]::Equals($s.advisor, 'opus')) { throw 'Invalid advisor.' }
    if ($Create -and !$s.PSObject.Properties['id']) { continue }
    $guid = [guid]::Empty
    if ($s.id -isnot [string] -or ![guid]::TryParseExact($s.id, 'D', [ref]$guid) -or
        $guid -eq [guid]::Empty -or $s.id -ne $guid.ToString() -or $seen.ContainsKey($s.id)) {
        throw "Missing, invalid or repeated $suffix ID."
    }
    $seen[$s.id] = $true
}
$wt = Get-Command wt.exe -ErrorAction SilentlyContinue
# Started from Bootstrap, the sessions would inherit its session variables through wt.exe and record the wrong permission mode.
'CLAUDECODE', 'CLAUDE_PID', 'CLAUDE_EFFORT', 'CLAUDE_CODE_ENTRYPOINT', 'CLAUDE_CODE_EXECPATH', 'CLAUDE_CODE_SESSION_ID', 'CLAUDE_CODE_SESSION_ATTENDED',
'CLAUDE_CODE_CHILD_SESSION', 'CLAUDE_CODE_CHILD_NOTES_DIR', 'CLAUDE_CODE_BRIDGE_SESSION_ID', 'CLAUDE_CODE_MESSAGING_SOCKET', 'CLAUDE_CODE_MESSAGING_TOKEN' |
    ForEach-Object { Remove-Item "Env:$_" -ErrorAction SilentlyContinue }

function Test-Transcript($id) { [bool](Get-ChildItem -Path (Join-Path $config "projects\*\$id.jsonl") -ErrorAction SilentlyContinue) }
# Any process with the ID in its command line counts, so node.exe from an npm install is found too. This script's own process is left out.
function Test-Open($id) { [bool](Get-CimInstance Win32_Process -Filter "ProcessId <> $PID AND CommandLine LIKE '%$id%'") }

if ($Create) {
    foreach ($s in $sessions) { if (-not $s.id) { $s | Add-Member -NotePropertyName id -NotePropertyValue ([guid]::NewGuid().ToString()) -Force } }
    [IO.File]::WriteAllText($registry, ($record | ConvertTo-Json -Depth 100))
}

$failed = 0
$started = @()
foreach ($s in $sessions) {
    if (Test-Open $s.id) {
        if ($Create -and -not (Test-Transcript $s.id)) { Write-Output "$($s.role) is open but has not started. Close its window and run again."; $failed++ }
        else { Write-Output "$($s.role) is already open." }
        continue
    }
    # Only JSON true opts in. PowerShell would also treat a nonempty string like "false" as true.
    $mode = 'plan'
    if ($s.role -cin 'Director', 'Orchestrator') {
        $mode = 'default'
        if ([object]::Equals($s.permissionMode, 'bypassPermissions') -and [object]::Equals($s.isolatedBypass, $true)) {
            $mode = 'bypassPermissions'
        }
    }
    # Only the last --settings counts, so each file covers both inbound messages and advisor policy.
    $settings = if ($s.advisor) { 'messaging.json' } else { 'no-advisor.json' }
    if ([object]::Equals($s.unattendedMessaging, $true)) { $settings = "unattended-$settings" }
    $arguments = @('--model', $s.model, '--effort', $s.effort, '--permission-mode', $mode, '--settings', ".claude/$settings")
    if ($s.advisor) { $arguments += @('--advisor', $s.advisor) }
    if ($Create) {
        if (Test-Transcript $s.id) { Write-Output "$($s.role) already exists."; continue }
        $arguments = @('--session-id', $s.id, '-n', $s.name) + $arguments
        $arguments += "You are the $($s.role). Read docs/roles/$($s.role.ToLowerInvariant()).md, then reply with one word: ready."
        $started += $s
    } elseif (Test-Transcript $s.id) {
        $arguments = @('--resume', $s.id) + $arguments
    } else {
        Write-Output "$($s.role): session $($s.id) was not found. Nothing was opened for it."; $failed++; continue
    }
    # Start-Process joins its arguments. Transport one data token through either terminal.
    $json = ConvertTo-Json -Compress -InputObject $arguments
    $data = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))
    $options = "-NoProfile -NoExit -ExecutionPolicy Bypass -File .claude/role.ps1 $data"
    if ($wt) {
        Start-Process wt.exe -WorkingDirectory $root -ArgumentList "-w new --title $($s.role) --suppressApplicationTitle -d . powershell.exe $options"
    } else {
        Start-Process powershell.exe -WorkingDirectory $root -ArgumentList $options
    }
    Write-Output "Opened $($s.role)."
}

# A new session writes its transcript once it has taken the role prompt.
foreach ($s in $started) {
    $deadline = (Get-Date).AddSeconds(90)
    while (-not (Test-Transcript $s.id) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 2 }
    if (Test-Transcript $s.id) { Write-Output "$($s.role) started as $($s.name), session $($s.id)." }
    else { Write-Output "$($s.role) did not start."; $failed++ }
}
exit $failed
