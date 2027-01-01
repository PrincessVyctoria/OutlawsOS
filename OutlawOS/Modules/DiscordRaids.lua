-- Modules/DiscordRaids.lua: raids made with /createraid in Discord. OutlawBot writes DiscordRaids.lua; at login (and /reload) an
-- officer's OutlawOS adds each raid to the guild calendar once, which then syncs to the guild like any other event.
-- A raid already on the calendar with the same name and time is never added twice.
-- The reactions under the Discord post come along as sign-ups: a role is a seat, ? is standby, taking it back is "can't come".
-- The newest answer counts, wherever it was given: in OutlawOS, on Discord or on the website. A Discord or website answer only counts when it is newer than the seat they have (a seat
-- from Discord keeps the time of the reaction), so any number of officers can bring the same list in and a leader's own changes stay.
-- A raid changed with /editraid carries `edit`, when that was: each change is applied once (db.discordEdits), so a later one made here stays.
-- The raid has the same event id for all of them, so it is one event, and one that was deleted stays deleted.
local GuildOS = _G.GuildOS
if not GuildOS then return end
local M = {}
GuildOS.DiscordRaids = M

local function say(m) if GuildOS.Print then GuildOS:Print(m) end end

function M:Find(title, when)
    for id, e in pairs(GuildOS.Calendar:GetEvents()) do
        if e.title == title and e.when == when and not e.canceled then return id end
    end
end

local ROLE = { T = "TANK", H = "HEALER", D = "DPS" }
-- d: what this client remembers of the raid (its event, the Discord answers already applied). Returns added, taken off, left alone.
function M:Seats(d, r)
    local cal = GuildOS.Calendar
    local e = cal:GetEvents()[d.ev]
    if not e or type(r.signups) ~= "table" or not cal:MaySeat(e) then return 0, 0, 0 end
    local members, now = {}, GetServerTime()
    for i = 1, GetNumGuildMembers() or 0 do
        local full, _, _, _, _, _, _, _, _, _, class = GetGuildRosterInfo(i)
        if full then members[(full:match("^([^-]+)") or full):lower()] = { full, class } end
    end
    local added, off, own = 0, 0, 0
    d.seen = d.seen or {}
    -- Who leaves the seat they have in this same list: that seat is free for the others, whoever comes first in it.
    local leaving = {}
    for _, p in ipairs(r.signups) do
        local m = type(p.n) == "string" and members[p.n:lower()]
        local key = m and GuildOS:KeyOfRosterName(m[1])
        local had = key and e.rsvps and e.rsvps[key]
        if had and had.status == "yes" and math.min(tonumber(p.at) or 0, now) > (tonumber(had.by and had.q or had.ts) or 0)
            and (p.s ~= "yes" or (not e.noRole and ROLE[p.r] ~= had.role)) then leaving[key] = true end
    end
    for _, p in ipairs(r.signups) do
        local m = type(p.n) == "string" and members[p.n:lower()]
        local at = math.min(tonumber(p.at) or 0, now)
        local mark = table.concat({ tostring(p.r), tostring(p.s), at }, "|")
        if m and d.seen[p.n] ~= mark then
            local had = e.rsvps and e.rsvps[GuildOS:KeyOfRosterName(m[1])]
            -- how new the seat they have is: the reaction it came from, or when a leader set it
            local since = had and (had.by and had.status ~= "no" and had.q or had.ts) or 0
            if had and had.status == "no" and (d.seen[p.n] or ""):find("|no|", 1, true) then since = 0 end     -- we took them off ourselves, for Discord
            -- The same reaction, but Discord moved them on or off standby since, and nobody touched the seat here: that counts as new.
            local was = had and had.by and at == since and (d.seen[p.n] or ""):match("^[^|]*|([^|]*)|")
            if was and was ~= p.s and was == had.status then since = at - 1 end
            d.seen[p.n] = mark
            leaving[GuildOS:KeyOfRosterName(m[1])] = nil
            local role = not e.noRole and ROLE[p.r] or nil
            if had and not had.by and at <= (tonumber(had.ts) or 0) then own = own + 1      -- their own answer in OutlawOS is newer
            elseif had and at <= (tonumber(since) or 0) then      -- already in, or changed by a leader since
            elseif p.s == "no" then
                if had and had.status ~= "no" then cal:Seat(d.ev, m[1], had.role, "no", m[2]); off = off + 1 end
            else
                local st = p.s == "wait" and "wait" or "yes"
                local kept = had and had.status == "yes" and had.role == role
                if st == "yes" and not kept then
                    local taken = 0
                    for k, x in pairs(e.rsvps or {}) do if x.status == "yes" and x.role == role and not leaving[k] then taken = taken + 1 end end
                    if cal.IsLocked(e) or (role and e.slots and e.slots[role] and taken >= e.slots[role]) then st = "wait" end
                end
                if not (had and had.status == st and had.role == role) then
                    cal:Seat(d.ev, m[1], role, st, m[2], { q = at > 0 and at or now })
                    added = added + 1
                end
            end
        end
    end
    return added, off, own
end

