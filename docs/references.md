# References and downloads

[Repository guide](../README.md) · [Worked examples and individual KB downloads](december-2026.md)

## Start a servicing cycle

- [Windows Server release information and update history](https://learn.microsoft.com/en-us/windows/release-health/windows-server-release-info) — Match a build to its release date and KB.
- [Microsoft Update Catalog](https://www.catalog.update.microsoft.com/) · [Catalog download instructions](https://learn.microsoft.com/en-us/troubleshoot/windows-client/installing-updates-features-roles/download-updates-drivers-hotfixes-windows-update-catalog) — Select the product, architecture and complete download set.
- [Servicing stack updates](https://learn.microsoft.com/en-us/windows/deployment/update/servicing-stack-updates) · [ADV990001, latest servicing stacks](https://msrc.microsoft.com/update-guide/vulnerability/ADV990001)
- [Checkpoint cumulative updates and Catalog usage](https://learn.microsoft.com/en-us/windows/deployment/update/catalog-checkpoint-cumulative-updates) — Server 2025, multiple MSUs and language or feature changes.
- [Microsoft Security Update Guide](https://msrc.microsoft.com/update-guide) — Review security fixes and affected products.

| Release | Known issues | Support dates | Catalog search |
| --- | --- | --- | --- |
| 2016 | [1607 and Server 2016](https://learn.microsoft.com/en-us/windows/release-health/status-windows-10-1607-and-windows-server-2016) | [Lifecycle](https://learn.microsoft.com/en-us/lifecycle/products/windows-server-2016) · [ESU](https://learn.microsoft.com/en-us/windows-server/get-started/extended-security-updates-windows-server-2016) | [OS](https://www.catalog.update.microsoft.com/Search.aspx?q=Windows%20Server%202016%20x64) · [SSU](https://www.catalog.update.microsoft.com/Search.aspx?q=Servicing%20Stack%20Update%20Server%202016) · [.NET](https://www.catalog.update.microsoft.com/Search.aspx?q=.NET%20Framework%20Server%202016%20x64) |
| 2019 | [1809 and Server 2019](https://learn.microsoft.com/en-us/windows/release-health/status-windows-10-1809-and-windows-server-2019) | [Lifecycle](https://learn.microsoft.com/en-us/lifecycle/products/windows-server-2019) | [OS](https://www.catalog.update.microsoft.com/Search.aspx?q=Windows%20Server%202019%20x64) · [.NET](https://www.catalog.update.microsoft.com/Search.aspx?q=.NET%20Framework%20Server%202019%20x64) |
| 2022 | [Server 2022](https://learn.microsoft.com/en-us/windows/release-health/status-windows-server-2022) | [Lifecycle](https://learn.microsoft.com/en-us/lifecycle/products/windows-server-2022) | [OS](https://www.catalog.update.microsoft.com/Search.aspx?q=Microsoft%20server%20operating%20system%20version%2021H2%20x64) · [.NET](https://www.catalog.update.microsoft.com/Search.aspx?q=.NET%20Framework%20Server%2021H2%20x64) |
| 2025 | [Server 2025](https://learn.microsoft.com/en-us/windows/release-health/status-windows-server-2025) | [Lifecycle](https://learn.microsoft.com/en-us/lifecycle/products/windows-server-2025) | [OS](https://www.catalog.update.microsoft.com/Search.aspx?q=Microsoft%20server%20operating%20system%20version%2024H2%20x64) · [.NET](https://www.catalog.update.microsoft.com/Search.aspx?q=.NET%20Framework%20Server%2024H2%20x64) |

Catalog searches can include other products. Use the exact KB download links in the [dated example](december-2026.md) when reproducing that scenario. Check both the server product label and architecture.

## DISM and Windows deployment

| Topic | Microsoft documentation |
| --- | --- |
| Platform and tools | [Supported platforms](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-supported-platforms) · [Windows ADK and WinPE downloads](https://learn.microsoft.com/en-us/windows-hardware/get-started/adk-install) |
| Image paths, logs and scratch space | [DISM global options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-global-options-for-command-line-syntax) · [Edition servicing](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-windows-edition-servicing-command-line-options) |
| Package operations | [MSU and CAB command reference](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-operating-system-package-servicing-command-line-options) · [Add or remove packages offline](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/add-or-remove-packages-offline-using-dism) |
| Mounting and saving | [Modify an image](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/mount-and-modify-a-windows-image-using-dism) · [Image management options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-image-management-command-line-options-s14) |
| Servicing order | [Add updates to an image](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/servicing-the-image-with-windows-updates-sxs) · [Dynamic Update for Windows installation media](https://learn.microsoft.com/en-us/windows/deployment/update/media-dynamic-update) |
| Other components | [Update Windows RE](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/add-update-to-winre) · [Customize Windows PE](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/winpe-mount-and-customize) · [.NET Framework versions and dependencies](https://learn.microsoft.com/en-us/dotnet/framework/migration-guide/versions-and-dependencies) |

## PowerShell command reference

- **DISM** — [Module](https://learn.microsoft.com/en-us/powershell/module/dism/) · [Add-WindowsPackage](https://learn.microsoft.com/en-us/powershell/module/dism/add-windowspackage) · [Get-WindowsPackage](https://learn.microsoft.com/en-us/powershell/module/dism/get-windowspackage) · [Get-WindowsEdition](https://learn.microsoft.com/en-us/powershell/module/dism/get-windowsedition)
- **Image mounts** — [Get-WindowsImage](https://learn.microsoft.com/en-us/powershell/module/dism/get-windowsimage) · [Mount-WindowsImage](https://learn.microsoft.com/en-us/powershell/module/dism/mount-windowsimage) · [Dismount-WindowsImage](https://learn.microsoft.com/en-us/powershell/module/dism/dismount-windowsimage)
- **Storage** — [Mount-DiskImage](https://learn.microsoft.com/en-us/powershell/module/storage/mount-diskimage) · [Dismount-DiskImage](https://learn.microsoft.com/en-us/powershell/module/storage/dismount-diskimage) · [Get-Disk](https://learn.microsoft.com/en-us/powershell/module/storage/get-disk) · [Get-Partition](https://learn.microsoft.com/en-us/powershell/module/storage/get-partition) · [Get-Volume](https://learn.microsoft.com/en-us/powershell/module/storage/get-volume)
- **Hyper-V** — [New-VHD](https://learn.microsoft.com/en-us/powershell/module/hyper-v/new-vhd) · [Mount-VHD](https://learn.microsoft.com/en-us/powershell/module/hyper-v/mount-vhd) · [Dismount-VHD](https://learn.microsoft.com/en-us/powershell/module/hyper-v/dismount-vhd) · [Get-VHD](https://learn.microsoft.com/en-us/powershell/module/hyper-v/get-vhd) · [Test-VHD](https://learn.microsoft.com/en-us/powershell/module/hyper-v/test-vhd)
- **Baseline creation** — [Convert-VHD](https://learn.microsoft.com/en-us/powershell/module/hyper-v/convert-vhd) · [Merge-VHD](https://learn.microsoft.com/en-us/powershell/module/hyper-v/merge-vhd)
- **Evidence** — [Get-FileHash](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/get-filehash) · [Export-Csv](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/export-csv)

## Templates, deployment and recovery

- [Disk Management and virtual hard disks](https://learn.microsoft.com/en-us/windows-server/storage/disk-management/manage-virtual-hard-disks)
- [VHDX differencing disk behavior](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-vhdx/83f6b700-6216-40f0-aa99-9fcb421206e2) · [Parent locator and identity checks](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-vhdx/b6332a98-624d-46b8-bd0e-b77b573662f9)
- [Hyper-V checkpoint and differencing disk troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-server/virtualization/hyper-v-snapshots-checkpoints-differencing-disks)
- [Generalize a Windows installation](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/sysprep--generalize--a-windows-installation) · [Sysprep command-line options](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/sysprep-command-line-options)
- [Windows Update logs](https://learn.microsoft.com/en-us/windows/deployment/update/windows-update-logs) · [Deployment logs](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/deployment-troubleshooting-and-log-files)
- [Troubleshoot 0x800F0823](https://learn.microsoft.com/en-us/troubleshoot/windows-server/installing-updates-features-roles/troubleshoot-windows-update-error-0x800f0823) · [Windows servicing errors](https://learn.microsoft.com/en-us/troubleshoot/windows-server/installing-updates-features-roles/fix-windows-update-errors) · [Windows exit code 3010](https://learn.microsoft.com/en-us/windows/win32/debug/system-error-codes--1700-3999-)

## PowerShell conventions

- [Approved verbs](https://learn.microsoft.com/en-us/powershell/scripting/developer/cmdlet/approved-verbs-for-windows-powershell-commands) · [ShouldProcess](https://learn.microsoft.com/en-us/powershell/scripting/learn/deep-dives/everything-about-shouldprocess)
- [PSScriptAnalyzer rules](https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/rules-recommendations) · [Avoid command aliases](https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/rules/avoidusingcmdletaliases)
- [Comment-based help](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_comment_based_help) · [Windows PowerShell character encoding](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_character_encoding?view=powershell-5.1)
