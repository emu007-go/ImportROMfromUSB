# USB ROM Importer for ROCKNIX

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
