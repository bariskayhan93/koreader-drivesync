#!/bin/sh
# prepare.sh - stages everything the Kindle needs in drivesync/setup/out/, laid out as under /mnt/us:
#   extensions/drivesync/bin/rclone      rclone for linux-arm-v7 (downloaded)
#   extensions/drivesync/cacert.pem      Mozilla CA bundle (downloaded; the Kindle's own one may be old)
#   extensions/drivesync/rclone.conf     your rclone config with the [gdrive] remote
#   koreader/plugins/drivesync.koplugin  the KOReader plugin from this repo
# Then run install.sh to copy it to the Kindle.
# Env: RCLONE_CONF (default ~/.config/rclone/rclone.conf), DS_OUT, DS_CACHE, DS_OFFLINE=1 (tests: no downloads)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
CONF=${RCLONE_CONF:-$HOME/.config/rclone/rclone.conf}
OUT=${DS_OUT:-$HERE/out}
CACHE=${DS_CACHE:-$HERE/out-cache}

if ! grep -q '^\[gdrive\]' "$CONF" 2>/dev/null; then
  echo "No [gdrive] remote in $CONF." >&2
  echo "Make it first:  rclone config create gdrive drive scope drive.readonly" >&2
  exit 1
fi

mkdir -p "$CACHE"
if [ "${DS_OFFLINE:-0}" != 1 ]; then
  if [ ! -f "$CACHE/rclone" ]; then
    echo "Downloading rclone for linux-arm-v7 ..."
    curl -fsSL -o "$CACHE/rclone.zip" https://downloads.rclone.org/rclone-current-linux-arm-v7.zip
    unzip -o -j -q "$CACHE/rclone.zip" '*/rclone' -d "$CACHE"
    rm -f "$CACHE/rclone.zip"
  fi
  echo "Downloading the CA bundle ..."
  curl -fsSL -o "$CACHE/cacert.pem" https://curl.se/ca/cacert.pem
fi

rm -rf "$OUT"
K="$OUT/extensions/drivesync"
mkdir -p "$K/bin" "$OUT/koreader/plugins"
cp "$CACHE/rclone" "$K/bin/rclone"
chmod +x "$K/bin/rclone"
cp "$CACHE/cacert.pem" "$K/cacert.pem"
cp "$CONF" "$K/rclone.conf"
chmod 600 "$K/rclone.conf"
cp -R "$HERE/../drivesync.koplugin" "$OUT/koreader/plugins/"
echo "Staged in $OUT. Next: sh $HERE/install.sh"
