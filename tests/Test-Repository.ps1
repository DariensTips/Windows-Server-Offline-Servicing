#Requires -Version 5.1
<#
.SYNOPSIS
Checks the repository without attaching disks or calling DISM.
.DESCRIPTION
Run in a fresh PowerShell process. Uses temporary files and private module
substitutes for the Windows-specific functions. No elevated rights required.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Path $PSScriptRoot -Parent
$manifest = Join-Path -Path $root -ChildPath 'OfflineServicing/OfflineServicing.psd1'
$script:Passed = 0

function Assert-Result {
    param([bool]$Condition, [string]$Label)
    if (-not $Condition) {
        throw "Failed check '$Label'."
    }
    $script:Passed++
    Write-Verbose "Passed '$Label'."
}

function Assert-Rejection {
    param([scriptblock]$Operation, [string]$Pattern)
    try {
        $null = & $Operation
    }
    catch {
        if ($_.Exception.Message -notmatch $Pattern) {
            throw
        }
        Assert-Result $true $Pattern
        return
    }
    throw "Expected a failure matching '$Pattern'."
}

function Test-Syntax {
    param([string]$Source, [string]$Label)
    $tokens = $null
    $issues = $null
    $null = [System.Management.Automation.Language.Parser]::ParseInput(
        $Source, [ref]$tokens, [ref]$issues
    )
    if ($issues.Count -gt 0) {
        throw "Parse error in $Label. $($issues[0].Message)"
    }
}

$blocks = 0
$links = 0
$files = Get-ChildItem -LiteralPath $root -Recurse -File |
    Where-Object { $_.Extension -in @('.ps1', '.psd1', '.psm1', '.md') }
foreach ($file in $files) {
    $contents = [System.IO.File]::ReadAllText($file.FullName)
    if ($file.Extension -eq '.md') {
        $relativeLinks = [regex]::Matches($contents, '\]\((?!https://|#)([^)\s]+)\)')
        foreach ($link in $relativeLinks) {
            $linkedFile = Join-Path -Path $file.DirectoryName -ChildPath $link.Groups[1].Value
            if (-not (Test-Path -LiteralPath $linkedFile -PathType Leaf)) {
                throw "Unresolved reference in $($file.Name) to '$linkedFile'."
            }
            $links++
        }
        $fences = [regex]::Matches($contents, '(?ms)^```powershell\r?\n(.*?)^```\s*$')
        foreach ($fence in $fences) {
            Test-Syntax $fence.Groups[1].Value $file.Name
            $blocks++
        }
    }
    else {
        Test-Syntax $contents $file.Name
    }
}

