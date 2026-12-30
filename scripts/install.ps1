# Installs template_windows_cli/ (default) or template_windows_desktop/ into a project directory.
# Local: ./scripts/install.ps1 -Destination <path> [-Template cli|desktop]
# Web: download this script successfully before invoking it as a script block with -Ref <full commit hash>. See guides/GETTING_STARTED.md.
param(
    [Parameter(Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string]$Destination = '.',
    [ValidateSet('cli', 'desktop')]
    [string]$Template = 'cli',
    [ValidatePattern('^(main|[a-fA-F0-9]{40})$')]
    [string]$Ref = 'main'
)

$ErrorActionPreference = 'Stop'

function Assert-UnlinkedDirectories($Directory) {
    for ($item = $Directory; $item; $item = $item.Parent) {
        if ($item.Exists -and ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            throw "Use the real directory path instead of a linked directory: $($item.FullName)"
        }
    }
}

function Install-TemplateTree($SourceDirectory, $TargetDirectory, $Prefix) {
    foreach ($entry in Get-ChildItem -LiteralPath $SourceDirectory -Force) {
        $relative = $Prefix + $entry.Name
        if (!$payloadFiles.Contains($relative) -and !$payloadDirectories.Contains($relative)) {
            continue
        }
        $target = Join-Path $TargetDirectory $entry.Name
        $existing = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
        if ($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            Write-Output "Skipped source link $relative"
        }
        elseif ($existing -and (!$entry.PSIsContainer -or !$existing.PSIsContainer -or `
            ($existing.Attributes -band [System.IO.FileAttributes]::ReparsePoint))) {
            Write-Output "Kept existing $relative"
        }
        elseif ($entry.PSIsContainer -and $payloadDirectories.Contains($relative)) {
            [void][System.IO.Directory]::CreateDirectory($target)
            Install-TemplateTree $entry.FullName $target "$relative/"
        }
        elseif (!$entry.PSIsContainer -and $payloadFiles.Contains($relative)) {
            $pending = Join-Path $lock 'pending'
            [System.IO.File]::Copy($entry.FullName, $pending, $false)
            [System.IO.File]::Move($pending, $target)
            Write-Output "Installed $relative"
        }
    }
}

$templateFolder = @{
    cli = 'template_windows_cli'
    desktop = 'template_windows_desktop'
}[$Template.ToLowerInvariant()]
$scratch = $null
$lock = $null
$lockCandidate = $null
try {
    # Only the in-memory web script block has no script path.
    if ($PSCommandPath) {
        $localTemplate = Join-Path $PSScriptRoot "../$templateFolder"
        if (!$PSBoundParameters.ContainsKey('Destination')) {
            throw 'Choose a destination: ./scripts/install.ps1 -Destination <path>'
        }
        if (!(Test-Path -LiteralPath $localTemplate -PathType Container)) {
            throw "Missing local template: $templateFolder"
        }
        $source = Get-Item -LiteralPath $localTemplate -Force
    }
    else {
        $repository = 'multi-agent-project-starter'
        $scratch = Join-Path ([IO.Path]::GetTempPath()) "$repository-$([guid]::NewGuid())"
        [void][IO.Directory]::CreateDirectory($scratch)
        $archive = Join-Path $scratch 'starter.zip'
        Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/krsticlazar/$repository/archive/$Ref.zip" -OutFile $archive
        # An inherited PSModulePath can give 5.1 the PowerShell 7 Archive module.
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory($archive, (Join-Path $scratch 'source'))
        # Check the expected archive directory layout.
        $roots = @(Get-ChildItem -LiteralPath (Join-Path $scratch 'source') -Force)
        $extracted = Join-Path $scratch "source/$repository-$Ref/$templateFolder"
        if ($roots.Count -ne 1 -or $roots[0].Name -ne "$repository-$Ref" -or !(Test-Path -LiteralPath $extracted -PathType Container)) {
            throw "Unexpected starter archive layout for ref $Ref."
        }
        $source = Get-Item -LiteralPath $extracted -Force
    }
    if (!$source.PSIsContainer) {
        throw 'Extract the template into a real directory before installing.'
    }
    Assert-UnlinkedDirectories $source
    $sourceRoot = $source.FullName
    $manifest = Get-Item -LiteralPath (Join-Path $source.Parent.FullName 'scripts/payload.txt') -Force
    if ($manifest.PSIsContainer -or ($manifest.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
        throw 'Missing or linked payload inventory.'
    }
    $payloadFiles = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $payloadDirectories = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($path in [IO.File]::ReadAllLines($manifest.FullName)) {
        if ($path.StartsWith("$templateFolder/", [StringComparison]::Ordinal)) {
            $relative = $path.Substring($templateFolder.Length + 1)
            [void]$payloadFiles.Add($relative)
            while ($relative.Contains('/')) {
                $relative = $relative.Substring(0, $relative.LastIndexOf('/'))
                [void]$payloadDirectories.Add($relative)
            }
        }
    }
    if ($payloadFiles.Count -eq 0) {
        throw "Empty payload inventory for $templateFolder."
    }
    $provider = $null
    $drive = $null
    $destinationPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination, [ref]$provider, [ref]$drive)
    if ($provider.Name -ne 'FileSystem') {
        throw 'Choose a filesystem destination.'
    }
    $destinationPath = [System.IO.Path]::GetFullPath($destinationPath)
    $trimmedDestination = $destinationPath.TrimEnd('\', '/')
    $separator = [System.IO.Path]::DirectorySeparatorChar

    if (($trimmedDestination + $separator).StartsWith(($sourceRoot + $separator), [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Choose a destination outside the template directory.'
    }

    $root = Get-Item -LiteralPath $destinationPath -Force -ErrorAction SilentlyContinue
    if ($root -and (!$root.PSIsContainer -or ($root.Attributes -band [System.IO.FileAttributes]::ReparsePoint))) {
        throw "Destination must be a directory, without a link at its root: $destinationPath"
    }
    $parent = if ($root) { $root.Parent } else { [System.IO.Directory]::GetParent($trimmedDestination) }
    Assert-UnlinkedDirectories $parent
    if (!$root) {
        if (!$parent -or !$parent.Exists) {
            throw "Destination parent directory does not exist: $parent"
        }
        [void][System.IO.Directory]::CreateDirectory($destinationPath)
    }

    $lockPath = Join-Path $destinationPath '.starter-install-lock'
    $lockCandidate = "$lockPath.$([guid]::NewGuid())"
    [void][IO.Directory]::CreateDirectory($lockCandidate)
    try {
        [IO.Directory]::Move($lockCandidate, $lockPath)
    }
    catch {
        throw "Cannot acquire installation lock: $lockPath"
    }
    $lock = $lockPath
    $lockCandidate = $null

    Install-TemplateTree $sourceRoot $destinationPath ''
    Write-Output "Installation finished in $destinationPath. Review any kept paths before running ASK_ME.md."
}
finally {
    if ($lock) {
        Remove-Item -LiteralPath (Join-Path $lock 'pending') -Force -ErrorAction SilentlyContinue
        [IO.Directory]::Delete($lock)
    }
    if ($lockCandidate) {
        [IO.Directory]::Delete($lockCandidate)
    }
    if ($scratch) {
        Remove-Item -LiteralPath $scratch -Recurse -Force -ErrorAction SilentlyContinue
    }
}
