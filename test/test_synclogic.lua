-- test_synclogic.lua - tests for drivesync.koplugin/synclogic.lua (no KOReader needed).
-- run from the repo root:  luajit drivesync/test/test_synclogic.lua
package.path = "drivesync/drivesync.koplugin/?.lua;" .. package.path
local S = require("synclogic")

local failed = 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then print("ok   - " .. name) else print("FAIL - " .. name .. ": " .. tostring(err)); failed = failed + 1 end
end
local function eq(got, want)
    if got ~= want then error(string.format("got %q, want %q", tostring(got), tostring(want)), 2) end
end
local function has(s, part)
    if not s:find(part, 1, true) then error(string.format("%q does not contain %q", s, part), 2) end
end

local function opts(over)
    local o = {
        rclone = "/mnt/us/extensions/drivesync/bin/rclone",
        config = "/mnt/us/extensions/drivesync/rclone.conf",
        cacert = "/mnt/us/extensions/drivesync/cacert.pem",
        remote = "gdrive:Kindle",
        dest   = "/mnt/us/documents/Downloads/Drive",
        log    = "/mnt/us/extensions/drivesync/last.log",
    }
    for k, v in pairs(over or {}) do o[k] = v end
    return o
end

local NEW1 = "2026/11/30 13:00:01 INFO  : 2026-11-30 Çalışma notları.html: Copied (new)\n"
local NEW2 = "2026/11/30 13:00:02 INFO  : report.pdf: Copied (new)\n"
local UPD1 = "2026/11/30 13:00:03 INFO  : plan.epub: Copied (replaced existing)\n"

test("DEFAULTS has the paths of the spec", function()
    eq(S.DEFAULTS.remote, "gdrive:")
    eq(S.DEFAULTS.dest, "/mnt/us/documents/Downloads/Drive")
    eq(S.DEFAULTS.rclone, "/mnt/us/extensions/drivesync/bin/rclone")
    eq(S.DEFAULTS.config, "/mnt/us/extensions/drivesync/rclone.conf")
    eq(S.DEFAULTS.cacert, "/mnt/us/extensions/drivesync/cacert.pem")
    eq(S.DEFAULTS.log, "/mnt/us/extensions/drivesync/last.log")
end)

test("build_command copies, never syncs", function()
    local c = S.build_command(opts())
    has(c, "copy 'gdrive:Kindle' '/mnt/us/documents/Downloads/Drive'")
    has(c, "--drive-export-formats epub,pdf")
    has(c, "--config '/mnt/us/extensions/drivesync/rclone.conf'")
    has(c, "--log-file '/mnt/us/extensions/drivesync/last.log'")
    has(c, "--log-level INFO")
    -- /mnt/us is FAT: names with ? " * < > | \\ : must be encoded, or each sync fails
    has(c, "--local-encoding Slash,LtGt,DoubleQuote,Colon,Question,Asterisk,Pipe,BackSlash,Ctl,RightSpace,RightPeriod,InvalidUtf8,Dot")
    eq(c:sub(1, 15), "SSL_CERT_FILE='")
    -- light on the Kindle: low CPU priority, small Go heap, one file at a time
    has(c, "GOGC=50 nice -n 10 '/mnt/us/extensions/drivesync/bin/rclone' copy")
    has(c, "--transfers 1 --checkers 2")
    if c:find(" sync ", 1, true) then error("command contains ' sync '") end
end)

test("build_command quotes a path with a single quote", function()
    has(S.build_command(opts{ dest = "/mnt/us/it's here" }), [['/mnt/us/it'\''s here']])
end)

test("count_changes counts new and updated files", function()
    local c = S.count_changes(NEW1 .. NEW2 .. UPD1)
    eq(c.new, 2); eq(c.updated, 1)
end)

test("count_changes on an empty log", function()
    local c = S.count_changes("")
    eq(c.new, 0); eq(c.updated, 0)
end)

test("summary: 2 new", function() eq(S.summary(0, NEW1 .. NEW2), "2 new documents") end)
test("summary: 1 new", function() eq(S.summary(0, NEW1), "1 new document") end)
test("summary: 1 new, 1 updated", function() eq(S.summary(0, NEW1 .. UPD1), "1 new document, 1 updated") end)
test("summary: only updated", function() eq(S.summary(0, UPD1), "1 document updated") end)
test("summary: nothing new", function() eq(S.summary(0, ""), "No new documents") end)

test("summary: folder missing", function()
    eq(S.summary(3, "ERROR : Attempt 1/3 failed with 1 errors and: directory not found\n"),
       "No Drive folder 'Kindle' — check that it is shared with kindle-reader")
end)

test("summary: folder not shared or deleted (404 with root_folder_id)", function()
    eq(S.summary(1, "NOTICE: Failed to copy: couldn't list directory: googleapi: Error 404: File not found: ., notFound\n"),
       "No Drive folder 'Kindle' — check that it is shared with kindle-reader")
end)

test("summary: wrong clock", function()
    eq(S.summary(1, "x509: certificate has expired or is not yet valid: current time 2010-01-01\n"),
       "Sync failed: check the Kindle clock")
end)

test("summary: key revoked or clock off by minutes", function()
    eq(S.summary(1, 'oauth2: cannot fetch token: 400 Bad Request Response: {"error": "invalid_grant", "error_description": "Invalid JWT Signature."}\n'),
       "Sync failed: Drive key not accepted — check the Kindle clock, or make a new key")
end)

test("summary: no internet", function()
    eq(S.summary(1, "dial tcp: lookup www.googleapis.com: no such host\n"), "Sync failed: no internet")
end)

test("summary: other failure", function()
    eq(S.summary(7, "anything else"), "Sync failed (code 7) — see last log")
end)

test("exit_code: Lua 5.1 style raw status", function()
    eq(S.exit_code(0), 0); eq(S.exit_code(3 * 256), 3)
end)
test("exit_code: Lua 5.2 style (ok, how, code)", function()
    eq(S.exit_code(true, "exit", 0), 0); eq(S.exit_code(nil, "exit", 3), 3)
end)
test("exit_code: killed by a signal is a failure", function()
    eq(S.exit_code(nil, "signal", 9), 128 + 9)
end)

test("kill_command stops only this plugin's rclone copy", function()
    eq(S.kill_command(opts()), "pkill -f '[/]mnt/us/extensions/drivesync/bin/rclone copy'")
end)

if failed > 0 then print(failed .. " test(s) failed"); os.exit(1) end
print("all tests passed")
