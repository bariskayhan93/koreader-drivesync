-- synclogic.lua - the parts of Drive sync that do not need KOReader: the rclone command line,
-- reading its log, and the message the owner sees. Tested by drivesync/test/test_synclogic.lua.
local M = {}

local KIT = "/mnt/us/extensions/drivesync"

M.DEFAULTS = {
    rclone = KIT .. "/bin/rclone",
    config = KIT .. "/rclone.conf",
    cacert = KIT .. "/cacert.pem",
    log    = KIT .. "/last.log",
    remote = "gdrive:",
    dest   = "/mnt/us/documents/Downloads/Drive",
}

local function q(s)
    return "'" .. tostring(s):gsub("'", [['\'']]) .. "'"
end

-- One shell line. "copy" adds and updates files; it never deletes a file on the Kindle.
function M.build_command(o)
    return table.concat({
        "SSL_CERT_FILE=" .. q(o.cacert),
        "GOGC=50 nice -n 10",                -- the Kindle has 512 MB and one core: stay light
        q(o.rclone), "copy", q(o.remote), q(o.dest),
        "--transfers 1 --checkers 2",
        "--config", q(o.config),
        "--drive-export-formats epub,pdf",
        "--log-file", q(o.log),
        "--log-level INFO",
        -- /mnt/us is FAT: encode the characters it refuses, so one odd name can not fail each sync
        "--local-encoding Slash,LtGt,DoubleQuote,Colon,Question,Asterisk,Pipe,BackSlash,Ctl,RightSpace,RightPeriod,InvalidUtf8,Dot",
    }, " ")
end

local function count(text, needle)
    local n, i = 0, 1
    while true do
        local s, e = text:find(needle, i, true)
        if not s then return n end
        n, i = n + 1, e + 1
    end
end

function M.count_changes(log_text)
    log_text = log_text or ""
    return {
        new     = count(log_text, ": Copied (new)"),
        updated = count(log_text, ": Copied (replaced existing)"),
    }
end

-- Known failures, checked in this order before the generic message.
local FAILURES = {
    { "x509:",           "Sync failed: check the Kindle clock" },
    { "invalid_grant",   "Sync failed: Drive key not accepted — check the Kindle clock, or make a new key" },
    { "dial tcp",        "Sync failed: no internet" },
}

function M.summary(exit_code, log_text)
    log_text = log_text or ""
    if exit_code == 0 then
        local c = M.count_changes(log_text)
        if c.new == 0 and c.updated == 0 then return "No new documents" end
        if c.new == 0 then
            return c.updated .. (c.updated == 1 and " document updated" or " documents updated")
        end
        local text = c.new .. (c.new == 1 and " new document" or " new documents")
        if c.updated > 0 then text = text .. ", " .. c.updated .. " updated" end
        return text
    end
    -- exit 3 / "directory not found": path lookup; 404 "notFound": root_folder_id not shared or deleted
    if exit_code == 3 or log_text:find("directory not found", 1, true)
        or log_text:find("notFound", 1, true) then
        return "No Drive folder 'Kindle' — check that it is shared with kindle-reader"
    end
    for _, f in ipairs(FAILURES) do
        if log_text:find(f[1], 1, true) then return f[2] end
    end
    return "Sync failed (code " .. tostring(exit_code) .. ") — see last log"
end

-- os.execute returns a raw wait status in Lua 5.1 (code * 256) and (ok, "exit"|"signal", n) with
-- Lua 5.2 compatibility. Return one exit code; a signal n becomes 128 + n, as in a shell.
function M.exit_code(a, how, n)
    if how == "exit" then return n end
    if how == "signal" then return 128 + n end
    if type(a) == "number" then
        if a > 255 then return math.floor(a / 256) end
        return a
    end
    return a and 0 or 1
end

-- Stops an rclone that this plugin started, after the owner cancels the sync.
function M.kill_command(o)
    -- "[/]mnt..." matches rclone's command line but not the "sh -c" line that runs pkill itself
    local p = o.rclone .. " copy"
    return "pkill -f " .. q("[" .. p:sub(1, 1) .. "]" .. p:sub(2))
end

return M
