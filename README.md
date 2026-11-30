# Drive sync for KOReader

Put a file into a Google Drive folder. Tap **Sync now** on the Kindle. The file is in KOReader.

```mermaid
flowchart LR
    A[Claude] --> D[(Google Drive<br/>folder Kindle)]
    B[Computer] --> D
    C[Phone] --> D
    D -- "Sync now (rclone copy)" --> K[Kindle<br/>documents/downloads]
```

- Runs only when you tap **Sync now**. Nothing runs in the background.
- Adds and updates files. Never deletes a file on the Kindle.
- Google Docs arrive as EPUB.
- The Kindle reads Drive as a service account in your own Google Cloud project. It sees only the one
  folder that you share with it.

## Requirements

- A jailbroken Kindle with KOReader and SSH
- A Mac or Linux computer with [gcloud CLI](https://cloud.google.com/sdk/docs/install), `curl` and `unzip`

## Install

```mermaid
flowchart LR
    S1[1. Drive folder] --> S2[2. Service account] --> S3[3. Share folder] --> S4[4. Install] --> S5[5. Restart KOReader]
```

**1. Make the Drive folder.** In Google Drive, make a folder `Kindle`. Save its id (from
`drive.google.com/drive/folders/<id>`):

```sh
git clone https://github.com/bariskayhan93/koreader-drivesync.git && cd koreader-drivesync
mkdir -p ~/.config/drivesync && echo <id> > ~/.config/drivesync/folder_id
```

**2. Make the service account and its key.**

```sh
gcloud auth login
P=kindle-sync-$RANDOM
gcloud projects create $P
gcloud services enable drive.googleapis.com --project $P
gcloud iam service-accounts create kindle-reader --project $P
gcloud iam service-accounts keys create ~/.config/drivesync/sa.json \
  --iam-account kindle-reader@$P.iam.gserviceaccount.com
chmod 600 ~/.config/drivesync/sa.json
echo kindle-reader@$P.iam.gserviceaccount.com
```

**3. Share the folder.** In Google Drive, share `Kindle` with the address that the last command
printed, as **Viewer**.

**4. Install on the Kindle.** `KINDLE` is the SSH host of the Kindle (default `kindle`).

```sh
sh setup/prepare.sh
KINDLE=kindle sh setup/install.sh   # prints "rclone v..." when it works
```

**5. Restart KOReader.** Top menu → Exit → Restart KOReader.

## Use

**Tools → Drive sync → Sync now.** Wi-Fi turns on if it is off. When the sync ends, you see
for example "2 new documents". Tap the message to cancel the sync.

If the sync fails, the message gives the cause: no internet, wrong Kindle clock, key not accepted,
or folder not shared. **Show last log** shows the full log.

**Gesture (optional).** Settings → Taps and gestures → Gesture manager → choose a gesture →
General → **Drive sync: sync now**.

## Settings

Close KOReader, then edit `/mnt/us/koreader/settings.reader.lua`:

| Setting | Default |
|---|---|
| `drivesync_remote` | `gdrive:` (the shared folder) |
| `drivesync_dest` | `/mnt/us/documents/downloads` |

## Remove access

Delete the key in Google Cloud Console → IAM → Service accounts, or stop sharing the folder.

## Send from Claude (optional)

The skill in `skill/send-to-kindle/` makes Claude save the current answer or artifact as a plain
HTML file in the Drive folder `Kindle`. It needs the Google Drive connector.

- Claude Code: `ln -s "$PWD/skill/send-to-kindle" ~/.claude/skills/`
- claude.ai: `cd skill && zip -r send-to-kindle.zip send-to-kindle`, then upload it in
  Settings → Capabilities → Skills.

## Development

```sh
luajit test/test_synclogic.lua
sh test/install_test.sh
```

`drivesync.koplugin/` is the plugin, `setup/` installs it, `docs/` has the design.

MIT License