-- A raid changed in Discord (3.00.23): name, time, length, size, roles and note. `r.all`: every later date of its series too. The sign-ups stay.
function M:Edit(id, r)
    local cal, n = GuildOS.Calendar, tonumber(r.edit)
    local e = type(id) == "string" and cal:GetEvents()[id]
    if not (n and e) or e.canceled then return end
    GuildOS.db.discordEdits = GuildOS.db.discordEdits or {}
    local seen = GuildOS.db.discordEdits
    if (tonumber(seen[id]) or 0) >= n or not cal:MayEdit(e) then return end
    local title, when = type(r.title) == "string" and r.title or e.title, tonumber(r.when) or e.when
    local x = cal.ExtraOf(e)
    x.dur, x.slots = tonumber(r.dur) or x.dur, { TANK = r.tanks, HEALER = r.healers, DPS = r.dps }
    local note = type(r.note) == "string" and r.note:sub(1, 400) or e.note
    if r.all and cal.UpdateSeries then cal:UpdateSeries(id, title, when, r.size, note, e.kind, nil, x) else cal:Update(id, title, when, r.size, note, e.kind, nil, x) end
    seen[id] = n
    say(title .. " was changed in Discord. The calendar has the new details.")
    return true
end

function M:Import()
    local list, cal = _G.OutlawOSDiscordRaids, GuildOS.Calendar
    if type(list) ~= "table" then list = {} end
    if not (cal and cal.Create and GuildOS.db and GuildOS.MayCreateEvents and GuildOS:MayCreateEvents()) then return 0 end
    GuildOS.db.discordRaids = GuildOS.db.discordRaids or {}
    local done, n, now = GuildOS.db.discordRaids, 0, GetServerTime and GetServerTime() or time()
    for id, d in pairs(done) do if type(d) ~= "table" or (d.when or 0) < now - 30 * 86400 then done[id] = nil end end
    for id, at in pairs(GuildOS.db.discordEdits or {}) do if (tonumber(at) or 0) < now - 60 * 86400 then GuildOS.db.discordEdits[id] = nil end end
    for _, r in ipairs(list) do
        local id, title, when = r and r.id, r and r.title, r and tonumber(r.when)
        if type(id) == "string" and type(title) == "string" and when and not done[id] and when > now - 3600 then
            local eid = "D15C" .. id:upper()
            if r.weekly then eid = cal.OccurrenceId(eid, when) end
            local gone = cal:IsDeleted(eid) or (r.weekly and cal:IsSeriesEnded("D15C" .. id:upper()))
            local had = cal:GetEvents()[eid] and eid or self:Find(title, when)
            if not had and not gone then
                local note = type(r.note) == "string" and r.note:sub(1, 400) or ""
                local extra = { dur = r.dur, slots = { TANK = r.tanks, HEALER = r.healers, DPS = r.dps } }
                local ok
                if r.weekly and cal.CreateSeries then ok = cal:CreateSeries(title, when, r.size, note, "RAID", nil, (r.rep == "biweekly" or r.rep == "monthnth") and r.rep or "weekly", extra, "D15C" .. id:upper(), r.untilT)
                else ok = cal:Create(title, when, r.size, note, "RAID", nil, extra, eid) end
                if ok then
                    n = n + 1; had = cal:GetEvents()[eid] and eid or self:Find(title, when)
                    if had and tonumber(r.edit) then GuildOS.db.discordEdits = GuildOS.db.discordEdits or {}; GuildOS.db.discordEdits[had] = tonumber(r.edit) end      -- made as it is now
                end
            end
            if had or gone then done[id] = { when = when, ev = had or eid, seen = {} } end      -- refused (rank not known yet): tried again next login
        end
        local d = id and done[id]
        if d and r.edit and self:Edit(d.ev, r) then d.when = when or d.when end
        if d and when and when > now - 3600 then
            local a, off, own = self:Seats(d, r)
            if a + off > 0 then
                say(string.format("Discord sign-ups for %s: %d added or changed%s%s.", title, a, off > 0 and (", " .. off .. " taken off") or "",
                    own > 0 and (", " .. own .. " answered in OutlawOS and left as is") or ""))
            end
        end
    end
    -- Answers from Discord and the website for raids that were made here: never a new raid, only seats in one that is there.
    for _, r in ipairs(type(_G.OutlawOSDiscordSeats) == "table" and _G.OutlawOSDiscordSeats or {}) do
        local id, when = type(r) == "table" and r.ev, type(r) == "table" and tonumber(r.when)
        local e = type(id) == "string" and cal:GetEvents()[id]
        if e and r.edit then self:Edit(id, r) end
        if e and not e.canceled and when and e.when == when and when > now - 3600 then
            done["S:" .. id] = type(done["S:" .. id]) == "table" and done["S:" .. id] or { when = when, ev = id, seen = {} }
            local a, off = self:Seats(done["S:" .. id], r)
            if a + off > 0 then say(string.format("Sign-ups from Discord and the website for %s: %d added or changed%s.", tostring(e.title), a, off > 0 and (", " .. off .. " taken off") or "")) end
        end
    end
    if n > 0 then say(n .. " raid" .. (n == 1 and "" or "s") .. " from Discord added to the calendar.") end
    return n
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    local C = GuildOS.Compat
    -- late, and not the same second for every officer: the guild's calendar has had time to arrive first
    if C and C.After then C.After(45 + math.random(0, 30), function() GuildOS:SafeCall(M.Import, M) end) end
end)
