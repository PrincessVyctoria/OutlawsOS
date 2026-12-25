----------------------------------------------------------------------
-- Guild OS - Backup / Restore
-- Export the current guild's saved data to a copyable string, and
-- restore it back (replaces the guild DB and reloads). Useful before a
-- risky change or to move a config between accounts.
----------------------------------------------------------------------
local Backup = {}
GuildOS.Backup = Backup
local L = GuildOS.L

local LibSerialize = LibStub("GuildOS-LibSerialize")
local LibDeflate = LibStub("OutlawOS-LibDeflate")

local PREFIX = "GOSBKP1:"   -- format/version tag
local PREFIX2 = "GOSBKP2:"  -- the same, squeezed piece by piece (";" between them): the weekly one (2.39.00)
Backup.SKIP = { marketItems = true, allianceData = true }

----------------------------------------------------------------------
-- Serialize the current guild DB to a print-safe string.
----------------------------------------------------------------------
function Backup:Export()
    if not GuildOS.db then return nil end
    -- 2.38.00: without what the client finds again by itself (item names) or the allied guilds send again.
    local copy = {}
    for k, v in pairs(GuildOS.db) do if not Backup.SKIP[k] then copy[k] = v end end
    local ok, ser = pcall(function() return LibSerialize:Serialize(copy) end)
    if not ok or type(ser) ~= "string" then return nil end
    local compressed = LibDeflate:CompressDeflate(ser)
    local encoded = LibDeflate:EncodeForPrint(compressed)
    return PREFIX .. encoded
end

----------------------------------------------------------------------
-- Decode a backup string into a table (without applying it).
-- Returns (table, nil) on success or (nil, reason) on failure.
----------------------------------------------------------------------
function Backup:Decode(text)
    if not text or text == "" then return nil, "empty" end
    local ser
    local pieces = strtrim(text):match("^" .. PREFIX2 .. "(.+)$")
    if pieces then
        local out = {}
        for piece in pieces:gmatch("[^;]+") do
            local c = LibDeflate:DecodeForPrint(piece)
            out[#out + 1] = c and LibDeflate:DecompressDeflate(c)
            if not out[#out] then return nil, "decompress" end
        end
        ser = table.concat(out)
        local ok, data = LibSerialize:Deserialize(ser)
        if not ok or type(data) ~= "table" then return nil, "deserialize" end
        return data, nil
    end
    local payload = strtrim(text):match("^" .. PREFIX .. "(.+)$")
    if not payload then return nil, "bad_format" end
    local compressed = LibDeflate:DecodeForPrint(payload)
    if not compressed then return nil, "decode" end
    ser = LibDeflate:DecompressDeflate(compressed)
    if not ser then return nil, "decompress" end
    local ok, data = LibSerialize:Deserialize(ser)
    if not ok or type(data) ~= "table" then return nil, "deserialize" end
    return data, nil
end

----------------------------------------------------------------------
-- Replace the current guild's saved table and reload to rebind it.
----------------------------------------------------------------------
function Backup:Import(text)
    local data, err = self:Decode(text)
    if not data then return false, err end
    if not GuildOS.guildKey or not GuildOSDB then return false, "no_guild" end
    -- What is here now is kept first, so a restore of the wrong thing can be taken back.
    self:Snapshot("before a restore", true)
    for k in pairs(self.SKIP) do if data[k] == nil then data[k] = GuildOS.db and GuildOS.db[k] end end   -- not in it: what is here stays
    GuildOSDB[GuildOS.guildKey] = data
    GuildOS:Print(L["Backup restored. Reloading..."])
    ReloadUI()
    return true
end

----------------------------------------------------------------------
-- UI: export popup + restore paste window.
----------------------------------------------------------------------
function Backup:ShowExport()
    local str = self:Export()
    if not str then
        GuildOS:Print(L["|cffFF4444Backup failed.|r"])
        return
    end
    GuildOS:ShowExportPopup(L["OutlawOS Backup"], str)
end

function Backup:ShowRestore()
    local UI = GuildOS.UI
    local C = GuildOS.Colors

    local f = self.restoreFrame
    if not f then
        f = CreateFrame("Frame", "GuildOSRestoreFrame", UIParent, "BackdropTemplate")
        f:SetSize(460, 280)
        f:SetPoint("CENTER")
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = GuildOS.UI:Edge(f) })
        f:SetBackdropColor(GuildOS.Colors.bg.r, GuildOS.Colors.bg.g, GuildOS.Colors.bg.b, 0.98)
        f:SetBackdropBorderColor(C.border.r, C.border.g, C.border.b, C.border.a)
        UI:StylePopup(f, { closeOnEscape = true })
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function(s) s:StartMoving() end)
        f:SetScript("OnDragStop", function(s) s:StopMovingOrSizing() end)

        local title = UI:CreateTitle(f, L["Restore Backup"], 15)
        title:SetPoint("TOPLEFT", 16, -14)

        local close = UI:CreateCloseButton(f)
        close:SetPoint("TOPRIGHT", -8, -8)
        close:SetScript("OnClick", function() f:Hide() end)

        local warn = UI:CreateText(f,
            L["|cffFF8800Warning:|r this replaces ALL of this guild's OutlawOS data and reloads. Paste a backup string below."],
            10, C.silver.r, C.silver.g, C.silver.b)
        warn:SetPoint("TOPLEFT", 16, -40)
        warn:SetPoint("TOPRIGHT", -16, -40)
        warn:SetJustifyH("LEFT")

        local box = CreateFrame("EditBox", nil, f, "BackdropTemplate")
        box:SetPoint("TOPLEFT", 16, -80)
        box:SetPoint("BOTTOMRIGHT", -16, 52)
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = GuildOS.UI:Edge(box) })
        box:SetBackdropColor(GuildOS.Colors.well.r, GuildOS.Colors.well.g, GuildOS.Colors.well.b, 1)
        box:SetBackdropBorderColor(C.border.r, C.border.g, C.border.b, 0.5)
        box:SetMultiLine(true)
        GuildOS:ApplyFont(box, 10)
        box:SetTextColor(C.text.r, C.text.g, C.text.b)
        box:SetTextInsets(6, 6, 6, 6)
        box:SetAutoFocus(false)
        box:SetScript("OnEscapePressed", function(self2) self2:ClearFocus() end)
        f.box = box

        local restoreBtn = UI:CreateButton(f, L["Restore & Reload"], 160, 26)
        restoreBtn:SetPoint("BOTTOM", 0, 14)
        restoreBtn:SetBaseColor(C.red.r * 0.30, C.red.g * 0.30, C.red.b * 0.30, 0.9)
        restoreBtn:SetScript("OnClick", function()
            GuildOS.Dialogs["OUTLAWOS_RESTORE_TEXT"] = GuildOS.Dialogs["OUTLAWOS_RESTORE_TEXT"] or {
                text = "Replace all of this guild's OutlawOS data on this computer with the backup you pasted?",
                button1 = "Restore and reload", button2 = L["Cancel"], twice = true, sure = "What is here now is gone after this. Are you sure?",
                OnAccept = function()
                    local ok, err = GuildOS.Backup:Import(box:GetText())
                    if not ok then GuildOS:Print(L["|cffFF4444Restore failed:|r "] .. tostring(err)) end
                end,
                timeout = 0, whileDead = true, hideOnEscape = true,
            }
            GuildOS:ShowDialog("OUTLAWOS_RESTORE_TEXT")
        end)

        self.restoreFrame = f
    end
    f.box:SetText("")
    f:Show()
