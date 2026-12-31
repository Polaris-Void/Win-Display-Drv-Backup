<div align="center">

# Win-Display-Drv-Backup

**Back up and restore your GPU/display drivers with two double-clicks — native PnPUtil, nothing to install.**

`Backup.bat` exports every third-party Display-class driver package from the Windows driver store to `%SystemDrive%\Backup_Display_Driver`; `Restore.bat` installs them back with `pnputil /add-driver … /install`. The pair is made for the classic ritual: clean Windows reinstall, no internet yet, and a graphics driver that is already on disk.

[![offline 100%](https://img.shields.io/badge/offline-100%25-0b7d72)](#privacy)
[![zero dependencies](https://img.shields.io/badge/dependencies-0-2ea44f)](#requirements)
[![no telemetry](https://img.shields.io/badge/telemetry-none-0b7d72)](#privacy)
[![Apache 2.0 license](https://img.shields.io/badge/license-Apache--2.0-blue)](#license)

English | [فارسی](README.FA.md)

</div>

---

**Download (V6):** [release page](https://github.com/Polaris-Void/Win-Display-Drv-Backup/releases/tag/V6) · [Backup.bat](https://github.com/Polaris-Void/Win-Display-Drv-Backup/releases/download/V6/Backup.bat) · [Restore.bat](https://github.com/Polaris-Void/Win-Display-Drv-Backup/releases/download/V6/Restore.bat) · [Win-Display-Drv-Backup.zip](https://github.com/Polaris-Void/Win-Display-Drv-Backup/releases/download/V6/Win-Display-Drv-Backup.zip)


## What it does

- **Backup** — asks Windows (via `Get-WindowsDriver -Online`) for installed
  driver packages in the **Display** class (GUID
  `{4d36e968-e325-11ce-bfc1-08002be10318}`) that are third-party (`oem*.inf`),
  then exports each one with `pnputil /export-driver` into
  `%SystemDrive%\Backup_Display_Driver` (usually `C:\Backup_Display_Driver`).
  In-box Microsoft basic display drivers are intentionally skipped.
- **Restore** — verifies the backup folder exists and contains `.inf`
  files, shows how many `.inf` files it found and asks for a `Y/N`
  confirmation, then installs every package under it (subfolders
  included) with `pnputil /add-driver … /subdirs /install`. Answering
  `N` changes nothing.

Both scripts self-elevate (UAC) — cancelling the UAC prompt changes
nothing and the script says so. The first (unelevated) process waits for
the elevated copy and exits with the same exit code, so a caller checking
`errorlevel` sees the real result. Backup asks for one confirmation before
writing anything (that single confirmation explicitly says it will add to
the existing packages when older ones are already in the folder), prints
per-driver status with an exported/failed count, and Restore shows
PnPUtil's own per-package output. They distinguish
“no third-party display drivers found” from real errors, and close after
5 seconds on normal completion or confirmation cancellation; cancelling
or failing UAC elevation instead waits for a key press. Exit code `3010` from PnPUtil is reported as success with a
restart required, not as a failure.

## Features

- Display-class only — no bloated full-driver-store dump
- Native tools only: `pnputil` + PowerShell's `Get-WindowsDriver`
- Clear exit reporting: success / none found / failure with code; `3010` = success, restart required. Script exit codes: `0` success (including `3010`), `1` error, `2` cancelled, `3` nothing to do
- Backup and Restore both ask for confirmation before writing/installing (Restore shows the INF file count)
- Restore validates the backup before touching anything
- Fully offline; the backup is plain driver packages you can copy anywhere

<a name="requirements"></a>
## Requirements

Windows 10/11 with PowerShell (built in) and administrator rights
(requested via UAC). The administrator check tries `net session` first
and falls back to a PowerShell Administrators-role check, so a disabled
Server service does not block an already-elevated administrator; if
PowerShell itself is blocked, that fallback cannot run. If the backup
path exists as a file, both scripts stop with a clear error; if it is a
junction/symlink, its real target (resolved via PowerShell) is shown
before the confirmation. Backup needs a third-party GPU driver installed;
restore needs the backup folder at `%SystemDrive%\Backup_Display_Driver`.

## Usage

1. **Before** reinstalling Windows (or swapping GPUs): run `Backup.bat`,
   approve UAC, and wait for `[SUCCESS]`.
2. Copy `%SystemDrive%\Backup_Display_Driver` somewhere safe — another drive or USB.
   A backup on the partition you are about to format is not a backup.
3. **After** the reinstall: put the folder back at
   `%SystemDrive%\Backup_Display_Driver`, run `Restore.bat`, approve UAC and
   confirm with `Y` when asked.
4. Restart Windows so the restored display driver takes over (required
   if the script reports exit code `3010`).

> ⚠️ **Restore installs every `.inf` under the backup folder.** Only put
> driver packages there that you trust and that match your hardware.
> Driver packages are kernel-level code — treat the backup folder like an
> installer you downloaded.
>
> ⚠️ **Backups accumulate.** Running `Backup.bat` again into the same
> folder is meant to keep older driver versions next to the new ones and
> Restore installs all of them; if PnPUtil refuses to export over an
> already-present package folder, that driver is reported as an error
> instead. The script
> warns and asks for confirmation when the folder already contains
> packages; for a clean backup,
> rename or delete the old folder first, then run Backup again.

## Exactly what changes

<table width="100%">
<thead><tr><th align="left">Script</th><th align="left">Effect</th></tr></thead>
<tbody>
<tr><td align="left"><code>Backup.bat</code></td><td align="left">Creates <code>%SystemDrive%\Backup_Display_Driver</code> if needed; exports third-party Display driver packages into it. Installs/uninstalls nothing</td></tr>
<tr><td align="left"><code>Restore.bat</code></td><td align="left">Adds and installs all driver packages under that folder into the driver store; a restart is recommended</td></tr>
<tr><td align="left">Registry / settings</td><td align="left">Only what Windows itself writes when a driver is installed</td></tr>
</tbody></table>

## Undo

There is nothing to undo after a backup (delete the folder). After a
restore, remove the driver the normal Windows way — Device Manager →
Display adapters → Uninstall device (tick “attempt to remove the driver”
to also drop the package), or `pnputil /delete-driver oemXX.inf /uninstall`.

## FAQ

**Does it back up all drivers?** No — Display class only, third-party
packages only. That is the point: small, fast, exactly the GPU driver.

**“No third-party Display class drivers found”?** Your GPU is running on
the in-box Microsoft Basic Display Adapter; there is nothing to export.

**Can I restore on a different PC / GPU?** Matching, properly signed
packages can install, but a driver for different hardware simply won't
bind, and unsigned or wrong-architecture packages may be rejected.
Back up per machine.

<a name="privacy"></a>
## Privacy

Fully offline. No network requests, no telemetry — `pnputil` and
PowerShell run locally, and the backup never leaves your disk unless you
copy it.

## License

Released under the [Apache License 2.0](LICENSE). See [SECURITY.md](SECURITY.md)
for the security policy and legal disclaimer; report issues through the
repository's Issues tab.
