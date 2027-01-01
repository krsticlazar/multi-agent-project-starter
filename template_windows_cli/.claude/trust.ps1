# Mark this project folder as trusted in Codex after the owner agrees. -Check only reads.
param([switch]$Check)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

# Codex folds only ASCII letters in Windows project keys.
function Get-Key($Path) { [regex]::Replace($Path, '[A-Z]', { param($m) $m.Value.ToLowerInvariant() }) }

function Send-Line($Text) {
    # ASCII JSON reads the same in every console code page.
    $ascii = [regex]::Replace($Text, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
    $bytes = [Text.Encoding]::ASCII.GetBytes($ascii + "`n")
    $server.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
    $server.StandardInput.BaseStream.Flush()
}

function Invoke-Codex($Method, $Params) {
    Send-Line (@{id=1; method=$Method; params=$Params} | ConvertTo-Json -Compress -Depth 5)
    while ($true) {
        $read = $server.StandardOutput.ReadLineAsync()
        if (!$read.Wait(30000)) { throw 'Codex did not answer in time.' }
        if ($null -eq $read.Result) { throw 'Codex did not answer.' }
        $reply = $read.Result | ConvertFrom-Json
        if ($reply.id -ne 1 -or $reply.method) { continue }
        if ($reply.error) { throw "Codex rejected $Method." }
        return $reply.result
    }
}

function Get-Trust {
    $layer = @((Invoke-Codex 'config/read' @{includeLayers=$true}).layers | Where-Object { $_.name.type -eq 'user' })
    if ($layer.Count -ne 1) { throw 'Codex returned no user settings.' }
    $level = $null
    if ($layer[0].config.projects) {
        foreach ($entry in $layer[0].config.projects.PSObject.Properties) {
            if ((Get-Key $entry.Name) -ceq (Get-Key $root)) { $level = $entry.Value.trust_level }
        }
    }
    @{level=$level; version=$layer[0].version}
}

$server = $null
try {
    if ($root -eq [Environment]::GetFolderPath('UserProfile') -or $root -eq [IO.Path]::GetPathRoot($root)) {
        throw 'Refusing to trust a home folder or drive root.'
    }
    $codex = @(Get-Command codex -CommandType Application)[0].Source
    $start = New-Object Diagnostics.ProcessStartInfo
    if ($codex -like '*.exe') {
        $start.FileName = $codex
        $start.Arguments = 'app-server'
    } else {
        $start.FileName = $env:ComSpec
        $start.Arguments = '/d /s /c ""' + $codex + '" app-server"'
    }
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    # Windows PowerShell opens the pipe with the console encoding and may send a byte order mark.
    $encoding = [Console]::InputEncoding
    [Console]::InputEncoding = New-Object Text.UTF8Encoding $false
    try { $server = [Diagnostics.Process]::Start($start) } finally { [Console]::InputEncoding = $encoding }
    [void](Invoke-Codex 'initialize' @{clientInfo=@{name='maps-bootstrap'; version='1'}})
    Send-Line '{"method":"initialized"}'
    $state = Get-Trust
    if (!$state.level -and !$Check) {
        # Codex owns its configuration file. Its version check rejects a concurrent change.
        [void](Invoke-Codex 'config/value/write' @{
            keyPath = 'projects."' + (Get-Key $root).Replace('\', '\\') + '".trust_level'
            value = 'trusted'
            mergeStrategy = 'replace'
            expectedVersion = $state.version
        })
        $state = Get-Trust
        if ($state.level -cne 'trusted') { throw 'Codex did not keep the change.' }
    }
    $shown = if ($state.level) { $state.level } else { 'not set' }
    "Codex trust for ${root}: $shown"
    $code = if ($state.level -ceq 'trusted') { 0 } else { 1 }
} catch {
    "Codex trust is not confirmed: $($_.Exception.Message) Choose Trust when Codex or ChatGPT asks."
    $code = 1
} finally {
    if ($server) {
        try { $server.StandardInput.Close() } catch { }
        if (!$server.WaitForExit(10000)) { $server.Kill() }
        $server.Dispose()
    }
}
exit $code
