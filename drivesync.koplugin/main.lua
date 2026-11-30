--[[
Drive sync: Tools → Drive sync → Sync now copies new files from the Google Drive folder "Kindle"
to /mnt/us/documents/Downloads/Drive with rclone. rclone runs only during a sync; nothing runs in the background.
]]
local Dispatcher = require("dispatcher")
local InfoMessage = require("ui/widget/infomessage")
local NetworkMgr = require("ui/network/manager")
local TextViewer = require("ui/widget/textviewer")
local Trapper = require("ui/trapper")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local logger = require("logger")
local _ = require("gettext")
local S = require("synclogic")

local DriveSync = WidgetContainer:extend{
    name = "drivesync",
    is_doc_only = false,
}

-- Adds "Drive sync: sync now" to the gesture manager's action list. It binds no gesture: the owner
-- chooses one (Settings → Taps and gestures → Gesture manager).
function DriveSync:onDispatcherRegisterActions()
    Dispatcher:registerAction("drivesync_sync_now", {
        category = "none", event = "DriveSyncNow", title = _("Drive sync: sync now"), general = true,
    })
end

function DriveSync:init()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
end

function DriveSync:onDriveSyncNow()
    self:syncNow()
    return true
end

function DriveSync:addToMainMenu(menu_items)
    menu_items.drivesync = {
        text = _("Drive sync"),
        sorting_hint = "tools",
        sub_item_table = {
            {
                text = _("Sync now"),
                keep_menu_open = true,
                callback = function() self:syncNow() end,
            },
            {
                text = _("Show last log"),
                keep_menu_open = true,
                callback = function() self:showLog() end,
            },
        },
    }
end

local function options()
    local o = {}
    for k, v in pairs(S.DEFAULTS) do o[k] = v end
    o.remote = G_reader_settings:readSetting("drivesync_remote") or o.remote
    o.dest = G_reader_settings:readSetting("drivesync_dest") or o.dest
    return o
end

local function readFile(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local text = f:read("*a")
    f:close()
    return text
end

local function notify(text)
    UIManager:show(InfoMessage:new{ text = text, timeout = 4 })
end

-- Shared by every DriveSync instance (one per FileManager or ReaderUI), so a second tap
-- from another view also sees the running sync.
local running = false

function DriveSync:syncNow()
    if running then
        notify(_("Sync already running"))
        return
    end
    -- Asks to turn Wi-Fi on when it is off, then calls back.
    NetworkMgr:runWhenOnline(function() self:runSync() end)
end

function DriveSync:runSync()
    if running then return end
    running = true
    local o = options()
    Trapper:wrap(function()
        local ok, err = pcall(function()
            local log = io.open(o.log, "w")     -- --log-file appends: start each sync with an empty log
            if log then log:close() end
            os.execute("mkdir -p " .. "'" .. o.dest:gsub("'", [['\'']]) .. "'")
            local cmd = S.build_command(o)
            logger.info("drivesync:", cmd)
            local completed, result = Trapper:dismissableRunInSubprocess(function()
                return tostring(S.exit_code(os.execute(cmd)))
            end, _("Syncing with Google Drive…\n\nTap to cancel."), true)
            if not completed then
                os.execute(S.kill_command(o))
                notify(_("Sync cancelled"))
                return
            end
            notify(S.summary(tonumber(result) or 1, readFile(o.log)))
            local FileManager = require("apps/filemanager/filemanager")
            if FileManager.instance then FileManager.instance:onRefresh() end
        end)
        running = false
        if not ok then
            logger.err("drivesync:", err)
            notify(_("Sync failed — see last log"))
        end
    end)
end

function DriveSync:showLog()
    local text = readFile(S.DEFAULTS.log)
    if not text or text == "" then
        notify(_("No sync yet"))
        return
    end
    if #text > 4096 then text = "…" .. text:sub(-4096) end
    UIManager:show(TextViewer:new{ title = _("Drive sync: last log"), text = text })
end

return DriveSync
