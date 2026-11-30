# Kindle Drive Sync Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One tap in KOReader copies the Google Drive folder `Kindle` to `/mnt/us/documents/Downloads/Drive`; Claude puts documents into that folder when the owner says "send to Kindle".

**Architecture:** A KOReader plugin runs the `rclone` binary in a subprocess on demand (no background process). Pure logic (command, log parsing, messages) is in one Lua module with tests that run on the Mac. A Claude skill writes a JavaScript-free HTML file to Drive with the Google Drive connector. A setup kit on the Mac copies rclone, its config and the plugin to the Kindle over SSH (port 2222).

**Tech Stack:** KOReader plugin API (Lua/LuaJIT), rclone `linux-arm-v7`, POSIX sh / busybox on the Kindle, SSH (`kindle`) from the Mac, Claude skill (`SKILL.md`).

**Spec:** `docs/superpowers/specs/2026-11-30-kindle-drive-sync-design.md`

## Global Constraints

- Device: Kindle Paperwhite 3, firmware 5.16.2.1.1, jailbroken, KOReader installed. No USB.
- Remote: `gdrive:Kindle`. Local folder: `/mnt/us/documents/Downloads/Drive`.
- Kit folder on the Kindle: `/mnt/us/extensions/drivesync/` with `bin/rclone`, `rclone.conf`, `cacert.pem`, `last.log`.
- Plugin folder on the Kindle: `/mnt/us/koreader/plugins/drivesync.koplugin/`.
- rclone remote: name `gdrive`, type `drive`, `scope = drive.readonly`.
- Command uses `rclone copy` (never `sync`), with `--drive-export-formats epub,pdf`, and `SSL_CERT_FILE` set to the kit's `cacert.pem`.
- Trigger: only the menu item "Drive sync → Sync now". No auto-sync, no background process.
- KOReader UI must not freeze during a sync. Only one sync at a time.
- Claude output: one HTML file, no JavaScript, no external CSS or fonts, name `YYYY-MM-DD <short title>.html`, in Drive folder `Kindle`.
- Repo layout: all new code under `drivesync/`. Do not change `serve.py` or `web/`.

## Review Focus

1. Wi-Fi is off when the owner taps "Sync now" → KOReader asks to turn Wi-Fi on, then the sync starts; it does not fail silently. (Task 3, device check.)
2. File names with spaces and Turkish letters (`2026-11-30 Çalışma notları.html`) → arrive with the same name and open. (Task 2 command quoting test; Task 1 device check.)
3. No internet, expired token, or wrong clock (TLS error) → a short message that names the cause, and the log is kept; no freeze. (Task 2 `summary` tests on exit codes and log text.)
4. The Drive folder `Kindle` does not exist or is empty → "No Drive folder 'Kindle'" or "No new documents", not an error dump. (Task 2 tests.)
5. The owner taps "Sync now" again while a sync runs → second tap shows "Sync already running". (Task 3 device check.)

---

### Task 1: rclone runs on the Kindle (setup kit over SSH + guide)

This task proves the main risk first. Stop the plan and report if `rclone version` fails on the device.
The Kindle has SSH on port 2222; the Mac's `~/.ssh/config` names it `kindle` (user root). Facts read
on 2026-11-30: armv7l, firmware 5.16.2.1.1, clock correct, `/mnt/us` is `fuse.fsp` without `noexec`,
`curl` and `wget` present, 2.6 GB free.

**Files:**
- Create: `drivesync/setup/prepare.sh` (Mac: downloads rclone `linux-arm-v7` and `cacert.pem`, copies `~/.config/rclone/rclone.conf` and `drivesync/drivesync.koplugin/`, stages them in `drivesync/setup/out/` with the Kindle layout: `extensions/drivesync/...`, `koreader/plugins/drivesync.koplugin/...`)
- Create: `drivesync/setup/install.sh` (Mac: `tar -C out -cf - . | ssh "$KINDLE" "tar -xf - -C '$DS_ROOT'"`, then `ssh "$KINDLE" "chmod +x $DS_ROOT/extensions/drivesync/bin/rclone"`)
- Create: `drivesync/README.md` (owner guide)
- Modify: `.gitignore` (add `drivesync/setup/out/`, `rclone.conf`)
- Test: `drivesync/test/install_test.sh`

**Interfaces:**
- Produces: on the Kindle, `/mnt/us/extensions/drivesync/bin/rclone`, `rclone.conf`, `cacert.pem`, and the plugin folder.
- Produces: `install.sh` reads env `KINDLE` (default `kindle`) and `DS_ROOT` (default `/mnt/us`). `prepare.sh` reads env `RCLONE_CONF` (default `~/.config/rclone/rclone.conf`) and `DS_OFFLINE=1` (skip downloads, for tests).

