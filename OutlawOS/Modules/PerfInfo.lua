-- PerfInfo (2.30.03): the top of /outlawos perf. Who ran it, when, on what computer and with which settings, what else
-- was loaded, and the freezes of this session with what was busy at the time. Read only when the report is asked for;
-- the one thing that runs all the time is the freeze watch, a comparison a frame. Nothing here is sent anywhere: it is
-- text in a box, and the player decides whether to copy it.

local GuildOS = GuildOS
local Info = {}
GuildOS.PerfInfo = Info

----------------------------------------------------------------------
-- Freezes
----------------------------------------------------------------------
Info.FREEZE = 0.25      -- seconds a frame has to take
Info.KEEP = 12          -- the latest ones kept, and the worst one
Info.LOADING = 4        -- seconds after a loading screen that still count as loading
function Info:Reset()
    self.log, self.worst, self.nFreeze, self.nLoading, self.nSlow = {}, nil, 0, 0, 0
    self.frames, self.secs = 0, 0
end
Info:Reset()

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return nil end
    return a, b, c, d
end
-- A text or number as it is, nil for nothing or for a value the game keeps secret.
local function plain(v)
    if v == nil or (GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(v)) then return nil end
    return v
end
local function str(v) v = plain(v); return v ~= nil and v ~= "" and tostring(v) or "unknown" end

local function addonCount() return call(C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns) or 0 end
local function addonName(i) return (call(C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo, i)) end
local function addonLoaded(i) return call(C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded, i) and true or false end

local function metric(name, which)
    local P, M = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if type(P) ~= "table" or type(M) ~= "table" or M[which] == nil then return nil end
    return tonumber((call(P.GetAddOnMetric, name, M[which])))
end

-- The addon that took most of the last frame, by the game's own meter.
local function busiest()
    if type(C_AddOnProfiler) ~= "table" then return nil end
    local best, ms = nil, 0
    for i = 1, addonCount() do
        if addonLoaded(i) then
            local n = addonName(i)
            local t = n and metric(n, "LastTime")
            if t and t > ms then best, ms = n, t end
        end
    end
    return best, ms
end

-- What a page took to build: Lua memory before and after, garbage of the building included. A cleanup of the game's own
-- in between only makes the number smaller. Kept for the report, by page.
Info.pages = {}
function Info:Page(name, fn, ...)
    local kb = collectgarbage("count")
    local a, b, c = fn(...)
    self.pages[name] = (self.pages[name] or 0) + math.max(0, collectgarbage("count") - kb)
    return a, b, c
end

