----------------------------------------------------------------------
-- OutlawOS - Speed (2.37.00): how smoothly the game runs, kept by month, and three habits that keep it smooth.
--   * Every few minutes the frames and freezes counted by PerfInfo are added to this month's record (this computer only,
--     about 100 bytes a month, a year kept). /outlawos speed shows this month against the last one.
--   * Two small numbers (average frames, freezes an hour) ride the member data, so the Guild Master sees how the guild
--     runs, by version, in the same report. On the first login of a month she is told it is ready.
--   * On a flight path or while AFK, memory is cleaned up whole: nobody is playing then.
--   * Guild pop-ups that come by themselves wait until combat is over (Quiet, below).
----------------------------------------------------------------------
local S = {}
GuildOS.Speed = S
local EVERY, KEEP = 300, 12

local function info() return GuildOS.PerfInfo end
local function month(t) return date("%Y-%m", t) end
local function book()
    GuildOSDB = GuildOSDB or {}
    GuildOSDB.speed = type(GuildOSDB.speed) == "table" and GuildOSDB.speed or {}
    return GuildOSDB.speed
end

local seen = { frames = 0, secs = 0, freeze = 0, slow = 0 }
function S:Save()
    local I = info()
    if not I then return end
    -- After a reset of the counters what they hold is new.
    if I.secs < seen.secs then seen.frames, seen.secs, seen.freeze, seen.slow = 0, 0, 0, 0 end
    local dt = I.secs - seen.secs
    if dt < 1 then return end
    local b, m = book(), month(GetServerTime())
    local r = b[m]
    if not r then
        r = { frames = 0, secs = 0, freeze = 0, slow = 0, mem = 0, logins = 0, login = 0 }
        b[m] = r
        local names = {}
        for k in pairs(b) do names[#names + 1] = k end
        table.sort(names)
        for i = 1, #names - KEEP do b[names[i]] = nil end
    end
    r.frames, r.secs = r.frames + I.frames - seen.frames, r.secs + dt
    r.freeze, r.slow = r.freeze + (I.nFreeze or 0) - seen.freeze, r.slow + (I.nSlow or 0) - seen.slow
    r.mem = math.max(r.mem or 0, math.floor(collectgarbage("count") / 1024))
    seen.frames, seen.secs, seen.freeze, seen.slow = I.frames, I.secs, I.nFreeze or 0, I.nSlow or 0
end

-- { frames a second, freezes an hour times ten } for the member data, or nil before there is an hour to go by.
function S:Mine()
    local r = book()[month(GetServerTime())]
    if not r or r.secs < 3600 then return nil end
    return { math.min(999, math.floor(r.frames / r.secs + 0.5)), math.min(9999, math.floor(r.freeze * 36000 / r.secs + 0.5)) }
end

local function line(name, r)
    local h = math.max(1 / 60, r.secs / 3600)
    return string.format("%s: %.0f hours played, %.0f frames a second, %.1f freezes an hour, %.1f slow frames an hour, most memory %d MB",
        name, r.secs / 3600, r.frames / math.max(1, r.secs), r.freeze / h, r.slow / h, r.mem or 0)
end

function S:Lines()
    self:Save()
    local out, b, names = {}, book(), {}
    for k in pairs(b) do names[#names + 1] = k end
    table.sort(names, function(a, c) return a > c end)
    out[#out + 1] = "This computer, all addons included:"
    if #names == 0 then out[#out + 1] = "  Nothing recorded yet. Play for a few minutes." end
    for i = 1, math.min(6, #names) do out[#out + 1] = "  " .. line(names[i], b[names[i]]) end
    local now, last = b[names[1] or ""], b[names[2] or ""]
    if now and last and now.secs > 3600 and last.secs > 3600 then
        local a, c = now.freeze / now.secs, last.freeze / last.secs
        out[#out + 1] = a < c * 0.9 and "  Better than last month: fewer freezes." or a > c * 1.1 and "  Worse than last month: more freezes. /outlawos perf says what they were."
            or "  About the same as last month."
    end
    if GuildOS:IsOfficer() then
        local by, slow, n = {}, {}, 0
        for key, m in pairs(GuildOS.db and GuildOS.db.members or {}) do
            local s = type(m) == "table" and type(m.speed) == "table" and m.speed
            local fps, fz = s and tonumber(s[1]), s and tonumber(s[2])
            if fps and fz then
                n = n + 1
                local v = tostring(m.addonVersion or "?")
                local r = by[v] or { v = v, n = 0, fps = 0, fz = 0 }
                by[v] = r
                r.n, r.fps, r.fz = r.n + 1, r.fps + fps, r.fz + fz / 10
                slow[#slow + 1] = { name = tostring(key):match("^([^%-]+)") or key, fps = fps, fz = fz / 10 }
            end
        end
        out[#out + 1] = ""
        out[#out + 1] = string.format("The guild: %d members' computers have told how this month runs.", n)
        local vs = {}
        for _, r in pairs(by) do vs[#vs + 1] = r end
        table.sort(vs, function(a, c) return a.v > c.v end)
        for i = 1, math.min(8, #vs) do
            out[#out + 1] = string.format("  %s: %d members, %.0f frames a second, %.1f freezes an hour", vs[i].v, vs[i].n, vs[i].fps / vs[i].n, vs[i].fz / vs[i].n)
        end
        table.sort(slow, function(a, c) if a.fz ~= c.fz then return a.fz > c.fz end return a.name < c.name end)
        if #slow > 0 then out[#out + 1] = "  Most freezes an hour (whatever the cause):" end
        for i = 1, math.min(10, #slow) do out[#out + 1] = string.format("    %s: %.1f, %d frames a second", slow[i].name, slow[i].fz, slow[i].fps) end
    end
    return out
end

function S:Show()
    if GuildOS.EKO and GuildOS.EKO.TextPopup then
        GuildOS.EKO:TextPopup("Monthly speed report", "How the game has run, month by month.", table.concat(self:Lines(), "\n"))
    end
end

----------------------------------------------------------------------
-- Memory while nobody plays
----------------------------------------------------------------------
local function rest()
    local gc = GuildOS.GarbageCare
    if not gc or gc.run or not gc.On() or GetTime() - gc.last < 600 then return end
    local away = (UnitOnTaxi and UnitOnTaxi("player")) or (UnitIsAFK and UnitIsAFK("player"))
    if not away then return end
    if gc.floor and collectgarbage("count") - gc.floor < 8 * 1024 then return end   -- not worth it
    gc:Begin()
end

----------------------------------------------------------------------
-- Quiet: a pop-up that comes by itself waits for the end of combat. Only the last of each kind is kept.
----------------------------------------------------------------------
local held, order = {}, {}
local after = CreateFrame("Frame")
after:SetScript("OnEvent", function()
    after:UnregisterEvent("PLAYER_REGEN_ENABLED")
    GuildOS.Compat.After(2, function()
        if InCombatLockdown and InCombatLockdown() then after:RegisterEvent("PLAYER_REGEN_ENABLED") return end
        for _, k in ipairs(order) do
            local h = held[k]
            held[k] = nil
            if h then GuildOS:SafeCall(h.fn, unpack(h, 1, h.n)) end
        end
        wipe(order)
    end)
end)
function S.Quiet(owner, name)
    local fn = owner and owner[name]
    if type(fn) ~= "function" then return end
    owner[name] = function(...)
        if not (InCombatLockdown and InCombatLockdown()) then return fn(...) end
        local k = tostring(owner) .. name
        if not held[k] then order[#order + 1] = k end
        held[k] = { fn = fn, n = select("#", ...), ... }
        after:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN"); boot:RegisterEvent("PLAYER_LOGOUT")
boot:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_LOGOUT" then S:Save() return end
    for _, p in ipairs({ { GuildOS.Announcements, "ShowNext" }, { GuildOS.Digest, "ShowOnLogin" }, { GuildOS.EKO, "ShowBannerArt" }, { GuildOS.EKO, "ShowBanner" },
        { GuildOS.EKO, "ShowRise" }, { GuildOS.CoreWelcome, "Show" }, { GuildOS.Marks, "CratePopup" }, { GuildOS.KeepsakeUnlock, "Show" },
        { GuildOS, "MaybeShowFoundingLetter" }, { GuildOS.EKO, "CheckOutdated" } }) do S.Quiet(p[1], p[2]) end
    GuildOS.Compat.NewTicker(EVERY, function() S:Save() end)
    GuildOS.Compat.NewTicker(30, rest)
    GuildOS.Compat.After(75, function()
        local m = month(GetServerTime())
        if IsGuildLeader and IsGuildLeader() and GuildOSDB and GuildOSDB.speedTold ~= m then
            local first = GuildOSDB.speedTold == nil
            GuildOSDB.speedTold = m
            if not first then GuildOS:Print("Your monthly speed report is ready: /outlawos speed") end
        end
    end)
end)
