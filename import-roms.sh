#!/bin/bash

set -uo pipefail

APP_ROOT="/storage/apps/usb-rom-importer"
ROM_ROOT="/storage/roms"
MOUNT_ROOT="/storage/.usb-rom-import"
LOG_DIR="$APP_ROOT/logs"
LOG_FILE="$LOG_DIR/last-import.log"
USB_DEVICE=""
USB_MOUNT=""

mkdir -p "$LOG_DIR" "$MOUNT_ROOT"
: > "$LOG_FILE"

say() {
  printf '%s\n' "$*" | tee -a "$LOG_FILE"
}

find_usb_partition() {
  best_device=""
  best_size=0

  for sys_partition in /sys/class/block/sd*[0-9]; do
    [ -e "$sys_partition" ] || continue

    resolved_path=$(readlink -f "$sys_partition" 2>/dev/null || true)
    case "$resolved_path" in
      */usb*/*) ;;
      *) continue ;;
    esac

    partition_name=$(basename "$sys_partition")
    partition_device="/dev/$partition_name"
    filesystem=$(blkid -s TYPE -o value "$partition_device" 2>/dev/null || true)
    case "$filesystem" in
      exfat|vfat|ntfs|ext2|ext3|ext4) ;;
      *) continue ;;
    esac

    partition_size=$(cat "$sys_partition/size" 2>/dev/null || printf '0')
    case "$partition_size" in
      ''|*[!0-9]*) partition_size=0 ;;
    esac

    if [ "$partition_size" -gt "$best_size" ]; then
      best_device="$partition_device"
      best_size="$partition_size"
    fi
  done

  [ -n "$best_device" ] || return 1
  printf '%s\n' "$best_device"
}

mounted_at() {
  awk -v device="$1" '$1 == device { print $2; exit }' /proc/mounts \
    | sed 's/\\040/ /g'
}

unmount_usb() {
  if [ -n "$USB_MOUNT" ] && grep -q "^$USB_DEVICE " /proc/mounts 2>/dev/null; then
    sync
    umount "$USB_DEVICE" >/dev/null 2>&1 || true
  fi
}

trap unmount_usb EXIT INT TERM

say "USB ROM Importer"
say "================"
say "Waiting for a USB storage drive..."

attempt=0
while [ "$attempt" -lt 20 ]; do
  USB_DEVICE=$(find_usb_partition 2>/dev/null || true)
  [ -n "$USB_DEVICE" ] && break
  attempt=$((attempt + 1))
  sleep 1
done

if [ -z "$USB_DEVICE" ]; then
  say ""
  say "ERROR: No USB storage partition was detected."
  say "Reconnect the drive firmly while the screen is awake, then try again."
  exit 1
fi

FILESYSTEM=$(blkid -s TYPE -o value "$USB_DEVICE" 2>/dev/null || true)
LABEL=$(blkid -s LABEL -o value "$USB_DEVICE" 2>/dev/null || true)
say "Found: $USB_DEVICE (${LABEL:-unlabeled}, ${FILESYSTEM:-unknown})"

USB_MOUNT=$(mounted_at "$USB_DEVICE")
if [ -z "$USB_MOUNT" ]; then
  USB_MOUNT="$MOUNT_ROOT/$(basename "$USB_DEVICE")"
  mkdir -p "$USB_MOUNT"

  if [ "$FILESYSTEM" = "exfat" ] && command -v fsck.exfat >/dev/null 2>&1; then
    say "Checking the exFAT filesystem without making changes..."
    fsck.exfat -n "$USB_DEVICE" >> "$LOG_FILE" 2>&1 || \
      say "WARNING: The USB filesystem needs repair; copying will remain read-only."
  fi

  if ! mount -o ro "$USB_DEVICE" "$USB_MOUNT"; then
    say "ERROR: Could not mount $USB_DEVICE read-only."
    exit 1
  fi
else
  say "Using existing mount: $USB_MOUNT"
fi

SOURCE_ROOT="$USB_MOUNT"
if [ -d "$USB_MOUNT/roms" ]; then
  SOURCE_ROOT="$USB_MOUNT/roms"
elif [ -d "$USB_MOUNT/ROMS" ]; then
  SOURCE_ROOT="$USB_MOUNT/ROMS"
fi

say "Source: $SOURCE_ROOT"
say "Destination: $ROM_ROOT"
say "Existing ROM files will not be overwritten."
say ""

directory_list="$MOUNT_ROOT/source-directories.txt"
find "$SOURCE_ROOT" -mindepth 1 -maxdepth 1 -type d -print > "$directory_list"

sources=()
systems=()
matched=0
while IFS= read -r source_directory; do
  system_name=$(basename "$source_directory")
  destination_directory="$ROM_ROOT/$system_name"

  case "$system_name" in
    .*|'System Volume Information'|'lost+found') continue ;;
  esac

  if [ ! -d "$destination_directory" ]; then
    say "Skipping unknown system folder: $system_name"
    continue
  fi

  matched=$((matched + 1))
  sources+=("$source_directory")
  systems+=("$system_name")
done < "$directory_list"

rm -f "$directory_list"

if [ "$matched" -eq 0 ]; then
  unmount_usb
  USB_MOUNT=""
  say ""
  say "No matching ROM folders were found."
  say "On the USB drive, create roms/<system>/ folders using ROCKNIX names"
  say "such as roms/gba, roms/psx, roms/ps2, or roms/switch."
  exit 1
fi

system_list=$(IFS=,; printf '%s' "${systems[*]}")
say "Systems: $system_list"
say ""
say "Overall progress (updates every 5%):"

progress_filter() {
  tr '\r' '\n' |
  awk '
    BEGIN {
      next_mark = 0
      last_percent = -1
    }

    {
      sub(/^[[:space:]]+/, "", $0)
      if ($2 !~ /^[0-9]+%$/) {
        next
      }

      percent = $2
      sub(/%$/, "", percent)
      percent += 0

      if (percent < next_mark && percent != 100) {
        next
      }
      if (percent == last_percent) {
        next
      }

      printf "  [%3d%%]  %-9s copied  %-11s  ETA %s\n", \
        percent, $1, $3, $4
      fflush()
      last_percent = percent

      while (next_mark <= percent) {
        next_mark += 5
      }
    }
  '
}

failed=0
if ! rsync -rtvh \
    --ignore-existing \
    --partial-dir=.rsync-partial \
    --info=name0,progress2 \
    --exclude='.DS_Store' \
    --exclude='._*' \
    --exclude='.Spotlight-V100/' \
    --exclude='.Trashes/' \
    --exclude='System Volume Information/' \
    "${sources[@]}" "$ROM_ROOT/" 2>&1 |
    progress_filter |
    tee -a "$LOG_FILE"; then
  failed=1
fi

sync
unmount_usb
USB_MOUNT=""

say ""
if [ "$failed" -ne 0 ]; then
  say "Import stopped because rsync reported an error."
  say "See: $LOG_FILE"
  exit 1
fi

say "Import complete. Existing files were preserved."
say "The USB drive is safely unmounted and can now be removed."
say "Close this window to refresh EmulationStation."
