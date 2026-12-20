#Requires -Version 5.1
Set-StrictMode -Version Latest

# Build families only. Monthly revisions and prerequisites belong in the target KB.
$script:ServerRelease = @{
    '14393' = '2016'
    '17763' = '2019'
    '20348' = '2022'
    '26100' = '2025'
}

function Assert-ServicingHost {
    if ($PSVersionTable.PSEdition -ne 'Desktop' -or -not [Environment]::Is64BitProcess) {
        throw 'Use 64-bit Windows PowerShell 5.1 with the Windows DISM module.'
    }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Start Windows PowerShell as administrator.'
    }
    Import-Module -Name Dism -ErrorAction Stop
}

function Resolve-LocalItem {
    param(
        [Parameter(Mandatory)]
        [string]$LiteralPath,

        [switch]$Directory
    )

    $item = Get-Item -LiteralPath $LiteralPath -Force -ErrorAction Stop
    if ($item.PSProvider.Name -ne 'FileSystem' -or $item.PSIsContainer -ne $Directory.IsPresent) {
        throw "Unexpected item type. Check the file or directory path '$LiteralPath'."
    }
    if ($item.FullName.StartsWith('\\') -or $item.PSDrive.DisplayRoot -like '\\*') {
        throw "Use local storage for '$LiteralPath'."
    }
    return $item
}

function Get-ServerBuildNumber {
    param([Parameter(Mandatory)][string]$KernelPath)

    # Read the version resource without loading or executing the offline binary.
    return [System.Diagnostics.FileVersionInfo]::GetVersionInfo($KernelPath).FileBuildPart
}

# Keep the three DISM calls together so the contract tests can replace them in memory.
function Get-ImageEdition {
    param([Parameter(Mandatory)][string]$Path)

    (Dism\Get-WindowsEdition -Path $Path -ErrorAction Stop).Edition
}

function Get-ImagePackage {
    param([Parameter(Mandatory)][string]$Path)

    Dism\Get-WindowsPackage -Path $Path -ErrorAction Stop
}

function Invoke-ImageUpdate {
    param([Parameter(Mandatory)][hashtable]$Parameters)

    Dism\Add-WindowsPackage @Parameters
}

function Get-OfflineServerImage {
    <#
    .SYNOPSIS
    Inventories an already accessible offline Windows Server installation.
    .DESCRIPTION
    Returns the DISM edition, kernel build family and package state. No hive is
    loaded manually. No disk is attached, detached, booted or serviced.
    .PARAMETER Path
    Local root containing Windows, for example E:\ or C:\Lab\Mount.
    .EXAMPLE
    $image = Get-OfflineServerImage -Path 'E:\'
    $image.ServicingStack | Format-Table -Property PackageName, PackageState
    .OUTPUTS
    PSCustomObject with package collections and build information.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    Assert-ServicingHost
    $root = (Resolve-LocalItem -LiteralPath $Path -Directory).FullName
    $windows = Join-Path -Path $root -ChildPath 'Windows'
    if ($windows.TrimEnd('\') -eq $env:SystemRoot.TrimEnd('\')) {
        throw 'Refusing the running Windows installation.'
    }
    $kernel = Join-Path -Path $windows -ChildPath 'System32\ntoskrnl.exe'
    $hive = Join-Path -Path $windows -ChildPath 'System32\config\SYSTEM'
    foreach ($file in @($kernel, $hive)) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf -ErrorAction Stop)) {
            throw "Check the offline OS root. Missing '$file'."
        }
    }
    $edition = Get-ImageEdition -Path $root
    $build = [string](Get-ServerBuildNumber -KernelPath $kernel)
    if ($edition -notlike 'Server*' -or -not $script:ServerRelease.ContainsKey($build)) {
        throw "Unsupported Windows edition '$edition' or build family '$build'."
    }
    $packages = @(Get-ImagePackage -Path $root)
    $pendingStates = @('InstallPending', 'UninstallPending', 'PartiallyInstalled')
    [pscustomobject]@{
        Path              = $root
        ServerVersion     = $script:ServerRelease[$build]
        Edition           = $edition
        Build             = [int]$build
        ServicingStack    = @($packages | Where-Object { $_.PackageName -match 'ServicingStack' })
        CumulativeUpdates = @($packages | Where-Object { $_.PackageName -match 'RollupFix' })
        PendingPackages   = @($packages | Where-Object { [string]$_.PackageState -in $pendingStates })
        Packages          = $packages
    }
}

