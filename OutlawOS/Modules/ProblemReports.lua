----------------------------------------------------------------------
-- OutlawOS - Report a Problem (2.32.00)
-- The bug icon in the window's corner: a member says what went wrong in a sentence or two, sees everything that
-- will be sent, and sends it. The Guild Master and the helper she picks in Settings read them in one inbox.
--
-- Nothing goes on the guild channel but the short list of known problems. A report is whispered (the addon channel,
-- invisible in chat) to staff who are online; with nobody on it waits and is offered again every few minutes. The
-- module holds no frames and gathers nothing until the window is opened (UI/ProblemPanel.lua).
--
-- Staff keep tickets: reports of the same thing sit in one. A ticket's id is its first report's, and two staff
-- clients that grouped differently come together by the reports they share (Absorb).
----------------------------------------------------------------------
local P = {}
GuildOS.Problems = P

P.TEXT_MAX, P.TITLE_MAX, P.INFO_MAX = 400, 70, 3600
P.DAILY_MAX, P.KEEP_DAYS, P.TICKETS_MAX, P.KNOWN_MAX = 8, 60, 150, 30
P.RESEND = 300

P.KINDS = {
    { key = "broken", text = "Something's broken" },
    { key = "lag",    text = "It's laggy" },
    { key = "looks",  text = "Something looks wrong" },
    { key = "lost",   text = "I'm confused" },
    { key = "idea",   text = "I have an idea" },
}
P.KIND_TEXT = {}
for _, k in ipairs(P.KINDS) do P.KIND_TEXT[k.key] = k.text end
P.STATUS_ORDER = { "new", "look", "info", "fixed", "wont" }
P.STATUS = { new = "New", look = "Looking into it", info = "Need more info", fixed = "Fixed", wont = "Won't fix" }

local clean = GuildOS.Reports.Clean
P.Clean = function(s) return clean(s, P.TITLE_MAX) end
local short = GuildOS.Reports.short
local function now() return (GetServerTime and GetServerTime()) or time() end
local function me() return short(GuildOS.Compat.PlayerName() or "") or "" end
local function same(a, b) return type(a) == "string" and type(b) == "string" and a:lower() == b:lower() end
local seq = 0
local function newRev() seq = (seq + 1) % 100; return now() * 100 + seq end
local function closed(t) return t.st == "fixed" or t.st == "wont" end

function P:DB()
    local db = GuildOS.db
    if not db then return nil end
    local d = db.problems
    if not d then d = {}; db.problems = d end
    d.tickets = d.tickets or {}   -- staff: [id] = ticket
    d.out = d.out or {}           -- not confirmed yet: [id] = { act, to (nil: staff), data, at }
    d.mine = d.mine or {}         -- what this account sent, newest last
    return d
end

local function shared()
    local E = GuildOS.EKO
    local db = E and E.DB and E:DB()
    if not db then return nil end
    db.shared = db.shared or {}
    return db.shared
end

----------------------------------------------------------------------
-- Who reads them: the Guild Master, her GM Alts, and one helper
----------------------------------------------------------------------
function P:Helper()
    local s = shared()
    local r = s and s.probhelper
    local n = r and type(r.data) == "table" and r.data.n
    return type(n) == "string" and n ~= "" and n or nil
end

function P:SetHelper(name)
    if not self:IsGM() then return false, "Only the Guild Master picks the helper." end
    name = clean(name or "", 40)
    if name ~= "" and not GuildOS:GetMemberRecord(name) then return false, name .. " is not on the guild roster." end
    GuildOS.EKO:SetShared("probhelper", { n = name }, "NORMAL")
    return true
end

local function gmRank(rankName, index) return index == 0 or rankName == "GM Alt" or rankName == "Guild Master" end
function P:IsGM() return GuildOS.EKO and GuildOS.EKO.IsGMAccount and GuildOS.EKO.IsGMAccount() or false end
function P:IsStaff() return GuildOS:InEKO() and (self:IsGM() or same(self:Helper(), me())) or false end

