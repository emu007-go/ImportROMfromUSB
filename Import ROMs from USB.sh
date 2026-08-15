#!/bin/sh

. /etc/profile

APP_ROOT="/storage/apps/usb-rom-importer"

set_kill set "-9 rsync import-roms.sh text_viewer"
text_viewer -w -f 26 -t "Import ROMs from USB" -s "$APP_ROOT/import-roms.sh"
set_kill stop

# Refresh the game list after the result window is closed.
systemctl restart essway.service >/dev/null 2>&1 || true
