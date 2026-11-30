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

The Kindle reads Drive as a **Google service account**: a robot account in your own Google Cloud
project. You share only the folder `Kindle` with it, as Viewer. It can not see the rest of your Drive.
No third-party app gets access, and there is no login that expires.

1. Install the tools: `brew install --cask gcloud-cli`, then log in: `gcloud auth login`
2. In Google Drive, make a folder named `Kindle` in "My Drive". Copy its id from the address
   (`drive.google.com/drive/folders/<id>`) and save it:
   ```
   mkdir -p ~/.config/drivesync && echo <id> > ~/.config/drivesync/folder_id
   ```
3. Make the project, the service account and its key:
   ```
   P=kindle-sync-$RANDOM
   gcloud projects create $P
   gcloud services enable drive.googleapis.com --project $P
   gcloud iam service-accounts create kindle-reader --project $P --display-name "Kindle reader"
   gcloud iam service-accounts keys create ~/.config/drivesync/sa.json \
     --iam-account kindle-reader@$P.iam.gserviceaccount.com
   chmod 600 ~/.config/drivesync/sa.json
   ```
4. In Google Drive, share the folder `Kindle` with `kindle-reader@<project>.iam.gserviceaccount.com`
   as **Viewer** (turn off "Notify people").
5. Stage and copy everything to the Kindle:
   ```
   sh drivesync/setup/prepare.sh
   sh drivesync/setup/install.sh
   ```
   `install.sh` prints `rclone v...` from the Kindle when it works.
6. Restart KOReader (top menu → Exit → Restart KOReader).
7. Check: put a file into Drive `Kindle`, then on the Kindle tap Tools → Drive sync → Sync now.
   You see "1 new document".

To revoke the access: delete the key in Google Cloud Console → IAM → Service accounts, or stop
sharing the folder.

Without SSH, run the same `tar` copy with any other way to reach `/mnt/us`.

## A gesture for Sync now (optional)

The plugin adds the action **Drive sync: sync now** to KOReader's gesture manager. It binds no
gesture by itself. To use one: Settings (gear) → Taps and gestures → Gesture manager → Multiswipe →
choose a free multiswipe, for example **down-up**, which was free in the file browser on 2026-11-30 →
General → **Drive sync: sync now**. KOReader takes all touch input while it runs, so this does not
change any stock Kindle gesture.

## On the Kindle

| Path | What |
|---|---|
| `/mnt/us/extensions/drivesync/bin/rclone` | rclone for linux-arm-v7 (about 80 MB) |
| `/mnt/us/extensions/drivesync/sa.json` | the service account key (reads only the folder `Kindle`) |
| `/mnt/us/extensions/drivesync/rclone.conf` | remote `gdrive:` = the folder `Kindle`, read-only |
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

## The Claude skill "send to Kindle"

`drivesync/skill/send-to-kindle/SKILL.md` makes Claude write the current artifact as one plain HTML file
(no JavaScript; charts become tables) into Drive `Kindle`. Claude needs the Google Drive connector.

- Claude Code (Mac): `ln -s "$PWD/drivesync/skill/send-to-kindle" ~/.claude/skills/send-to-kindle`
- claude.ai and the phone app: `cd drivesync/skill && zip -r send-to-kindle.zip send-to-kindle`, then
  upload the zip in claude.ai → Settings → Capabilities → Skills. The phone app uses the same skills.

Tested 2026-11-30: the Drive connector's `create_file` with `contentMimeType: text/html` and
`disableConversionToGoogleType: true` keeps a plain `text/html` file (not a Google Doc).
