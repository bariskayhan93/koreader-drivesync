---
name: send-to-kindle
description: Send the current artifact, document, notes or answer to the owner's Kindle. Use when the user says "send to Kindle", "send this to my Kindle", "put this on my Kindle", "Kindle'a gönder", "Kindle'a at" or similar. Converts the content to one plain HTML file that KOReader can show, and saves it in the Google Drive folder "Kindle" with the Google Drive connector.
---

# Send to Kindle

The owner reads on a Kindle with KOReader. A KOReader plugin copies the Google Drive folder `Kindle`
to the Kindle when the owner taps **Sync now**. Your job: put one readable file into that folder.

## 1. Choose the content

- If the user names something ("send the plan", "send the last artifact"), use that.
- Else use the most recent artifact or document in this conversation. If there is none, use your
  last substantial answer.
- If more than one thing fits and the choice is not clear, ask in one short question.

## 2. Write one HTML file

KOReader shows HTML **without JavaScript** and with only simple CSS. Write the content again for that
reader. Do not copy the artifact's source.

- `<!DOCTYPE html>`, `<meta charset="utf-8">`, a `<title>`. Language attribute to match the text.
- Use only: `h1`–`h3`, `p`, `ul`/`ol`/`li`, `table` (with `border="1"`), `pre`/`code`, `blockquote`,
  `strong`/`em`, `a`, `hr`.
- No `<script>`, no `<style>` blocks longer than a few lines, no external CSS, no web fonts, no
  `<iframe>`, no forms or buttons.
- Interactive parts: a chart becomes a table of its numbers plus one sentence that says what it shows.
  A diagram becomes a numbered list or a short description. Tabs and accordions become sections.
- Images: leave them out unless they are essential and small; then inline them as a `data:` URI.
- Keep all the text. The Kindle screen is small, so prefer short paragraphs and narrow tables
  (split a wide table into two).

## 3. Save it to Drive

1. Find the folder: `search_files` with
   `title = 'Kindle' and mimeType = 'application/vnd.google-apps.folder' and parentId = 'root'`.
   If it does not exist, **stop**. Do not create it: a new folder is not shared with the Kindle's
   service account, so the Kindle would never get the file. Tell the user to follow
   `drivesync/README.md`, Setup steps 2 and 4 (make the folder, share it with `kindle-reader`).
2. `create_file` with:
   - `title`: `YYYY-MM-DD <short title>.html` (today's date; a title of 2–6 words; none of
     `/ \ : ? " * < > |`, because the Kindle's FAT storage refuses them)
   - `parentId`: the folder id
   - `contentMimeType`: `text/html`
   - `disableConversionToGoogleType`: `true` (else Drive makes a Google Doc; that still syncs as EPUB,
     but loses tables and code formatting)
   - `textContent`: the HTML
3. If a file with the same title exists, add ` (2)` to the new title. Do not overwrite.

## 4. Reply

One line: the file name, then "Tap Sync now on the Kindle." Nothing else.
