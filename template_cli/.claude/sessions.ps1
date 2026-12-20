# Opens the four role sessions in .runtime/sessions.json, each in its own Windows Terminal window,
# or in a PowerShell window when wt.exe is missing.
# Default (START_AGENTS.cmd): resumes each recorded session with no prompt. It never creates a session.
# -Create (Bootstrap only): gives each role without an ID a new one and starts the sessions that do not exist yet with their role prompt.
param([switch]$Create)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$registry = Join-Path $root '.runtime\sessions.json'
$config = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
$record = Get-Content -Raw -LiteralPath $registry | ConvertFrom-Json
$sessions = $record.sessions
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
    if (-not $s.id) { Write-Output "$($s.role): no session ID in the registry. Run Bootstrap."; $failed++; continue }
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
    $flags = "--model $($s.model) --effort $($s.effort) --permission-mode $mode --settings .claude/$settings"
    if ($s.advisor) { $flags += " --advisor $($s.advisor)" }
    $prompt = $null
    if ($Create) {
        if (Test-Transcript $s.id) { Write-Output "$($s.role) already exists."; continue }
        $command = "claude --session-id $($s.id) -n $($s.name) $flags"
        $prompt = "You are the $($s.role). Read docs/roles/$($s.role.ToLower()).md, then reply with one word: ready."
        $started += $s
    } elseif (Test-Transcript $s.id) {
        $command = "claude --resume $($s.id) $flags"
    } else {
        Write-Output "$($s.role): session $($s.id) was not found. Nothing was opened for it."; $failed++; continue
    }
    # wt treats ';' as a command separator, so names, flags and prompts stay free of it.
    if ($wt) {
        if ($prompt) { $command += " `"$prompt`"" }
        Start-Process wt.exe -WorkingDirectory $root -ArgumentList "-w new --title $($s.role) --suppressApplicationTitle -d . $command"
    } else {
        if ($prompt) { $command += " '$prompt'" }
        Start-Process powershell -WorkingDirectory $root -ArgumentList "-NoExit -Command $command"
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
