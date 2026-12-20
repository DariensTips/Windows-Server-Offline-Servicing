# Optional PowerShell module

[Repository guide](../README.md) · [Native DISM alternatives](servicing.md) · [Module source](../OfflineServicing/OfflineServicing.psm1)

Use these commands if you want a consistent inventory, a preview before making a change and a record of package state changes. The manual procedure works independently.

## Load and inspect

Use an elevated **64-bit Windows PowerShell 5.1** session on Windows with the in-box DISM module. Start in the extracted repository root. Review scripts before running them and follow your organization’s execution and signing policies. Hyper-V is needed only for the separate VHDX management commands.

```powershell
Import-Module -Name .\OfflineServicing\OfflineServicing.psd1 -Force -ErrorAction Stop
Get-Command -Module OfflineServicing
Get-Help -Name Get-OfflineServerImage -Full
Get-Help -Name Add-OfflineServerPackage -Full
```

Mount or attach a working copy yourself. The module never attaches disks, starts a guest, downloads updates, merges files or commits mounts.

```powershell
$Image = Get-OfflineServerImage -Path 'E:\'
$Image | Select-Object -Property Path, ServerVersion, Edition, Build
$Image.ServicingStack | Format-Table -Property PackageName, PackageState -Wrap
$Image.CumulativeUpdates | Format-Table -Property PackageName, PackageState -Wrap
$Image.PendingPackages | Format-Table -Property PackageName, PackageState -Wrap
```

`Build` is the kernel’s build family, such as `20348`. The module reads the file version resource and checks the DISM edition. It does not derive the cumulative revision from a kernel file. Inspect `$Image.Packages` for the full inventory. The two filtered collections use common naming patterns and may omit older or differently named updates.

## Preview and apply one package

Use a local file and an existing host log directory outside the offline image. The package filename here is illustrative. Substitute the exact name you downloaded.

```powershell
$Options = @{
    Path           = 'E:\'
    ServerVersion  = '2022'
    PackagePath    = 'C:\Packages\Server2022\Update.msu'
    LogDirectory   = 'C:\Servicing\Logs'
    PreventPending = $true
}
Add-OfflineServerPackage @Options -WhatIf
```

Review the path, image release, package identity and prerequisites. `-WhatIf` still reads the offline inventory. The host DISM provider may log those reads. No package is submitted, so the preview cannot establish applicability or simulate first boot.

```powershell
$Result = Add-OfflineServerPackage @Options -Confirm -Verbose -ErrorAction Stop
if ($null -ne $Result) {
    $Result | Select-Object -Property Path, PackagePath, RestartNeeded, LogPath
    $Result.ChangedPackages | Format-Table -Property PackageName, Before, After -Wrap
    $Result.PendingPackages | Format-Table -Property PackageName, PackageState -Wrap
}
```

The command calls `Add-WindowsPackage` once. It then inventories the image again. `ChangedPackages` lists new identities and state transitions still present after the operation. An empty list warrants checking the log for an already present or skipped package. If verification fails after a change, the command warns and returns an error. Inspect the image before retrying.

## Declare a Server 2025 checkpoint set

Only for a Server 2025 MSU, the module checks the entire folder against the file paths you declare. Make a clean local folder. Preserve the original filenames. Use all required checkpoint paths from the KB and pass the final target as `PackagePath`. This example uses the [December 2026 filenames](december-2026.md).

```powershell
$Folder = 'C:\Packages\Server2025\KB5143580'
$TargetName = 'windows11.0-KB5143580-x64_bb20f6fca5282bdfa7e60318a930a73da82e53e8.msu'
$CheckpointName = 'windows11.0-kb5043080-x64_953449672073f8fb99badb4cc6d5d7849b9c83e8.msu'
$Options = @{
    Path           = 'E:\'
    ServerVersion  = '2025'
    PackagePath    = Join-Path -Path $Folder -ChildPath $TargetName
    CheckpointPath = @(Join-Path -Path $Folder -ChildPath $CheckpointName)
    LogDirectory   = 'C:\Servicing\Logs'
}
Add-OfflineServerPackage @Options -WhatIf
```

For a target-only folder, omit `CheckpointPath`. For multiple checkpoints, pass an array of full paths. After checking the preview, use the confirmed invocation above with these options. The module passes only the target to DISM. It checks which files are present. Microsoft’s KB identifies which ones belong there.

## Parameters and operational limits

| Parameter | Behavior |
| --- | --- |
| `Path` | The offline root, such as `E:\` or `C:\Servicing\Mount`. Standard Windows directory layout required. |
| `ServerVersion` | Expected year, checked against the offline edition and build family. |
| `PackagePath` | A single, nonempty MSU or servicing CAB. Directory sweeps and wildcard expansion are excluded. |
| `CheckpointPath` | Optional explicit list of MSU peers allowed in a Server 2025 target folder. |
| `LogDirectory` | Existing local directory. A unique log filename is generated. Omit to use the host's temporary directory. |
| `PreventPending` | Stops when the initial inventory contains pending or partial packages and requests DISM's skip behavior for additional pending cases. Omit for native default behavior after reviewing prerequisites. |
| `WhatIf` and `Confirm` | Preview or confirm the package call through PowerShell's `ShouldProcess` mechanism. |

Use ordinary local paths on a trusted technician workstation. Avoid junctions, substituted drives, mapped paths and untrusted directories. Keep the package directory stable during a run. The checks catch common mistakes. They cannot determine ownership of a mounted volume, prove the payload is genuine, detect every alias of a path or infer the correct KB from a filename. Package applicability remains subject to DISM and the release documentation.

## Run the repository checks

These checks run in a fresh Windows PowerShell 5.1 or PowerShell 7 process. No elevation, network calls, VHDX files or PowerShell Gallery modules are needed for the test script.

```powershell
.\tests\Test-Repository.ps1 -Verbose
```

The suite checks local document links, parses the PowerShell examples and runs simulated inventory and package operations against temporary fixtures. It substitutes the Windows-specific functions in its own module session. Use the [validation checklist](../examples/validation.md) to test actual Windows servicing. For an additional local review with PSScriptAnalyzer installed, run the following command.

```powershell
Invoke-ScriptAnalyzer -Path .\OfflineServicing -Recurse -Severity Warning, Error
```
