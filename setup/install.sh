#!/bin/sh
# install.sh - copies what prepare.sh staged to the Kindle over SSH, then checks that rclone runs there.
# It overwrites the kit and the plugin; it never touches /mnt/us/documents.
# Env: KINDLE (ssh host, default kindle), DS_ROOT (default /mnt/us), DS_OUT (default ./out)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
KINDLE=${KINDLE:-kindle}
ROOT=${DS_ROOT:-/mnt/us}
OUT=${DS_OUT:-$HERE/out}

[ -x "$OUT/extensions/drivesync/bin/rclone" ] || { echo "Run prepare.sh first." >&2; exit 1; }

echo "Copying to $KINDLE:$ROOT ..."
COPYFILE_DISABLE=1 tar -C "$OUT" -cf - . | ssh "$KINDLE" "mkdir -p '$ROOT' && tar -xf - -C '$ROOT'"
ssh "$KINDLE" "chmod +x '$ROOT/extensions/drivesync/bin/rclone' && '$ROOT/extensions/drivesync/bin/rclone' version | head -1"
echo "Done. Restart KOReader to load the plugin."
