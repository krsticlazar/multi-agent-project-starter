# Offline launcher checks. Never invoke a terminal, provider or real transcript store.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ("starter sessions " + [char]0x17D + [guid]::NewGuid())
$launcher = Join-Path $root '.claude\sessions.ps1'
$registry = Join-Path $root '.runtime\sessions.json'
$env:CLAUDE_CONFIG_DIR = Join-Path $root 'fake home'
$project = Join-Path $env:CLAUDE_CONFIG_DIR 'projects\test'
$launches = New-Object Collections.ArrayList
$windows = @{}
$leases = @{}
$failId = $null
function Close-Role($id) {
    $leases[$id].Dispose()
    $leases.Remove($id)
    [IO.File]::Delete((Join-Path $root ".runtime\$id.launch"))
}
# Take the Windows Terminal path even where it is not installed.
function Get-Command { $true }
function Start-Process($FilePath, $WorkingDirectory, $ArgumentList) {
    if ($env:CLAUDECODE -or $env:NO_COLOR) { throw 'A role inherited the Bootstrap shell variables' }
    $launchIndex = $launches.Add($ArgumentList)
    if (($ArgumentList -join ' ') -notmatch '^-w (\S+) new-tab --title (\w+) ') { throw 'Expected a new tab in a chosen window' }
    $windows[$Matches[2]] = $Matches[1]
    if (($ArgumentList -join ' ') -notmatch ' -File \.claude[/\\]role\.ps1 ([A-Za-z0-9+/]+=*)$') {
        throw 'Expected a fixed role script and encoded arguments'
    }
    $ticket = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Matches[1])) | ConvertFrom-Json
    $arguments = $ticket.arguments
    $launches[$launchIndex] = $arguments
    $id = $arguments[1]
    $path = Join-Path $project "$id.jsonl"
    $leases[$id] = [IO.File]::Open((Join-Path $root ".runtime\$id.launch"), 'Open', 'ReadWrite', 'Read')
    if ($arguments[0] -ceq '--session-id') {
        [IO.File]::WriteAllText($path, '{}')
    }
    if ($failId -eq $id) { return }
    $env:STARTER_LAUNCH = $Matches[1]
    $eventData = @{
        hook_event_name = 'SessionStart'
        source = if ($arguments[0] -eq '--session-id') { 'startup' } else { 'resume' }
        cwd = $root
        session_id = $id
        transcript_path = $path
    }
    $OutputEncoding = [Text.UTF8Encoding]::new($false)
    $env:CLAUDE_PROJECT_DIR = $root
    $hookArgs = $hook.args
    $eventData | ConvertTo-Json -Compress | & $hook.command @hookArgs
    if ($LASTEXITCODE) { throw 'SessionStart hook failed' }
    Remove-Item Env:STARTER_LAUNCH -ErrorAction SilentlyContinue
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
    foreach ($file in 'sessions.ps1','role.ps1','ready.ps1','no-advisor.json','unattended-no-advisor.json') {
        Copy-Item -LiteralPath "$PSScriptRoot\..\template_cli\.claude\$file" -Destination (Split-Path $launcher)
    }
    $config = Get-Content -Raw -LiteralPath "$PSScriptRoot\..\template_cli\.claude\settings.json" | ConvertFrom-Json
    $hook = $config.hooks.SessionStart[0].hooks[0]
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
    $beforeCreate = @{sessions=$sessions} | ConvertTo-Json -Depth 100
    [IO.File]::WriteAllText($registry, $beforeCreate)
    $exclusive = [IO.File]::Open((Join-Path $root '.runtime\sessions.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    try {
        $blocked = $false
        try { & $launcher -Create -TimeoutSeconds 1; $blocked = $LASTEXITCODE -ne 0 } catch { $blocked = $true }
        if (!$blocked -or $launches.Count -or [IO.File]::ReadAllText($registry) -cne $beforeCreate) {
            throw 'A concurrent start reached allocation or launch'
        }
        # A start waits for one that finishes in time.
        $release = [powershell]::Create().AddScript({ param($stream) Start-Sleep -Seconds 1; $stream.Dispose() }).AddArgument($exclusive)
        [void]$release.BeginInvoke()
        $blocked = $false
        try { & $launcher -TimeoutSeconds 20 } catch { $blocked = $_.Exception.Message -like 'Missing, invalid or repeated*' }
        if (!$blocked -or $launches.Count) { throw 'Expected the waiting start to reach validation' }
    } finally { $exclusive.Dispose() }
    $env:CLAUDECODE = $env:NO_COLOR = '1'
    foreach ($create in $true, $false) {
        $launches.Clear()
        & $launcher -Create:$create -TimeoutSeconds 2
        if ($LASTEXITCODE -ne 0 -or $launches.Count -ne 4) { throw 'Expected four launches' }
        $saved = Get-Content -Raw -LiteralPath $registry | ConvertFrom-Json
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
            if ($arguments[0] -cne $operation -or $arguments[1] -cne $saved.sessions[$i].id) {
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
        if ($windows.Director -cne 'new' -or @('Planner','Orchestrator','Reviewer' | Where-Object { $windows[$_] -cne 'sample-agents' }).Count) {
            throw 'Expected the Director in its own window and the other roles in a shared one'
        }
        $launches.Clear()
        & $launcher -TimeoutSeconds 1
        if ($LASTEXITCODE -ne 0 -or $launches.Count) { throw 'Duplicate launch while roles are open' }
        foreach ($id in @($leases.Keys)) { Close-Role $id }
    }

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

    # START_AGENTS.cmd leaves the Director alone.
    & $launcher -Agents -TimeoutSeconds 2
    if ($LASTEXITCODE -or (($launches | ForEach-Object { $_[1] }) -join ',') -cne ($saved.sessions[1..3].id -join ',')) {
        throw 'Expected the Planner, Orchestrator and Reviewer only'
    }
    foreach ($id in @($leases.Keys)) { Close-Role $id }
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
} finally {
    foreach ($lease in $leases.Values) { $lease.Dispose() }
    if ((Split-Path $root -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and (Split-Path $root -Leaf) -like 'starter sessions *') {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
