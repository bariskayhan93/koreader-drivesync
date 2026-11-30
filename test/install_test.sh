#!/bin/sh
# install_test.sh - tests drivesync/setup/prepare.sh and install.sh on this computer, with no Kindle.
# A fake "ssh" first in PATH ignores the host and runs the remote command here, so install.sh unpacks
# into a temp folder that stands in for /mnt/us. prepare.sh runs with DS_OFFLINE=1 (no downloads).
# Needs: sh, tar.   run:  sh drivesync/test/install_test.sh
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
T=$(mktemp -d /tmp/ds-install.XXXXXX)
trap 'rm -rf "$T"; exit $RC' EXIT
RC=1
FAIL=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "FAIL - $1"; FAIL=1; fi; }

mkdir -p "$T/bin" "$T/cache" "$T/us"
printf '#!/bin/sh\nshift\nexec sh -c "$1"\n' > "$T/bin/ssh"; chmod +x "$T/bin/ssh"
printf '#!/bin/sh\necho "rclone v1.0-test"\n' > "$T/cache/rclone"
echo "-----BEGIN CERTIFICATE-----" > "$T/cache/cacert.pem"
printf '[gdrive]\ntype = drive\nscope = drive.readonly\n' > "$T/good.conf"
printf '[other]\ntype = s3\n' > "$T/bad.conf"

# 1) prepare.sh refuses a config without a [gdrive] remote
DS_OFFLINE=1 DS_CACHE="$T/cache" DS_OUT="$T/out-bad" RCLONE_CONF="$T/bad.conf" \
  sh "$ROOT/drivesync/setup/prepare.sh" >"$T/bad.log" 2>&1
check "prepare.sh refuses a config without [gdrive]" '[ $? -ne 0 ] && grep -q gdrive "$T/bad.log"'

# 2) prepare.sh stages the Kindle layout
DS_OFFLINE=1 DS_CACHE="$T/cache" DS_OUT="$T/out" RCLONE_CONF="$T/good.conf" \
  sh "$ROOT/drivesync/setup/prepare.sh" >"$T/prep.log" 2>&1
check "prepare.sh succeeds with a [gdrive] config" '[ $? -eq 0 ]'

# 3) install.sh copies it to the Kindle (here: $T/us) and the binary runs
PATH="$T/bin:$PATH" KINDLE=fake DS_ROOT="$T/us" DS_OUT="$T/out" \
  sh "$ROOT/drivesync/setup/install.sh" >"$T/inst.log" 2>&1
check "install.sh succeeds" '[ $? -eq 0 ]'
K="$T/us/extensions/drivesync"
check "rclone runs from the kit"      '"$K/bin/rclone" version 2>/dev/null | grep -q "rclone v"'
check "rclone.conf is in the kit"     'grep -q "\[gdrive\]" "$K/rclone.conf"'
check "cacert.pem is in the kit"      '[ -s "$K/cacert.pem" ]'
check "the plugin folder is copied"   '[ -f "$T/us/koreader/plugins/drivesync.koplugin/_meta.lua" ]'

[ $FAIL -eq 0 ] && { echo "all install tests passed"; RC=0; }
