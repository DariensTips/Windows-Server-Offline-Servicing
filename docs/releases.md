# Choose the right update sequence

[Repository guide](../README.md) · [Dated KB examples](december-2026.md) · [Apply the package](servicing.md)

## Read the target KB first

1. Find the exact product, edition and build of the offline installation. Use the [Windows Server release table](https://learn.microsoft.com/en-us/windows/release-health/windows-server-release-info) to match its build to update history. Compare numerical versions within the same release family.
2. Open the target KB. Read **Before you install**, the offline image instructions, known issues, product list and download instructions. A cumulative update can depend on an earlier servicing level even when it supersedes other fixes.
3. In the [Microsoft Update Catalog](https://www.catalog.update.microsoft.com/), select the x64 **server** product. Download only the packages required for this image. Keep different releases, languages, servicing stages and .NET packages in separate directories.
4. Inventory the installed servicing stack and OS cumulative packages. Separate `Installed` from `Superseded`, `Staged` and `InstallPending`. If an earlier stage is required, verify that stage before starting the next one.

| Term | Meaning for offline work |
| --- | --- |
| SSU | Servicing stack update. Updates the components that install other packages. |
| LCU | Latest cumulative update for the selected release and servicing date. Covers prior OS fixes subject to prerequisites. |
| Checkpoint | A cumulative update that provides a baseline for subsequent differential updates. |
| OOB | Out-of-band release. Read the KB to determine whether it is cumulative and whether it applies to this image. |
| FoD | Feature on Demand. Adding optional payloads or languages can require reapplying a cumulative update. |
| CBS | Component-Based Servicing, the servicing infrastructure behind Windows package operations. |

## Windows Server 2016 · 14393

**Catalog product** — Windows Server 2016. [Search the Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=Windows%20Server%202016%20x64).

- **Current servicing stack and qualifying OS update installed.** Apply the target cumulative MSU directly.
- **Old or unknown stack.** Check [ADV990001](https://msrc.microsoft.com/update-guide/vulnerability/ADV990001) and the target article. Obtain the separate applicable SSU, read its own prerequisites, apply it and confirm the resulting package state.
- **Old OS baseline.** When the target KB requires an earlier Windows update, install a qualifying update after meeting that earlier KB's SSU requirement. Verify the OS update before proceeding. See the [June 2025 starting image](december-2026.md) for a concrete example.

An SSU and an OS cumulative update satisfy different requirements. An up-to-date SSU alone cannot satisfy a minimum OS update date. The Windows Server 2016 extended support end date is January 12, 2027. For subsequent updates, check [ESU eligibility and prerequisites](https://learn.microsoft.com/en-us/windows-server/get-started/extended-security-updates-windows-server-2016). Servicing an evaluation VHDX does not grant a license or ESU entitlement.

## Windows Server 2019 · 17763

**Catalog product** — Windows Server 2019. [Search the Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=Windows%20Server%202019%20x64).

- **Serviced image.** Modern cumulative packages include the SSU. A standalone SSU KB shown in the release notes might have no separate Catalog download. Compare the installed minimum with the target article.
- **Early or original media.** Some older packages, including [KB5062557](https://support.microsoft.com/help/5062557), require the August 2021 SSU [KB5005112](https://support.microsoft.com/help/5005112). If missing and required, install the Server 2019 x64 SSU first. Then verify a qualifying OS update before applying a newer target.
- **Already beyond that level.** Keep the newer servicing stack. Check the actual package inventory before deciding to add an older prerequisite.

## Windows Server 2022 · 20348

**Catalog product** — Microsoft server operating system version **21H2**. [Search the Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=Microsoft%20server%20operating%20system%20version%2021H2%20x64).

- **Serviced image.** Check the combined update's required SSU and Windows update date. The SSU delivered inside an LCU can be newer than the minimum required to start installation.
- **Early or original media.** The offline instructions for [KB5062572](https://support.microsoft.com/help/5062572) call for [KB5030216](https://support.microsoft.com/help/5030216) from September 2023 or a later LCU. That older servicing level supplied SSU `20348.1960`. Check the intended target for additional prerequisites.
- **Conflicting minimums.** Record the published values, test the combined package on a disposable working disk and check the DISM and CBS logs. The [December 2026 example](december-2026.md) documents one such case.

## Windows Server 2025 · 26100

**Catalog product** — Microsoft server operating system version **24H2**. [Search the Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=Microsoft%20server%20operating%20system%20version%2024H2%20x64).

An OS build beginning with `26100` also occurs on Windows clients. Select the **server** listing and its architecture. Preserve the Catalog filenames.

| Image state | Files to make available |
| --- | --- |
| Required checkpoints already installed and no language or FoD changes | The target alone is normally sufficient. Check the KB. |
| One or more checkpoints missing, or baseline uncertain | Place all listed checkpoint MSUs and the target MSU together in one clean local folder. |
| Adding languages or Features on Demand | Use all preceding checkpoint payloads and the target together, even for previously installed checkpoints. Follow the full [customization procedure](https://learn.microsoft.com/en-us/windows/deployment/update/catalog-checkpoint-cumulative-updates). |

### Target-file discovery

Create a folder for a single release, architecture and target KB. Put only its MSUs there. Keep logs and scratch files elsewhere. The following example assumes `$ImageRoot` is the verified mount and you have copied the exact target filename into `$TargetMsu`.

```powershell
$TargetMsu = 'C:\Packages\Server2025\Set\Target.msu'
Get-ChildItem -LiteralPath (Split-Path -Path $TargetMsu -Parent) -Force |
    Select-Object -Property Name, Length
```

Replace the illustrative name with the real Catalog name. Run **one** of the next two commands. Both identify the final MSU. DISM discovers required peer MSUs and applies them in the appropriate order.

```powershell
Add-WindowsPackage -Path $ImageRoot -PackagePath $TargetMsu -ErrorAction Stop
```

```powershell
dism.exe "/Image:$ImageRoot" /Add-Package "/PackagePath:$TargetMsu"
```

For an uncustomized image, the alternative is to install each missing checkpoint in the order specified by Microsoft, verify each stage, then install the target. Never infer chronology from an alphabetical directory listing. When adding languages or FoDs, follow the single-target procedure and Microsoft's media servicing sequence.

## Other packages and image components

| Component | How to handle it |
| --- | --- |
| .NET Framework | Match the installed .NET versions and OS. Read the applicable .NET KB. Apply a supported offline MSU or CAB separately and verify its package state. |
| Language packs and optional features | Use a matching source. Install languages and features before the final OS cumulative update. Reapply the LCU as directed after customization. |
| Windows Recovery Environment | A separate `winre.wim` requires its own servicing procedure and applicable recovery payload. The OS package inventory cannot prove WinRE was updated. |
| WinPE, Setup and installation media | Follow the [Dynamic Update sequence](https://learn.microsoft.com/en-us/windows/deployment/update/media-dynamic-update). Review matching boot files, including `boot.stl` when a KB calls for it. Servicing a deployed VHDX does not rebuild an ISO. |
| Multiple WIM indexes | Apply and verify the intended updates for every index you distribute. A saved change to one index does not service the others. |

Use the [supplemental links](references.md) for .NET, WinRE, Features on Demand, Windows PE and servicing stack guidance.
