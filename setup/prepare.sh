#!/bin/sh
# prepare.sh - stages everything the Kindle needs in drivesync/setup/out/, laid out as under /mnt/us:
#   extensions/drivesync/bin/rclone      rclone for linux-arm-v7 (downloaded)
#   extensions/drivesync/cacert.pem      Mozilla CA bundle (downloaded; the Kindle's own one may be old)
#   extensions/drivesync/sa.json         the Google service account key (it can read only the shared folder)
#   extensions/drivesync/rclone.conf     made here: remote [gdrive] = that folder, read-only
#   koreader/plugins/drivesync.koplugin  the KOReader plugin from this repo
# Then run install.sh to copy it to the Kindle.
# Env: DS_SA_KEY (default ~/.config/drivesync/sa.json), DS_FOLDER_ID (default: the contents of
#      ~/.config/drivesync/folder_id), DS_OUT, DS_CACHE, DS_OFFLINE=1 (tests: no downloads)
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
CFG=$HOME/.config/drivesync
KEY=${DS_SA_KEY:-$CFG/sa.json}
if [ -z "${DS_FOLDER_ID+x}" ] && [ -f "$CFG/folder_id" ]; then DS_FOLDER_ID=$(cat "$CFG/folder_id"); fi
FOLDER=${DS_FOLDER_ID:-}
OUT=${DS_OUT:-$HERE/out}
CACHE=${DS_CACHE:-$HERE/out-cache}

if ! grep -q '"type": *"service_account"' "$KEY" 2>/dev/null; then
  echo "$KEY is not a Google service account key. See drivesync/README.md, Setup." >&2
  exit 1
fi
if [ -z "$FOLDER" ]; then
  echo "DS_FOLDER_ID is empty: give the id of the Drive folder Kindle (or write it to $CFG/folder_id)." >&2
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
cp "$KEY" "$K/sa.json"
chmod 600 "$K/sa.json"
printf '[gdrive]\ntype = drive\nscope = drive.readonly\nservice_account_file = /mnt/us/extensions/drivesync/sa.json\nroot_folder_id = %s\n' \
  "$FOLDER" > "$K/rclone.conf"
cp -R "$HERE/../drivesync.koplugin" "$OUT/koreader/plugins/"
echo "Staged in $OUT. Next: sh $HERE/install.sh"
