----------------------------------------------------------------------
-- OutlawOS - the export for outside tools (1.51.61)
--
-- A small, versioned table of what tools outside the game read: OutlawBot (the guild's Discord bot) and the
-- OutlawOS Companion. It is its own saved variable, OutlawOSExport, so it sits at the top of the account's
-- SavedVariables\OutlawOS.lua and a tool reads it without parsing the whole guild database.
--
-- The game writes saved variables only on /reload and logout, so the export is rebuilt then (PLAYER_LOGOUT runs
-- before the save). Its shape is the contract: fields are added, never renamed or removed, while `v` is 1.
--
--   OutlawOSExport = {
--     v = 1,                  -- the format; a tool refuses one it does not know
--     at = 1797000000,        -- when it was written (Unix seconds, UTC)
--     addon = "1.51.61",      -- the OutlawOS that wrote it
--     guild = "Eastern Kingdoms Outlaws", realm = "...", by = "Vyctoria Windwhisper",
--     realmOffset = -300,     -- the realm's clock minus UTC, in minutes (GuildOS:ServerUtcOffset), so the app shows realm time
--     calendar = {            -- the guild's events from a day ago to 60 days ahead, by start, at most 100
--       { id = "...", title = "...", start = 1797123456,   -- start: Unix seconds, UTC
--         kind = "SOCIAL",    -- RAID, DUNGEON, PVP, FARM, SOCIAL or OTHER
--         size = 40, note = "...", location = "...", author = "...",
--         level = "...", lead = "...", repeats = true|false,
--         canceled = true|false, going = 12, alliance = true|false },
--     },
--     roster = {              -- the guild roster for the Outlaws app; only with the web companion switched on
--       complete = true|nil,  -- true when `members` is the whole guild, so a name missing from it has left
--       officerMax = 3,       -- ranks 0..officerMax are officers, absent until the officers chose
--       members = {           -- the web companion's line for each, without gear, crafting or looks
--         { key = "Name", name = "Name", class = "MAGE", race = "Gnome", level = 60, rank = "Officer",
--           rankIndex = 3, avgIlvl = 66, spec = "Frost", prefRoles = { "RANGED" },
--           professions = { { name = "Tailoring", skill = 300 } }, att25 = 88, main = "Key of the main",
--           joinedAt = 1797000000, lastUpdate = 1797000000,
--           online = true|nil },  -- online when this export was written (`at`); the game saves only on /reload and logout
--       },
--     },
--     -- Each section below is there only with the web companion switched on, like the roster.
--     marks = { { key = "name", bal = 120, shards = 4 } },   -- Marks balances for OutlawBot's /marks (2.04.00)
--     people = {              -- only from an officer's client, web companion or not (2.45.00): who holds which rank, for
--                             -- OutlawBot's nicknames and rank roles. Names are joined with ";" to keep the file small.
--       ranks = { { name = "Officer", who = "Name;Name" } },   -- highest rank first, the whole guild
--       alts = "Alt=Main;Alt=Main",
--       left = "Name=1797000000;Name=1796000000",              -- left or removed in the last 90 days and not back
--       hidden = "Name;Name",                                  -- in the guild, kept out of outside tools: no rank given
--     },
--     app = {                 -- for the Outlaws app and its Companion (3.14.00): the Shop, crates, everybody's Marks and pets, the
--                             -- festival, and what became of actions from the app. Modules/AppLink.lua; docs/SYNC.md of the app
--     },
--     problems = {            -- only from the Guild Master's or her helper's client, web companion or not (2.44.00):
--                             -- problem reports for OutlawBot to post, oldest first, at most 60, no names in them
--       { id = "...", also = { "ids merged into it" }, kind = "It's laggy", page = "Calendar", title = "..." or nil,
--         st = "new",         -- new, look, fixed or wont
--         ver = "2.44.00" or nil, at = 1797000000, people = 2, said = { { t = "...", v = "2.44.00" } } },
--     },
--     leave = {               -- who is on leave, from the Time away tab (the officer's private note left out)
--       { name = "Name", untilAt = 1797000000, note = "Visiting family", at = 1796000000 },
--     },
--     trials = {              -- only from an officer's client: running trials and those decided in the last 30 days
--       { key = "Name-Realm", name = "Name", state = "trial", start = 1796000000, ends = 1797000000,
--         sponsor = "Name", notes = { { text = "...", author = "...", at = 1796000000 } } },   -- the last 10 notes
--     },
--     rosterlog = {           -- only from an officer's client: joins, leaves, kicks, promotions, newest first
--       { action = "promote", target = "Name", author = "Name", detail = "Outlaw", at = 1796000000 },
--     },
--     notes = {               -- only from an officer's client: OutlawOS's officer notes, the last 10 each
--       { key = "Name-Realm", name = "Name", notes = { { text = "...", author = "...", at = 1796000000 } } },
--     },
--     polls = {               -- open first, then newest, at most 20
--       { id = "...", question = "...", options = { "Yes", "No" }, author = "...", ts = 1796000000,
--         closed = false, closesAt = 1797000000, votes = 12,
--         counts = { 8, 4 },  -- absent while a poll that hides its results is open
--       },
--     },
--     bulletin = { { id = "...", title = "...", text = "...", author = "...", ts = 1796000000, expires = 1797000000, pinned = true } },
--     gazette = { { week = "1796000000", text = "...", at = 1796000000, by = "..." } },   -- the newest 4 issues
--     showcase = {
--       members = { { name = "Name", notoriety = { level = 7, title = "Wanted", score = 80 },
--                     keepsakes = { count = 9, total = 60, pins = { { id = "globe", name = "...", rarity = "epic", at = 1796000000 } } } } },
--       -- a member may also have pets = { { id = "cat3", kind = "Masked Lion", name = "Mr Socks", level = 30, founder = true|nil } }   (2.53.00)
--       achievements = { level = 3, renown = 1200, title = "...", earned = { { title = "...", at = 1796000000, key = "Name-Realm" } },
--                        next = { { title = "...", current = 4, target = 10 } } },
--       milestones = { { type = "ding", name = "Name", key = "Name-Realm", detail = "60", ts = 1796000000 } },
--     },
--     motd = { text = "..." },   -- the guild's message of the day; absent while the game has not read one
--     bank = {                -- the newest picture of the guild bank any member's addon read, absent before one
--       at = 1796000000, by = "Name", money = 1234567,   -- copper
--       tabs = { { name = "Consumables", at = 1796000000, items = { { id = 13444, name = "Major Mana Potion", q = 1, c = 40 } } } },
--       needs = { { id = 13444, name = "...", n = 60, have = 40, note = "..." } },
--       requests = { { who = "Name", id = 13444, name = "...", n = 5, note = "...", ts = 1796000000 } },   -- open ones
--     },
--   }
-- Roster lines also carry mainSpec and offSpec ({ key, name, role = T|H|D }) when the member set them in My Toon.
-- Alliance-only events and deleted ones are left out; a canceled one stays, with canceled = true, so a tool can
-- take it down. Names the Web tab keeps off the site are kept off the roster too.
----------------------------------------------------------------------
local OE = {}
GuildOS.OutlawExport = OE

OE.VERSION = 1
OE.BACK, OE.AHEAD, OE.MAX = 86400, 60 * 86400, 100

-- Plain text: colour codes, links and pictures taken out (a link keeps its words).
local function plain(v)
    return (v:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""))
end

local function str(v, n)
    if type(v) ~= "string" then return nil end
    v = plain(v):gsub("[%c]", " ")
    if v == "" then return nil end
    return v:sub(1, n or 500)
end

-- The same, keeping line breaks (the Gazette and the bulletin are written in lines).
local function lines(v, n)
    if type(v) ~= "string" then return nil end
    v = plain(v):gsub("\r\n", "\n"):gsub("[%c]", function(c) return c == "\n" and "\n" or " " end)
    if v == "" then return nil end
    return v:sub(1, n or 2000)
end

local function int(v)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return nil end
    return math.floor(v)
end

local function shortOf(name)
    return type(name) == "string" and (name:match("^([^-]+)") or name) or nil
end

-- Whether this client shares the guild outside the game: the web companion switched on, and not refused.
function OE:Sharing()
    local c = GuildOS.Companion
    if not (c and c.IsEnabled and GuildOS.db and c:IsEnabled()) then return false end
    return not (c.Refused and c:Refused())
end

-- A name the Web tab keeps off the site, kept out of every section too.
function OE:Hidden(name)
    local hidden = GuildOS.db and (GuildOS.db.web or {}).hidden
    local s = shortOf(name)
    return (hidden and s and hidden[s]) and true or false
end

function OE:Calendar()
    local cal = GuildOS.Calendar
    local out = {}
    if not (cal and cal.GetEvents and GuildOS.db and GuildOS.db.calendar) then return out end
    local now = GetServerTime()
    for id, e in pairs(cal:GetEvents() or {}) do
        local when = type(e) == "table" and tonumber(e.when)
        if when and when >= now - self.BACK and when <= now + self.AHEAD and not e.allianceOnly
            and not (cal.IsDeleted and cal:IsDeleted(id)) then
            local going = 0
            for _, r in pairs(type(e.rsvps) == "table" and e.rsvps or {}) do
                if type(r) == "table" and r.status == "yes" then going = going + 1 end
            end
            -- Who it is, for the app's members only (3.17.01): { k = key, n = name, c = class, r = role, s = yes|wait|no, t = when }
            local who
            if self:Sharing() then
                who = {}
                for k, r in pairs(type(e.rsvps) == "table" and e.rsvps or {}) do
                    local n = type(r) == "table" and shortOf(r.name) or (type(k) == "string" and shortOf(k)) or nil
                    if type(r) == "table" and type(k) == "string" and n and #who < 80 and not self:Hidden(n) then
                        who[#who + 1] = { k = k, n = str(n, 48), c = str(r.class, 16), r = str(r.role, 8), s = r.status == "yes" and "yes" or r.status == "wait" and "wait" or "no", t = int(r.ts) }
                    end
                end
                table.sort(who, function(a, b) return a.k < b.k end)
            end
            out[#out + 1] = {
                id = tostring(id), title = str(e.title, 100) or "Event", start = math.floor(when),
                kind = str(e.kind, 12) or "OTHER", size = tonumber(e.size), note = str(e.note, 1000),
                location = str(e.location, 100), author = str(e.author, 48), level = str(tostring(e.level or ""), 20),
                lead = str(e.lead, 48), repeats = type(e.series) == "table", canceled = e.canceled and true or false,
                going = going, signups = who, alliance = e.shareAlliance and true or false,
            }
        end
    end
    table.sort(out, function(a, b) if a.start ~= b.start then return a.start < b.start end return a.id < b.id end)
    while #out > self.MAX do table.remove(out) end
    return out
end

-- The fields the app shows of each person. Gear, crafting, looks and the rest stay in the web companion's string.
OE.ROSTER_FIELDS = { "key", "name", "class", "race", "level", "rank", "rankIndex", "avgIlvl", "spec", "prefRoles",
    "professions", "att25", "main", "joinedAt", "lastUpdate" }

function OE:Roster()
    local companion = GuildOS.Companion
    if not (companion and companion.MemberLine and self:Sharing() and GuildOS.db.members) then return nil end
    local realm = GuildOS:GetClientRealm()
    local hidden = (GuildOS.db.web or {}).hidden
    local specs = GuildOS.db.specs
    local known = GuildOS.MySpecs and GuildOS.MySpecs.SPECS or {}
    local function specOf(k)
        local e = type(k) == "string" and known[k]
        return e and { key = e.key, name = e.en, role = e.role } or nil
    end
    local members = {}
    for i = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do
        local fullName, rankName, rankIndex, level, _, _, _, _, online, _, classFile = GetGuildRosterInfo(i)
        if fullName then
            local short = fullName:match("^([^-]+)") or fullName
            if not (hidden and hidden[short]) then
                local key = GuildOS:GetPlayerKey(short, fullName:match("-(.+)$") or realm)
                local line = companion.MemberLine(key, short, classFile, level, rankName, rankIndex)
                local out = {}
                for _, f in ipairs(self.ROSTER_FIELDS) do out[f] = line[f] end
                -- The main spec and offspec the member chose in My Toon, when they did.
                local rec = type(specs) == "table" and specs[short]
                if type(rec) == "table" then out.mainSpec, out.offSpec = specOf(rec.ms), specOf(rec.os) end
                if online then out.online = true end   -- online when the export was written (`at`), not live
                members[#members + 1] = out
            end
        end
    end
    if #members == 0 then return nil end
    local s = GuildOS.db.settings
    local max = s and s.officerMaxRank
    return {
        complete = GuildOS:WholeRoster() and true or nil,
        officerMax = type(max) == "number" and max >= 0 and max <= 9 and max == math.floor(max) and max or nil,
        members = members,
    }
end

----------------------------------------------------------------------
-- The sections the Outlaws app reads besides the roster
----------------------------------------------------------------------
function OE:Leave()
    local Lv = GuildOS.Leave
    local out = {}
    if not (Lv and Lv.List) then return out end
    for _, e in ipairs(Lv.List()) do
        if not self:Hidden(e.name) and #out < 200 then
            out[#out + 1] = { name = e.name, untilAt = int(e.u), note = str(e.n, 80), at = int(e.at) or 0 }
        end
    end
    return out
end

OE.TRIAL_KEEP = 30 * 86400   -- a decided trial stays in the export this long
OE.TRIAL_NOTES = 10

function OE:Trials()
    local TT = GuildOS.TrialTracker
    if not (TT and TT.GetState and GuildOS:IsOfficer() and type(GuildOS.db.trials) == "table") then return nil end
    local now, out = GetServerTime(), {}
    for key, t in pairs(GuildOS.db.trials) do
        if type(t) == "table" and type(key) == "string" and not self:Hidden(key) then
            local state = TT:GetState(key)
            local open = state == "trial" or state == "review" or state == "left"
            local decided = int(t.resolvedDate) or int(t.startDate) or 0
            if state and (open or decided >= now - self.TRIAL_KEEP) then
                local notes, list = {}, type(t.notes) == "table" and t.notes or {}
                for i = math.max(1, #list - self.TRIAL_NOTES + 1), #list do
                    local n = list[i]
                    if type(n) == "table" and str(n.text) then
                        notes[#notes + 1] = { text = str(n.text, 300), author = str(n.author, 48), at = int(n.timestamp) or 0 }
                    end
                end
                out[#out + 1] = {
                    key = key, name = shortOf(key), state = state, start = int(t.startDate) or 0,
                    ends = int(TT:EndOf(t)), sponsor = str(t.sponsor, 48), notes = notes,
                }
            end
        end
    end
    table.sort(out, function(a, b) if a.start ~= b.start then return a.start > b.start end return a.key < b.key end)
    while #out > 100 do table.remove(out) end
    return out
end

OE.LOG_KEEP = 90 * 86400     -- roster log events this recent
OE.LOG_MAX = 200
OE.NOTE_KEEP = 10            -- officer notes per member
OE.NOTE_MEMBERS = 300

-- The roster log (Modules/RosterLog.lua): who joined, left, was removed, promoted or demoted, and by whom.
function OE:RosterLog()
    local RL = GuildOS.RosterLog
    if not (RL and RL.GetLog and GuildOS:IsOfficer()) then return nil end
    local now, out = GetServerTime(), {}
    for _, e in ipairs(RL:GetLog() or {}) do
        if #out >= self.LOG_MAX then break end
        local at = type(e) == "table" and int(e.timestamp)
        if at and at >= now - self.LOG_KEEP and str(e.action) and str(e.target) and not self:Hidden(e.target) then
            out[#out + 1] = { action = str(e.action, 20), target = str(e.target, 48), author = str(e.author, 48),
                detail = str(e.detail, 48), at = at }
        end
    end
    return out
end

-- OutlawOS's officer notes (Modules/OfficerNotes.lua), newest first for each member.
function OE:OfficerNotes()
    local store = GuildOS.db and GuildOS.db.officerNotes
    if not (GuildOS.OfficerNotes and GuildOS:IsOfficer() and type(store) == "table") then return nil end
    local out = {}
    for key, rec in pairs(store) do
        if type(key) == "string" and type(rec) == "table" and type(rec.notes) == "table" and not self:Hidden(key) then
            local notes = {}
            for _, n in ipairs(rec.notes) do
                if #notes >= self.NOTE_KEEP then break end
                if type(n) == "table" and str(n.text) then
                    notes[#notes + 1] = { text = str(n.text, 300), author = str(n.author, 48), at = int(n.timestamp) or 0 }
                end
            end
            if #notes > 0 then out[#out + 1] = { key = key, name = shortOf(key), notes = notes } end
        end
    end
    table.sort(out, function(a, b) if a.notes[1].at ~= b.notes[1].at then return a.notes[1].at > b.notes[1].at end return a.key < b.key end)
    while #out > self.NOTE_MEMBERS do table.remove(out) end
    return out
end

function OE:Polls()
    local P = GuildOS.Polls
    local out = {}
    if not (P and P.GetSorted and GuildOS.db.polls and GuildOS.db.polls.list) then return out end
    for _, p in ipairs(P:GetSorted()) do
        if #out >= 20 then break end
        local options = {}
        for i, o in ipairs(type(p.options) == "table" and p.options or {}) do options[i] = str(o, 100) or "?" end
        if str(p.question) and #options >= 2 then
            local closed = P:IsClosed(p) and true or false
            local counts, votes = {}, 0
            for i = 1, #options do counts[i] = 0 end
            for _, opt in pairs(type(p.votes) == "table" and p.votes or {}) do
                local o = tonumber(opt)
                if o and counts[o] then counts[o] = counts[o] + 1; votes = votes + 1 end
            end
            for o, n in pairs(p.tally or {}) do if counts[o] then counts[o] = n; votes = votes + n end end
            out[#out + 1] = {
                id = tostring(p.id), question = str(p.question, 200), options = options, author = str(p.author, 48),
                ts = int(p.ts) or 0, closed = closed, closesAt = int(p.closesAt), votes = votes,
                counts = (closed or not p.hideResults) and counts or nil,
            }
        end
    end
    return out
end

function OE:Bulletin()
    local B = GuildOS.Bulletin
    local out = {}
    if not (B and B.Shown) then return out end
    for _, m in ipairs(B:Shown() or {}) do
        if #out >= 20 then break end
        if type(m) == "table" and lines(m.text) then
            out[#out + 1] = { id = tostring(m.id), title = str(m.title, 100), text = lines(m.text, 1000),
                author = str(m.author, 48), ts = int(m.ts) or 0, expires = int(m.expires), pinned = m.pinned and true or nil }
        end
    end
    return out
end

OE.ISSUES = 4

function OE:Gazette()
    local N = GuildOS.Newsroom
    local out = {}
    if not (N and N.Issues) then return out end
    for _, iss in ipairs(N:Issues()) do
        if #out >= self.ISSUES then break end
        if type(iss) == "table" and lines(iss.text) then
            out[#out + 1] = { week = tostring(iss.week), text = lines(iss.text, 12000), at = int(iss.at) or 0, by = str(iss.by, 48) }
        end
    end
    return out
end

-- Notoriety for each main, the Showcase of whoever pinned keepsakes, and the guild's achievements and milestones.
function OE:Showcase()
    local E, K, A = GuildOS.EKO, GuildOS.Keepsakes, GuildOS.Achievements
    local byName, members = {}, {}
    local function rec(name)
        local r = byName[name:lower()]
        if not r then
            r = { name = name }
            byName[name:lower()] = r
            members[#members + 1] = r
        end
        return r
    end
    local roster = {}
    if E and E.Roster then
        local ok, r = pcall(E.Roster, E)
        if ok and type(r) == "table" then roster = r end
    end
    if E and E.Notoriety and E.NotorietyLevel and E.TitleOf and E.MainOf then
        for name, m in pairs(roster) do
            if type(name) == "string" and not self:Hidden(name) and E:MainOf(name) == name then
                local ok, score = pcall(E.Notoriety, E, name, type(m) == "table" and m.level or 0)
                if ok and tonumber(score) then
                    local lvl = E:NotorietyLevel(score)
                    rec(name).notoriety = { level = lvl, title = E:TitleOf(lvl), score = int(score) }
                end
            end
        end
    end
    if K and K.ShowcaseOf and K.Count and K.SeenPins then
        -- Pins are kept under the name in lower case: the roster gives it back its capitals.
        local proper = {}
        for name in pairs(roster) do if type(name) == "string" then proper[name:lower()] = name end end
        local names = {}
        for low in pairs(K:SeenPins()) do if proper[low] then names[#names + 1] = proper[low] end end
        local me = shortOf(GuildOS.Compat and GuildOS.Compat.PlayerName and GuildOS.Compat.PlayerName() or UnitName("player"))
        if me then names[#names + 1] = me end
        local done = {}
        for _, name in ipairs(names) do
            if not done[name:lower()] and not self:Hidden(name) and #members < 400 then
                done[name:lower()] = true
                local ok, list = pcall(K.ShowcaseOf, K, name)
                if ok and type(list) == "table" and #list > 0 then
                    local pins = {}
                    for _, p in ipairs(list) do
                        pins[#pins + 1] = { id = tostring(p.id), name = str(K:Label(p.id, p.rec), 60),
                            rarity = K:RarityOf(p.id, p.rec), at = int(type(p.rec) == "table" and p.rec.at) }
                    end
                    local okC, count, total = pcall(K.Count, K, name)
                    rec(name).keepsakes = { count = okC and count or nil, total = okC and total or nil, pins = pins }
                end
                -- the pets they show off (2.53.00): for their page on the website
                local PN, Pt = GuildOS.PetNews, GuildOS.Pets
                local okP, pets = pcall(function() return PN and Pt and PN:Of(name) or {} end)
                if okP and type(pets) == "table" and #pets > 0 then
                    local t = {}
                    for i, e in ipairs(pets) do t[i] = { id = e.id .. Pt.Stage(e.id, e.lv), kind = Pt.NameOf(e.id, e.lv), name = str(e.name, 24), level = e.lv, founder = e.f or nil } end
                    rec(name).pets = t
                end
            end
        end
    end
    local out = { members = members, milestones = {} }
    if A and A.Data and A:Data() then
        local level, renown = A:Renown()
        local _, title = A:Insignia()
        local earned, nxt = {}, {}
        for _, e in ipairs(A:Earned()) do
            if #earned >= 60 then break end
            earned[#earned + 1] = { title = str(e.title, 120), at = int(e.at) or 0, key = e.key }
        end
        for _, e in ipairs(A:Next()) do
            if #nxt >= 5 then break end
            nxt[#nxt + 1] = { title = str(e.title, 120), current = int(e.current), target = int(e.target) }
        end
        out.achievements = { level = int(level), renown = int(renown), title = str(title, 60), earned = earned, next = nxt }
    end
    for _, ev in ipairs((GuildOS.db.milestones and GuildOS.db.milestones.events) or {}) do
        if #out.milestones >= 30 then break end
        if type(ev) == "table" and not self:Hidden(ev.name) then
            out.milestones[#out.milestones + 1] = { type = str(ev.type, 20), name = str(ev.name, 48), key = ev.key,
                detail = str(ev.detail, 60), ts = int(ev.ts) or 0 }
        end
    end
    return out
end

-- The guild bank as the newest picture has it, what the officers said it needs, and the open requests.
function OE:Bank()
    local B = GuildOS.GuildBank
    if not (B and B.Store and type(GuildOS.db.guildBank) == "table") then return nil end
    local newest, by = B:Newest()
    if not newest or newest == 0 then return nil end
    local store = B:Store()
    local function itemName(id)
        local ok, name, quality = pcall(GuildOS.Compat.ItemDetails, id)
        if ok then return str(name, 80), int(quality) end
    end
    local tabs = {}
    for tab = 1, 8 do
        local t = store.tabs[tab]
        if type(t) == "table" then
            local byId, items = {}, {}
            for _, slot in pairs(t.slots or {}) do
                local id = int(slot.id)
                if id then
                    local e = byId[id]
                    if not e then
                        local name, q = itemName(id)
                        e = { id = id, name = name, q = q, c = 0 }
                        byId[id] = e
                        items[#items + 1] = e
                    end
                    e.c = e.c + (int(slot.c) or 0)
                end
            end
            table.sort(items, function(a, b)
                if (a.name or "") ~= (b.name or "") then return (a.name or "~") < (b.name or "~") end
                return a.id < b.id
            end)
            tabs[#tabs + 1] = { name = str(t.name, 60) or ("Tab " .. tab), at = int(t.ts) or 0, items = items }
        end
    end
    local needs = {}
    for _, r in ipairs(B:NeedRows()) do
        local name = itemName(r.id)
        needs[#needs + 1] = { id = int(r.id), name = name, n = int(r.n), have = int(r.have) or 0, note = str(r.note, 100) }
    end
    local requests = {}
    for _, r in ipairs(B:RequestRows()) do
        if r.st == "open" and #requests < 30 and not self:Hidden(r.who) then
            requests[#requests + 1] = { who = shortOf(r.who), id = int(r.item), name = (itemName(r.item)), n = int(r.n),
                note = str(r.note, 100), ts = int(r.ts) or 0 }
        end
    end
    return { at = int(newest), by = shortOf(by), money = int(store.moneyNow), tabs = tabs, needs = needs, requests = requests }
end

-- The guild's message of the day. The game reads it with the roster, so it can be empty early in a session: an
-- empty one is left out, and the app keeps the last one it had.
function OE:Motd()
    local text = str(GuildOS.GuildManager and GuildOS.GuildManager:GetMOTD() or (GetGuildRosterMOTD and GetGuildRosterMOTD()), 255)
    return text and { text = text } or nil
end

-- Marks balances (2.04.00), for OutlawBot's /marks command: one line per member with a record, family key and balance.
--   marks = { { key = "name", bal = 120, shards = 4 }, ... }   (at most 500, largest first)
function OE:MarksBalances()
    local M = GuildOS.Marks
    if not (M and M.Calc and M.Balance) then return nil end
    local out = {}
    for f, a in pairs(M:Calc().fam) do
        if type(f) == "string" and f ~= "" then
            out[#out + 1] = { key = f, bal = M:Balance(f) or 0, shards = (a and a.shards) or 0 }
        end
    end
    table.sort(out, function(x, y) if x.bal ~= y.bal then return x.bal > y.bal end return x.key < y.key end)
    while #out > 500 do out[#out] = nil end
    return out
end

-- What came out of crates in the last days (3.00.25), for OutlawBot's feed: rare or better items, and pets from Pet Crates.
--   finds = { { at = 1767052800, who = "Main Name", what = "Hall of Legends", slot = "Collection backdrop", r = "legendary", pet = true or nil }, ... }
OE.FIND_DAYS, OE.FIND_MAX = 4, 600
function OE:Finds()
    local M, Pt = GuildOS.Marks, GuildOS.Pets
    if not (M and M.Calc and M.PrizeNameRaw) then return nil end
    local A, from, out = M:Calc(), GetServerTime() - OE.FIND_DAYS * 86400, {}
    local function add(at, fam, what, slot, r, pet)
        local who = M:Proper(fam)
        if self:Hidden(who) then return end
        out[#out + 1] = { at = int(at), who = str(who, 48), what = str(what, 80), slot = str(slot, 40), r = r, pet = pet }
    end
    for fam, a in pairs(A.fam) do
        for _, c in ipairs(a.crates or {}) do
            local r = c.at >= from and M:PrizeRarity(c.prize)
            if r and (M.RARITY_RANK[r] or 0) >= 3 and not c.prize:find("^shards") then
                local name = M:PrizeNameRaw(c.prize)
                local what, slot = name:match("^(.+) %(([^()]+)%)$")
                add(c.at, fam, what or name, slot, r)
            end
        end
    end
    for _, f in ipairs(A.feed) do
        if f.pet and f.at >= from and Pt and Pt.SPECIES[f.pet] then add(f.at, f.fam, Pt.NameOf(f.pet, 1), nil, Pt.SPECIES[f.pet][7] == "legendary" and "legendary" or "rare", true) end
    end
    table.sort(out, function(x, y) if x.at ~= y.at then return x.at > y.at end if x.who ~= y.who then return x.who < y.who end return x.what < y.what end)
    while #out > OE.FIND_MAX do out[#out] = nil end
    return out
end

-- Written only when the whole roster was read: OutlawBot takes somebody missing from it for gone.
function OE:People()
    if not GuildOS:IsOfficer() or not GuildOS:WholeRoster() then return nil end
    local E = GuildOS.EKO
    local byRank, here, top, alts, hidden = {}, {}, 0, {}, {}
    for i = 1, GetNumGuildMembers() do
        local full, rank, index = GetGuildRosterInfo(i)
        local name = shortOf(full)
        here[name] = true
        if self:Hidden(name) then hidden[#hidden + 1] = name
        else
            index = (tonumber(index) or 0) + 1
            local r = byRank[index]
            if not r then r = { name = str(rank, 40) or "?", list = {} }; byRank[index] = r end
            r.list[#r.list + 1] = name
            if index > top then top = index end
            local main = E and E.MainOf and shortOf(E:MainOf(name))
            if main and main ~= name then alts[#alts + 1] = name .. "=" .. main end
        end
    end
    local ranks = {}
    for i = 1, top do
        local r = byRank[i]
        if r then ranks[#ranks + 1] = { name = r.name, who = table.concat(r.list, ";") } end
    end
    local left, seen = {}, {}
    for _, e in ipairs(GuildOS.RosterLog and GuildOS.RosterLog:GetLog() or {}) do   -- newest first
        local name = shortOf(e.target)
        if name and (e.action == "leave" or e.action == "kick") and not here[name] and not seen[name] and not self:Hidden(name) then
            seen[name] = true
            left[#left + 1] = name .. "=" .. (int(e.timestamp) or 0)
        end
    end
    return { ranks = ranks, alts = table.concat(alts, ";"), left = table.concat(left, ";"), hidden = table.concat(hidden, ";") }
end

function OE:ProblemReports()
    local P = GuildOS.Problems
    return P and P.ForDiscord and P:ForDiscord() or nil
end

-- Each section is built in its own pcall: one that fails leaves the others, and the error is kept for /outlawos errors.
OE.SECTIONS = { "roster", "leave", "trials", "rosterlog", "notes", "polls", "bulletin", "gazette", "showcase", "bank", "motd", "marks", "finds", "problems", "people", "heist", "app" }
OE.BUILDERS = { roster = "Roster", leave = "Leave", trials = "Trials", rosterlog = "RosterLog", notes = "OfficerNotes",
    polls = "Polls", bulletin = "Bulletin", gazette = "Gazette", showcase = "Showcase", bank = "Bank", motd = "Motd", marks = "MarksBalances", finds = "Finds", problems = "ProblemReports", people = "People", heist = "HeistNow", app = "App" }
OE.ALWAYS = { roster = true, problems = true, people = true }   -- the ones that decide for themselves

-- The Great Heist for the website: how far the guild is, nobody's name.
function OE:HeistNow() local H = GuildOS.Heist; return H and H.Public and H:Public() or nil end

-- For the Outlaws app, the website and Discord: the Shop, crates, Marks, pets, the festival (Modules/AppLink.lua, docs/SYNC.md of the app)
function OE:App() return GuildOS.AppLink and GuildOS.AppLink:Export() or nil end

function OE:Build()
    local guild, _, _, realm = GetGuildInfo and GetGuildInfo("player")
    if not guild then return end   -- out of a guild (or not loaded): keep the last export
    OutlawOSExport = {
        v = self.VERSION, at = GetServerTime(), addon = GuildOS.VERSION,
        guild = guild, realm = realm or (GetRealmName and GetRealmName()) or nil,
        by = GuildOS.Compat and GuildOS.Compat.PlayerName() or UnitName("player"),
        calendar = self:Calendar(),
    }
    if GuildOS.ServerUtcOffset then
        local ok, off = pcall(GuildOS.ServerUtcOffset, GuildOS)
        if ok and type(off) == "number" then OutlawOSExport.realmOffset = off end
    end
    -- Each in its own pcall: a section that cannot be built must never cost the calendar or another section.
    -- The roster checks the web companion itself and problem reports and people do not need it; the others are left out with it switched off.
    local sharing = self:Sharing()
    for _, name in ipairs(self.SECTIONS) do
        if self.ALWAYS[name] or sharing then
            local ok, v = pcall(self[self.BUILDERS[name]], self)
            if ok then OutlawOSExport[name] = v
            elseif GuildOS.RecordError then GuildOS:RecordError("export " .. name .. ": " .. tostring(v)) end
        end
    end
end

function OE:Initialize()
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGOUT")
    f:SetScript("OnEvent", function() pcall(OE.Build, OE) end)
end
