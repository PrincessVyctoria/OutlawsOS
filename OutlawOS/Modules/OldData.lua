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
Old.DAILY_DAYS, Old.EVENT_DAYS, Old.POLL_DAYS, Old.RESTORE_DAYS, Old.BANK_DAYS = 90, 180, 180, 30, 60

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

    -- 2.38.00: what allied guilds sent, for guilds that are no allies: our own guild from when it was somebody else's
    -- ally, and guilds that left the alliance.
    items = {}
    local A = GuildOS.Alliance
    local mine, pact = A and A.MyGuildName and A:MyGuildName(), A and A.Get and A:Get()
    local own, others = false, 0
    for guild in pairs(type(db.allianceData) == "table" and db.allianceData or {}) do
        if mine and (guild == mine or (pact and type(pact.guilds) == "table" and not pact.guilds[guild])) then
            items[#items + 1] = { db.allianceData, guild }
            if guild == mine then own = true else others = others + 1 end
        end
    end
    offer(own and others > 0 and "lists of our own guild and of guilds no longer allied, saved as if allied"
        or own and "a second copy of our own guild, saved as if it were an ally" or "lists of guilds no longer allied", items, function()
        if GuildOS.AllianceSync then GuildOS.AllianceSync._indexDirty = true end
    end)

    -- Each trial progress note carried the member's professions. Nothing shows them; new notes leave them out.
    items = {}
    for _, t in pairs(db.trials or {}) do
        for _, s in pairs(type(t) == "table" and type(t.snapshots) == "table" and t.snapshots or {}) do
            if type(s) == "table" and s.professions ~= nil then items[#items + 1] = { s, "professions" } end
        end
    end
    offer("profession lists inside trial progress notes (no page shows them)", items)

    -- The bank's history past two months. The list has to stay without gaps, so it goes its own way.
    local bank = type(db.guildBank) == "table" and type(db.guildBank.ledger) == "table" and db.guildBank
    if bank then
        local limit2, old = now() - self.BANK_DAYS * 86400, {}
        for _, e in ipairs(bank.ledger) do if type(e) == "table" and (tonumber(e.t) or now()) < limit2 then old[#old + 1] = e end end
        if #old > 0 then
            out[#out + 1] = { name = "guild bank history older than two months (\"all time\" totals then count the last two)", items = {}, count = #old, extra = old, run = function()
                local keep = {}
                for _, e in ipairs(bank.ledger) do if type(e) ~= "table" or (tonumber(e.t) or now()) >= limit2 then keep[#keep + 1] = e end end
                bank.ledger = keep
            end }
        end
    end
    return out
end

-- Sizes, taken in slices, then done(plan, total).
function Old:Size(plan, done)
    local measure = GuildOS.Upkeep.Measure
    local co = coroutine.create(function()
        local total = 0
        for _, p in ipairs(plan) do
            p.bytes = p.extra and measure(p.extra) or 0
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
        if p.run then GuildOS:SafeCall(p.run); n = n + (p.count or 0) end
        if p.done then GuildOS:SafeCall(p.done) end
    end
    GuildOS:Print(string.format("Cleaned up %d old entries, about %s. The saved file gets smaller the next time you log out.", n, size(total)))
    if GuildOS.RefreshRosterUI then pcall(GuildOS.RefreshRosterUI, GuildOS) end
end

----------------------------------------------------------------------
-- Tidy (2.43.00): once a day, what is over keeps its result and loses its details. No question asked: nothing a page
-- shows goes. Only this computer's copy, and only what guildmates no longer send around (events go to others for two days
-- after, polls for two weeks), so nothing comes back.
--   events   90 days on: who said yes, the raid's report (who was there), the title, the time and who made it
--   polls    60 days after closing: the count of each answer and my own vote, not the list of voters
--   festivals a year on: the draw with its winners, and how much each member did, not each thing they did
--   Newsroom 30 days after it was published, used or taken off: a story's own text (the Gazette keeps its issue)
--   allies   the lists allied guilds sent, three days after this guild has no alliance any more
----------------------------------------------------------------------
Old.TRIM_EVENT, Old.TRIM_POLL, Old.TRIM_NEWS, Old.TRIM_ALLY = 90 * 86400, 60 * 86400, 30 * 86400, 3 * 86400
local EVENT_KEEP = { id = true, title = true, when = true, kind = true, size = true, author = true, createdAt = true, canceled = true,
    series = true, shareAlliance = true, allianceOnly = true, dur = true }

function Old:TrimEvents()
    local events, limit, n = GuildOS.db.calendar and GuildOS.db.calendar.events or {}, now() - self.TRIM_EVENT, 0
    -- The latest date of a repeating event is what the next ones are made from: it stays whole.
    local last = {}
    for _, e in pairs(events) do
        local sid = type(e) == "table" and type(e.series) == "table" and e.series.id
        if sid and (tonumber(e.when) or 0) > (last[sid] or 0) then last[sid] = tonumber(e.when) or 0 end
    end
    for id, e in pairs(events) do
        local when = type(e) == "table" and tonumber(e.when)
        local sid = when and type(e.series) == "table" and e.series.id
        if when and when < limit and not e.slim and not (sid and last[sid] == when) then
            local s = { slim = true }
            for k in pairs(EVENT_KEEP) do s[k] = e[k] end
            if type(e.recap) == "table" then s.recap = { a = e.recap.a, z = e.recap.z, b = "", p = e.recap.p } end
            for k, r in pairs(type(e.rsvps) == "table" and e.rsvps or {}) do
                if type(r) == "table" and r.status == "yes" then
                    s.rsvps = s.rsvps or {}
                    s.rsvps[k] = { status = "yes", name = r.name, role = r.role, ally = r.ally }
                end
            end
            s.rsvps, s.note = s.rsvps or {}, ""
            events[id] = s   -- the walk is over ids that are there already: one is only given a new value
            n = n + 1
        end
    end
    return n
end

function Old:TrimPolls()
    local P, limit, n = GuildOS.Polls, now() - self.TRIM_POLL, 0
    if not (P and GuildOS.db.polls and GuildOS.db.polls.list) then return 0 end
    -- "Did you watch with us?" is read by name on the Movies tab: those keep their voters.
    local named = {}
    local E = GuildOS.EKO
    local ok, m = pcall(function() return E and E.Movie and E.Movie.Get() end)
    for _, h in ipairs(ok and type(m) == "table" and m.history or {}) do if h.seen then named[h.seen] = true end end
    for id, p in pairs(GuildOS.db.polls.list) do
        if type(p) == "table" and not p.tally and not named[id] and P:IsClosed(p)
            and math.max(tonumber(p.ts) or now(), tonumber(p.closesAt) or 0) < limit then
            P:ToTally(p); n = n + 1
        end
    end
    return n
end

function Old:TrimFestivals()
    local db, n = GuildOS.db, 0
    local list = { { GuildOS.WinterVeil, "veil" }, { GuildOS.NewYear, "newyear" }, { GuildOS.LoveIsInTheAir, "love" }, { GuildOS.LunarNewYear, "lunar" },
        { GuildOS.EggHunt, "egghunt" }, { GuildOS.ChildrensWeek, "childweek" }, { GuildOS.Midsummer, "midsummer" }, { GuildOS.Heist, "heist" } }
    for _, f in ipairs(list) do
        local M, stores = f[1], db[f[2]]
        -- The same festival has come round again: a year has passed, and its pages read the new year's store.
        if type(M) == "table" and tonumber(M.YEAR) and tonumber(M.SHOW_FROM) and now() >= M.SHOW_FROM and type(stores) == "table" then
            for year, s in pairs(stores) do
                if tonumber(year) and tonumber(year) < M.YEAR and type(s) == "table" and not s.slim then
                    for part, t in pairs(s) do
                        if type(t) == "table" and part ~= "draw" and part ~= "winners" and part ~= "names" then
                            local counts = {}
                            for who, v in pairs(t) do
                                local c = 0
                                if type(v) == "table" then for _ in pairs(v) do c = c + 1 end else c = v end
                                counts[who] = c
                            end
                            s[part] = counts
                        end
                    end
                    s.slim = true
                    n = n + 1
                end
            end
        end
    end
    return n
end

function Old:TrimNews()
    local d, limit, n = GuildOS.db.newsroom, now() - self.TRIM_NEWS, 0
    if type(d) ~= "table" then return 0 end
    local function age(r) return math.max(math.floor((tonumber(r.rev) or 0) / 100), tonumber(r.at) or 0) end
    local function clear(t, done, field)
        for _, r in pairs(type(t) == "table" and t or {}) do
            if type(r) == "table" and done(r) and (r[field] or "") ~= "" and age(r) > 0 and age(r) < limit then r[field] = ""; n = n + 1 end
        end
    end
    clear(d.stories, function(r) return r.st == "published" or r.st == "gone" end, "body")
    clear(d.tips, function(r) return r.st == "used" or r.st == "dismissed" end, "text")
    clear(d.ads, function(r) return r.gone end, "text")
    return n
end

function Old:TrimAllies()
    local db, A = GuildOS.db, GuildOS.Alliance
    if not (A and A.Get) then return 0 end
    if A:Get() or not db.pactSeenAt then db.pactSeenAt = now() return 0 end
    if type(db.allianceData) ~= "table" or next(db.allianceData) == nil or now() - db.pactSeenAt < self.TRIM_ALLY then return 0 end
    db.allianceData = {}
    if GuildOS.AllianceSync then GuildOS.AllianceSync._indexDirty = true end
    return 1
end

function Old:Tidy()
    local db = GuildOS.db
    if not db or now() - (db.tidiedAt or 0) < 86400 then return end
    db.tidiedAt = now()
    -- a second apart: none of them takes long, and together they still should not meet in one frame
    for i, f in ipairs({ "TrimEvents", "TrimPolls", "TrimFestivals", "TrimNews", "TrimAllies" }) do
        GuildOS.Compat.After(i, function() if GuildOS.db == db then GuildOS:SafeCall(Old[f], Old) end end)
    end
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

-- When a lot has gathered (2.38.00): the same window by itself, two minutes after login, at most every two weeks. It
-- only shows the list; nothing goes until its button is pressed twice.
Old.OFFER_BYTES, Old.OFFER_EVERY = 2 * 1048576, 14 * 86400
function Old:Offer()
    if not GuildOS.db or not GuildOSDB or now() - (GuildOSDB.oldOffered or 0) < self.OFFER_EVERY then return end
    if (InCombatLockdown and InCombatLockdown()) or (IsInInstance and IsInInstance()) or not GuildOS:WholeRoster() then
        GuildOS.Compat.After(300, function() Old:Offer() end)
        return
    end
    local plan = self:Plan()
    if #plan == 0 then GuildOSDB.oldOffered = now() return end
    self:Size(plan, function(_, total)
        GuildOSDB.oldOffered = now()
        if total < Old.OFFER_BYTES then return end
        GuildOS:Print(string.format("OutlawOS holds about %s of old data on this computer. Have a look at what it is; nothing goes unless you say so. (/outlawos cleanup opens this again.)", size(total)))
        Old:Show()
    end)
end
local offerEv = CreateFrame("Frame")
offerEv:RegisterEvent("PLAYER_LOGIN")
offerEv:SetScript("OnEvent", function()
    GuildOS.Compat.After(120, function() GuildOS:SafeCall(Old.Offer, Old) end)
    local function tidy()
        if GuildOS.Compat.Busy() then GuildOS.Compat.After(300, tidy) return end
        GuildOS:SafeCall(Old.Tidy, Old)
    end
    GuildOS.Compat.After(210, tidy)
end)