function Resolve-UpdateFile {
    param([Parameter(Mandatory)][string]$LiteralPath)

    $file = Resolve-LocalItem -LiteralPath $LiteralPath
    if ($file.Extension -notin @('.msu', '.cab') -or $file.Length -eq 0) {
        throw "Supply a nonempty .msu or .cab file. Check '$LiteralPath'."
    }
    return $file
}

function Assert-CheckpointFolder {
    param(
        [Parameter(Mandatory)]
        [System.IO.FileInfo]$Target,

        [string[]]$CheckpointPath
    )

    $expected = @($Target.FullName)
    foreach ($path in $CheckpointPath) {
        $checkpoint = Resolve-UpdateFile -LiteralPath $path
        if ($checkpoint.Extension -ne '.msu' -or $checkpoint.DirectoryName -ne $Target.DirectoryName) {
            throw 'Each checkpoint must be an MSU in the same directory as the target.'
        }
        if ($checkpoint.FullName -in $expected) {
            throw "Duplicate package '$path'."
        }
        $expected += $checkpoint.FullName
    }
    $entries = @(Get-ChildItem -LiteralPath $Target.DirectoryName -Force -ErrorAction Stop)
    foreach ($entry in $entries) {
        if ($entry.PSIsContainer -or $entry.FullName -notin $expected) {
            throw "Unexpected entry '$($entry.Name)'. Isolate the target and declared checkpoints."
        }
    }
    if ($entries.Count -ne $expected.Count) {
        throw 'The checkpoint folder changed during validation. Verify its contents.'
    }
}

