# Offline servicing for Windows Server VHDX images

**[Darien’s Tips](https://www.youtube.com/@darienstips9409) · Windows Server 2016, 2019, 2022 and 2025 · x64**

Apply Microsoft Update Standalone Package (`.msu`) files or supported Windows servicing cabinets (`.cab`) to a Windows installation while the VM is off. Use DISM.exe or the native PowerShell DISM module. The same package commands work against a mounted `install.wim` index.

**Start with the root of the offline Windows volume.** If you see `E:\Windows` on the technician computer, the image path is `E:\`. The VHDX filename identifies the disk to attach. The Windows volume inside it identifies the installation to service.

## Choose a starting point

| Your situation | Start here |
| --- | --- |
| The VHDX already has a drive letter | [Inspect, apply, verify and detach](docs/servicing.md) |
| You need to decide which packages to download | [Release-specific prerequisites](docs/releases.md) |
| You need an example with KB numbers and download links | [December 2026 examples](docs/december-2026.md) |
| You maintain a generalized Hyper-V template | [Service a child, test a copy and create a new baseline](docs/hyper-v.md) |
| You want repeatable checks and `-WhatIf` | [Optional PowerShell module](docs/module.md) |
| A package is pending, skipped or rejected | [Troubleshooting and recovery](docs/troubleshooting.md) |
| You want a repeatable record for each image | [Validation checklist](examples/validation.md) · [CSV template](examples/servicing-record.csv) |
| You need the original documentation | [Microsoft references and tools](docs/references.md) |

## Quick start for an attached VHDX

Use an **elevated, 64-bit Windows PowerShell 5.1** session on a compatible Windows host. Shut down the VM completely. Attach a writable working disk and confirm its drive letter. Keep the original baseline and any parents with dependent disks unchanged.

### 1. Confirm the target

Replace the sample drive and package path. The sample assumes the host can see `E:\Windows` on the intended working disk. Use the actual filename from the [Microsoft Update Catalog](https://www.catalog.update.microsoft.com/). Review the [release guide](docs/releases.md) before applying anything.

```powershell
$ImageRoot = 'E:\'
$PackagePath = 'C:\Packages\Server2019\Update.msu'

if ((Join-Path -Path $ImageRoot -ChildPath 'Windows') -eq $env:SystemRoot) {
    throw 'The selected root belongs to the running operating system.'
}
Get-WindowsEdition -Path $ImageRoot -ErrorAction Stop
Get-WindowsPackage -Path $ImageRoot -ErrorAction Stop |
    Where-Object {
        $_.PackageName -match 'ServicingStack|RollupFix' -or
        $_.PackageState -match 'Pending|PartiallyInstalled'
    } |
    Format-Table -Property PackageName, PackageState, InstallTime -Wrap
```

Check the **Image Version** line in the following output. The first version displayed belongs to the host's DISM tool.

```powershell
dism.exe "/Image:$ImageRoot" /Get-CurrentEdition
```

### 2. Apply one selected package

Choose **one** of these equivalent methods. Use the offline `/Image` or `-Path` parameter. `/Online` and `-Online` would target the technician computer. For Server 2025, put the required checkpoint MSUs beside the target and point to the **target MSU**. For Server 2016, handle the separate servicing stack update first when required.

**PowerShell**

```powershell
Add-WindowsPackage -Path $ImageRoot -PackagePath $PackagePath -ErrorAction Stop
```

**DISM.exe**

```powershell
dism.exe "/Image:$ImageRoot" /Add-Package "/PackagePath:$PackagePath"
$ExitCode = $LASTEXITCODE
if ($ExitCode -notin 0, 3010) {
    throw "DISM failed with exit code $ExitCode. Inspect the log before continuing."
}
if ($ExitCode -eq 3010) {
    Write-Warning 'A restart is required to finish servicing the target.'
}
```

### 3. Verify and close

```powershell
dism.exe "/Image:$ImageRoot" /Get-Packages /Format:Table
```

Compare the package identities and states with the starting inventory. A cumulative update often appears as `Package_for_RollupFix`. Searching for the KB number alone can miss it.

- **Attached VHDX** — Close handles and detach with the same disk tool used to attach it. Changes are written to the disk as you work.
- **DISM-mounted image** — [Save or discard the mount](docs/servicing.md) explicitly.
- **Install Pending** — Record the state and test first boot on a disposable copy. Each fresh deployment still has to finish its own pending actions.

## Which update path applies?

| Windows Server | Build family | Usual package path |
| --- | --- | --- |
| 2016 | `14393` | Check the separate servicing stack update (SSU), then any required earlier cumulative update, then the target. |
| 2019 | `17763` | Current cumulative updates include the SSU. Check the minimum already required on older media. |
| 2022 | `20348` | Combined SSU and cumulative update. Read the offline image prerequisite as well as the general prerequisite. |
| 2025 | `26100` | Check the Catalog download list for prerequisite checkpoints. Stage the correct set in an isolated folder. |

The [Windows Server release table](https://learn.microsoft.com/en-us/windows/release-health/windows-server-release-info) identifies current builds. The target KB determines the prerequisites. The [dated examples](docs/december-2026.md) are reference points for older images. The module contains no monthly KB list.

## Repository scope

The manual procedure uses built-in Windows servicing tools and requires no additional scripts. The optional [module](OfflineServicing/OfflineServicing.psd1) inventories an offline installation and wraps `Add-WindowsPackage` with path checks, release checks, logging and change reporting. Its [tests](tests/Test-Repository.ps1) simulate the DISM boundary.

The examples cover standard x64 Windows Server installations, including Server Core, Desktop Experience and applicable evaluation media. Confirm product, architecture, package type and eligibility independently. Azure Edition hotpatching, cluster orchestration and live-server patching have their own procedures. No Windows images, updates, activation material or credentials are distributed here.

**Use a recoverable working copy.** Test the resulting image on representative hardware or an isolated VM before promoting it. Review the [validation checklist](examples/validation.md) for the difference between a successful package call and a verified deployment.
