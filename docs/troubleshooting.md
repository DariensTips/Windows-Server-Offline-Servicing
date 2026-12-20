# Diagnose an offline servicing failure

[Repository guide](../README.md) · [Release rules](releases.md) · [Microsoft references](references.md)

Stop the sequence at the first unexpected result. Keep the original baseline unchanged. Record the target OS, DISM version, package filename, current state, timestamp and full error. Preserve the logs before retrying. A package operation may have changed the image before failing.

## Interpret the result

| Observation | Meaning and next action |
| --- | --- |
| `0` | DISM returned successfully. Confirm the expected package identity and state in the offline inventory. |
| `3010` or `RestartNeeded = True` | Completion requires a restart. For an offline target, plan the guest boot during validation. Restarting the technician computer cannot complete guest servicing. |
| `Installed` | The package is installed in the inspected image. Still validate a deployment. |
| `Install Pending` or `InstallPending` | An online phase remains. Log it and boot a disposable deployment to verify completion. |
| `Staged` | Content is available. Verify whether the package still needs installation. |
| `Superseded` | A newer package may cover it. Identify the active replacement and check prerequisites. |
| `UninstallPending` or `PartiallyInstalled` | Stop and investigate the previous operation before adding more updates. |
| No visible change | Verify the target, prior state and log. A duplicate or `PreventPending` skip may have occurred. |
| `0x800F0823` | CBS requires a newer servicing stack. Compare the current and required versions in the logs and check the target KB. |
| `0x800F081E` | Package inapplicable. Recheck product, build family, architecture, supersedence, image type, SSU and prerequisites. |
| Error 87 | Check arguments, paths, quoting and the installed DISM version. Verify that the option is supported for an offline target. |
| Access denied or read-only media | Check elevation, write access, disk attachment mode, volume encryption, VM state and ownership of the mount. |
| Space or extraction error | Check the guest volume, host VHDX volume and local scratch space. WinPE often needs an explicit scratch directory on disk. |
| Server 2025 update cannot be resolved | Rebuild the isolated package folder from the target Catalog download list. Confirm release, architecture and every required checkpoint. |
| Test child cannot open | Check the unchanged parent, path and identity. Inspect `Get-VHD` and `Test-VHD`. Restore the correct chain from backup if necessary. |

## Find the relevant records

Prefer the dedicated log supplied with `/LogPath` or `-LogPath`. The normal host default is `%WINDIR%\Logs\DISM\dism.log`. Inspect CBS records for package-level details. Use the CBS path referenced by DISM and check the offline Windows directory where available. After a test deployment, inspect that guest's own logs for first-boot actions.

```powershell
$ImageRoot = 'E:\'
$LogPath = 'C:\Servicing\Runs\Example\Add-Package.log'
$LogFiles = @(
    $LogPath
    (Join-Path -Path $env:SystemRoot -ChildPath 'Logs\DISM\dism.log')
    (Join-Path -Path $ImageRoot -ChildPath 'Windows\Logs\CBS\CBS.log')
)
foreach ($LogFile in $LogFiles) {
    if (Test-Path -LiteralPath $LogFile -PathType Leaf) {
        Select-String -LiteralPath $LogFile -Pattern '0x800f', 'requires Servicing Stack', 'failed', 'pending' |
            Select-Object -Last 20 -Property Path, LineNumber, Line
    }
}
```

Correlate timestamps with the specific servicing session. A prior failure in a shared log can be unrelated. Preserve the first relevant CBS error and the final DISM exit code. Sanitize logs before sharing them.

## When a prerequisite cannot complete offline

1. Verify the prerequisite identity on the actual working image. A successful test on another copy does not change this disk.
2. If the target can be staged under Microsoft's instructions, verify each stage and record any pending work. If CBS blocks the next stage, stop.
3. To keep the baseline generalized and the workflow offline, choose a newer qualifying source image or retain the last successful offline stage and finish further updates during deployment.
4. If a maintenance boot is unavoidable, treat that as a separate image-building cycle. Use a disposable maintenance copy, finish servicing, follow supported generalization and shutdown procedures where applicable, and capture a fresh candidate. Never promote the boot-tested sibling as an untouched generalized template.

## Recover safely

- **Working VHDX** — Close handles, detach the disk and keep the failed child and logs until diagnosis is complete. Recreate the child from a known-good parent. Detaching cannot undo direct writes.
- **Mounted WIM** — Use `Get-WindowsImage -Mounted` or `dism.exe /Get-MountedImageInfo` to identify the correct mount. Discard an uncommitted failed WIM mount if appropriate, and start again from a clean copy.
- **Broken chain** — Preserve all members. Avoid forced parent-ID changes, ad hoc renaming and manual deletion of Hyper-V checkpoint files.
- **Boot failure** — Microsoft limits `/RevertPendingActions` to recovery of a nonbooting offline Windows installation. It is unsuitable for clearing normal pending work in a deployment template.

Avoid forced applicability overrides, manual removal of `pending.xml`, component store deletions and irreversible cleanup as a way to make the next update install. Keep the prior baseline available for rollback.

[Microsoft DISM package limitations](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/dism-operating-system-package-servicing-command-line-options) · [Servicing stack error 0x800F0823](https://learn.microsoft.com/en-us/troubleshoot/windows-server/installing-updates-features-roles/troubleshoot-windows-update-error-0x800f0823) · [Windows return codes](https://learn.microsoft.com/en-us/windows/win32/debug/system-error-codes--1700-3999-)
