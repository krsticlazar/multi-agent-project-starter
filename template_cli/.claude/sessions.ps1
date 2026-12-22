# Opens the four role sessions in .runtime/sessions.json as tabs in one Windows Terminal window,
# or in separate PowerShell windows when wt.exe is missing.
# Default (START_AGENTS.cmd): resumes each recorded session with no prompt. It never creates a session.
# -Create (Bootstrap only): allocate and prompt only roles without an ID.
param(
    [switch]$Create,
    [ValidateSet('Director','Planner','Orchestrator','Reviewer')][string]$Role,
    [string]$Transcript,
    [ValidateRange(1,300)][int]$TimeoutSeconds = 90
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$runtime = Join-Path $root '.runtime'
$registry = Join-Path $runtime 'sessions.json'
$config = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
$projects = [IO.Path]::GetFullPath((Join-Path $config 'projects'))
if ($Transcript -and (!$Role -or $Create)) { throw 'Use -Transcript only to resume a single verified legacy role.' }

function Test-Transcript($path, $id) {
    if ($path -isnot [string] -or ![IO.File]::Exists($path)) { return $false }
    $file = [IO.FileInfo]::new($path)
    $file.FullName -eq $path -and $file.Name -eq "$id.jsonl" -and
        $file.Directory.Parent.FullName -eq $projects -and $file.Length -gt 0
}

function Get-Receipt($session) {
    $path = Join-Path $runtime "$($session.id).ready.json"
    if (![IO.File]::Exists($path)) { return }
    # Allow the hook to atomically replace an earlier receipt during polling. A receipt in use counts as not ready yet.
    try { $stream = [IO.File]::Open($path, 'Open', 'Read', 'Read, Delete') } catch [IO.IOException] { return }
    $reader = [IO.StreamReader]::new($stream)
    try { $receipt = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
    if ($root -eq $receipt.root -and $session.name -ceq $receipt.name -and
        (Test-Transcript $receipt.transcript $session.id)) { return $receipt }
}

function Test-Running($path, $token) {
    # Only a wrapper holding the launch file for writing counts as live.
    if (!$token -or ![IO.File]::Exists($path)) { return $false }
    try {
        [IO.File]::Open($path, 'Open', 'Read', 'Read').Dispose()
        return $false
    } catch [IO.IOException] {
        if (($_.Exception.HResult -band 65535) -ne 32) { return $false }
    }
    $reader = [IO.StreamReader]::new([IO.File]::Open($path, 'Open', 'Read', 'ReadWrite'))
    try { $reader.ReadToEnd() -ceq $token } finally { $reader.Dispose() }
}

# Closing a window skips the wrapper's cleanup. Its record is stale only if that start was confirmed,
# nothing holds the file and no Claude process for the session remains.
function Test-Closed($path, $token, $id) {
    if (!$token) { return $false }
    try { $reader = [IO.StreamReader]::new([IO.File]::Open($path, 'Open', 'Read', 'None')) }
    catch [IO.IOException] { return $false }
    try { if ($reader.ReadToEnd() -cne $token) { return $false } } finally { $reader.Dispose() }
    !(Get-CimInstance Win32_Process | Where-Object CommandLine -match "--(resume|session-id) $id")
}

$lock = [IO.File]::Open((Join-Path $runtime 'sessions.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
try {
# Validate the complete input before allocating IDs or starting any role.
$raw = [IO.File]::ReadAllText($registry)
# Keep ISO timestamps in optional registry metadata as strings where the parser supports it.
$jsonOptions = @{}
if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind')) { $jsonOptions.DateKind = 'String' }
$record = $raw | ConvertFrom-Json @jsonOptions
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
    foreach ($key in 'isolatedBypass','unattendedMessaging','remoteControl') {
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
# A Store execution alias can resolve even when its app is unavailable.
$shell = 'powershell.exe'
$pwsh = Get-Command pwsh.exe -ErrorAction SilentlyContinue
if ($pwsh) {
    try {
        $major = & $pwsh.Source -NoProfile -NonInteractive -Command '$PSVersionTable.PSVersion.Major' 2>$null
        if ($LASTEXITCODE -eq 0 -and $major -eq '7') { $shell = $pwsh.Source }
    } catch { Write-Verbose "PowerShell 7 unavailable: $_" }
}
# Started from Bootstrap, the sessions would inherit its session variables through wt.exe and record the wrong permission mode.
# Its shell also turns off colors and Git prompts. Keep the owner's own values in a direct start.
if ($env:CLAUDECODE) { 'NO_COLOR', 'GIT_TERMINAL_PROMPT' | ForEach-Object { Remove-Item "Env:$_" -ErrorAction SilentlyContinue } }
'CLAUDECODE', 'CLAUDE_PID', 'CLAUDE_EFFORT', 'CLAUDE_CODE_ENTRYPOINT', 'CLAUDE_CODE_EXECPATH', 'CLAUDE_CODE_SESSION_ID', 'CLAUDE_CODE_SESSION_ATTENDED',
'CLAUDE_CODE_CHILD_SESSION', 'CLAUDE_CODE_CHILD_NOTES_DIR', 'CLAUDE_CODE_BRIDGE_SESSION_ID', 'CLAUDE_CODE_MESSAGING_SOCKET', 'CLAUDE_CODE_MESSAGING_TOKEN',
'CLAUDE_CODE_STARTER_READS_FOLDER_SETTINGS' |
    ForEach-Object { Remove-Item "Env:$_" -ErrorAction SilentlyContinue }

if ($Role) { $sessions = $sessions | Where-Object role -eq $Role }
$new = @($sessions | Where-Object { !$_.id })
if ($new.Count) {
    foreach ($s in $new) { $s | Add-Member -NotePropertyName id -NotePropertyValue ([guid]::NewGuid().ToString()) }
    $temp = "$registry.$([guid]::NewGuid()).tmp"
    try {
        [IO.File]::WriteAllText($temp, ($record | ConvertTo-Json -Depth 100))
        [IO.File]::Replace($temp, $registry, [NullString]::Value)
    } finally { [IO.File]::Delete($temp) }
}

$failed = 0
$pending = @{}
foreach ($s in $sessions) {
    $path = Join-Path $runtime "$($s.id).launch"
    $receipt = Get-Receipt $s
    if ([IO.File]::Exists($path) -and (Test-Closed $path $receipt.token $s.id)) { [IO.File]::Delete($path) }
    if ([IO.File]::Exists($path)) {
        if (Test-Running $path $receipt.token) { Write-Output "$($s.role) is already open." }
        else { Write-Output "$($s.role) has an unresolved launch. Check the window and $path before recovery."; $failed++ }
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
    # Ignore legacy advisor selections. Each inbound policy also suppresses inherited Advisor settings.
    $settings = 'no-advisor.json'
    if ([object]::Equals($s.unattendedMessaging, $true)) { $settings = "unattended-$settings" }
    $arguments = @('--model', $s.model, '--effort', $s.effort, '--permission-mode', $mode, '--settings', ".claude/$settings")
    # Name it explicitly, so the optional value cannot consume another argument.
    if ($s.role -ceq 'Director' -and [object]::Equals($s.remoteControl, $true)) { $arguments = @('--remote-control', $s.name) + $arguments }
    $history = $receipt.transcript
    if ($s -in $new) {
        $arguments = @('--session-id', $s.id, '-n', $s.name) + $arguments
        $arguments += "You are the $($s.role). Read docs/roles/$($s.role.ToLowerInvariant()).md, then reply with one word: ready."
    } else {
        if ($Transcript -and ![IO.File]::Exists((Join-Path $runtime "$($s.id).ready.json"))) { $history = $Transcript }
        if (!(Test-Transcript $history $s.id) -or ($Transcript -and $history -ne $Transcript)) {
            Write-Output "$($s.role) has no verified transcript for this project. Check the role before recovery."
            $failed++; continue
        }
        $arguments = @('--resume', $s.id) + $arguments
    }
    # Start-Process joins its arguments. Transport one data token through either terminal.
    $token = [guid]::NewGuid().ToString()
    $json = @{arguments=$arguments; token=$token; root=$root; name=$s.name; transcript=$history} | ConvertTo-Json -Compress
    $data = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))
    $options = "-NoProfile -NoExit -ExecutionPolicy Bypass -File .claude/role.ps1 $data"
    # Reserve before dispatch. Even a terminal that opens after the deadline cannot race a retry.
    $writer = [IO.StreamWriter]::new([IO.File]::Open($path, 'CreateNew', 'Write', 'None'))
    try { $writer.Write($token) } finally { $writer.Dispose() }
    if ($wt) {
        # A named window is reused, so a recovered role returns as a tab next to the others.
        Start-Process wt.exe -WorkingDirectory $root -ArgumentList "-w $slug-agents new-tab --title $($s.role) --suppressApplicationTitle -d . `"$shell`" $options"
        # Tabs opened at the same moment land in random order. Give each one a few seconds to appear first.
        for ($i = 0; $i -lt 50 -and !(Test-Running $path $token); $i++) { Start-Sleep -Milliseconds 100 }
    } else {
        Start-Process $shell -WorkingDirectory $root -ArgumentList $options
    }
    $pending[$s.id] = $token
    Write-Output "Requested $($s.role)."
}

$opened = $pending.Count
$timer = [Diagnostics.Stopwatch]::StartNew()
while ($pending.Count) {
    foreach ($s in $sessions) {
        $token = $pending[$s.id]
        if (!$token) { continue }
        $path = Join-Path $runtime "$($s.id).launch"
        if ($token -ceq (Get-Receipt $s).token -and (Test-Running $path $token)) {
            Write-Output "$($s.role) started as $($s.name), session $($s.id)."
        } elseif ($timer.Elapsed.TotalSeconds -ge $TimeoutSeconds -or ![IO.File]::Exists($path)) {
            Write-Output "$($s.role) did not confirm startup. Check the window before recovery."
            $failed++
        } else { continue }
        $pending.Remove($s.id)
    }
    if ($pending.Count) { Start-Sleep -Milliseconds 250 }
}
# The owner talks to the Director, which is the first tab.
if ($wt -and !$Role -and $opened -eq 4) { Start-Process wt.exe -WorkingDirectory $root -ArgumentList "-w $slug-agents focus-tab --target 0" }
} finally { $lock.Dispose() }
exit $failed