-- One walk of the roster: every staff member online, or whether `who` is staff.
local function staff(who)
    local helper, out = P:Helper(), not who and {} or nil
    for i = 1, GetNumGuildMembers() or 0 do
        local name, rankName, index, _, _, _, _, _, online = GetGuildRosterInfo(i)
        local s = name and short(name)
        if s and (gmRank(rankName, index) or same(s, helper)) then
            if who then if same(s, who) then return true end
            elseif online and not same(s, me()) then out[#out + 1] = name end
        end
    end
    return out or false
end

local function onlineAs(who)
    for i = 1, GetNumGuildMembers() or 0 do
        local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
        if online and name and same(short(name), who) then return name end
    end
end

----------------------------------------------------------------------
-- Sending
----------------------------------------------------------------------
P.onChange = {}
local function changed() for _, fn in pairs(P.onChange) do GuildOS:SafeCall(fn) end end

local function send(act, data, target)
    GuildOS.SyncService:Publish("problem", act, data, { target = target, priority = "BULK" })
end

-- Everything not confirmed yet, to whoever it is for, if they are on. Nothing on the wire with nothing waiting.
function P:Flush(only)
    local d = self:DB()
    if not d or next(d.out) == nil or not IsInGuild() then return 0 end
    local crew, sentTo, t = nil, 0, now()
    for id, o in pairs(d.out) do
        if t - (o.at or 0) > 21 * 86400 then d.out[id] = nil
        elseif not only or only == id then
            if o.to then
                local target = onlineAs(o.to)
                if target then send(o.act, o.data, target); sentTo = sentTo + 1 end
            else
                crew = crew or staff()
                for _, target in ipairs(crew) do send(o.act, o.data, target); sentTo = sentTo + 1 end
            end
        end
    end
    return sentTo
end

function P:Today()
    local n, t = 0, now()
    for _, m in ipairs(self:DB().mine) do if t - (m.at or 0) < 86400 then n = n + 1 end end
    return n
end

-- The page the window is on, in words: "Calendar", "Raids > Raid Night".
function P:Page()
    local f = GuildOS.RosterFrame
    local def = f and f.activeTab and GuildOS.UI:GetFeature(f.activeTab)
    if not def then return "Outside the window" end
    local panel = f.tabPanels and f.tabPanels[f.activeTab]
    local sub = panel and panel.activeSub
    if type(sub) ~= "string" or sub == "" then return def.label end
    local nice = { raidnight = "Raid Night", raidtools = "Raid Tools", mychar = "My Toon" }
    return def.label .. " > " .. (nice[sub] or sub:sub(1, 1):upper() .. sub:sub(2))
end

-- What the addon adds to a report. The full performance report only with "It's laggy" (it runs a speed test).
function P:Info(kind, page)
    local out = {}
    local function add(s) out[#out + 1] = s end
    if kind == "lag" and GuildOS.PerfInfo then
        for _, l in ipairs(GuildOS.PerfInfo:Lines()) do add(l) end
    else
        local v, b, _, toc = GetBuildInfo()
        local _, class = UnitClass("player")
        add(string.format("Character: %s, level %s %s", me(), tostring(UnitLevel("player")), tostring(class)))
        add(string.format("OutlawOS %s, game %s (%s), interface %s, %s", tostring(GuildOS.VERSION), tostring(v), tostring(b), tostring(toc), GetLocale()))
        local w, h = 0, 0
        if GetPhysicalScreenSize then w, h = GetPhysicalScreenSize() end
        add(string.format("Screen: %dx%d, game UI scale %.2f, OutlawOS scale %d%%", w or 0, h or 0, UIParent:GetEffectiveScale() or 1,
            (GuildOS:GetSetting("uiScale") or 1) * 100 + 0.5))
        local f = GuildOS.RosterFrame
        if f and f:IsShown() then add(string.format("Window: %dx%d", f:GetWidth() or 0, f:GetHeight() or 0)) end
        local ring = GuildOS.State.errors or {}
        add("OutlawOS errors this session: " .. #ring)
        for i = math.max(1, #ring - 2), #ring do add("  " .. tostring(ring[i].msg):gsub("%s+", " "):sub(1, 260)) end
        local names, n = {}, (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns)()
        local info, loaded = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo, C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
        for i = 1, n do if loaded(i) then names[#names + 1] = (info(i)) end end
        add("Other addons (" .. math.max(0, #names - 1) .. "): " .. table.concat(names, ", "):sub(1, 700))
    end
    add("Page: " .. (page or self:Page()) .. ", at " .. date("%Y-%m-%d %H:%M"))
    return table.concat(out, "\n"):gsub("|", "/"):sub(1, P.INFO_MAX)
end

-- A newer version than this one that guildmates run, or nil.
function P:Newer() return GuildOS.EKO and GuildOS.EKO.NewerRelease and GuildOS.EKO:NewerRelease() or nil end

function P:Submit(kind, page, text, info, too)
    local d = self:DB()
    if not d or not GuildOS:InEKO() then return false, "Reports are for members of Eastern Kingdoms Outlaws." end
    text = clean(text or "", P.TEXT_MAX)
    if not P.KIND_TEXT[kind] then return false, "Pick what kind of problem it is first." end
    if not too and #text < 8 then return false, "Add a few words about what happened." end
    if self:Today() >= P.DAILY_MAX then return false, "That is " .. P.DAILY_MAX .. " reports today. Please send the rest tomorrow, or tell an officer." end
    for _, m in ipairs(d.mine) do
        if too and m.tk == too then return false, "You already told us about this one." end
    end
    local t = now()
    local rec = { id = string.format("%s%d%02d", (me():lower():gsub("[^%a]", "")):sub(1, 5), t, math.random(0, 99)), n = me(), k = kind,
        p = clean(page or "", 60), t = text, v = tostring(GuildOS.VERSION), at = t, too = too, i = info,
        dc = 1 }   -- the window told them their words go to Discord, without their name
    d.mine[#d.mine + 1] = { id = rec.id, k = kind, p = rec.p, t = text ~= "" and text or nil, at = t, tk = too }
    while #d.mine > 25 do table.remove(d.mine, 1) end
    if self:IsStaff() then
        self:Take(rec)
        for _, target in ipairs(staff()) do send("rep", rec, target) end
        changed()
        return true, "Saved in the inbox."
    end
    d.out[rec.id] = { act = "rep", data = rec, at = t }
    local n = self:Flush(rec.id)
    changed()
    return true, n > 0 and "Sent. Thank you! You will hear back here when it is fixed."
        or "Saved. Nobody who reads these is online, so it goes out by itself as soon as one is. Thank you!"
end

-- A member's answer to "Need more info".
function P:Answer(id, text)
    local d = self:DB()
    text = clean(text or "", P.TEXT_MAX)
    if text == "" then return false end
    for _, m in ipairs(d.mine) do
        if m.id == id then
            m.a, m.q2 = text, nil
            d.out["a" .. id] = { act = "ans", data = { id = id, a = text }, at = now() }
            self:Flush("a" .. id)
            changed()
            return true
        end
    end
end

----------------------------------------------------------------------
-- Tickets (staff)
----------------------------------------------------------------------
local STOP = { that = true, this = true, with = true, when = true, have = true, from = true, does = true, just = true, they = true,
    what = true, there = true, some = true, like = true, will = true, your = true, very = true, doesn = true }
local function words(s)
    local out, n = {}, 0
    for w in tostring(s or ""):lower():gmatch("%a%a%a%a+") do
        if not STOP[w] and not out[w] then out[w] = true; n = n + 1 end
    end
    return out, n
end
-- Two texts about the same thing: at least two longer words in common, and half of the shorter one's.
local function alike(a, b)
    local wa, na = words(a)
    local wb, nb = words(b)
    local hit = 0
    for w in pairs(wa) do if wb[w] then hit = hit + 1 end end
    return hit >= 2 and hit >= math.min(na, nb) * 0.5
end

local function find(id)
    local list = P:DB().tickets
    if list[id] then return list[id] end
    for _, t in pairs(list) do
        if t.r[id] then return t end
        for _, a in ipairs(t.al or {}) do if a == id then return t end end
    end
end
P.Find = function(_, id) return id and find(id) or nil end

local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end

-- A report into its ticket: the one the member named, one that sounds the same on the same page, or a new one.
function P:Take(rec)
    local d = self:DB()
    if find(rec.id) then return find(rec.id), false end
    local t = rec.too and find(rec.too)
    if not t then
        for _, x in pairs(d.tickets) do
            if not closed(x) and x.k == rec.k and x.p == rec.p and rec.t ~= "" then
                for _, r in pairs(x.r) do if alike(r.t, rec.t) then t = x break end end
            end
            if t then break end
        end
    end
    if not t then
        if count(d.tickets) >= P.TICKETS_MAX then self:Prune(true) end
        t = { id = rec.id, at = rec.at, k = rec.k, p = rec.p, st = "new", title = clean(rec.t ~= "" and rec.t or P.KIND_TEXT[rec.k], P.TITLE_MAX), r = {}, al = {}, srev = 0 }
        d.tickets[t.id] = t
    end
    t.r[rec.id] = { n = rec.n, v = rec.v, at = rec.at, t = rec.t, dc = rec.dc }
    t.last = math.max(t.last or 0, rec.at)
    -- One page of details is plenty; a newer one replaces it, as it is from the newer version.
    if rec.i and rec.i ~= "" then t.i, t.iby = rec.i, rec.n .. ", " .. rec.v end
    t.rev = newRev()
    return t, true
end

function P:People(t, game)   -- `game`: without those who only pressed a button in Discord; OutlawBot counts them itself
    local seen, n = {}, 0
    for _, r in pairs(t.r) do if not seen[r.n] and not (game and r.ds) then seen[r.n] = true; n = n + 1 end end
    return n, seen
end

function P:List(filter)
    local out = {}
    for _, t in pairs(self:DB().tickets) do
        if filter == "all" or (filter == "open" and not closed(t)) or filter == t.st then out[#out + 1] = t end
    end
    local rank = { new = 1, info = 2, look = 3, fixed = 4, wont = 5 }
    table.sort(out, function(a, b)
        if rank[a.st] ~= rank[b.st] then return rank[a.st] < rank[b.st] end
        local na, nb = self:People(a), self:People(b)
        if na ~= nb then return na > nb end
        return (a.last or 0) > (b.last or 0)
    end)
    return out
end

function P:NewCount()
    if not self:IsStaff() then return 0 end
    local n = 0
    for _, t in pairs(self:DB().tickets) do if t.st == "new" then n = n + 1 end end
    return n
end

local function share(t)
    for _, target in ipairs(staff()) do send("tk", t, target) end
end

local pubAt
-- Changes come in bursts (a title, then a status): the public list goes out once, a few seconds after the last.
local function publishSoon()
    local stamp = GetTime()
    pubAt = stamp
    C_Timer.After(6, function() if pubAt == stamp then GuildOS:SafeCall(P.PublishKnown, P) end end)
end

function P:Set(t, field)
    if not self:IsStaff() then return end
    for k, v in pairs(field) do t[k] = v end
    if field.st and field.st ~= "new" and t.pub == nil then t.pub = true end
    t.srev, t.by = newRev(), me()
    t.rev = t.srev
    if closed(t) then t.done = now() else t.done = nil end
    share(t)
    publishSoon()
    changed()
end

-- What was pressed under the reports in Discord (3.00.11). OutlawBot writes DiscordBugs.lua on this PC: a status staff
-- set there, and who pressed Me Too or added details. A status counts when it is newer than the one here.
function P:FromDiscord()
    local list, d = _G.OutlawOSDiscordBugs, self:DB()
    if type(list) ~= "table" or not d or not self:IsStaff() then return 0, 0 end
    local set, more = 0, 0
    for _, b in ipairs(list) do
        local t = type(b) == "table" and type(b.id) == "string" and self:Find(b.id)
        if t then
            local new = 0
            for _, x in ipairs(type(b.said) == "table" and b.said or {}) do
                if type(x) == "table" and type(x.id) == "string" and #x.id <= 40 and type(x.n) == "string" and not t.r[x.id] then
                    local at = math.min(tonumber(x.at) or now(), now())
                    t.r[x.id] = { n = clean(x.n, 40), v = "Discord", at = at, t = clean(x.t or "", P.TEXT_MAX), ds = 1 }
                    t.last = math.max(t.last or 0, at)
                    new = new + 1
                end
            end
            local at = tonumber(b.at) or 0
            if P.STATUS[b.st] and at > 0 and at <= now() + 300 and at * 100 > (t.srev or 0) and (t.st ~= b.st or (b.ver and t.ver ~= b.ver)) then
                if b.st ~= "fixed" then t.ver = nil end
                self:Set(t, { st = b.st, ver = type(b.ver) == "string" and b.ver:match("^%d+%.%d+%.%d+$") or t.ver })
                set = set + 1
            elseif new > 0 then
                t.rev = newRev()
                share(t)
            end
            more = more + new
        end
    end
    if set + more > 0 then
        changed()
        GuildOS:Print(string.format("|cffffb347Problem reports from Discord:|r %d status change%s, %d answer%s from members. Click the bug icon in OutlawOS to read them.",
            set, set == 1 and "" or "s", more, more == 1 and "" or "s"))
    end
    return set, more
end

-- "Need more info": the question goes to everyone who reported it, now or when they next log in.
function P:Ask(t, q)
    q = clean(q or "", 200)
    if q == "" then return end
    local d, t0 = self:DB(), now()
    local asked = {}
    for rid, r in pairs(t.r) do
        if not r.ds and not asked[r.n] and not same(r.n, me()) then
            asked[r.n] = true
            d.out["q" .. rid] = { act = "q", to = r.n, data = { id = rid, q = q }, at = t0 }
        end
    end
    t.q = q
    self:Set(t, { st = "info" })
    self:Flush()
end

-- `b` into `a` (the older stays): its reports, and its id as an alias so members' copies still find it.
function P:Merge(a, b)
    if a == b then return a end
    if (b.at or 0) < (a.at or 0) or ((b.at or 0) == (a.at or 0) and b.id < a.id) then a, b = b, a end
    for id, r in pairs(b.r) do a.r[id] = a.r[id] or r end
    a.al = a.al or {}
    local have = { [a.id] = true }
    for _, x in ipairs(a.al) do have[x] = true end
    for _, x in ipairs(b.al or {}) do if not have[x] then have[x] = true; a.al[#a.al + 1] = x end end
    if not have[b.id] then a.al[#a.al + 1] = b.id end
    if (b.srev or 0) > (a.srev or 0) then
        a.st, a.title, a.ver, a.pub, a.q, a.srev, a.by, a.done = b.st, b.title, b.ver, b.pub, b.q, b.srev, b.by, b.done
    end
    if (b.last or 0) > (a.last or 0) and b.i then a.i, a.iby = b.i, b.iby end
    a.last = math.max(a.last or 0, b.last or 0)
    a.rev = math.max(a.rev or 0, b.rev or 0)
    self:DB().tickets[b.id] = nil
    self:DB().tickets[a.id] = a
    return a
end

function P:MergeByHand(a, b)
    local t = self:Merge(a, b)
    t.rev = newRev()
    share(t); publishSoon(); changed()
    return t
end

function P:Delete(t)
    self:DB().tickets[t.id] = nil
    publishSoon(); changed()
end

function P:Prune(hard)
    local d, t0 = self:DB(), now()
    for id, t in pairs(d.tickets) do
        if closed(t) and t0 - (t.done or t.last or 0) > (hard and 7 or P.KEEP_DAYS) * 86400 then d.tickets[id] = nil end
    end
end

-- The report to paste to whoever fixes it.
function P:Text(t)
    local n = self:People(t)
    local out = { t.title, string.format("%s, on %s. %d %s, first %s, last %s.", P.KIND_TEXT[t.k] or "?", t.p, n, n == 1 and "person" or "people",
        date("%b %d", t.at), date("%b %d %H:%M", t.last or t.at)), "Status: " .. P.STATUS[t.st] .. (t.ver and " in " .. t.ver or ""), "" }
    local list = {}
    for _, r in pairs(t.r) do list[#list + 1] = r end
    table.sort(list, function(a, b) return a.at < b.at end)
    out[#out + 1] = "What they said:"
    for _, r in ipairs(list) do
        out[#out + 1] = string.format("- %s (%s): %s", r.n, r.v, r.t ~= "" and r.t or "me too")
        if r.a then out[#out + 1] = "    answered: " .. r.a end
    end
    if t.q then out[#out + 1] = "Asked: " .. t.q end
    if t.i then out[#out + 1] = ""; out[#out + 1] = "Details (" .. (t.iby or "?") .. "):"; out[#out + 1] = t.i end
    return table.concat(out, "\n")
end

-- For OutlawBot, which posts them in the Discord's feedback channel, where every member reads them: never a name, an
-- answer, a question or the technical details, and only the words of members whose window said they would be posted.
P.OUT_DAYS, P.OUT_MAX, P.OUT_WORDS = 30, 60, 4
function P:ForDiscord()
    if not self:DB() or not self:IsStaff() then return nil end
    local out, t0 = {}, now()
    for _, t in pairs(self:DB().tickets) do
        if t0 - math.max(t.last or 0, t.done or 0) < P.OUT_DAYS * 86400 then
            local said = {}
            for _, r in pairs(t.r) do if r.dc and r.t ~= "" then said[#said + 1] = r end end
            if #said > 0 then
                table.sort(said, function(a, b) return a.at < b.at end)
                local texts = {}
                for i = 1, math.min(#said, P.OUT_WORDS) do texts[i] = { t = said[i].t, v = said[i].v } end
                out[#out + 1] = { id = t.id, also = t.al and #t.al > 0 and t.al or nil, kind = P.KIND_TEXT[t.k], page = t.p,
                    title = t.pub and t.title or nil, st = t.st == "info" and "look" or t.st, ver = t.ver, at = t.at,
                    people = (self:People(t, true)), said = texts }
            end
        end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.id < b.id end)
    while #out > P.OUT_MAX do out[#out] = nil end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.id < b.id end)
    return out
end

----------------------------------------------------------------------
-- The known problems everyone can see: titles and statuses only, never a name or a report's own words
----------------------------------------------------------------------
function P:Known()
    local s = shared()
    local r = s and s.probknown
    return r and type(r.data) == "table" and r.data or {}
end

function P:PublishKnown()
    if not self:IsStaff() then return end
    local list, t0 = {}, now()
    for _, t in pairs(self:DB().tickets) do
        if t.pub and t.st ~= "new" and not (closed(t) and t0 - (t.done or 0) > 21 * 86400) then list[#list + 1] = t end
    end
    table.sort(list, function(a, b) return (a.srev or 0) > (b.srev or 0) end)
    local data = {}
    for i = 1, math.min(#list, P.KNOWN_MAX) do
        local t = list[i]
        data[i] = { i = t.id, t = t.title, p = t.p, k = t.k, s = t.st == "info" and "look" or t.st, f = t.ver, l = t.al and #t.al > 0 and t.al or nil }
    end
    local s = shared()
    if not s then return end
    local function sig(l)
        local o = {}
        for i, e in ipairs(l) do o[i] = table.concat({ tostring(e.i), tostring(e.t), tostring(e.s), tostring(e.f), type(e.l) == "table" and #e.l or 0 }, "\1") end
        return table.concat(o, "\2")
    end
    if s.probknown and type(s.probknown.data) == "table" and sig(s.probknown.data) == sig(data) then return end
    s.probknown = { rev = now(), by = me(), data = data }
    send("known", { rev = s.probknown.rev, by = me(), data = data })
    self:Fixed()
end

-- Known problems on this page or that sound like `text`: what the window shows while a member types.
function P:Matches(kind, page, text)
    local out = {}
    for _, e in ipairs(self:Known()) do
        if type(e) == "table" and type(e.t) == "string" then
            if (#(text or "") >= 8 and alike(e.t, text)) then table.insert(out, 1, e)
            elseif e.p == page and e.s ~= "wont" then out[#out + 1] = e end
        end
    end
    return out
end

local function knownFor(m)
    for _, e in ipairs(P:Known()) do
        if type(e) == "table" then
            if e.i == m.tk or e.i == m.id then return e end
            for _, a in ipairs(type(e.l) == "table" and e.l or {}) do if a == m.tk or a == m.id then return e end end
        end
    end
end
P.KnownFor = function(_, m) return knownFor(m) end

local function older(a, b)   -- version a before b
    local x, y = {}, {}
    for n in tostring(a):gmatch("%d+") do x[#x + 1] = tonumber(n) end
    for n in tostring(b):gmatch("%d+") do y[#y + 1] = tonumber(n) end
    for i = 1, math.max(#x, #y) do if (x[i] or 0) ~= (y[i] or 0) then return (x[i] or 0) < (y[i] or 0) end end
    return false
end

-- Tells a member once that something they sent is fixed.
function P:Fixed()
    for _, m in ipairs(self:DB().mine) do
        if not m.told then
            local e = knownFor(m)
            if e and e.s == "fixed" then
                m.told = true
                local ver = type(e.f) == "string" and e.f or nil
                GuildOS:Print(string.format("|cff66dd66Fixed%s:|r %s. Thanks for reporting it!%s", ver and " in " .. ver or "", e.t,
                    ver and older(GuildOS.VERSION, ver) and " You are on " .. GuildOS.VERSION .. ", so please update OutlawOS." or ""))
            end
        end
    end
end

----------------------------------------------------------------------
-- Receiving
----------------------------------------------------------------------
local function str(v, max) return type(v) == "string" and clean(v, max) or nil end
local function block(v) return type(v) == "string" and v:gsub("|", "/"):sub(1, P.INFO_MAX) or nil end

local function readReport(d, who)
    if type(d) ~= "table" or type(d.id) ~= "string" or #d.id > 30 or not P.KIND_TEXT[d.k] or not same(d.n, who) then return nil end
    return { id = d.id, n = who, k = d.k, p = str(d.p, 60) or "?", t = str(d.t, P.TEXT_MAX) or "", v = str(d.v, 12) or "?",
        at = math.min(tonumber(d.at) or now(), now()), too = type(d.too) == "string" and d.too or nil, i = block(d.i), dc = d.dc == 1 and 1 or nil }
end

local function readTicket(d)
    if type(d) ~= "table" or type(d.id) ~= "string" or type(d.r) ~= "table" or not P.KIND_TEXT[d.k] or not P.STATUS[d.st] then return nil end
    local t = { id = d.id, at = tonumber(d.at) or now(), last = tonumber(d.last), k = d.k, p = str(d.p, 60) or "?", st = d.st, title = str(d.title, P.TITLE_MAX) or "?",
        ver = str(d.ver, 12), q = str(d.q, 200), by = str(d.by, 40), srev = tonumber(d.srev) or 0, rev = tonumber(d.rev) or 0, done = tonumber(d.done),
        i = block(d.i), iby = str(d.iby, 60), r = {}, al = {} }
    if d.pub ~= nil then t.pub = d.pub and true or false end
    for id, r in pairs(d.r) do
        if type(id) == "string" and type(r) == "table" and type(r.n) == "string" then
            t.r[id] = { n = clean(r.n, 40), v = str(r.v, 12) or "?", at = tonumber(r.at) or t.at, t = str(r.t, P.TEXT_MAX) or "", a = str(r.a, P.TEXT_MAX), dc = r.dc == 1 and 1 or nil, ds = r.ds == 1 and 1 or nil }
        end
    end
    for _, a in ipairs(type(d.al) == "table" and d.al or {}) do if type(a) == "string" then t.al[#t.al + 1] = a end end
    return t
end

-- Another staff client's ticket into mine: every ticket of mine that shares a report with it becomes one.
function P:Absorb(t)
    local mine = {}
    for _, x in pairs(self:DB().tickets) do
        local hit = x.id == t.id
        if not hit then for id in pairs(t.r) do if x.r[id] then hit = true break end end end
        if hit then mine[#mine + 1] = x end
    end
    if #mine == 0 then self:DB().tickets[t.id] = t; return t end
    for _, x in ipairs(mine) do
        for id, r in pairs(t.r) do
            local o = x.r[id]
            if o and r.a and not o.a then o.a = r.a end
            if o then r.dc = r.dc or o.dc; o.dc = r.dc end   -- a helper on an older version sends it back without the mark
        end
        if x.id == t.id then
            for id, r in pairs(x.r) do t.r[id] = t.r[id] or r end
            if (x.srev or 0) > (t.srev or 0) then t.st, t.title, t.ver, t.pub, t.q, t.srev, t.by, t.done = x.st, x.title, x.ver, x.pub, x.q, x.srev, x.by, x.done end
            t.i, t.iby, t.rev, t.last = t.i or x.i, t.iby or x.iby, math.max(t.rev or 0, x.rev or 0), math.max(t.last or 0, x.last or 0)
            self:DB().tickets[t.id] = t
        else
            t = self:Merge(t, x)
        end
    end
    return t
end

local flood, told = {}, {}
local function handle(env, sender)
    local d, act, who = env.data, env.act, short(sender)
    if type(d) ~= "table" or not who or same(who, me()) or not GuildOS:InEKO() then return end
    local db = P:DB()

    if act == "known" then
        if type(d.data) ~= "table" or type(d.rev) ~= "number" or not staff(who) then return end
        local s = shared()
        if s and (not s.probknown or (s.probknown.rev or 0) < d.rev) then
            for _, e in ipairs(d.data) do if type(e) == "table" then e.t, e.p, e.f = str(e.t, P.TITLE_MAX) or "?", str(e.p, 60), str(e.f, 12) end end
            s.probknown = { rev = d.rev, by = who, data = d.data }
            P:Fixed(); changed()
        end
    elseif act == "ack" then
        local o = type(d.id) == "string" and db.out[d.id]
        if o and (o.to and same(o.to, who) or not o.to and staff(who)) then
            local id = d.id
            db.out[id] = nil
            for _, m in ipairs(db.mine) do if m.id == id then m.got = true; if type(d.tk) == "string" then m.tk = d.tk end end end
            changed()
        end
    elseif act == "q" then
        if type(d.id) ~= "string" or not staff(who) then return end
        send("ack", { id = "q" .. d.id }, sender)
        for _, m in ipairs(db.mine) do
            if m.id == d.id and m.q ~= str(d.q, 200) then
                m.q, m.a, m.q2 = str(d.q, 200), nil, true
                GuildOS:Print("|cffffb347About your report:|r " .. (m.q or "") .. " Click the bug icon in OutlawOS, then My reports, to answer.")
                changed()
            end
        end
    elseif not P:IsStaff() then return
    elseif act == "rep" then
        local rec = readReport(d, who)
        if not rec or not GuildOS:GetMemberRecord(who) then return end
        local day = date("%j")
        local f = flood[who]
        if not f or f.day ~= day then f = { day = day, n = 0 }; flood[who] = f end
        local t = find(rec.id)
        if not t then
            f.n = f.n + 1
            if f.n > P.DAILY_MAX + 4 then return end
            t = P:Take(rec)
            if not told[t.id] then
                told[t.id] = true
                GuildOS:Print(string.format("|cffffb347Problem report:|r %s, %s (%s). Click the bug icon in OutlawOS to read it.", who, t.title, t.p))
            end
            changed()
        end
        send("ack", { id = rec.id, tk = t.id }, sender)
    elseif act == "ans" then
        if type(d.id) ~= "string" then return end
        local t = find(d.id)
        if t and t.r[d.id] and same(t.r[d.id].n, who) then
            t.r[d.id].a = str(d.a, P.TEXT_MAX)
            t.rev = newRev()
            if t.st == "info" then t.st, t.srev = "look", newRev() end
            GuildOS:Print("|cffffb347Problem report:|r " .. who .. " answered about " .. t.title .. ".")
            changed()
        end
        send("ack", { id = "a" .. d.id }, sender)
    elseif not staff(who) then return
    elseif act == "tk" then
        local t = readTicket(d)
        if t then P:Absorb(t); changed() end
    elseif act == "ask" then
        local since, list = tonumber(d.since) or 0, {}
        for _, t in pairs(db.tickets) do if (t.rev or 0) > since then list[#list + 1] = t end end
        table.sort(list, function(a, b) return a.rev > b.rev end)
        for i = 1, math.min(40, #list) do C_Timer.After(i * 0.6, function() GuildOS:SafeCall(send, "tk", list[i], sender) end) end
    end
end
P._handle = handle

if GuildOS.SyncService then
    GuildOS.SyncService:On("problem", function(env, sender) GuildOS:SafeCall(handle, env, sender) end)
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        C_Timer.After(20, function() GuildOS:SafeCall(P.FromDiscord, P) end)
        C_Timer.After(75, function()
            GuildOS:SafeCall(function()
                if not GuildOS:InEKO() or not P:DB() then return end
                P:Fixed()
                P:Flush()
                if P:IsStaff() then
                    P:FromDiscord()      -- again: right after a login the guild rank may not be known yet
                    P:Prune()
                    local since = 0
                    for _, t in pairs(P:DB().tickets) do since = math.max(since, t.rev or 0) end
                    local crew = staff()
                    if crew[1] then send("ask", { since = since }, crew[1]) end
                end
            end)
        end)
        GuildOS.Compat.NewTicker(P.RESEND, function() GuildOS:SafeCall(function() if P:DB() and GuildOS:InEKO() then P:Flush(); P:Fixed() end end) end)
    end)
end
