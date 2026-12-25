----------------------------------------------------------------------
-- OutlawOS - Old saved data (2.33.00): shows what could go and how much space it takes; the player decides.
-- Only this computer's copy. Settings > Data and support, or /outlawos cleanup.
--
-- What it offers: what is still held about people who left the guild, and records past the age anything reads them.
-- What it never touches: the ban list, whisper lists, loot and attendance, Marks, Keepsakes, snapshots made by hand,
-- and anything of a member who is still here.
----------------------------------------------------------------------
local Old = {}
GuildOS.OldData = Old
Old.DAILY_DAYS, Old.EVENT_DAYS, Old.POLL_DAYS, Old.RESTORE_DAYS = 90, 180, 180, 30

local function now() return GetServerTime() end
local function size(b)
    if b >= 1048576 then return string.format("%.1f MB", b / 1048576) end
    return string.format("%d KB", math.max(1, math.floor(b / 1024 + 0.5)))
end

-- { { name, note, items = { { table, key } }, run (after) } }. Reads only.
function Old:Plan()
    local db, out = GuildOS.db, {}
    local function offer(name, items, done) if #items > 0 then out[#out + 1] = { name = name, items = items, done = done } end end

    local plan, _, _, _, people = GuildOS.CleanupPlan(GuildOS)
    if plan then
        -- Notes, trials and alt links are the officers' to clear; everybody has profile leftovers.
        local officer, items, gone, n = GuildOS:IsOfficer(), {}, {}, 0
        for _, p in ipairs(plan) do
            if officer or p[3] == "profile" then
                items[#items + 1] = { p[1], p[2], p[3], p[4] }
                local s = (p[2]:match("^([^-]+)") or p[2]):lower()
                if not gone[s] then gone[s] = true; n = n + 1 end
            end
        end
        offer(string.format("%d people who left the guild%s", n, officer and " (profiles, trials, notes, alt links)" or ""), items, function()
            db.altStamps = db.altStamps or {}
            for _, i in ipairs(items) do
                if i[3] == "alts" then db.altStamps[i[2]] = now() end   -- a removal with its time: an older copy cannot bring it back
                if i[4] == "professions" and GuildOS.Professions and GuildOS.Professions.Changed then pcall(GuildOS.Professions.Changed, GuildOS.Professions, i[2]) end
            end
            db.clearedDeparted = db.clearedDeparted or {}
            for name in pairs(people) do if gone[name] then db.clearedDeparted[name] = now() end end
            if GuildOS.ChatLookup then GuildOS.ChatLookup._cache = nil end
        end)
    end

    local items, limit = {}, date("%Y-%m-%d", now() - self.DAILY_DAYS * 86400)
    for day in pairs(type(db.ekoDaily) == "table" and db.ekoDaily or {}) do
        if type(day) == "string" and day:match("^%d%d%d%d%-%d%d%-%d%d$") and day < limit then items[#items + 1] = { db.ekoDaily, day } end
    end
    offer("daily activity older than " .. self.DAILY_DAYS .. " days", items)

    items = {}
    local events = db.calendar and db.calendar.events or {}
    for id, e in pairs(events) do
        if type(e) == "table" and tonumber(e.when) and e.when < now() - self.EVENT_DAYS * 86400 then items[#items + 1] = { events, id } end
    end
    offer("calendar events older than six months", items)

    items = {}
    local polls = db.polls and db.polls.list or {}
    for id, p in pairs(polls) do
        if type(p) == "table" and p.closed and (tonumber(p.ts) or now()) < now() - self.POLL_DAYS * 86400 then items[#items + 1] = { polls, id } end
    end
    offer("polls closed more than six months ago", items)
    return out
end

-- Sizes, taken in slices, then done(plan, total).
function Old:Size(plan, done)
    local measure = GuildOS.Upkeep.Measure
    local co = coroutine.create(function()
        local total = 0
        for _, p in ipairs(plan) do
            p.bytes = 0
            for i, it in ipairs(p.items) do
                local v = it[1][it[2]]
                p.bytes = p.bytes + #tostring(it[2]) + 8 + (type(v) == "table" and measure(v) or #tostring(v))
                if i % 200 == 0 then coroutine.yield() end
            end
            total = total + p.bytes
        end
        return total
    end)
    local function step()
        local ok, total = coroutine.resume(co)
        if not ok then GuildOS:RecordError("old data: " .. tostring(total)) return end
        if coroutine.status(co) == "dead" then done(plan, total) else GuildOS.Compat.After(0.02, step) end
    end
    step()
end

function Old:Run(plan, total)
    local n = 0
    for _, p in ipairs(plan) do
        for _, it in ipairs(p.items) do if it[1][it[2]] ~= nil then it[1][it[2]] = nil; n = n + 1 end end
        if p.done then GuildOS:SafeCall(p.done) end
    end
    GuildOS:Print(string.format("Cleaned up %d old entries, about %s. The saved file gets smaller the next time you log out.", n, size(total)))
    if GuildOS.RefreshRosterUI then pcall(GuildOS.RefreshRosterUI, GuildOS) end
end

GuildOS.Dialogs = GuildOS.Dialogs or {}
GuildOS.Dialogs["OUTLAWOS_OLD_DATA"] = {
    text = "%s", button1 = "Clean it up", button2 = CANCEL or "Cancel", twice = true, sure = "It can't be brought back on this computer. Clean it up?",
    OnAccept = function(_, d) Old:Run(d.plan, d.total) end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function Old:Show()
    if not GuildOS.db then return end
    if not GuildOS:WholeRoster() then
        if GuildRoster then pcall(GuildRoster) elseif C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
        GuildOS:Print("The guild list is still loading. Try again in a few seconds.")
        return
    end
    local plan = self:Plan()
    if #plan == 0 then GuildOS:Print("No old data to clean up. Everything OutlawOS holds is in use.") return end
    self:Size(plan, function(p, total)
        local lines = { "Old data OutlawOS holds on this computer:", "" }
        for _, x in ipairs(p) do lines[#lines + 1] = string.format("%s: |cffFFD700%s|r", x.name:gsub("^%l", string.upper), size(x.bytes)) end
        lines[#lines + 1] = ""
        lines[#lines + 1] = string.format("Cleaning it up frees about |cffFFD700%s|r. The ban list, loot, attendance, Marks and everyone still in the guild stay.", size(total))
        GuildOS:ShowDialog("OUTLAWOS_OLD_DATA", (table.concat(lines, "\n"):gsub("%%", "%%%%")), nil, { plan = p, total = total })
    end)
end
