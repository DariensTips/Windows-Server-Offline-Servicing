# Update a generalized Hyper-V baseline

[Repository guide](../README.md) · [Service the Windows partition](servicing.md) · [Validation checklist](../examples/validation.md)

Keep the generalized parent unchanged. Apply updates to a differencing disk. After detaching it, copy that disk for a deployment test. If the test succeeds, create the next standalone baseline from the original **unbooted, serviced child**.

```mermaid
flowchart TD
    A["Generalized baseline"] -->|Create child| B["Offline working disk"]
    B -->|Service and detach| C["Serviced child"]
    C -->|Copy file| D["Disposable test copy"]
    D --> E{"Deployment passes?"}
    E -->|No| F["Review logs and revise"]
    F --> B
    E -->|Yes| G["Approve serviced child"]
    C -->|Unbooted source| G
    G --> H["New standalone baseline"]
```

| File | Role | May boot? |
| --- | --- | --- |
| `WS2022-Base.vhdx` | Unchanged parent and rollback point | Keep offline |
| `WS2022-Service.vhdx` | Working child receiving DISM writes | Keep offline |
| `WS2022-BootTest.vhdx` | Copy of the detached working child, with the same parent | Yes, in an isolated test VM |
| `WS2022-Next.vhdx` | New standalone baseline | Boot a disposable child or copy for the final check |

The test copy is a **sibling** of the working disk. Both still rely on the same baseline. A copied differencing file by itself is not portable. Changing the parent's visible data can invalidate its children. Keep the parent and its path stable for as long as any disk depends on it.

## 1. Create a working disk

Run the Hyper-V commands on the host that owns the files. Use the Hyper-V PowerShell management tools. The following example uses an existing folder and four distinct local paths. Adapt the names to the release. Run each stage separately.

```powershell
$Folder = 'D:\Lab\Templates'
$BaseDisk = Join-Path -Path $Folder -ChildPath 'WS2022-Base.vhdx'
$WorkingDisk = Join-Path -Path $Folder -ChildPath 'WS2022-Service.vhdx'
$TestDisk = Join-Path -Path $Folder -ChildPath 'WS2022-BootTest.vhdx'
$NextDisk = Join-Path -Path $Folder -ChildPath 'WS2022-Next.vhdx'

$Base = Get-VHD -Path $BaseDisk -ErrorAction Stop
if ($Base.Attached -or $Base.ParentPath -or -not (Test-VHD -Path $BaseDisk -ErrorAction Stop)) {
    throw 'Start with a detached, usable standalone baseline.'
}
foreach ($NewPath in @($WorkingDisk, $TestDisk, $NextDisk)) {
    if (Test-Path -LiteralPath $NewPath) {
        throw "Choose a new name. '$NewPath' already exists."
    }
}

New-VHD -Path $WorkingDisk -ParentPath $BaseDisk -Differencing -ErrorAction Stop |
    Select-Object -Property Path, VhdType, ParentPath
```

If you already have a working child, skip creation. Inspect its `ParentPath` and test the chain before proceeding. Confirm no running or saved VM owns the disks. A Hyper-V checkpoint file (`.avhdx`) managed by a VM requires the Hyper-V checkpoint workflow.

## 2. Locate the offline OS on that disk

Only inspect partitions belonging to the disk returned by `Mount-VHD`. Avoid taking the first drive letter on the host or the first partition on the VHDX. The example leaves the working disk attached on success so that you can inspect and service it.

```powershell
$Attached = Mount-VHD -Path $WorkingDisk -PassThru -ErrorAction Stop
try {
    $Disk = $Attached | Get-Disk -ErrorAction Stop
    if ($Disk.IsReadOnly -or $Disk.IsOffline) {
        throw 'The working disk must be writable and accessible to the host.'
    }
    $Candidates = @(
        foreach ($Partition in (Get-Partition -DiskNumber $Disk.Number -ErrorAction Stop)) {
            if ($Partition.DriveLetter -match '^[A-Z]$') {
                $Root = '{0}:\' -f $Partition.DriveLetter
                $Hive = Join-Path -Path $Root -ChildPath 'Windows\System32\config\SYSTEM'
                if (Test-Path -LiteralPath $Hive -PathType Leaf -ErrorAction Stop) {
                    $Root
                }
            }
        }
    )
    if ($Candidates.Count -ne 1) {
        throw 'Expected one accessible Windows volume. Inspect partitions and drive letters.'
    }
    $ImageRoot = $Candidates[0]
    Get-WindowsEdition -Path $ImageRoot -ErrorAction Stop
    dism.exe "/Image:$ImageRoot" /Get-CurrentEdition
    if ($LASTEXITCODE -ne 0) {
        throw 'DISM could not identify the target image.'
    }
}
catch {
    Dismount-VHD -Path $WorkingDisk -ErrorAction Stop
    throw
}
```

