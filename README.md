# Drive sync for KOReader

A KOReader plugin that copies new files from one Google Drive folder to a Kindle. Put a file into
the Drive folder `Kindle`, then tap **Tools → Drive sync → Sync now** on the Kindle. The file arrives
in `/mnt/us/documents/downloads`.

```
Claude ("send to Kindle") ─┐
Computer (drag to Drive)  ─┼─► Google Drive: Kindle/ ──Sync now──► Kindle: documents/downloads/
Phone (Share → Drive)     ─┘
```

- Nothing runs in the background. rclone runs only during a sync, then stops.
- `rclone copy` only adds and updates files. It never deletes a file on the Kindle.
- Google Docs in the folder arrive as EPUB.
- The Kindle reads Drive as a Google **service account** in your own Google Cloud project. It can read
  only the folder that you share with it. No third-party app gets access, and no login expires.

## Requirements

- A jailbroken Kindle with KOReader and SSH. Tested on a Paperwhite 3, firmware 5.16.2.1.1.
- An SSH host entry for the Kindle in `~/.ssh/config`. `install.sh` uses the host `kindle`; set
  `KINDLE=<host>` to use a different one.
- A Mac or Linux computer with `curl`, `unzip`, `shasum` and the
  [gcloud CLI](https://cloud.google.com/sdk/docs/install) (on a Mac: `brew install --cask gcloud-cli`).

## Install

1. Get the code and log in to Google Cloud:
   ```
   git clone https://github.com/bariskayhan93/koreader-drivesync.git
   cd koreader-drivesync
   gcloud auth login
   ```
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
   as **Viewer**. Turn off "Notify people".
5. Stage the files, then copy them to the Kindle:
   ```
   sh setup/prepare.sh
   sh setup/install.sh
   ```
   `prepare.sh` downloads rclone v1.76.0 for linux-arm-v7 (checksum pinned) and a CA bundle.
   `install.sh` prints `rclone v...` from the Kindle when it works. Without SSH, copy the contents of
   `setup/out/` to `/mnt/us` some other way.
6. Restart KOReader (top menu → Exit → Restart KOReader).
7. Test: put a file into the Drive folder `Kindle`, then tap Tools → Drive sync → Sync now. You see
   "1 new document".

To remove the access: delete the key in Google Cloud Console → IAM → Service accounts, or stop
sharing the folder.

## Use

| Menu item | What it does |
|---|---|
| Tools → Drive sync → **Sync now** | Turns on Wi-Fi if necessary, copies new and changed files, and shows a count. Tap to cancel. |
| Tools → Drive sync → **Show last log** | Shows the rclone log of the last sync. |

If a sync fails, the message names the cause: no internet, wrong Kindle clock, key not accepted, or
folder not shared.

**Gesture (optional).** The plugin adds the action **Drive sync: sync now** to the gesture manager.
It binds no gesture itself. To bind one: Settings → Taps and gestures → Gesture manager → choose a
free gesture → General → **Drive sync: sync now**.

**Other folders.** Close KOReader, then set `drivesync_remote` (default `gdrive:`) and
`drivesync_dest` (default `/mnt/us/documents/downloads`) in `/mnt/us/koreader/settings.reader.lua`.

## Files on the Kindle

| Path | What |
|---|---|
| `/mnt/us/koreader/plugins/drivesync.koplugin/` | the plugin |
| `/mnt/us/extensions/drivesync/bin/rclone` | rclone for linux-arm-v7 (about 80 MB) |
| `/mnt/us/extensions/drivesync/rclone.conf` | remote `gdrive:` = the folder `Kindle`, read-only |
| `/mnt/us/extensions/drivesync/sa.json` | the service account key |
| `/mnt/us/extensions/drivesync/cacert.pem` | CA certificates for HTTPS |
| `/mnt/us/extensions/drivesync/last.log` | the log of the last sync |

## Claude skill "send to Kindle" (optional)

`skill/send-to-kindle/SKILL.md` makes Claude write the current artifact or answer as one plain HTML
file (no JavaScript; charts become tables) into the Drive folder `Kindle`. Claude needs the Google
Drive connector.

- Claude Code: `ln -s "$PWD/skill/send-to-kindle" ~/.claude/skills/send-to-kindle`
- claude.ai and the phone app: `cd skill && zip -r send-to-kindle.zip send-to-kindle`, then upload
  the zip in claude.ai → Settings → Capabilities → Skills.

## Repository

| Path | What |
|---|---|
| `drivesync.koplugin/` | the plugin: `main.lua` (KOReader UI), `synclogic.lua` (command line and messages, no KOReader needed) |
| `setup/` | `prepare.sh` stages the files, `install.sh` copies them over SSH |
| `skill/` | the Claude skill |
| `test/` | tests that run on the computer, without a Kindle |
| `docs/` | the design and the implementation plan |

Run the tests from the repository root:

```
luajit test/test_synclogic.lua
sh test/install_test.sh
```

## License

MIT. See [LICENSE](LICENSE).