function Info:Freeze(secs)
    local P = GuildOS.Perf
    local label, ms = P.frameLabel, P.frameMs or 0
    if (P.prevMs or 0) > ms then label, ms = P.prevLabel, P.prevMs end
    local who, whoMs = busiest()
    local e = {
        ms = secs * 1000, at = date("%H:%M:%S"), zone = plain((call(GetRealZoneText))),
        combat = InCombatLockdown and InCombatLockdown() and true or nil,
        label = ms >= 1 and label or nil, lms = ms, who = who, wms = whoMs, own = metric("OutlawOS", "LastTime"),
    }
    self.nFreeze = self.nFreeze + 1
    if not self.worst or e.ms > self.worst.ms then self.worst = e end
    self.log[#self.log + 1] = e
    if #self.log > self.KEEP then table.remove(self.log, 1) end
end

local function freezeLine(e)
    local s = string.format("  %s  %.0f ms, %s%s", e.at, e.ms, str(e.zone), e.combat and ", in combat" or "")
    if e.who and (e.wms or 0) >= 1 then
        s = s .. string.format("; busiest addon %s %.0f ms", e.who, e.wms)
        if e.own and e.who ~= "OutlawOS" then s = s .. string.format(", OutlawOS %.0f ms", e.own) end
    end
    if e.label then s = s .. string.format("; OutlawOS part: %s %.0f ms", e.label, e.lms) end
    -- Nobody's addon time comes near the freeze: the game itself, the disk or the driver.
    if e.who and (e.wms or 0) < e.ms * 0.25 then s = s .. "; no addon explains it (the game itself, disk, graphics or memory cleanup)" end
    return s
end

do
    local f = CreateFrame("Frame")
    local loadedAt = GetTime()
    local loading = true
    for _, ev in ipairs({ "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED", "PLAYER_ENTERING_WORLD" }) do
        GuildOS.Compat.RegisterEvent(f, ev)
    end
    f:SetScript("OnEvent", function(_, ev)
        loading = ev == "LOADING_SCREEN_ENABLED"
        loadedAt = GetTime()
    end)
    f:SetScript("OnUpdate", function(_, e)
        local P = GuildOS.Perf
        if e > 0.05 then
            if loading or GetTime() - loadedAt < Info.LOADING then
                if e >= Info.FREEZE then Info.nLoading = Info.nLoading + 1 end
            else
                Info.nSlow = Info.nSlow + 1
                if e >= Info.FREEZE then pcall(Info.Freeze, Info, e) end
            end
        end
        if not loading then Info.frames, Info.secs = Info.frames + 1, Info.secs + e end
        -- The game's frame time is the last frame's: what ran in it was noted partly before this frame's turn here
        -- and partly after it, so two turns are kept.
        P.prevLabel, P.prevMs, P.frameLabel, P.frameMs = P.frameLabel, P.frameMs, nil, 0
    end)
end

----------------------------------------------------------------------
-- The computer
----------------------------------------------------------------------
local function cvar(name) return plain((call(C_CVar and C_CVar.GetCVar or GetCVar, name))) end

-- The game tells an addon neither the processor nor the memory, so a fixed piece of Lua work stands in for the
-- processor: the best of five short runs, in milliseconds. Two reports can be compared by it.
function Info:SpeedTest()
    local clock = debugprofilestop
    if not clock then return nil end
    local best
    for _ = 1, 5 do
        local t0 = clock()
        local t, x = {}, 7
        for i = 1, 20000 do x = (x * 31 + i) % 2147483647; t[i % 512 + 1] = x end
        for i = 1, 400 do t[i] = tostring(t[i]) .. ":" .. i end
        table.sort(t, function(a, b) return tostring(a) < tostring(b) end)
        local ms = clock() - t0
        if not best or ms < best then best = ms end
    end
    return best
end

local function system()
    local os = call(IsWindowsClient) and "Windows" or call(IsMacClient) and "Mac" or call(IsLinuxClient) and "Linux" or "unknown system"
    if call(Is64BitClient) then os = os .. ", 64-bit game" end
    return os
end

local function graphicsCard()
    local names = {}
    local list = call(C_VideoOptions and C_VideoOptions.GetGxAdapterInfo)
    for _, a in ipairs(type(list) == "table" and list or {}) do
        if type(a) == "table" and plain(a.name) then
            names[#names + 1] = a.name .. (a.isLowPower and " (low power)" or "") .. (a.isExternal and " (external)" or "")
        end
    end
    local chosen = cvar("gxAdapter")
    if #names == 0 then return str(chosen) end
    return table.concat(names, " / ") .. (#names > 1 and ("; chosen in the game: " .. (chosen ~= "" and chosen or "automatic")) or "")
end

local WINDOW = { ["1"] = "full screen", ["0"] = "in a window" }
local function display()
    local w, h = call(GetPhysicalScreenSize)
    local out = { w and h and string.format("%dx%d", w, h) or "unknown size", WINDOW[cvar("gxMaximize") or ""] }
    local function add(label, name, fmt) local v = cvar(name); if v and v ~= "" then out[#out + 1] = label .. " " .. (fmt and fmt(v) or v) end end
    local function pct(v) return string.format("%d%%", (tonumber(v) or 0) * 100 + 0.5) end
    add("quality", "graphicsQuality"); add("raid quality", "RAIDgraphicsQuality"); add("render scale", "renderScale", pct)
    add("vsync", "gxVSync", function(v) return v == "0" and "off" or "on" end)
    if cvar("useMaxFPS") ~= "0" then add("FPS limit", "maxFPS") end
    if cvar("useMaxFPSBk") ~= "0" then add("in background", "maxFPSBk") end
    if cvar("useUiScale") == "1" then add("UI scale", "uiScale", pct) end
    return table.concat(out, ", ")
end

----------------------------------------------------------------------
-- The other addons
----------------------------------------------------------------------
-- The `n` heaviest by the game's meter (session average and worst frame) and by memory. The memory count stops the game
-- for a moment (over 100 ms with many addons): only here, when somebody asks for the report.
local function addons(add, n)
    local upd = C_AddOns and C_AddOns.UpdateAddOnMemoryUsage or UpdateAddOnMemoryUsage
    local get = C_AddOns and C_AddOns.GetAddOnMemoryUsage or GetAddOnMemoryUsage
    call(upd)
    local list, total = {}, 0
    for i = 1, addonCount() do
        if addonLoaded(i) then
            local name = addonName(i)
            if name then
                local kb = tonumber((call(get, name))) or 0
                total = total + kb
                list[#list + 1] = { name = name, kb = kb, avg = metric(name, "SessionAverageTime"), peak = metric(name, "PeakTime") }
            end
        end
    end
    add(string.format("Addons loaded: %d, using %.0f MB together", #list, total / 1024))
    local function top(field, fmt)
        table.sort(list, function(a, b)
            if (a[field] or 0) ~= (b[field] or 0) then return (a[field] or 0) > (b[field] or 0) end
            return a.name < b.name
        end)
        local out = {}
        for i = 1, math.min(n, #list) do if (list[i][field] or 0) > 0 then out[#out + 1] = fmt(list[i]) end end
        return #out > 0 and table.concat(out, ", ") or nil
    end
    local mem = top("kb", function(a) return string.format("%s %.0f MB", a.name, a.kb / 1024) end)
    local avg = top("avg", function(a) return string.format("%s %.2f", a.name, a.avg) end)
    local peak = top("peak", function(a) return string.format("%s %.0f", a.name, a.peak) end)
    if mem then add("  Most memory: " .. mem) end
    if avg then add("  Most time a frame (ms, session average): " .. avg) end
    if peak then add("  Worst single frame (ms): " .. peak) end
    -- In one sentence, whose time it is. Only where the game measures addons.
    local ours, sum, other = 0, 0, nil
    for _, a in ipairs(list) do
        local v = a.avg or 0
        sum = sum + v
        if a.name == "OutlawOS" then ours = v elseif not other or v > (other.avg or 0) then other = a end
    end
    if sum > 0.05 then
        local share = ours / sum
        if other and (other.avg or 0) > ours * 1.5 then
            add(string.format("  Verdict: %s uses the most time, %.2f ms a frame against OutlawOS's %.2f. If the game stutters, try it without %s first.", other.name, other.avg, ours, other.name))
        elseif share > 0.4 and ours > 1 then
            add(string.format("  Verdict: OutlawOS is %.0f%% of what addons take here. Please send this report.", share * 100))
        else
            add(string.format("  Verdict: OutlawOS is %.0f%% of what addons take here. No addon stands out.", share * 100))
        end
    end
end

local function count(t) local n = 0; for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end return n end

----------------------------------------------------------------------
-- The report's top
----------------------------------------------------------------------
-- Each part on its own, so one the game refuses leaves the rest standing.
function Info:Lines()
    local lines = {}
    local function add(s) lines[#lines + 1] = s end
    local function part(name, fn)
        local ok, err = pcall(fn)
        if not ok then add(name .. ": could not be read (" .. tostring(err):sub(1, 120) .. ")") end
    end
    -- First, before the rest of the report makes the computer busy.
    local speed
    part("Speed test", function() speed = self:SpeedTest() end)

    part("Player", function()
        local class = call(UnitClass, "player")
        local _, rank = call(GetGuildInfo, "player")
        add("OutlawOS performance report")
        add(string.format("Character: %s, level %s %s, %s%s", str(GuildOS.Compat.PlayerName()), str(call(UnitLevel, "player")), str(class),
            plain(rank) and "rank " .. rank or "no guild", GuildOS:IsOfficer() and " (officer)" or ""))
        local sh, sm = call(GetGameTime)
        add(string.format("Run at: %s on this computer%s", date("%Y-%m-%d %H:%M:%S"), sh and string.format(", %02d:%02d server time", sh, sm or 0) or ""))
        add(string.format("Playing since the last login or reload: %d min", math.floor((GetTime() - (self.startedAt or GetTime())) / 60 + 0.5)))
    end)
    part("Versions", function()
        local v, b, _, toc = call(GetBuildInfo)
        add(string.format("OutlawOS %s, game %s (%s), interface %s, %s", str(GuildOS.VERSION), str(v), str(b), str(toc), str(call(GetLocale))))
    end)
    part("Computer", function()
        add("Computer: " .. system())
        add("  Graphics card: " .. graphicsCard() .. ", " .. str(call(GetCurrentGraphicsAPI) or cvar("gxApi")))
        add("  Processor and memory: the game does not tell addons. Speed test: "
            .. (speed and string.format("%.1f ms (lower is faster; compare it with other reports)", speed) or "not possible here"))
        add("  Display: " .. display())
    end)
    part("Now", function()
        local fps = call(GetFramerate)
        local _, _, home, world = call(GetNetStats)
        add(string.format("Frames: %.0f a second now, %.0f on average; latency %s ms home, %s ms world", fps or 0,
            self.secs > 0 and self.frames / self.secs or 0, str(home), str(world)))
        local n = call(GetNumGroupMembers) or 0
        local _, kind = call(IsInInstance)
        local _, online = call(GetNumGuildMembers)
        add(string.format("Where: %s%s, %s%s; guild members online: %s", str(call(GetRealZoneText)), kind and kind ~= "none" and " (" .. kind .. ")" or "",
            n > 0 and "group of " .. n or "alone", InCombatLockdown and InCombatLockdown() and ", in combat" or "", str(online)))
    end)
    part("Freezes", function()
        add(string.format("Freezes (a frame over %d ms): %d, and %d around loading screens; frames over 50 ms: %d", self.FREEZE * 1000,
            self.nFreeze, self.nLoading, self.nSlow))
        local w, listed = self.worst, false
        for _, e in ipairs(self.log) do if e == w then listed = true end end
        if w and not listed then add("  Worst:"); add(freezeLine(w)); add("  Latest:") end
        for _, e in ipairs(self.log) do add(freezeLine(e) .. (e == w and #self.log > 1 and "  [worst]" or "")) end
    end)
    part("Addons", function() addons(add, 6) end)
    part("OutlawOS", function()
        local db, s = GuildOS.db or {}, GuildOS.db and GuildOS.db.settings or {}
        local gc = GuildOS.GarbageCare
        add(string.format("OutlawOS memory cleanup: %s, %d whole cleanups, longest step %.1f ms", s.autoGCOff and "off" or "on", gc.fulls or 0, gc.maxMs or 0))
        add(string.format("OutlawOS data: %d members, %d alt links, %d trials, %d events, %d polls", count(db.members), count(db.altLinks),
            count(db.trials), count(db.calendar and db.calendar.events), count(db.polls and db.polls.list)))
        local pages, sum = {}, 0
        for name, kb in pairs(self.pages) do pages[#pages + 1] = { name = name, kb = kb }; sum = sum + kb end
        if #pages > 0 then
            table.sort(pages, function(a, b) return a.kb > b.kb end)
            local top = {}
            for i = 1, math.min(8, #pages) do top[i] = string.format("%s %.1f MB", pages[i].name, pages[i].kb / 1024) end
            add(string.format("OutlawOS pages opened since the last reload: %d, %.1f MB to build; most: %s", #pages, sum / 1024, table.concat(top, ", ")))
        end
        local saved = GuildOS.Upkeep and GuildOS.Upkeep.last   -- measured by Upkeep three minutes after login
        if saved and saved.list then
            local big = {}
            for i = 1, math.min(5, #saved.list) do big[i] = string.format("%s %.1f MB", saved.list[i].key, saved.list[i].bytes / 1048576) end
            add(string.format("OutlawOS saved data: about %.1f MB; biggest: %s", (saved.total or 0) / 1048576, table.concat(big, ", ")))
        end
        if GuildOS.Pace then add(GuildOS.Pace:Line()) end
        local cs = GuildOS.CommSystem
        local c = cs and cs.SyncCounters and cs:SyncCounters()
        local st = GuildOS.State.comm or {}
        local who = {}
        for name, n in pairs(st.from or {}) do who[#who + 1] = { name = name, n = n } end
        if #who > 0 then
            table.sort(who, function(a, b) return a.n > b.n end)
            local top, all = {}, 0
            for _, w in ipairs(who) do all = all + w.n end
            for i = 1, math.min(5, #who) do top[i] = string.format("%s %.0f KB", tostring(who[i].name):match("^([^%-]+)") or "?", who[i].n / 1024) end
            add(string.format("OutlawOS messages came from %d people, %.0f KB; most from: %s", #who, all / 1024, table.concat(top, ", ")))
        end
        if c then
            add(string.format("OutlawOS messages: %d received, %d dropped%s; %d that raised an error%s", c.received or 0, c.dropped or 0,
                c.topReason and " (mostly " .. tostring(c.topReason) .. ")" or "", st.recvErrors or 0,
                st.lastRecvError and ": " .. tostring(st.lastRecvError):sub(1, 160) or ""))
        end
    end)
    part("Versions in the guild", function()
        local E = GuildOS.EKO
        if not (E and E.PatchUsers) then return end
        local by, on = {}, 0
        for _, u in ipairs(E:PatchUsers()) do
            if u.online and u.v then on = on + 1; by[u.v] = (by[u.v] or 0) + 1 end
        end
        local list = {}
        for v, n in pairs(by) do list[#list + 1] = { v = v, n = n } end
        table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.v > b.v end)
        local out = {}
        for i = 1, math.min(8, #list) do out[i] = list[i].v .. " x" .. list[i].n end
        if on > 0 then add("OutlawOS versions online: " .. table.concat(out, ", ") .. (#list > 8 and ", and " .. (#list - 8) .. " others" or "")) end
    end)
    part("Errors", function()
        local ring = GuildOS.State.errors or {}
        add("OutlawOS errors this session: " .. #ring)
        for i = math.max(1, #ring - 4), #ring do add("  " .. tostring(ring[i].msg):gsub("%s+", " "):sub(1, 220)) end
    end)
    add("")
    return lines
end

Info.startedAt = GetTime()