end

----------------------------------------------------------------------
-- Snapshots: the guild's data kept inside the saved variables, taken by itself
--
-- An addon cannot write a file to the disk, so the copy is kept where the addon already saves: in
-- GuildOSDB, beside (never inside) the guild's own table, as the same print-safe text the Backup
-- button gives. One a day while you play, the newest kept; one more before any restore.
----------------------------------------------------------------------
-- 1.51.31: weekly, two kept, officers only. Copying a 10 MB guild (serialize, then compress) froze the game for a
-- moment 75 seconds after login and left tens of MB of garbage; each copy also stayed in memory (about 1.2 MB).
-- Members do not need their own: the guild's data comes back from the officers on the next sync.
Backup.SNAPSHOT_EVERY = 7 * 86400     -- seconds between the automatic ones
Backup.SNAPSHOT_KEEP = 1              -- automatic ones kept, 2 before 1.53.00 (the "before a restore" ones are extra, two at most)
Backup.SNAPSHOT_MAX_BYTES = 1500000   -- a guild bigger than this is not copied: the saved file would grow too much

local function nowTs() return (GetServerTime and GetServerTime()) or time() end

function Backup:Snapshots()
    if not GuildOSDB or not GuildOS.guildKey then return {} end
    GuildOSDB._snapshots = GuildOSDB._snapshots or {}
    GuildOSDB._snapshots[GuildOS.guildKey] = GuildOSDB._snapshots[GuildOS.guildKey] or {}
    return GuildOSDB._snapshots[GuildOS.guildKey]
end

-- Take one now. `manual` (a button or a restore) skips the once-a-day gate. Returns the entry, or nil and why.
function Backup:Snapshot(reason, manual)
    local list = self:Snapshots()
    local t = nowTs()
    if not manual and list[1] and t - (list[1].ts or 0) < self.SNAPSHOT_EVERY then return nil, "recent" end
    local str = self:Export()
    if not str then return nil, "export" end
    return self:Keep(str, reason)
end

