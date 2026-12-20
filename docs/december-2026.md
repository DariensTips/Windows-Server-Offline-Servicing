# Worked examples for December 2026

[Repository guide](../README.md) · [Release rules](releases.md) · [Package procedure](servicing.md)

**Reference date · December 19, 2026.** These examples use the December 10 out-of-band OS cumulative updates. Each incorporates the December 8 OS fixes. For a different month, start again with the [release table](https://learn.microsoft.com/en-us/windows/release-health/windows-server-release-info) and current KB instructions. A filename is a starting clue. Verify the mounted installation.

## Targets and downloads

| Server | Target article | Resulting OS build after completion | x64 download |
| --- | --- | --- | --- |
| 2016 | [KB5143581](https://support.microsoft.com/help/5143581) | `14393.9784` | [Server 2016](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5143581) |
| 2019 | [KB5143582](https://support.microsoft.com/help/5143582) | `17763.9625` | [Server 2019](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5143582) |
| 2022 | [KB5143584](https://support.microsoft.com/help/5143584) | `20348.6019` | [Server OS 21H2](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5143584) |
| 2025 | [KB5143580](https://support.microsoft.com/help/5143580) | `26100.34034` | [Server OS 24H2](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5143580) |

The December targets for **2016, 2019 and 2022** require an installed Windows update dated July 8, 2025 or later. A later qualifying cumulative update satisfies that date. There is no need to install the July package again on a newer qualifying image. The 2025 example uses the checkpoint instructions in its own KB.

## Server 2016 · Starting at 14393.8148

[KB5061010](https://support.microsoft.com/help/5061010) is the June 10, 2025 update. This image predates the July requirement.

| Stage | Decision | Article and download |
| --- | --- | --- |
| 1 · Servicing stack | Check the installed SSU. Apply the December SSU if required. | [KB5134638](https://support.microsoft.com/help/5134638) · [Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5134638) |
| 2 · Earlier cumulative update | If the July level is missing, apply a qualifying update such as the July 8 release. Its resulting build is `14393.8246`. | [KB5062560](https://support.microsoft.com/help/5062560) · [Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5062560) |
| 3 · December target | Proceed when the prerequisite is satisfied. | [KB5143581](https://support.microsoft.com/help/5143581) · [Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5143581) |

The July article named [KB5062799](https://support.microsoft.com/help/5062799) as the then-current SSU. Its instruction is to use the latest applicable SSU. The December article identifies KB5134638. Avoid installing every historical SSU.

**If the July package remains pending**, determine whether the next package can be staged. If CBS requires completion, stop that offline sequence. Booting a test copy completes work only on that copy. Follow the [pending prerequisite decision](troubleshooting.md) before advancing the baseline.

## Server 2019 · Starting at 17763.8148

[KB5074975](https://support.microsoft.com/help/5074975), released December 18, 2025, includes SSU `17763.8020`. The target requires `17763.7557` or later. The starting image should satisfy both the stack and July requirements if those packages are installed. After checking, apply the **single KB5143582 MSU**.

For an older source, inspect [KB5005112](https://support.microsoft.com/help/5005112) ([SSU download](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5005112)) and then [KB5062557](https://support.microsoft.com/help/5062557) ([July download](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5062557)). The July LCU is `17763.7558` and includes SSU `17763.7557`. Apply only prerequisites the image lacks.

## Server 2022 · Starting at 20348.4052

[KB5063880](https://support.microsoft.com/help/5063880), released August 12, 2025, includes SSU `20348.3920`. This meets the general servicing stack minimum listed for KB5143584 exactly and satisfies the July date.

**Documentation caveat.** The [December KB](https://support.microsoft.com/help/5143584) also calls `20348.6004` a minimum in its offline paragraph. That is the SSU it delivers. The September 2023 article it references identifies `20348.1960`. These values are inconsistent. Try the combined KB5143584 on a recoverable copy and validate the outcome. A successful direct installation on this exact starting build has not been established here.

If DISM reports `0x800F0823`, inspect CBS for the required and current stack before choosing another package. On older media review [KB5030216](https://support.microsoft.com/help/5030216) ([September 2023 download](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5030216)) and [KB5062572](https://support.microsoft.com/help/5062572) ([July 2025 download](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5062572)). Select the **21H2** server product.

## Server 2025 · Checkpoint example

The [KB5143580 installation instructions](https://support.microsoft.com/help/5143580) identify [KB5043080](https://www.catalog.update.microsoft.com/Search.aspx?q=KB5043080) as the checkpoint. Use the 24H2 server download. The following are the published x64 filenames for this specific example.

| Role | Filename |
| --- | --- |
| Checkpoint | `windows11.0-kb5043080-x64_953449672073f8fb99badb4cc6d5d7849b9c83e8.msu` |
| Target | `windows11.0-KB5143580-x64_bb20f6fca5282bdfa7e60318a930a73da82e53e8.msu` |

For a clean two-file example, copy both into `C:\Packages\Server2025\KB5143580`. Replace `E:\` with the verified offline Windows volume or mount directory. Validate the set first.

```powershell
$ImageRoot = 'E:\'
$Folder = 'C:\Packages\Server2025\KB5143580'
$TargetName = 'windows11.0-KB5143580-x64_bb20f6fca5282bdfa7e60318a930a73da82e53e8.msu'
$CheckpointName = 'windows11.0-kb5043080-x64_953449672073f8fb99badb4cc6d5d7849b9c83e8.msu'
$Target = Join-Path -Path $Folder -ChildPath $TargetName
$Checkpoint = Join-Path -Path $Folder -ChildPath $CheckpointName
$Entries = @(Get-ChildItem -LiteralPath $Folder -Force -ErrorAction Stop)
if ($Entries.Count -ne 2 -or
    -not (Test-Path -LiteralPath $Checkpoint -PathType Leaf) -or
    -not (Test-Path -LiteralPath $Target -PathType Leaf)) {
    throw 'Check the two published x64 MSU files and remove unrelated items from the package folder.'
}
```

Use either native PowerShell or DISM.exe. Supply only the target path in the servicing call.

```powershell
Add-WindowsPackage -Path $ImageRoot -PackagePath $Target -ErrorAction Stop
```

```powershell
dism.exe "/Image:$ImageRoot" /Add-Package "/PackagePath:$Target"
```

A previously serviced image with the checkpoint installed and no language or FoD changes can use the [target-only scenario](releases.md). Future releases can list different or additional checkpoints.

## Selecting a single MSU without renaming it

For the 2016, 2019 and 2022 examples, place each stage's selected x64 MSU in its own folder. This sample selects KB5143582 by its original filename and rejects zero or multiple matches. Change the folder and KB together for another stage.

```powershell
$ImageRoot = 'E:\'
$Folder = 'C:\Packages\Server2019\KB5143582'
$MatchesFound = @(Get-ChildItem -LiteralPath $Folder -Filter '*KB5143582*x64*.msu' -File -ErrorAction Stop)
if ($MatchesFound.Count -ne 1) {
    throw 'Expect exactly one matching x64 package.'
}
$PackagePath = $MatchesFound[0].FullName
```

Choose one method from the [package procedure](servicing.md). Inspect the result before changing stages. Use the [validation record](../examples/validation.md) to distinguish the intended OS build from the build actually observed after first boot.