$null = Test-ModuleManifest -Path $manifest
$module = Import-Module -Name $manifest -PassThru -Force
$folder = Join-Path -Path ([IO.Path]::GetTempPath()) -ChildPath ([guid]::NewGuid().ToString('N'))
$originalRoot = $env:SystemRoot
try {
    $image = Join-Path -Path $folder -ChildPath 'Test image'
    $set = Join-Path -Path $folder -ChildPath 'Update files'
    $logs = Join-Path -Path $folder -ChildPath 'Logs'
    $config = Join-Path -Path $image -ChildPath 'Windows/System32/config'
    foreach ($directory in @($config, $set, $logs)) {
        $null = [IO.Directory]::CreateDirectory($directory)
    }
    $target = Join-Path -Path $set -ChildPath 'Target.msu'
    $checkpoint = Join-Path -Path $set -ChildPath 'Checkpoint.msu'
    $cabinet = Join-Path -Path $logs -ChildPath 'Service.cab'
    $kernel = Join-Path -Path $image -ChildPath 'Windows/System32/ntoskrnl.exe'
    $hive = Join-Path -Path $config -ChildPath 'SYSTEM'
    foreach ($file in @($hive, $kernel, $target, $cabinet)) {
        [IO.File]::WriteAllText($file, 'fixture')
    }

    $state = @{
        Build   = 14393
        Edition = 'ServerDatacenterEval'
        Calls   = 0
        Fail    = $false
        Change  = $false
        State   = 'Installed'
        Last    = $null
    }
    & $module {
        param($Fixture)
        $script:Fixture = $Fixture
        function script:Assert-ServicingHost { }
        function script:Get-ServerBuildNumber {
            param([string]$KernelPath)
            if ([IO.File]::ReadAllText($KernelPath) -ne 'fixture') { throw 'Unexpected kernel.' }
            $script:Fixture.Build
        }
        function script:Get-ImageEdition {
            param([string]$Path)
            if (-not $Path) { throw 'Path required.' }
            $script:Fixture.Edition
        }
        function script:Get-ImagePackage {
            param([string]$Path)
            if (-not $Path) { throw 'Path required.' }
            [pscustomobject]@{ PackageName = 'Package_for_ServicingStack_1'; PackageState = 'Installed' }
            [pscustomobject]@{ PackageName = 'Package_for_RollupFix'; PackageState = $script:Fixture.State }
        }
        function script:Invoke-ImageUpdate {
            param([hashtable]$Parameters)
            $script:Fixture.Calls++
            $script:Fixture.Last = $Parameters
            if ($script:Fixture.Fail) { throw 'Simulated DISM failure.' }
            if ($script:Fixture.Change) { $script:Fixture.State = 'InstallPending' }
            [pscustomobject]@{ RestartNeeded = $true }
        }
    } $state

    # Windows PowerShell and PowerShell on Unix both exercise the host-root check.
    if (-not $originalRoot) { $env:SystemRoot = '/host/Windows' }
    $options = @{
        Path          = $image
        ServerVersion = '2016'
        PackagePath   = $target
        LogDirectory  = $logs
    }
    foreach ($pair in @(@(14393, '2016'), @(17763, '2019'), @(20348, '2022'), @(26100, '2025'))) {
        $state.Build = $pair[0]
        $options.ServerVersion = $pair[1]
        $info = Get-OfflineServerImage -Path $image
        Assert-Result ($info.ServerVersion -eq $pair[1]) "Build $($pair[0])"
        Assert-Result ($info.PendingPackages.Count -eq 0) 'No pending state'
        Assert-Result ($info.ServicingStack.Count -eq 1 -and $info.CumulativeUpdates.Count -eq 1) 'Inventory'
        Add-OfflineServerPackage @options -WhatIf
    }
    Assert-Result ($state.Calls -eq 0) 'WhatIf preserves image'
    $state.Build = 19045
    Assert-Rejection { Get-OfflineServerImage -Path $image } 'Unsupported'
    $state.Build = 26100
    $state.Edition = 'Professional'
    Assert-Rejection { Get-OfflineServerImage -Path $image } 'Unsupported'
    $state.Edition = 'ServerStandard'
    Assert-Rejection { Get-OfflineServerImage -Path $logs } 'Missing'
    $env:SystemRoot = Join-Path -Path $image -ChildPath 'Windows'
    Assert-Rejection { Get-OfflineServerImage -Path $image } 'running Windows'
    if ($originalRoot) { $env:SystemRoot = $originalRoot } else { $env:SystemRoot = '/host/Windows' }

    $options.ServerVersion = '2019'
    Assert-Rejection { Add-OfflineServerPackage @options } 'Expected Server'
    $options.ServerVersion = '2025'
    $options.PackagePath = $set
    Assert-Rejection { Add-OfflineServerPackage @options } 'item type'
    $options.PackagePath = $kernel
    Assert-Rejection { Add-OfflineServerPackage @options } 'nonempty'
    $inImage = Join-Path -Path $config -ChildPath 'Unwanted.msu'
    [IO.File]::WriteAllText($inImage, 'fixture')
    $options.PackagePath = $inImage
    Assert-Rejection { Add-OfflineServerPackage @options } 'outside the offline image'
    $options.PackagePath = $target
    [IO.File]::WriteAllText($checkpoint, '')
    Assert-Rejection { Add-OfflineServerPackage @options -CheckpointPath $checkpoint } 'nonempty'
    [IO.File]::WriteAllText($checkpoint, 'fixture')
    Assert-Rejection { Add-OfflineServerPackage @options } 'Unexpected entry'
    Assert-Rejection { Add-OfflineServerPackage @options -CheckpointPath $cabinet } 'same directory'
    Assert-Rejection { Add-OfflineServerPackage @options -CheckpointPath $target } 'Duplicate'
    $options.CheckpointPath = @($checkpoint)
    $options.LogDirectory = $set
    Assert-Rejection { Add-OfflineServerPackage @options } 'log directory'
    $options.LogDirectory = $config
    Assert-Rejection { Add-OfflineServerPackage @options } 'outside the offline image'
    $options.LogDirectory = $logs
    foreach ($status in @('InstallPending', 'UninstallPending', 'PartiallyInstalled')) {
        $state.State = $status
        Assert-Rejection { Add-OfflineServerPackage @options -PreventPending } 'pending or partial'
    }
    Assert-Result ($state.Calls -eq 0) 'Rejected operations never call DISM'
    $state.State = 'Installed'
    $state.Change = $true
    $result = Add-OfflineServerPackage @options -PreventPending
    Assert-Result ($state.Calls -eq 1 -and $state.Last.PackagePath -eq $target) 'Only target passed'
    Assert-Result ($state.Last.Path -eq $image -and -not $state.Last.ContainsKey('Online')) 'Offline path'
    Assert-Result ($state.Last.PreventPending -and $state.Last.NoRestart) 'Request flags'
    Assert-Result ($result.RestartNeeded -and $result.PendingPackages.Count -eq 1) 'Restart and pending'
    Assert-Result ($result.ChangedPackages[0].After -eq 'InstallPending') 'State transition'
    $state.State = 'Installed'
    $second = Join-Path -Path $set -ChildPath 'Second.msu'
    [IO.File]::WriteAllText($second, 'fixture')
    $options.CheckpointPath = @($checkpoint, $second)
    $multiple = Add-OfflineServerPackage @options
    Assert-Result ($state.Calls -eq 2 -and $multiple.PackagePath -eq $target) 'Multiple checkpoints, one call'
    Assert-Result (-not $state.Last.ContainsKey('CheckpointPath')) 'Checkpoint list stays local'
    $state.Build = 14393
    $state.State = 'Installed'
    $options.ServerVersion = '2016'
    Assert-Rejection { Add-OfflineServerPackage @options } 'only to Windows Server 2025'
    $options.Remove('CheckpointPath')
    $options.PackagePath = $cabinet
    $state.Change = $false
    $warnings = $null
    $same = Add-OfflineServerPackage @options -WarningVariable warnings -WarningAction SilentlyContinue
    Assert-Result ($same.ChangedPackages.Count -eq 0 -and $warnings.Count -gt 0) 'No-change warning'
    Assert-Result ($state.Last.PackagePath -eq $cabinet) 'Explicit CAB'
    Assert-Result ($result.LogPath -ne $same.LogPath) 'Unique logs'
    $state.Fail = $true
    Assert-Rejection { Add-OfflineServerPackage @options -WarningAction SilentlyContinue } 'Simulated DISM'
    "Passed $script:Passed checks. Parsed $blocks PowerShell examples and checked $links local links. No live DISM calls."
}
finally {
    $env:SystemRoot = $originalRoot
    Remove-Module -ModuleInfo $module -Force
    if (Test-Path -LiteralPath $folder) {
        Remove-Item -LiteralPath $folder -Force -Recurse
    }
}
