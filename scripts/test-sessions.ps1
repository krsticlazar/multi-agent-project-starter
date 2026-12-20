# Offline launcher checks. Never invoke a terminal, provider or real transcript store.
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ("starter sessions " + [guid]::NewGuid())
$launcher = Join-Path $root '.claude\sessions.ps1'
$registry = Join-Path $root '.runtime\sessions.json'
$env:CLAUDE_CONFIG_DIR = Join-Path $root 'fake home'
$project = Join-Path $env:CLAUDE_CONFIG_DIR 'projects\test'
$launches = New-Object Collections.ArrayList
function Get-CimInstance { }
function Start-Process($FilePath, $WorkingDirectory, $ArgumentList) {
    $launchIndex = $launches.Add($ArgumentList)
    if (($ArgumentList -join ' ') -notmatch ' -File \.claude[/\\]role\.ps1 ([A-Za-z0-9+/]+=*)$') {
        throw 'Expected a fixed role script and encoded arguments'
    }
    $arguments = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Matches[1])) | ConvertFrom-Json
    $launches[$launchIndex] = $arguments
    if ($arguments[0] -ceq '--session-id') {
        [IO.File]::WriteAllText((Join-Path $project "$($arguments[1]).jsonl"), '{}')
    }
}

function Assert-Rejected($label, $baseline, [scriptblock]$change, [bool]$create) {
    $record = $baseline | ConvertFrom-Json
    & $change $record
    $before = $record | ConvertTo-Json -Depth 100 -Compress
    [IO.File]::WriteAllText($registry, $before)
    $launches.Clear()
    $rejected = $false
    try {
        & $launcher -Create:$create
    } catch { $rejected = $true }
    if (!$rejected -or $launches.Count -ne 0 -or [IO.File]::ReadAllText($registry) -cne $before) {
        throw "Expected '$label' to fail before any write or launch (Create=$create)"
    }
}

try {
    [void][IO.Directory]::CreateDirectory($project)
    [void][IO.Directory]::CreateDirectory((Split-Path $registry))
    [void][IO.Directory]::CreateDirectory((Split-Path $launcher))
    foreach ($file in 'sessions.ps1','role.ps1','messaging.json','no-advisor.json','unattended-messaging.json','unattended-no-advisor.json') {
        Copy-Item -LiteralPath "$PSScriptRoot\..\template_cli\.claude\$file" -Destination (Split-Path $launcher)
    }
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
    $sessions[1].PSObject.Properties.Remove('isolatedBypass')
    $sessions[3].PSObject.Properties.Remove('unattendedMessaging')
    $existingId = [guid]::NewGuid().ToString()
    $sessions[3] | Add-Member -NotePropertyName id -NotePropertyValue $existingId
    $beforeCreate = @{sessions=$sessions} | ConvertTo-Json -Depth 100
    [IO.File]::WriteAllText($registry, $beforeCreate)
    foreach ($create in $true, $false) {
        $launches.Clear()
        & $launcher -Create:$create
        if ($LASTEXITCODE -ne 0 -or $launches.Count -ne 4) { throw 'Expected four launches' }
        $saved = Get-Content -Raw -LiteralPath $registry | ConvertFrom-Json
        if ($saved.sessions[3].id -cne $existingId -or @($saved.sessions.id | Select-Object -Unique).Count -ne 4) {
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
            if ($settings.crossSessionInbound -ne $policy) { throw "Wrong inbound policy for $($roles[$i])" }
            if (($i -eq 0) -ne ($command -cmatch '--advisor opus(?: |$)')) { throw 'Wrong advisor argument' }
        }
    }
    $beforeResume = [IO.File]::ReadAllText($registry)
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
    if ((Split-Path $root -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and (Split-Path $root -Leaf) -like 'starter sessions *') {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
