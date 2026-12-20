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
    [void]$launches.Add($ArgumentList)
    if ($ArgumentList -match '--session-id ([a-f0-9-]+)') {
        [IO.File]::WriteAllText((Join-Path $project "$($Matches[1]).jsonl"), '{}')
    }
}

try {
    [void][IO.Directory]::CreateDirectory($project)
    [void][IO.Directory]::CreateDirectory((Split-Path $registry))
    [void][IO.Directory]::CreateDirectory((Split-Path $launcher))
    foreach ($file in 'sessions.ps1','messaging.json','no-advisor.json','unattended-messaging.json','unattended-no-advisor.json') {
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
    [IO.File]::WriteAllText($registry, (@{sessions=$sessions} | ConvertTo-Json))
    foreach ($create in $true, $false) {
        $launches.Clear()
        & $launcher -Create:$create
        if ($LASTEXITCODE -ne 0 -or $launches.Count -ne 4) { throw 'Expected four launches' }
        $operation = if ($create) { '--session-id' } else { '--resume' }
        for ($i = 0; $i -lt 4; $i++) {
            $mode = @('bypassPermissions','plan','default','plan')[$i]
            $policy = if ($i -eq 2) { 'accept' } else { 'refuse' }
            $command = $launches[$i]
            if (!$command.Contains($operation) -or $command -notmatch "--permission-mode $mode --settings (\S+)") {
                throw "Unexpected command $command"
            }
            $settings = Get-Content -Raw -LiteralPath (Join-Path $root $Matches[1]) | ConvertFrom-Json
            if ($settings.crossSessionInbound -ne $policy) { throw "Wrong inbound policy for $($roles[$i])" }
        }
    }
    'Session policy checks passed.'
} finally {
    if ((Split-Path $root -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and (Split-Path $root -Leaf) -like 'starter sessions *') {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