- [ ] **Step 1: Write `drivesync/test/install_test.sh`** in the style of `test/runner.sh`: in a temp dir, put a fake `ssh` first in `PATH` that ignores its host argument and runs `sh -c "$2"` locally; stage `out/` with `DS_OFFLINE=1`, a dummy `rclone` script that prints `rclone v1.0-test`, a dummy conf with `[gdrive]`; run `KINDLE=x DS_ROOT=$T/us sh drivesync/setup/install.sh`. Assert: `$T/us/extensions/drivesync/bin/rclone version` prints `rclone v`; `rclone.conf` and `cacert.pem` exist; `$T/us/koreader/plugins/drivesync.koplugin/` exists. Assert also that `prepare.sh` exits non-zero with a conf that has no `[gdrive]`.
- [ ] **Step 2: Run it.** `sh drivesync/test/install_test.sh` → FAIL (no scripts).
- [ ] **Step 3: Write `prepare.sh` and `install.sh`.** `prepare.sh`: `https://downloads.rclone.org/rclone-current-linux-arm-v7.zip`, `https://curl.se/ca/cacert.pem`; refuse with a clear message if the conf has no `[gdrive]`. Both scripts `set -eu`.
- [ ] **Step 4: Run it.** → PASS.
- [ ] **Step 5: Write `drivesync/README.md`**: (1) `brew install rclone`; (2) `rclone config create gdrive drive scope drive.readonly` and the browser login; (3) make the Drive folder `Kindle`; (4) `sh drivesync/setup/prepare.sh && sh drivesync/setup/install.sh`; (5) restart KOReader; (6) the check below.
- [ ] **Step 6: Device check over SSH.** Owner puts `2026-11-30 Çalışma notları.html` into Drive `Kindle`. Run:
  ```
  ssh kindle 'export SSL_CERT_FILE=/mnt/us/extensions/drivesync/cacert.pem
    /mnt/us/extensions/drivesync/bin/rclone version
    /mnt/us/extensions/drivesync/bin/rclone --config /mnt/us/extensions/drivesync/rclone.conf lsf gdrive:Kindle'
  ```
  Expected: a version line, then the test file name with correct letters. After one hour, run the `lsf` again and `grep expiry` the Kindle conf: the expiry is newer (token refresh writes back).
- [ ] **Step 7: Commit.** `git add drivesync .gitignore && git commit -m "drivesync: setup kit that puts rclone on the Kindle over SSH"`

### Task 2: Pure sync logic module

**Files:**
- Create: `drivesync/drivesync.koplugin/synclogic.lua`
- Test: `drivesync/test/test_synclogic.lua`, run with `luajit` (`brew install luajit`; KOReader uses LuaJIT).

**Interfaces:**
- Produces:
  - `synclogic.build_command(opts) -> string` — `opts = {rclone, config, cacert, remote, dest, log}`; returns one shell line: `SSL_CERT_FILE=<cacert> <rclone> copy <remote> <dest> --config <config> --drive-export-formats epub,pdf --log-file <log> --log-level INFO`. Every path single-quoted (escape `'` as `'\''`).
  - `synclogic.count_changes(log_text) -> {new = int, updated = int}` — counts lines containing `: Copied (new)` and `: Copied (replaced existing)`.
  - `synclogic.summary(exit_code, log_text) -> string` — the message the owner sees.
  - `synclogic.DEFAULTS` — table with the Global Constraints paths.

- [ ] **Step 1: Write the failing tests** (plain `assert`, no framework):
  - `build_command` with `dest = "/mnt/us/documents/Downloads/Drive"` and `remote = "gdrive:Kindle"` contains `copy 'gdrive:Kindle' '/mnt/us/documents/Downloads/Drive'`, contains `--drive-export-formats epub,pdf`, starts with `SSL_CERT_FILE='`, and does not contain ` sync `.
  - `build_command` with `dest = "/mnt/us/it's here"` contains `'/mnt/us/it'\''s here'`.
  - `count_changes` on a log with two `INFO  : 2026-11-30 Çalışma notları.html: Copied (new)` style lines and one `: Copied (replaced existing)` returns `{new=2, updated=1}`; on `""` returns `{new=0, updated=0}`.
  - `summary(0, <2 new>)` == `"2 new documents"`; `summary(0, <1 new>)` == `"1 new document"`; `summary(0, <1 new, 1 updated>)` == `"1 new document, 1 updated"`; `summary(0, "")` == `"No new documents"`.
  - `summary(3, "...directory not found...")` == `"No Drive folder 'Kindle'"`.
  - `summary(1, "...x509: certificate has expired or is not yet valid...")` == `"Sync failed: check the Kindle clock"`.
  - `summary(1, "...invalid_grant...")` == `"Sync failed: Google login expired — run rclone config again"`.
  - `summary(1, "...dial tcp: lookup www.googleapis.com...")` == `"Sync failed: no internet"`.
  - `summary(7, "anything else")` == `"Sync failed (code 7) — see last log"`.
- [ ] **Step 2: Run.** `luajit drivesync/test/test_synclogic.lua` → FAIL (module not found). Set `package.path` in the test to `drivesync/drivesync.koplugin/?.lua;` .. `package.path`.
- [ ] **Step 3: Implement `synclogic.lua`.** Use `string.find(text, pattern, 1, true)` (plain find) for log matching; check the specific failure texts in the order of the tests before the generic message.
- [ ] **Step 4: Run.** → prints `all tests passed`, exit 0.
- [ ] **Step 5: Commit.** `git commit -m "drivesync: sync command and result messages"`

