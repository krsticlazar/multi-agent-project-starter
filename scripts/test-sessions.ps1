# Offline launcher checks. Never invoke a terminal, provider or real transcript store.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ("starter sessions " + [char]0x17D + [guid]::NewGuid())
$launcher = Join-Path $root '.claude\sessions.ps1'
$registry = Join-Path $root '.runtime\sessions.json'
$env:CLAUDE_CONFIG_DIR = Join-Path $root 'fake home'
$project = Join-Path $env:CLAUDE_CONFIG_DIR 'projects\test'
$launches = New-Object Collections.ArrayList
$leases = @{}
$failId = $null
function Close-Role($id) {
    $leases[$id].Dispose()
    $leases.Remove($id)
    [IO.File]::Delete((Join-Path $root ".runtime\$id.launch"))
}
$preferred = (Get-Command pwsh.exe -ErrorAction Stop).Source
$expectedShell = $preferred
$terminal = $true
$probe = 'available'
function Get-Command($Name) {
    if ($Name -eq 'wt.exe') { return $terminal }
    if ($Name -eq 'pwsh.exe') {
        if ($probe -eq 'missing') { return }
        if ($probe -eq 'dead') { return @{Source="$root\dead\pwsh.exe"} }
    }
    Microsoft.PowerShell.Core\Get-Command $Name
}
function Start-Process($FilePath, $WorkingDirectory, $ArgumentList) {
    if ($ArgumentList -ceq '-w sample-agents focus-tab --target 0') {
        if (!$terminal -or $launches.Count -ne 4) { throw 'Unexpected Director focus' }
        $focus.Count++
        return
    }
    if ($env:CLAUDECODE -or $env:NO_COLOR) { throw 'A role inherited the Bootstrap shell variables' }
    $launchIndex = $launches.Add($ArgumentList)
    if ($terminal) {
        $prefix = '-w sample-agents new-tab --title '
        if ($FilePath -ne 'wt.exe' -or !$ArgumentList.StartsWith($prefix) -or
            !$ArgumentList.Contains(' -d . "' + $expectedShell + '" -NoProfile ')) { throw "Wrong tab: $ArgumentList" }
    } elseif ($FilePath -ne $expectedShell) { throw "Wrong window shell: $FilePath" }
    if (($ArgumentList -join ' ') -notmatch ' -File \.claude[/\\]role\.ps1 ([A-Za-z0-9+/]+=*)$') {
        throw 'Expected a fixed role script and encoded arguments'
    }
    $data = $Matches[1]
    $ticket = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($data)) | ConvertFrom-Json
    $arguments = $ticket.arguments
    $launches[$launchIndex] = $arguments
    $id = $arguments[1]
    if ($terminal -and $ArgumentList -notlike ('*--title ' + $ticket.name.Substring('sample-'.Length) + ' *')) {
        throw 'Wrong role title'
    }
    # Claude Code shows its status icon in the tab title.
    if ($ArgumentList -like '*suppressApplicationTitle*') { throw 'The tab title must stay editable' }
    $path = Join-Path $project "$id.jsonl"
    $reservation = Join-Path $root ".runtime\$id.launch"
    if ($arguments[0] -ceq '--session-id') {
        [IO.File]::WriteAllText($path, '{}')
    }
    if ($failId -eq $id) {
        $leases[$id] = [IO.File]::Open($reservation, 'Open', 'ReadWrite', 'Read')
        return
    }
    $eventData = @{
        hook_event_name = 'SessionStart'
        source = if ($arguments[0] -eq '--session-id') { 'startup' } else { 'resume' }
        cwd = $root
        session_id = $id
        transcript_path = $path
    }
    $env:CLAUDE_PROJECT_DIR = $root
    # Run the selected shell, wrapper and configured hook. Only the fixture can resolve as claude.
    [IO.File]::WriteAllText("$root\event.json", ($eventData | ConvertTo-Json -Compress))
    $savedPath = $env:PATH
    try {
        $env:PATH = "$root;$env:SystemRoot\System32;$env:SystemRoot\System32\WindowsPowerShell\v1.0"
        $options = $ArgumentList.Substring($ArgumentList.IndexOf('-NoProfile')).Replace('-NoExit','-NonInteractive')
        [IO.File]::Delete("$root\modules.txt")
        $child = Microsoft.PowerShell.Management\Start-Process $expectedShell -ArgumentList $options -WorkingDirectory $root -WindowStyle Hidden -PassThru -Wait
        if ($child.ExitCode -or [IO.File]::Exists($reservation)) { throw 'Role wrapper failed' }
        if ([IO.File]::ReadAllText("$root\modules.txt") -ne 'True') { throw 'Hook loaded incompatible modules' }
        $actual = [IO.File]::ReadAllText("$root\args.txt").Trim()
        $expected = foreach ($arg in $arguments) { if ($arg.Contains(' ')) { '"' + $arg + '"' } else { $arg } }
        if ($actual -cne ($expected -join ' ')) { throw "Wrong Claude arguments: $actual" }
        if ([IO.File]::ReadAllText("$root\fullscreen.txt").Trim() -ne $fullscreen) { throw 'Wrong fullscreen mode' }
    } finally { $env:PATH = $savedPath }
    # The stand-in exited. Model a still-open window for the duplicate-launch checks.
    [IO.File]::WriteAllText($reservation, $ticket.token)
    $leases[$id] = [IO.File]::Open($reservation, 'Open', 'ReadWrite', 'Read')
}

