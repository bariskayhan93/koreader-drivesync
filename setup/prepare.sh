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

# A fixed rclone release, tested on the Kindle PW3 (5.16.2.1.1). To move to a new release: change both
# lines (checksum from https://downloads.rclone.org/<version>/SHA256SUMS) and test on the Kindle.
RCLONE_VERSION=v1.76.0
RCLONE_SHA256=${DS_RCLONE_SHA256:-090e1e2ce0f2a27c6c5ad5b2a2f7bbf7570933f3523e8bf83cb25ee50115f885}
ZIP="$CACHE/rclone-$RCLONE_VERSION-linux-arm-v7.zip"

mkdir -p "$CACHE"
if [ "${DS_OFFLINE:-0}" != 1 ]; then
  if [ ! -f "$ZIP" ]; then
    echo "Downloading rclone $RCLONE_VERSION for linux-arm-v7 ..."
    curl -fsSL -o "$ZIP" "https://downloads.rclone.org/$RCLONE_VERSION/rclone-$RCLONE_VERSION-linux-arm-v7.zip"
  fi
  echo "Downloading the CA bundle ..."
  curl -fsSL -o "$CACHE/cacert.pem" https://curl.se/ca/cacert.pem
fi
if [ "$(shasum -a 256 "$ZIP" 2>/dev/null | cut -d' ' -f1)" != "$RCLONE_SHA256" ]; then
  echo "$ZIP: wrong checksum (or missing). Delete it and run again." >&2
  exit 1
fi
rm -f "$CACHE/rclone"
unzip -o -j -q "$ZIP" '*/rclone' -d "$CACHE"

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