### Task 3: KOReader plugin UI

**Files:**
- Create: `drivesync/drivesync.koplugin/_meta.lua` (`name = "drivesync"`, `fullname = _("Drive sync")`, one-line description)
- Create: `drivesync/drivesync.koplugin/main.lua`

**Interfaces:**
- Consumes: `synclogic.build_command`, `synclogic.summary`, `synclogic.DEFAULTS` (Task 2).
- Produces: menu "Drive sync" in the Tools menu (file manager and reader), items "Sync now" and "Show last log".

- [ ] **Step 1: Implement `main.lua`.** `WidgetContainer:extend{ name = "drivesync", is_doc_only = false }`; `init` calls `self.ui.menu:registerToMainMenu(self)`; `addToMainMenu(menu_items)` adds `menu_items.drivesync` with `sorting_hint = "tools"`.
  - "Sync now": if `self.running` → `InfoMessage` "Sync already running". Else `NetworkMgr:runWhenOnline(function() ... end)` (this asks to turn Wi-Fi on), then `Trapper:wrap` + `Trapper:dismissableRunInSubprocess(fn, _("Syncing with Google Drive…"))`, where `fn` runs `os.execute(build_command(DEFAULTS))` and returns the exit code. Read `last.log`, show `InfoMessage{ text = summary(code, log), timeout = 4 }`. If the file manager is open (`require("apps/filemanager/filemanager").instance`), call its `onRefresh()`. Clear `self.running` in every path (dismiss included).
  - `os.execute` in LuaJIT returns the status code; normalise `true/0` and `code*256` forms to a plain exit code in one local helper.
  - "Show last log": `TextViewer` with the last 4 KB of `last.log`, or "No sync yet".
  - Truncate `last.log` before each run (`--log-file` appends).
  - Remote and local folder: `G_reader_settings:readSetting("drivesync_remote")` and `("drivesync_dest")`, each falling back to `DEFAULTS`. No menu for them in this version (spec Part 2 settings; change by editing `settings.reader.lua`).
- [ ] **Step 2: Unit tests still pass.** `luajit drivesync/test/test_synclogic.lua` → `all tests passed`.
- [ ] **Step 3: Install on the Kindle.** `sh drivesync/setup/prepare.sh && sh drivesync/setup/install.sh`, then restart KOReader.
- [ ] **Step 4: Device checks** (each expected result must hold):
  - Tools → Drive sync → Sync now, with the test file in Drive → "1 new document"; the file is in `Downloads/Drive` and opens.
  - Sync now again → "No new documents".
  - Wi-Fi off, Sync now → KOReader asks to turn Wi-Fi on, then syncs.
  - Tap Sync now twice fast → "Sync already running".
  - Rename the Drive folder to `Kindle2`, Sync now → "No Drive folder 'Kindle'". Rename it back.
  - During a sync the "Syncing…" box is shown and the UI still draws.
  - After the sync, `ssh kindle 'ps | grep [r]clone'` shows nothing.
- [ ] **Step 5: Commit.** `git commit -m "drivesync: KOReader menu to sync the Drive folder on demand"`

### Task 4: Claude "send to Kindle" skill

**Files:**
- Create: `drivesync/skill/send-to-kindle/SKILL.md`
- Modify: `drivesync/README.md` (how to install the skill: symlink to `~/.claude/skills/send-to-kindle` for Claude Code; zip and upload in claude.ai Settings → Capabilities → Skills for the phone)

**Interfaces:**
- Consumes: Drive folder `Kindle` (Task 1); the plugin downloads whatever lands there (Task 3).

- [ ] **Step 1: Test the Drive connector** (implementer, in a Claude session with the Google Drive connector): create `2026-11-30 connector test.html` with a `<h1>`, a table and a `<pre>` block in folder `Kindle`. Read back its metadata. Record in the README which one happened: `text/html` file, or a Google Doc (`application/vnd.google-apps.document`). Run Sync now on the Kindle and open the result (HTML or the exported EPUB). Expected: heading, table and code block are readable.
- [ ] **Step 2: Write `SKILL.md`.** Frontmatter `name: send-to-kindle`; description triggers: "send to Kindle", "Kindle'a gönder", "put this on my Kindle". Body, from the spec Part 3: take the current artifact or document; write one HTML file (no `<script>`, no external CSS, no web fonts; headings, paragraphs, lists, tables, `<pre>`; charts and diagrams → a table or a text description; small inline images only); find or use the folder `Kindle` with the Drive connector; name `YYYY-MM-DD <short title>.html`; reply with one line naming the file and "Tap Sync now on the Kindle". Include the Step 1 finding (which MIME type to ask for).
- [ ] **Step 3: Check the skill.** In Claude Code with the skill installed, make a small artifact with a chart and say "send to Kindle". Expected: one file in Drive `Kindle` with no `<script>`; the chart is a table; Sync now on the Kindle shows "1 new document" and the file opens.
- [ ] **Step 4: Commit.** `git commit -m "drivesync: Claude skill that sends a document to the Kindle folder"`
