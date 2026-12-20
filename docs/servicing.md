# Service an offline Windows installation

[Repository guide](../README.md) · [Choose packages](releases.md) · [Resolve an error](troubleshooting.md)

## Prepare the technician computer

1. Use a supported x64 Windows host and a DISM version capable of servicing the target. For Server 2025 checkpoints, prefer a current Server 2025 or Windows 11 24H2 or newer servicing environment. Check [DISM supported platforms](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-supported-platforms) and the [Windows ADK](https://learn.microsoft.com/en-us/windows-hardware/get-started/adk-install). A newer ADK executable does not automatically update the in-box PowerShell DISM module.
2. Open a 64-bit elevated Windows PowerShell 5.1 session for the native cmdlet examples. DISM.exe can also run from an elevated command prompt or PowerShell 7. The variable syntax below is PowerShell.
3. Use a full shutdown. Avoid saved states, live VM disks and active checkpoint chains. Back up a standalone image or create a [working differencing disk](hyper-v.md). Keep package files, logs and scratch space on the technician computer.
4. Check free space on the guest OS partition and on the host volume holding the growing VHDX. Allow additional room for extraction and a new full disk. Unlock an encrypted target using your approved recovery process before servicing it.
5. Download the correct OS package and prerequisites from the [Catalog](https://www.catalog.update.microsoft.com/). Use the product and architecture in the listing. A filename that begins with `windows10.0` or `windows11.0` can be a valid server download.

## Pick one way to expose the image

| Starting point | Use as the image root | How to finish |
| --- | --- | --- |
| VHDX attached through Explorer, Disk Management, `Mount-VHD` or `Mount-DiskImage` | The Windows partition, for example `E:\` | Detach or eject the disk |
| VHDX mounted by DISM, where supported | The DISM mount directory | Unmount with an explicit save decision |
| WIM mounted by DISM or `Mount-WindowsImage` | The directory for the selected index | Save or discard the mounted index |
| Offline Windows partition accessed from WinPE | The volume as assigned in WinPE | Confirm writes, close handles and shut down or restart WinPE |

### Already attached

Identify the partition containing `Windows\System32\config\SYSTEM`. EFI, recovery and data volumes can belong to the same disk. Verify its backing disk in Disk Management. A guessed drive letter can point to another offline installation.

```powershell
$ImageRoot = 'E:\'
Get-Partition -DriveLetter E | Get-Disk |
    Format-List -Property Number, FriendlyName, Location, IsReadOnly, IsOffline

if (-not (Test-Path -LiteralPath (Join-Path -Path $ImageRoot -ChildPath 'Windows\System32\config\SYSTEM') -PathType Leaf)) {
    throw 'Select the root of the offline Windows partition.'
}
```

Use only a trusted path. Confirm that the path does not resolve to the running host, including through junctions or alternate drive letters.

### Attach without the Hyper-V module

On a host with the Storage module, attach the writable **working** VHDX. For a Hyper-V differencing chain, use the [Hyper-V procedure](hyper-v.md) instead.

```powershell
$DiskPath = 'D:\Lab\Working.vhdx'
$MountedDisk = Mount-DiskImage -ImagePath $DiskPath -Access ReadWrite -PassThru -ErrorAction Stop
$MountedDisk | Get-Disk | Get-Partition | Get-Volume |
    Format-Table -Property DriveLetter, FileSystemLabel, FileSystem, SizeRemaining, Size
```

Set `$ImageRoot` to the verified volume. If Windows did not assign a drive letter, identify the OS partition in Disk Management and assign an unused one temporarily. Never initialize or format an existing image in response to a prompt.

### Mount a WIM or a supported VHDX through DISM

Copy `install.wim` to writable storage. Use a new empty local directory. Select the correct edition and installation option from the WIM inventory. Repeat for each index you plan to deploy.

```powershell
$ImageFile = 'D:\Media\sources\install.wim'
$ImageRoot = 'C:\Servicing\Mount'
Get-WindowsImage -ImagePath $ImageFile |
    Format-Table -Property ImageIndex, ImageName, ImageDescription
```

The following example assumes you confirmed index 2. For a DISM-mounted VHD or VHDX the image index is 1. Use direct disk attachment when you need to select a specific partition on a multi-partition virtual disk.

```powershell
$ImageIndex = 2
$null = New-Item -Path $ImageRoot -ItemType Directory -ErrorAction Stop
Mount-WindowsImage -ImagePath $ImageFile -Index $ImageIndex -Path $ImageRoot -ErrorAction Stop
```

Equivalent DISM commands for a WIM, assuming the directory already exists and is empty, follow. Choose one mounting method. For this CLI example, set `$ImageIndex` to the confirmed index first. Never attach the same VHDX twice.

```powershell
dism.exe /Get-ImageInfo "/ImageFile:$ImageFile"
dism.exe /Mount-Image "/ImageFile:$ImageFile" "/Index:$ImageIndex" "/MountDir:$ImageRoot"
```

## Inventory before changing the image

Create a separate host directory for each run. Keep it outside both the mounted image and the package folder. Replace the package path with the selected file.

```powershell
$RunPath = Join-Path -Path 'C:\Servicing\Runs' -ChildPath ([guid]::NewGuid().ToString('N'))
$Scratch = Join-Path -Path $RunPath -ChildPath 'Scratch'
$null = New-Item -Path $Scratch -ItemType Directory -Force -ErrorAction Stop
$LogPath = Join-Path -Path $RunPath -ChildPath 'Add-Package.log'
$PackagePath = 'C:\Packages\Server2022\Update.msu'

Get-WindowsEdition -Path $ImageRoot -ErrorAction Stop
dism.exe "/Image:$ImageRoot" /Get-CurrentEdition
$Before = Get-WindowsPackage -Path $ImageRoot -ErrorAction Stop
$Before | Select-Object -Property PackageName, PackageState, ReleaseType, InstallTime |
    Export-Csv -LiteralPath (Join-Path -Path $RunPath -ChildPath 'Before.csv') -NoTypeInformation -Encoding UTF8
Get-FileHash -LiteralPath $PackagePath -Algorithm SHA256
```

Record the complete package identity and its state. A hash records which bytes you used. Compare it to a trusted published hash where available. A locally generated hash alone cannot establish publisher identity.

Identify the release by **edition and build family**. Client and server releases can share a build number. Use the [release guide](releases.md), check the target KB and distinguish installed updates from staged or pending ones. If the technician's PowerShell session loads a different DISM version than the Deployment and Imaging Tools Environment, record which one you used.

## Apply the selected package

### Option A · Native PowerShell

```powershell
$PackageOptions = @{
    Path             = $ImageRoot
    PackagePath      = $PackagePath
    LogPath          = $LogPath
    ScratchDirectory = $Scratch
    ErrorAction      = 'Stop'
}
$Result = Add-WindowsPackage @PackageOptions
$Result | Format-List -Property Path, Online, RestartNeeded, LogPath
```

### Option B · DISM.exe

```powershell
$DismArguments = @(
    "/Image:$ImageRoot"
    '/Add-Package'
    "/PackagePath:$PackagePath"
    "/ScratchDir:$Scratch"
    "/LogPath:$LogPath"
)
& dism.exe @DismArguments
$ExitCode = $LASTEXITCODE
switch ($ExitCode) {
    0       { Write-Output 'DISM completed. Verify the package state.' }
    3010    { Write-Warning 'DISM completed. The target requires a restart.' }
    default { throw "DISM returned $ExitCode. Review $LogPath." }
}
```

Keep the whole argument together when a path contains spaces. Capture `$LASTEXITCODE` immediately. A native executable can return a failure code even when the PowerShell preference for errors is `Stop`.

### Choosing switches and package types

| Purpose | DISM.exe | PowerShell |
| --- | --- | --- |
| Offline operating system | `/Image:` | `-Path` |
| Add a selected MSU or serviceable CAB | `/Add-Package /PackagePath:` | `Add-WindowsPackage -PackagePath` |
| List package identities | `/Get-Packages` | `Get-WindowsPackage` |
| Inspect a package in the image | `/Get-PackageInfo /PackageName:` | `Get-WindowsPackage -PackageName` |
| Skip packages when pending operations apply | `/PreventPending` | `-PreventPending` |
| Set local working space | `/ScratchDir:` | `-ScratchDirectory` |
| Write a dedicated log | `/LogPath:` | `-LogPath` |

- Pass a supported MSU directly. For a supported standalone CAB use the same syntax with the CAB path. A random CAB extracted from an MSU may be metadata or one piece of a larger update.
- `/Get-PackageInfo /PackagePath:` inspects a CAB. To inspect an MSU after servicing, use the package identity from the image. A KB number alone is rarely a complete package identity.
- Use an explicit target file. Passing a directory can recursively collect unrelated packages. Server 2025 has a separate [checkpoint discovery](releases.md) mechanism.
- `-PreventPending` can **skip** a package. It does not finish pending actions. Verify what happened even after a successful call. Preserve applicability checking. Avoid `-IgnoreCheck` and `/IgnoreCheck`.
- For multiple prerequisite stages, use a separate log and inventory for each. Confirm the current prerequisite before continuing. Never blindly iterate over a directory ordered by name or KB number.

## Verify package state

```powershell
$After = Get-WindowsPackage -Path $ImageRoot -ErrorAction Stop
$After | Select-Object -Property PackageName, PackageState, ReleaseType, InstallTime |
    Export-Csv -LiteralPath (Join-Path -Path $RunPath -ChildPath 'After.csv') -NoTypeInformation -Encoding UTF8
Compare-Object -ReferenceObject $Before -DifferenceObject $After -Property PackageName, PackageState
$After | Where-Object { $_.PackageState -match 'Pending|PartiallyInstalled' } |
    Format-Table -Property PackageName, PackageState -Wrap
```

In the comparison, `=>` identifies the new state and `<=` the prior state. Look for the expected package revision. A pending cumulative update may leave the offline image version at an earlier revision. If nothing changed, inspect the log for a duplicate, a skip or an applicability issue.

## Close the image using its original method

Move the console outside the mounted tree, close Explorer and any open files, and save the logs on the host.

| Mount owner | Finish successfully | If the attempt failed |
| --- | --- | --- |
| Explorer or Disk Management | Eject or **Detach VHD** | Detach and quarantine the working disk |
| Storage module | `Dismount-DiskImage -ImagePath $DiskPath` | Detach and retain diagnostics |
| Hyper-V module | `Dismount-VHD -Path $WorkingDisk` | Detach and recreate the child from its unchanged parent if needed |
| `Mount-WindowsImage` | `Dismount-WindowsImage -Path $ImageRoot -Save` | `Dismount-WindowsImage -Path $ImageRoot -Discard` for an uncommitted WIM |
| DISM image mount | `dism.exe /Unmount-Image "/MountDir:$ImageRoot" /Commit` | Use `/Discard` for an uncommitted WIM |

Disk attachment writes directly to the attached disk. There is no DISM commit step for a disk attached in Explorer, Storage or Hyper-V. Keep a recoverable VHDX copy regardless of the mounting method. A detach is never a rollback. Validate a disposable deployment before promoting a new image.