-- Put a finished copy with the others. Returns the entry, or nil and why.
function Backup:Keep(str, reason)
    local list = self:Snapshots()
    if #str > self.SNAPSHOT_MAX_BYTES then return nil, "big" end
    table.insert(list, 1, { ts = nowTs(), reason = reason or "automatic", text = str, size = #str })
    -- Keep the newest automatic ones, and two of the "before a restore" ones.
    local keepAuto, keepBefore, out = 0, 0, {}
    for _, e in ipairs(list) do
        local isBefore = e.reason == "before a restore"
        if isBefore then
            keepBefore = keepBefore + 1
            if keepBefore <= 2 then out[#out + 1] = e end
        else
            keepAuto = keepAuto + 1
            if keepAuto <= self.SNAPSHOT_KEEP then out[#out + 1] = e end
        end
    end
    for i = #list, 1, -1 do list[i] = nil end
    for i, e in ipairs(out) do list[i] = e end
    return list[1]
end

-- The weekly copy, a few milliseconds a frame (2.39.00). It was done in one frame 75 seconds after an officer's login,
-- which froze the game once a week. First the data is copied, a table at a time, so that what changes meanwhile cannot
-- tear it; then it is written out and squeezed in pieces. Nothing runs in combat. done(entry or nil, why).
Backup.PIECE = 12288
function Backup:SnapshotSlowly(reason, done)
    if self.slow then return end
    local db, key = GuildOS.db, GuildOS.guildKey
    local clock = debugprofilestop or function() return 0 end
    local t0 = 0
    local function rest() if clock() - t0 > 3 then coroutine.yield() end end
    local co = coroutine.create(function()
        local copy, queue = {}, {}
        for k, v in pairs(db) do
            if not self.SKIP[k] then
                if type(v) == "table" then local n = {}; copy[k] = n; queue[#queue + 1] = v; queue[#queue + 1] = n else copy[k] = v end
            end
        end
        while #queue > 0 do
            local to, from = table.remove(queue), table.remove(queue)
            for k, v in pairs(from) do
                if type(v) == "table" then local n = {}; to[k] = n; queue[#queue + 1] = v; queue[#queue + 1] = n else to[k] = v end
            end
            rest()
        end
        local write = LibSerialize:SerializeAsyncEx({ yieldCheck = function() return clock() - t0 > 3 end }, copy)
        local finished, ser
        repeat finished, ser = write(); if not finished then coroutine.yield() end until finished
        copy = nil
        local out = {}
        for i = 1, #ser, self.PIECE do
            coroutine.yield()
            out[#out + 1] = LibDeflate:EncodeForPrint(LibDeflate:CompressDeflate(ser:sub(i, i + self.PIECE - 1), { level = 3 }))
        end
        coroutine.yield()
        return PREFIX2 .. table.concat(out, ";")
    end)
    self.slow = CreateFrame("Frame")
    self.slow:SetScript("OnUpdate", function(f)
        if InCombatLockdown and InCombatLockdown() then return end
        t0 = clock()
        local ok, str = coroutine.resume(co)
        if ok and coroutine.status(co) ~= "dead" then return end
        f:SetScript("OnUpdate", nil)
        Backup.slow = nil
        if not ok then GuildOS:RecordError("backup: " .. tostring(str)) return done and done(nil, "error") end
        if GuildOS.guildKey ~= key then return end
        local e, why = Backup:Keep(str, reason)
        if done then done(e, why) end
    end)
end

function Backup:RestoreSnapshot(index)
    local e = self:Snapshots()[index]
    if not e then return false, "missing" end
    return self:Import(e.text)
end

local snapEv = CreateFrame("Frame")
snapEv:RegisterEvent("PLAYER_LOGIN")
snapEv:SetScript("OnEvent", function()
    C_Timer.After(75, function()
        GuildOS:SafeCall(function()
            if not GuildOS.db or not GuildOS.isGuilded then return end
            local list = Backup:Snapshots()
            if not GuildOS:IsOfficer() then
                -- A member's old automatic copies go: they only took memory and disk.
                for i = #list, 1, -1 do if list[i].reason ~= "before a restore" then table.remove(list, i) end end
                return
            end
            -- Fewer kept now: drop the extra automatic ones from before.
            local auto = 0
            for i = 1, #list do
                if list[i] and list[i].reason ~= "before a restore" then
                    auto = auto + 1
                    if auto > Backup.SNAPSHOT_KEEP then list[i] = false end
                end
            end
            for i = #list, 1, -1 do if list[i] == false then table.remove(list, i) end end
            -- Too big last time: do not spend the work to find that out again.
            if list[1] and (list[1].size or 0) > Backup.SNAPSHOT_MAX_BYTES * 0.95 then return end
            GuildOSDB._snapBig = GuildOSDB._snapBig or {}
            local big = GuildOSDB._snapBig[GuildOS.guildKey]
            if big and nowTs() - big < Backup.SNAPSHOT_EVERY then return end
            if list[1] and nowTs() - (list[1].ts or 0) < Backup.SNAPSHOT_EVERY then return end
            Backup:SnapshotSlowly("automatic", function(e, why)
            if not e and why == "big" then GuildOSDB._snapBig[GuildOS.guildKey] = nowTs() end
            if not e and why == "big" and not Backup.toldBig then
                Backup.toldBig = true
                GuildOS:Print(L["Your guild's data is too big for an automatic snapshot. Use Backup in Settings to copy it by hand."])
            end
            end)
        end)
    end)
end)