function Assert-Rejected($label, $baseline, [scriptblock]$change, [bool]$create) {
    $record = $baseline | ConvertFrom-Json
    & $change $record
    $before = $record | ConvertTo-Json -Depth 100 -Compress
    [IO.File]::WriteAllText($registry, $before)
    $launches.Clear()
    $rejected = $false
    try {
        & $launcher -Create:$create -TimeoutSeconds 1
    } catch { $rejected = $true }
    if (!$rejected -or $launches.Count -ne 0 -or [IO.File]::ReadAllText($registry) -cne $before) {
        throw "Expected '$label' to fail before any write or launch (Create=$create)"
    }
}

try {
    [void][IO.Directory]::CreateDirectory($project)
    [void][IO.Directory]::CreateDirectory((Split-Path $registry))
    [void][IO.Directory]::CreateDirectory((Split-Path $launcher))
    foreach ($file in 'sessions.ps1','role.ps1','ready.ps1','trust.ps1','no-advisor.json','unattended-no-advisor.json') {
        Copy-Item -LiteralPath "$PSScriptRoot\..\template_windows_cli\.claude\$file" -Destination (Split-Path $launcher)
    }
    $config = Get-Content -Raw -LiteralPath "$PSScriptRoot\..\template_windows_cli\.claude\settings.json" | ConvertFrom-Json
    $hook = $config.hooks.SessionStart[0].hooks[0]
    # Inspect module resolution inside the hook process, after its actual command.
    $moduleCheck = '; $local = (Get-Module Microsoft.PowerShell.Utility).ModuleBase.StartsWith($PSHOME, [StringComparison]::OrdinalIgnoreCase)' +
        '; [IO.File]::WriteAllText((Join-Path $env:CLAUDE_PROJECT_DIR ''modules.txt''), $local.ToString())'
    $standIn = @(
        '@echo off'
        'if defined CLAUDECODE exit /b 1'
        'if defined CLAUDE_CODE_SESSION_ID exit /b 1'
        '>args.txt echo %*'
        '>fullscreen.txt echo %CLAUDE_CODE_NO_FLICKER%'
        ($hook.command + ' ' + ($hook.args[0..3] -join ' ') + ' "' + $hook.args[4] + $moduleCheck + '" < event.json')
    )
    [IO.File]::WriteAllLines("$root\claude.cmd", $standIn)
    [void][IO.Directory]::CreateDirectory("$root\dead")
    [IO.File]::WriteAllText("$root\dead\pwsh.exe", 'invalid executable')
    $roles = @('Director', 'Planner', 'Orchestrator', 'Reviewer')
    $sessions = foreach ($role in $roles) {
        [pscustomobject]@{
            role = $role
            name = 'sample-' + $role.ToLowerInvariant()
            model = 'sonnet'
            effort = 'medium'
            permissionMode = if ($role -eq 'Planner') { 'plan' } else { 'bypassPermissions' }
            isolatedBypass = $role -eq 'Director'
            unattendedMessaging = $role -eq 'Orchestrator'
        }
    }
    $sessions[0] | Add-Member -NotePropertyName advisor -NotePropertyValue 'opus'
    $sessions[0] | Add-Member -NotePropertyName remoteControl -NotePropertyValue $true
    $sessions[1].PSObject.Properties.Remove('isolatedBypass')
    $sessions[3].PSObject.Properties.Remove('unattendedMessaging')
    $timestamp = '2026-12-22T03:02:01.000+02:00'
    $beforeCreate = @{sessions=$sessions; note=[string][char]0x17D; created=$timestamp} | ConvertTo-Json -Depth 100
    [IO.File]::WriteAllText($registry, $beforeCreate)
    $exclusive = [IO.File]::Open((Join-Path $root '.runtime\sessions.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    try {
        $blocked = $false
        try { & $launcher -Create -TimeoutSeconds 1; $blocked = $LASTEXITCODE -ne 0 } catch { $blocked = $true }
        if (!$blocked -or $launches.Count -or [IO.File]::ReadAllText($registry) -cne $beforeCreate) {
            throw 'A concurrent start reached allocation or launch'
        }
    } finally { $exclusive.Dispose() }
    $env:CLAUDECODE = $env:CLAUDE_CODE_SESSION_ID = $env:NO_COLOR = '1'
    $env:CLAUDE_CODE_NO_FLICKER = $null
    $fullscreen = '1'
    foreach ($create in $true, $false) {
        if (!$create) {
            $probe = 'missing'
            $expectedShell = 'powershell.exe'
            $env:CLAUDE_CODE_NO_FLICKER = $fullscreen = '0'
        }
        $launches.Clear()
        $focus = @{Count=0}
        & $launcher -Create:$create -TimeoutSeconds 2
        if ($LASTEXITCODE -ne 0 -or $launches.Count -ne 4 -or $focus.Count -ne 1) { throw 'Expected four tabs and Director focus' }
        $raw = [IO.File]::ReadAllText($registry)
        $saved = $raw | ConvertFrom-Json
        if ($saved.note -cne [string][char]0x17D) { throw 'Lost UTF-8 registry data' }
        if ((Get-Command ConvertFrom-Json).Parameters.ContainsKey('DateKind') -and !$raw.Contains($timestamp)) {
            throw 'Changed registry timestamp'
        }
        if ($create) { $original = $saved.sessions.id -join ',' }
        if (($saved.sessions.id -join ',') -cne $original -or @($saved.sessions.id | Select-Object -Unique).Count -ne 4) {
            throw 'Expected four unique IDs with the existing ID preserved'
        }
        $operation = if ($create) { '--session-id' } else { '--resume' }
        for ($i = 0; $i -lt 4; $i++) {
            $mode = @('bypassPermissions','plan','default','plan')[$i]
            $policy = if ($i -eq 2) { 'accept' } else { 'refuse' }
            $arguments = $launches[$i]
            $command = $arguments -join ' '
            if ($saved.sessions[$i].role -cne $roles[$i] -or $saved.sessions[$i].name -cne $sessions[$i].name -or
                $arguments[0] -cne $operation -or $arguments[1] -cne $saved.sessions[$i].id) {
                throw "Wrong session identity for $($roles[$i])"
            }
            if ($create -and ($arguments[2] -cne '-n' -or $arguments[3] -cne $saved.sessions[$i].name -or
                $arguments[-1] -cne "You are the $($roles[$i]). Read docs/roles/$($roles[$i].ToLowerInvariant()).md, then reply with one word: ready.")) {
                throw "Wrong name or prompt for $($roles[$i])"
            }
            if (!$command.Contains($operation) -or $command -notmatch "--permission-mode $mode --settings (\S+)") {
                throw "Unexpected command $command"
            }
            $settings = Get-Content -Raw -LiteralPath (Join-Path $root $Matches[1]) | ConvertFrom-Json
            $remote = @($arguments | Where-Object { $_ -like '--remote-control*' }).Count
            if ($remote -ne [int]($i -eq 0) -or ($remote -and !$command.Contains(" --remote-control $($saved.sessions[0].name) --model "))) {
                throw "Expected Remote Control for the Director alone, not $command"
            }
            if ($settings.crossSessionInbound -ne $policy) { throw "Wrong inbound policy for $($roles[$i])" }
            if ($command -match '--advisor' -or $settings.env.CLAUDE_CODE_DISABLE_ADVISOR_TOOL -ne '1') {
                throw 'Expected Advisor suppression even with a legacy registry'
            }
        }
        $launches.Clear()
        & $launcher -TimeoutSeconds 1
        if ($LASTEXITCODE -ne 0 -or $launches.Count) { throw 'Duplicate launch while roles are open' }
        # The other launcher version must recognize the same four live writers and UTF-8 receipts.
        $other = if ($PSVersionTable.PSVersion.Major -eq 7) { 'powershell.exe' } else { $preferred }
        $env:TEST_LAUNCHER = $launcher
        $lines = & $other -NoProfile -ExecutionPolicy Bypass -Command 'function Start-Process { throw 1 }; & $env:TEST_LAUNCHER; exit $LASTEXITCODE'
        if ($LASTEXITCODE -or @($lines -match 'is already open').Count -ne 4) { throw 'Cross-version receipt check failed' }
        foreach ($id in @($leases.Keys)) { Close-Role $id }
    }
    $terminal = $false
    foreach ($probe in 'dead','available') {
        $expectedShell = if ($probe -eq 'dead') { 'powershell.exe' } else { $preferred }
        $launches.Clear()
        & $launcher -Role Director -TimeoutSeconds 2
        if ($LASTEXITCODE -or $launches.Count -ne 1) { throw "Window launch failed: $probe" }
        Close-Role $saved.sessions[0].id
    }
    $launches.Clear()

    # Without the opt-in the Director starts locally.
    $withRemote = [IO.File]::ReadAllText($registry)
    $saved.sessions[0].PSObject.Properties.Remove('remoteControl')
    [IO.File]::WriteAllText($registry, ($saved | ConvertTo-Json -Depth 100))
    & $launcher -Role Director -TimeoutSeconds 2
    if ($LASTEXITCODE -or $launches.Count -ne 1 -or $launches[0] -contains '--remote-control') {
        throw 'Expected a Director without Remote Control'
    }
    Close-Role $saved.sessions[0].id
    [IO.File]::WriteAllText($registry, $withRemote)
    $launches.Clear()

    # A receipt that another process holds must not stop the launcher.
    & $launcher -Role Planner -TimeoutSeconds 2
    $busy = [IO.File]::Open((Join-Path $root ".runtime\$($saved.sessions[1].id).ready.json"), 'Open', 'Read', 'None')
    try { & $launcher -Role Planner -TimeoutSeconds 1 } finally { $busy.Dispose() }
    if ($LASTEXITCODE -ne 1 -or $launches.Count -ne 1) { throw 'Expected a busy receipt to stay unresolved' }
    Close-Role $saved.sessions[1].id
    $launches.Clear()

    # A closed window leaves the launch file behind. A confirmed start without a process can be reopened.
    & $launcher -Role Planner -TimeoutSeconds 2
    $leases[$saved.sessions[1].id].Dispose()
    & $launcher -Role Planner -TimeoutSeconds 2
    if ($LASTEXITCODE -or $launches.Count -ne 2) { throw 'Expected a closed window to reopen' }
    Close-Role $saved.sessions[1].id
    $launches.Clear()

    # Existing transcripts and previous acknowledgements cannot prove a new launch.
    $failId = $saved.sessions[1].id
    & $launcher -Role Planner -TimeoutSeconds 1
    if ($LASTEXITCODE -eq 0 -or $launches.Count -ne 1) { throw 'Failed resume reported success' }
    & $launcher -Role Planner -TimeoutSeconds 1
    if ($LASTEXITCODE -eq 0 -or $launches.Count -ne 1) { throw 'Unresolved launch was retried' }
    Close-Role $failId
    $failId = $null
    $launches.Clear()
    & $launcher -Role Planner -TimeoutSeconds 2
    if ($LASTEXITCODE -or $launches.Count -ne 1 -or $launches[0][1] -ne $saved.sessions[1].id) {
        throw 'Expected recovery of the Planner alone'
    }
    Close-Role $saved.sessions[1].id
    # A legacy ID needs positive owner identification, even with a matching filename.
    $legacy = $saved.sessions[2].id
    [IO.File]::Delete((Join-Path $root ".runtime\$legacy.ready.json"))
    $launches.Clear()
    $blocked = $false
    try { & $launcher -Role Orchestrator -TimeoutSeconds 1; $blocked = $LASTEXITCODE -ne 0 } catch { $blocked = $true }
    if (!$blocked -or $launches.Count) { throw 'Unbound ID was resumed' }
    & $launcher -Role Orchestrator -Transcript (Join-Path $project "$legacy.jsonl") -TimeoutSeconds 2
    if ($LASTEXITCODE -or $launches.Count -ne 1) { throw 'Verified migration failed' }
    Close-Role $legacy
    $beforeResume = [IO.File]::ReadAllText($registry)
    $sessions[3] | Add-Member -NotePropertyName id -NotePropertyValue $saved.sessions[3].id
    $beforeCreate = @{sessions=$sessions} | ConvertTo-Json -Depth 100
    $invalid = @{
        'missing sessions' = { param($r) $r.PSObject.Properties.Remove('sessions') }
        'sessions object' = { param($r) $r.sessions = $r.sessions[0] }
        'empty sessions' = { param($r) $r.sessions = @() }
        'incomplete roles' = { param($r) $r.sessions = @($r.sessions[0..2]) }
        'extra role' = { param($r) $r.sessions += $r.sessions[0] }
        'nested session array' = { param($r) $r.sessions[3] = @($r.sessions[3]) }
        'duplicate role' = { param($r) $r.sessions[3].role = 'Director' }
        'wrong role case' = { param($r) $r.sessions[3].role = 'reviewer' }
        'duplicate name' = { param($r) $r.sessions[3].name = $r.sessions[0].name }
        'different slug' = { param($r) $r.sessions[3].name = 'other-reviewer' }
        'wrong role suffix' = { param($r) $r.sessions[3].name = 'sample-planner' }
        'name with spaces' = { param($r) $r.sessions[3].name = 'sample project-reviewer' }
        'name with separator' = { param($r) $r.sessions[3].name = 'sample;project-reviewer' }
        'uppercase name' = { param($r) $r.sessions[3].name = 'Sample-reviewer' }
        'non-ASCII name' = { param($r) $r.sessions[3].name = "s$([char]0xE4)mple-reviewer" }
        'invalid model' = { param($r) $r.sessions[3].model = 'unknown' }
        'non-string model' = { param($r) $r.sessions[3].model = @('sonnet') }
        'invalid effort' = { param($r) $r.sessions[3].effort = 'maximum' }
        'invalid mode' = { param($r) $r.sessions[3].permissionMode = 'acceptEdits' }
        'invalid bypass flag' = { param($r) $r.sessions[3].isolatedBypass = 'false' }
        'invalid messaging flag' = { param($r) $r.sessions[3] | Add-Member -NotePropertyName unattendedMessaging -NotePropertyValue 1 -Force }
        'invalid remote flag' = { param($r) $r.sessions[0].remoteControl = 'true' }
        'invalid advisor' = { param($r) $r.sessions[3] | Add-Member -NotePropertyName advisor -NotePropertyValue 'off' -Force }
        'non-string advisor' = { param($r) $r.sessions[3] | Add-Member -NotePropertyName advisor -NotePropertyValue $true -Force }
        'invalid ID' = { param($r) $r.sessions[3].id = 'not-a-guid' }
        'duplicate ID' = {
            param($r)
            $r.sessions[0] | Add-Member -NotePropertyName id -NotePropertyValue $r.sessions[3].id -Force
        }
    }
    foreach ($case in $invalid.GetEnumerator()) {
        Assert-Rejected $case.Key $beforeCreate $case.Value $true
        Assert-Rejected $case.Key $beforeResume $case.Value $false
    }
    Assert-Rejected 'missing resume ID' $beforeResume { param($r) $r.sessions[3].PSObject.Properties.Remove('id') } $false
    'Session policy and registry checks passed.'

    # A stand-in Codex server checks the trust helper without reading real settings.
    $tools = Join-Path $root 'fake codex'
    [void][IO.Directory]::CreateDirectory($tools)
    $shell = (Get-Process -Id $PID).Path
    [IO.File]::WriteAllLines("$tools\codex.cmd", @('@echo off', 'if not "%~1"=="app-server" exit /b 9',
        ('"' + $shell + '" -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"')))
    [IO.File]::WriteAllText("$tools\server.ps1", @'
$store = Join-Path $PSScriptRoot 'state.json'
$reader = [IO.StreamReader]::new([Console]::OpenStandardInput(), [Text.UTF8Encoding]::new($false), $false)
$output = [Console]::OpenStandardOutput()
while ($null -ne ($line = $reader.ReadLine())) {
    if ($line[0] -ne '{') { exit 7 }  # Codex rejects a byte order mark.
    $request = $line | ConvertFrom-Json
    if (!$request.id) { continue }
    $state = [IO.File]::ReadAllText($store)
    $result = '{}'
    if ($request.method -eq 'config/read') {
        $result = '{"layers":[{"name":{"type":"system"},"version":"0","config":{}},{"name":{"type":"user"},"version":"v1","config":{"projects":' + $state + '}}]}'
    } elseif ($request.method -eq 'config/value/write') {
        $params = $request.params
        if ($params.expectedVersion -cne 'v1' -or $params.keyPath -cnotmatch '^projects\.(".+")\.trust_level$') { exit 8 }
        [IO.File]::WriteAllText($store, '{' + $Matches[1] + ':{"trust_level":"' + $params.value + '"}}')
    }
    $bytes = [Text.Encoding]::UTF8.GetBytes('{"method":"notice"}' + "`n" + '{"id":1,"result":' + $result + "}`n")
    $output.Write($bytes, 0, $bytes.Length)
    $output.Flush()
}
'@)
    $store = "$tools\state.json"
    $key = [regex]::Replace($root, '[A-Z]', { param($m) $m.Value.ToLowerInvariant() }).Replace('\', '\\')
    $trusted = '{"' + $key + '":{"trust_level":"trusted"}}'
    $declined = $trusted.Replace('"trusted"', '"untrusted"')
    $savedPath = $env:PATH
    $savedEncoding = [Console]::InputEncoding
    try {
        $env:PATH = "$tools;$savedPath"
        [Console]::InputEncoding = [Text.Encoding]::UTF8
        foreach ($case in @(@('{}','-Check',1,'{}'), @('{}','',0,$trusted), @($trusted,'',0,$trusted), @($declined,'',1,$declined))) {
            [IO.File]::WriteAllText($store, $case[0])
            $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $root '.claude\trust.ps1'))
            if ($case[1]) { $arguments += $case[1] }
            $shown = & $shell $arguments
            if ($LASTEXITCODE -ne $case[2] -or [IO.File]::ReadAllText($store) -cne $case[3]) {
                throw "Wrong Codex trust result for $($case[0]) $($case[1]): $shown"
            }
        }
    } finally {
        $env:PATH = $savedPath
        [Console]::InputEncoding = $savedEncoding
    }
    'Codex trust checks passed.'
} finally {
    foreach ($lease in $leases.Values) { $lease.Dispose() }
    if ((Split-Path $root -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and (Split-Path $root -Leaf) -like 'starter sessions *') {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
