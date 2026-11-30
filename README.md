# Drive sync: send work documents to KOReader through Google Drive

Put a file into the Google Drive folder `Kindle`. On the Kindle, tap **Tools → Drive sync → Sync now**.
The file arrives in `/mnt/us/documents/Downloads/Drive`. Nothing runs in the background: rclone runs only during
the sync, then stops.

```
Claude ("send to Kindle") ─┐
Computer (drag to Drive) ──┼─► Google Drive: Kindle/ ──Sync now──► Kindle: documents/Downloads/Drive/
Phone (Share → Drive)    ──┘
```

`rclone copy` only adds and updates files. It never deletes a file on the Kindle. Google Docs in the
folder arrive as EPUB.

## Setup (one time, from the Mac)

You need: a jailbroken Kindle with KOReader and SSH (this repo's host name is `kindle`, port 2222,
in `~/.ssh/config`), and `brew`.

1. Install rclone on the Mac: `brew install rclone`
2. Log in to Google. A browser opens; allow access. The access is read-only.
   ```
   rclone config create gdrive drive scope drive.readonly
   ```
3. In Google Drive, make a folder named `Kindle` in "My Drive".
4. Stage and copy everything to the Kindle:
   ```
   sh drivesync/setup/prepare.sh
   sh drivesync/setup/install.sh
   ```
   `install.sh` prints `rclone v...` from the Kindle when it works.
5. Restart KOReader (top menu → Exit → Restart KOReader).
6. Check: put a file into Drive `Kindle`, then on the Kindle tap Tools → Drive sync → Sync now.
   You see "1 new document".

Without SSH, run the same `tar` copy with any other way to reach `/mnt/us`.

## On the Kindle

| Path | What |
|---|---|
| `/mnt/us/extensions/drivesync/bin/rclone` | rclone for linux-arm-v7 (about 80 MB) |
| `/mnt/us/extensions/drivesync/rclone.conf` | your Google login. rclone writes the refreshed token back here |
| `/mnt/us/extensions/drivesync/cacert.pem` | certificates for HTTPS |
| `/mnt/us/extensions/drivesync/last.log` | the log of the last sync (Tools → Drive sync → Show last log) |
| `/mnt/us/koreader/plugins/drivesync.koplugin/` | the plugin |

To use other folders, set `drivesync_remote` and `drivesync_dest` in
`/mnt/us/koreader/settings.reader.lua` while KOReader is closed.

## Tests (on the Mac)

```
sh drivesync/test/install_test.sh
luajit drivesync/test/test_synclogic.lua
```