function Add-OfflineServerPackage {
    <#
    .SYNOPSIS
    Adds one selected package to an already mounted offline Windows Server image.
    .DESCRIPTION
    Checks the image release and the supplied paths before using Add-WindowsPackage.
    For a Server 2025 MSU, lists allowed peer files explicitly. DISM discovers
    checkpoints. The caller must verify applicability and KB prerequisites.
    .PARAMETER Path
    Root of a writable offline Windows installation.
    .PARAMETER ServerVersion
    Expected release. The image build family must match this value.
    .PARAMETER PackagePath
    Exact local path of the target MSU or serviceable CAB.
    .PARAMETER CheckpointPath
    Local paths of all required checkpoint MSUs beside the Server 2025 target.
    .PARAMETER LogDirectory
    Existing local host directory. Defaults to the host temporary directory.
    .PARAMETER PreventPending
    Stop on observed pending packages and ask DISM to skip pending operations.
    .EXAMPLE
    Add-OfflineServerPackage -Path 'E:\' -ServerVersion 2019 -PackagePath 'D:\KB\Update.msu' -WhatIf
    .EXAMPLE
    $options = @{
        Path           = 'E:\'
        ServerVersion  = '2025'
        PackagePath    = 'D:\Set\Target.msu'
        CheckpointPath = 'D:\Set\Checkpoint.msu'
    }
    Add-OfflineServerPackage @options -Confirm
    .OUTPUTS
    PSCustomObject with the DISM log path, restart indicator and observed package changes.
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium', PositionalBinding = $false)]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidateSet('2016', '2019', '2022', '2025')]
        [string]$ServerVersion,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$PackagePath,

        [ValidateNotNullOrEmpty()]
        [string[]]$CheckpointPath,

        [ValidateNotNullOrEmpty()]
        [string]$LogDirectory = [System.IO.Path]::GetTempPath(),

        [switch]$PreventPending
    )

    $before = Get-OfflineServerImage -Path $Path -ErrorAction Stop
    if ($before.ServerVersion -ne $ServerVersion) {
        throw "Expected Server $ServerVersion. Found Server $($before.ServerVersion) at '$($before.Path)'."
    }
    $target = Resolve-UpdateFile -LiteralPath $PackagePath
    $logs = Resolve-LocalItem -LiteralPath $LogDirectory -Directory
    $imagePrefix = $before.Path.TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    foreach ($pathToCheck in @($target.FullName, $logs.FullName)) {
        $isRoot = $pathToCheck.TrimEnd('\', '/') -eq $before.Path.TrimEnd('\', '/')
        if ($isRoot -or $pathToCheck.StartsWith($imagePrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Keep packages and logs outside the offline image.'
        }
    }
    if ($ServerVersion -eq '2025' -and $target.Extension -eq '.msu') {
        Assert-CheckpointFolder -Target $target -CheckpointPath $CheckpointPath
        if ($logs.FullName.TrimEnd('\', '/') -eq $target.DirectoryName.TrimEnd('\', '/')) {
            throw 'Keep the log directory separate from the checkpoint folder.'
        }
    }
    elseif ($CheckpointPath) {
        throw 'CheckpointPath applies only to Windows Server 2025 MSU targets.'
    }
    if ($before.PendingPackages.Count -gt 0) {
        if ($PreventPending) {
            throw 'The offline image has pending or partial package operations. Review PendingPackages.'
        }
        Write-Warning 'Pending or partial package operations exist. A prerequisite may need a boot.'
    }

    $logName = 'DISM-{0}-{1}.log' -f $ServerVersion, [guid]::NewGuid().ToString('N')
    $log = Join-Path -Path $logs.FullName -ChildPath $logName
    $action = "Add '$($target.FullName)' to Windows Server $ServerVersion"
    if (-not $PSCmdlet.ShouldProcess($before.Path, $action)) {
        return
    }

    $parameters = @{
        Path           = $before.Path
        PackagePath    = $target.FullName
        LogPath        = $log
        NoRestart      = $true
        PreventPending = $PreventPending.IsPresent
        ErrorAction    = 'Stop'
    }
    Write-Verbose "Writing the DISM log to '$log'."
    try {
        $result = Invoke-ImageUpdate -Parameters $parameters
    }
    catch {
        Write-Warning "The package operation failed. Inspect '$log' before retrying."
        throw
    }
    try {
        $after = Get-OfflineServerImage -Path $before.Path -ErrorAction Stop
    }
    catch {
        Write-Warning "The package call returned but verification failed. Inspect '$log' before retrying."
        throw
    }
    $oldStates = @{}
    foreach ($package in $before.Packages) {
        $oldStates[$package.PackageName] = [string]$package.PackageState
    }
    $changes = @(foreach ($package in $after.Packages) {
        $previous = $oldStates[$package.PackageName]
        if ($previous -ne [string]$package.PackageState) {
            [pscustomobject]@{
                PackageName = $package.PackageName
                Before      = $previous
                After       = [string]$package.PackageState
            }
        }
    })
    if ($changes.Count -eq 0) {
        Write-Warning "No new or changed package states observed. Check for a skip or existing update in '$log'."
    }
    [pscustomobject]@{
        Path            = $before.Path
        ServerVersion   = $ServerVersion
        PackagePath     = $target.FullName
        LogPath         = $log
        RestartNeeded   = if ($null -ne $result) { $result.RestartNeeded } else { $null }
        ChangedPackages = $changes
        PendingPackages = $after.PendingPackages
    }
}

Export-ModuleMember -Function Get-OfflineServerImage, Add-OfflineServerPackage
