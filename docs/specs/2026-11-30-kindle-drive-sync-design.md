# Send work documents to KOReader through Google Drive — design

Date: 2026-11-30
Status: draft, waiting for approval

## Intent

The owner reads work documents on a jailbroken Kindle Paperwhite 3 (firmware 5.16.2.1.1) with KOReader.
Today each transfer needs the Mac and many manual steps. The owner wants to send a document in one
step from any place where they already work: a chat with Claude (phone or Mac), a file on the
Mac, a file on the phone. The first and most important source is Claude artifacts.

Google Drive is the sync point. All devices can write to it. The Kindle only reads from it.

## Goals

- One step to send a document, from each source:
  - Claude chat: the owner says "send to Kindle".
  - Mac: drag a file into the Drive folder `Kindle`.
  - Phone: Share → Drive → `Kindle`.
- One tap on the Kindle: a "Sync now" item in KOReader gets the new files.
- No load on the battery or memory when the owner does not sync. Nothing runs in the background.
- A short message on the Kindle after a sync, for example "2 new documents".

## Non-goals

- Highlights and notes do not go back to Drive. The chain goes in one direction.
- No sync while the Kindle sleeps (the Kindle stops Wi-Fi in sleep).
- No full display of interactive artifacts (JavaScript, live charts). Only their text and static content.
- No support for other Kindle models or firmware in the first version.

## Anti-goals (failures even if the code works)

- The Mac becomes necessary again for a normal transfer.
- A sync deletes a document on the Kindle that the owner is reading. (Use copy, not mirror.)
- The sync makes KOReader freeze while it runs.
- A background process stays alive and uses battery or memory.
- The Google access expires and the owner must log in again from the Mac.

## Constraints

- Device: Kindle Paperwhite 3, jailbroken, KOReader installed, ARMv7 (i.MX6). Firmware 5.16.2.1.1 uses
  the soft-float system (not `kindlehf`). rclone is a static Go binary, so this does not matter for it.
- Storage: user space is `/mnt/us`. Books are in `/mnt/us/documents`.
- KOReader shows HTML without JavaScript and with only basic CSS.
- Claude artifacts are private pages on claude.ai. The Kindle can not log in and open them. Claude must
  convert the content before it goes to Drive.
- Claude on the phone and on the Mac can write to Google Drive with the Google Drive connector.
- TLS on the Kindle: the system certificate store may be old. rclone must use a CA bundle that we supply.
- The Kindle clock must be correct, or TLS and the Google login fail.

## Approaches

Considered for the Kindle side:

1. **rclone, run by a KOReader plugin — chosen by the owner.** rclone is a tested program that handles
   the Google login and refreshes the token without help. Cost: one binary of about 50 MB on the Kindle,
   and one config file made on the Mac one time.
2. **Lua only, the plugin talks to the Google Drive API.** No extra binary. But we must write the OAuth
   login, token refresh and download code. More work, and it breaks more easily.
3. **Move to Dropbox and use KOReader's own cloud storage.** No code. But the owner must leave Google
   Drive, the KOReader Dropbox sync has had token and large-file problems, and it is not automatic.

Rejected earlier: Syncthing (needs a second device that is always on), an OPDS server (needs hosting),
Send-to-Kindle email (goes to the Amazon library, not to KOReader).

## Design

### Data flow

```
Claude chat ──"send to Kindle"──┐
Mac Finder ── drag ────────────┼──► Google Drive: Kindle/ ──rclone copy──► /mnt/us/documents/Downloads/Drive/ ──► KOReader
Phone ── Share → Drive ─────────┘
```

### Part 1 — rclone on the Kindle (one-time setup)

- Binary: official rclone release for `linux-arm-v7`, at `/mnt/us/extensions/drivesync/bin/rclone`.
- Access (changed 2026-11-30, owner decision): a **Google service account** in the owner's own Cloud
  project. The owner shares only the Drive folder `Kindle` with it, as Viewer. Its JSON key goes to
  `/mnt/us/extensions/drivesync/sa.json`. `prepare.sh` writes `rclone.conf`: remote `gdrive`, type `drive`,
  `scope = drive.readonly`, `service_account_file`, `root_folder_id` = the `Kindle` folder id. The remote
  is therefore `gdrive:`. Reasons: rclone's shared OAuth client_id is retired during 2026; an OAuth token
  reads the whole Drive; a service account reads only the shared folder and has no expiring login.
- CA bundle: `/mnt/us/extensions/drivesync/cacert.pem` (Mozilla bundle). Set `SSL_CERT_FILE` to it.
- The copy of these three files to the Kindle uses the same Wi-Fi method as the jailbreak (`serve.py`),
  or SSH (port 2222, host `kindle`). No USB.

### Part 2 — KOReader plugin `drivesync.koplugin`

- Command:
  ```
  rclone copy gdrive:Kindle /mnt/us/documents/Downloads/Drive \
    --config <conf> --drive-export-formats epub,pdf \
    --log-file <log> --log-level INFO --stats-one-line
  ```
  `copy` adds and updates files. It never deletes files on the Kindle.
  `--drive-export-formats epub,pdf` makes Google Docs in the folder arrive as EPUB.
- Trigger: only the menu item "Drive sync → Sync now" (the owner's decision). If Wi-Fi is off, ask
  KOReader to turn it on first. Do not start a second sync while one runs.
- No auto-sync in the first version. rclone runs only for the time of one sync, then stops. It uses
  about 30–60 MB of RAM for that time; the Kindle has 512 MB.
- Runs in a subprocess, so the UI does not freeze.
- After the sync: count new files from the rclone log, show "N new documents" for some seconds, and
  refresh the file browser if it is open. On failure: show a short message and keep the log.
- Menu items: "Sync now", "Show last log".
- Settings: remote path (default `gdrive:Kindle`), local folder (default `/mnt/us/documents/Downloads/Drive`).

### Part 3 — Claude skill "send to Kindle"

- One `SKILL.md`, used in Claude Code (Mac) and uploaded as a skill to claude.ai (phone).
- When the owner says "send to Kindle" (or "Kindle'a gönder"), Claude:
  1. Takes the current artifact or document.
  2. Writes it as **one HTML file that works without JavaScript**: plain headings, paragraphs, lists,
     tables, `<pre>` for code, no external CSS, no web fonts. Charts and diagrams become a table or a
     text description. Images: only if they can be inline and small.
  3. Writes it to the Drive folder `Kindle` with the Google Drive connector. File name:
     `YYYY-MM-DD <short title>.html`.
  4. Tells the owner the file name in one line.
- If the Drive connector can not write a plain `.html` file and makes a Google Doc instead, this still
  works: rclone exports the Google Doc as EPUB (see Part 2). The builder must test which one happens.

## Left to the builder

- The exact KOReader APIs for the subprocess and for the file browser refresh.
- How to find "new files" (rclone log lines or a file list before and after).
- The test on the real Drive connector (plain HTML file or Google Doc).
- The step-by-step setup guide for Part 1, in the README style of this repo.

## Open risks

- rclone `linux-arm-v7` on this Kindle: not tested yet. First task: run `rclone version` on the device.
- rclone RAM use on a large folder. Keep the `Kindle` folder small; the owner can move old files out.
