# Baseline validation checklist

[Repository guide](../README.md) · [Hyper-V steps](../docs/hyper-v.md) · [CSV template](servicing-record.csv)

Use one record per image, stage and KB. Record observations separately from expected values. Store populated copies and lab evidence **outside the public repository**. The example file is a header-only CSV.

## Before servicing

- [ ] Record the working disk, unchanged parent or source WIM, selected index, edition, build, installation option and architecture.
- [ ] Confirm the VM is fully shut down, the planned write target is disposable and the previous baseline is recoverable.
- [ ] Identify the host DISM version, OS volume and free space on the image, host and scratch volumes.
- [ ] Review the target KB, known issues and product lifecycle. Confirm the Catalog selection, architecture and required files.
- [ ] Record the starting SSU, cumulative update identities and pending operations. Save a package inventory and file hashes.

## After each package stage

- [ ] Preserve the DISM exit code or the cmdlet result, log path and any restart indication.
- [ ] Compare package inventories and record the exact observed state. Investigate missing, partially installed or skipped updates.
- [ ] Confirm each required earlier stage before proceeding. Record separate .NET or WinRE servicing when applicable.
- [ ] Close the mount using the correct mechanism. For a directly attached VHDX, detach before copying.

## Disposable deployment test

- [ ] Verify the test disk’s parent and identity. Attach only the disposable copy to an isolated VM of the correct generation.
- [ ] Complete specialization, deployment and required restarts without an external update source changing the result.
- [ ] Verify the edition and full build. Confirm the intended package completed and did not roll back. Inspect CBS and event logs if the build differs.
- [ ] Confirm the required roles, features, drivers and applications work. Record any exceptions.
- [ ] Shut down the test guest, release its disk and record the disposition of the candidate.

The following read-only command runs **inside the disposable test VM** after setup. It does no servicing. The registry reports the update build revision (UBR).

```powershell
$Version = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
[pscustomobject]@{
    Edition          = $Version.EditionID
    InstallationType = $Version.InstallationType
    Build            = '{0}.{1}' -f $Version.CurrentBuildNumber, $Version.UBR
}
```

## Publish a baseline internally

- [ ] Use the unbooted serviced child as the conversion source. Give the new standalone disk a distinct name.
- [ ] Verify the virtual capacity, empty parent path, disk type and `Test-VHD` result.
- [ ] Test a disposable copy or child of the final baseline. Record the actual build and the date of the successful deployment.
- [ ] Keep the old parent while any children depend on it. Retain the rollback copy and the validation record according to local policy.
- [ ] Exclude VHDX files, Windows packages, machine identifiers, hashes of internal images and raw logs from the public GitHub repository.

## Suggested CSV usage

Use UTC timestamps such as `2026-12-19T20:15:00Z`. Use labels such as `Offline`, `Test copy` or `Final validation` for the stage. If a package is pending, leave `ObservedBootBuild` blank until a deployment has been checked. Preserve an offline row even when a sibling later succeeds. Suggested decisions include `Hold`, `Retest` and `Approved`.
