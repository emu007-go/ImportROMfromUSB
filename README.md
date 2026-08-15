# USB ROM Importer for ROCKNIX

*Tested on Retroid Pocket Flip 2.*

## Installation

You can copy these files to your handheld over the network via SSH (using an SFTP client like FileZilla or WinSCP) or by inserting the SD card into your computer:

1. Copy the `usb-rom-importer` directory to `/storage/apps/` on your handheld.
2. Copy the `Import ROMs from USB.sh` script to `/storage/roms/ports/` on your handheld.
3. Restart EmulationStation or reboot your device so the new port appears.

## Usage

Put ROMs on a USB drive using the same system directory names that ROCKNIX
uses. Either of these layouts works:

```text
USB/roms/gba/
USB/roms/psx/
USB/roms/ps2/
USB/roms/switch/
```

or:

```text
USB/gba/
USB/psx/
USB/ps2/
USB/switch/
```

On the handheld, open **Ports → Import ROMs from USB**. The importer:

- detects USB mass storage automatically;
- mounts it read-only when ROCKNIX has not already mounted it;
- copies locally with `rsync` and visible progress;
- shows one overall percentage, speed, and ETA without flooding the screen;
- filters macOS metadata such as `.DS_Store` and `._*`;
- skips ROM files already present on the handheld;
- keeps resumable partial transfers separately;
- safely unmounts the USB drive when finished; and
- refreshes EmulationStation after the result window is closed.

The last run is logged at:

```text
/storage/apps/usb-rom-importer/logs/last-import.log
```