If the OS partition lacks a letter, identify it manually and assign an unused letter on the **working** disk. If the disk is offline because of a signature collision, detach duplicate disks and investigate before retrying. Never change the original parent to resolve a collision.

## 3. Service and detach

With `$ImageRoot` set, follow the [inventory, package and verification steps](servicing.md). Use one method per package. Keep a record of the resulting state. If DISM fails, retain the diagnostics and detach the working disk before investigating. Do not advance an unverified candidate.

After all operations finish, close open handles on the guest volume.

```powershell
Set-Location -LiteralPath $Folder
Dismount-VHD -Path $WorkingDisk -ErrorAction Stop
if ((Get-VHD -Path $WorkingDisk -ErrorAction Stop).Attached) {
    throw 'The working disk is still attached.'
}
```

## 4. Boot a copy of the serviced child

Keep the copy next to the original child so that the same parent locator resolves. This file copy refuses to overwrite an existing test disk.

```powershell
[System.IO.File]::Copy($WorkingDisk, $TestDisk, $false)
$TestInfo = Get-VHD -Path $TestDisk -ErrorAction Stop
if ($TestInfo.ParentPath -ne $BaseDisk -or -not (Test-VHD -Path $TestDisk -ErrorAction Stop)) {
    throw 'The test copy cannot resolve the expected parent.'
}
$TestInfo | Select-Object -Property Path, VhdType, ParentPath, Attached
```

Attach **only the test copy** as the OS disk of a disposable VM with the original generation, firmware and required security configuration. Keep its network disconnected for the first deployment so Windows Update cannot change the result. Let specialization and pending servicing finish, including any requested reboots. Check the edition, resulting build, expected package state and required workloads. Shut the VM down fully and detach its disk from the VM configuration.

> Booting the copy finalizes pending work only in that copy. If an earlier package must be fully installed before the next package can apply, testing a sibling cannot advance the unbooted original. See [handling a pending prerequisite](troubleshooting.md).

## 5. Create a new independent baseline

Run this stage only after the disposable VM passes. Recheck paths and source state. Keep the entire source chain detached. `Convert-VHD` copies the logical disk to a new file. Explicitly request `Dynamic` or `Fixed` to produce an independent disk. Keeping the default source type could retain a differencing relationship.

```powershell
$Source = Get-VHD -Path $WorkingDisk -ErrorAction Stop
if ($Source.Attached -or $Source.VhdType -ne 'Differencing' -or $Source.ParentPath -ne $BaseDisk) {
    throw 'Check the original serviced child and its parent.'
}
if ((Get-VHD -Path $BaseDisk -ErrorAction Stop).Attached -or
    (Get-VHD -Path $TestDisk -ErrorAction Stop).Attached) {
    throw 'Detach the parent and test disk before conversion.'
}
if (-not (Test-VHD -Path $WorkingDisk -ErrorAction Stop) -or (Test-Path -LiteralPath $NextDisk)) {
    throw 'Check the source chain and choose an unused destination.'
}

Convert-VHD -Path $WorkingDisk -DestinationPath $NextDisk -VHDType Dynamic -ErrorAction Stop

$Next = Get-VHD -Path $NextDisk -ErrorAction Stop
$Next | Select-Object -Property Path, VhdType, ParentPath, FileSize, Size
if ($Next.ParentPath -or $Next.VhdType -notin @('Dynamic', 'Fixed') -or
    $Next.Size -ne $Source.Size -or -not (Test-VHD -Path $NextDisk -ErrorAction Stop)) {
    throw 'The new disk has not passed structural verification.'
}
```

A dynamically expanding disk can be fully independent. `Size` measures virtual capacity and `FileSize` measures current host allocation. The expected results are a blank `ParentPath`, the requested type, the original virtual capacity and a successful `Test-VHD`.

**Protect the previous baseline.** `Merge-VHD` writes into an existing ancestor in the chain. Its `-DestinationPath` names a member of that chain. Avoid merging into a parent that must remain unchanged.

## 6. Verify the final artifact

A usable disk chain does not guarantee a successful Windows deployment. Create a fresh disposable child of `$NextDisk`, test first boot again and record the observed result. Keep the new parent unbooted. Retain the previous baseline until all dependent disks are accounted for and rollback is no longer needed.

[Microsoft Hyper-V cmdlets and VHDX format references](references.md)
