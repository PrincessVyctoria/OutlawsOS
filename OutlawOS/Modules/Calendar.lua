----------------------------------------------------------------------
-- Guild OS - Calendar / Signups
-- Officers create events; members RSVP (Yes/Tentative/No) with their role.
-- Synced via SyncService (domain "event"): create/update/cancel are officer
-- actions, rsvp is a member action recorded per player on every client. This is
-- the "Plan A" synced addon board — it does NOT depend on C_Calendar (which is
-- unreliable on the Anniversary client).
----------------------------------------------------------------------
local Calendar = {}
GuildOS.Calendar = Calendar
local L = GuildOS.L

Calendar.STATUS = { YES = "yes", TENTATIVE = "tentative", NO = "no" }
Calendar.ROLES  = { "TANK", "HEALER", "DPS" }
Calendar.ROLE_SET = { TANK = true, HEALER = true, DPS = true }

-- The sizes an event of a kind offers (issue #283): a dungeon is a party of five, every other kind the
-- game's raid sizes.
function Calendar.SizesFor(kind, raidSizes)
    if kind == "DUNGEON" then return { 5 } end
    -- The raid sizes, then 0: no player limit (a social night, a movie).
    local out = {}
    for i, v in ipairs(raidSizes) do out[i] = v end
    out[#out + 1] = 0
    return out
end

-- Size 0 is "no limit": it never fills up. The text a size is shown as (`long`: for a sentence).
function Calendar.SizeText(n, long)
    n = tonumber(n)
    if n == 0 then return long and "no limit" or "None" end
    return tostring(n)
end

-- The same character, whether or not a realm is written: on retail the whole key, as IsOfficerByName.
local function sameName(a, b)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    if GuildOS.Client and GuildOS.Client.isRetail and GuildOS.KeyOfRosterName then
        return GuildOS:KeyOfRosterName(a) == GuildOS:KeyOfRosterName(b)
    end
    return (a:match("^([^-]+)") or a) == (b:match("^([^-]+)") or b)
end

-- Whether a write from `sender` may touch an event (issue #283): an officer any; a creator who is not
-- one only an event under their own name, never a raid from the site. `existing` is the stored event
-- (nil for a new one), `incoming` what the write carries.
-- An ambassador of the sender's guild writing an event shared to the alliance, whatever its rank: the
-- alliance rule. A guild-only event still needs the calendar rank. `existing` and `incoming` are the two
-- sides of the write; either one shared is enough.
function Calendar.AllianceWrite(existing, incoming, sender)
    local ally = GuildOS.Alliance
    local pact = ally and ally:Get()
    local mine = ally and ally:MyGuildName()
    if not pact or not mine or not ally.IsAmbassador(pact, mine, sender) then
        return false
    end
    local shared = (type(existing) == "table" and existing.shareAlliance)
        or (type(incoming) == "table" and incoming.shareAlliance)
    return shared and true or false
end

-- Whether `name` runs an event: its lead or a co-host (2.30.00: the Co-host field takes several names, with commas).
function Calendar.Runs(e, name)
    if type(e) ~= "table" or type(name) ~= "string" then return false end
    if type(e.id) == "string" and e.id:sub(1, 4) == "web:" then return false end
    if sameName(e.lead, name) then return true end
    if type(e.coHost) == "string" then
        for one in e.coHost:gmatch("[^,]+") do if sameName(strtrim(one), name) then return true end end
    end
    return false
end
-- What a lead or co-host may send about their own event, whatever their rank (SyncService asks before it drops it).
local RUNNER_ACTS = { seat = true, lock = true, recap = true, update = true }
function Calendar.RunnerWrite(act, d, sender)
    if not RUNNER_ACTS[act] or type(d) ~= "table" then return false end
    local e = Calendar:GetEvents()[d.id or (type(d.event) == "table" and d.event.id) or ""]
    if not Calendar.Runs(e, sender) then return false end
    return act ~= "update" or (type(d.event) == "table" and sameName(d.event.author, e.author) and not d.event.shareAlliance == not e.shareAlliance)
end

function Calendar.MayWriteRemote(existing, incoming, sender, officer)
    if officer then return true end
    if type(existing) == "table" and type(incoming) == "table" and Calendar.RunnerWrite("update", { event = incoming }, sender) then return true end
    -- Each one on its own: ipairs over { existing, incoming } stops at a nil existing, and a new event
    -- under somebody else's name went through unread.
    local function theirs(e)
        if type(e) ~= "table" then return true end
        if type(e.id) == "string" and e.id:sub(1, 4) == "web:" then return false end
        return sameName(e.author, sender)
    end
    local own = (existing ~= nil or incoming ~= nil) and theirs(existing) and theirs(incoming)
    return own or Calendar.AllianceWrite(existing, incoming, sender)
end

-- Whether this character is an ambassador of their guild in the alliance. Only they create, edit, cancel
-- and answer requests for the alliance's events.
function Calendar:IsAllianceAmbassador()
    local ally = GuildOS.Alliance
    return ally ~= nil and ally.IsMyAmbassador ~= nil and ally:IsMyAmbassador() == true
end

-- Officers, and the ambassadors, may answer a slot request on an alliance event.
function Calendar:CanAnswerAlliance()
    return GuildOS:IsOfficer() or self:IsAllianceAmbassador()
end

-- Whether this client may change or delete an event: an officer any, a creator their own (issue #283).
function Calendar:MayManage(e)
    if GuildOS:IsOfficer() then return true end
    if type(e) == "table" and e.shareAlliance and self:IsAllianceAmbassador() then return true end
    return type(e) == "table" and not self:IsWebEvent(e) and GuildOS:MayCreateEvents()
        and sameName(e.author, GuildOS.Compat.PlayerName())
end

-- Who may edit it: those, and whoever leads or co-leads it (2.30.00). Cancelling and deleting stay with the others.
function Calendar:MayEdit(e)
    return self:MayManage(e) or Calendar.Runs(e, GuildOS.Compat.PlayerName())
end

-- An event posted only to the alliance stays off the guild's own calendar, its Now tab and its digest, for
-- everyone but those who manage it (officers, the ambassadors): they need to see it to edit or cancel it.
function Calendar:VisibleToGuild(e)
    if type(e) ~= "table" then return false end
    return not e.allianceOnly or self:MayManage(e)
end

-- Event categories. Order drives the picker; RAID is the default so legacy
-- events (created before kinds existed) read back as raids.
Calendar.KINDS = { "RAID", "DUNGEON", "PVP", "FARM", "SOCIAL", "OTHER" }
Calendar.DEFAULT_KIND = "RAID"

local KIND_SET = {}
for _, k in ipairs(Calendar.KINDS) do KIND_SET[k] = true end
local function normalizeKind(k) return (k and KIND_SET[k]) and k or Calendar.DEFAULT_KIND end

-- Localized display label for a category token.
function Calendar:KindLabel(k)
    k = normalizeKind(k)
    local map = {
        RAID = L["Raid"], DUNGEON = L["Dungeon"], PVP = L["PvP"],
        FARM = L["Farm"], SOCIAL = L["Social"], OTHER = L["Other"],
    }
    return map[k] or k
end

----------------------------------------------------------------------
-- The kinds a creator who is not an officer may create (issue #308)
----------------------------------------------------------------------
-- The guild's, as the ranks that create events are: an officer's choice, stamped and published on
-- guildcfg (`eventkinds`, newest wins, two in one second settle on the fewer kinds) and re-sent with
-- the ranks. Unset, every kind, as before #308; an officer always creates every kind. Held when an
-- event is created or changed here and again when one arrives (OnSync). The payload carries no `max`:
-- a client before this reads an unknown guildcfg action as the officer threshold, and one with no
-- `max` it ignores, so it goes on taking every kind from a member, as it always did.
local KINDS_FUTURE_SLACK = 300   -- seconds a stamp may run ahead of this client's clock, as the ranks'

-- Known kinds only, once each, in KINDS order; nil when `list` is no list.
function Calendar.CleanKinds(list)
    if type(list) ~= "table" then return nil end
    local want = {}
    for _, k in pairs(list) do
        if type(k) == "string" and KIND_SET[k] then want[k] = true end
    end
    local out = {}
    for _, k in ipairs(Calendar.KINDS) do
        if want[k] then out[#out + 1] = k end
    end
    return out
end

local function settings() return GuildOS.db and GuildOS.db.settings end

-- The kinds open to members, as a set; nil when the guild never chose (every kind).
function Calendar:MemberKinds()
    local s = settings()
    local list = s and Calendar.CleanKinds(s.eventKinds)
    if not list then return nil end
    local set = {}
    for _, k in ipairs(list) do set[k] = true end
    return set
end

function Calendar:KindOpenToMembers(kind)
    local set = self:MemberKinds()
    return set == nil or set[normalizeKind(kind)] == true
end

-- Whether this client creates an event of `kind`: an officer every kind, a rank that creates events
-- only a kind open to members.
function Calendar:MayCreateKind(kind)
    if GuildOS:IsOfficer() then return true end
    return GuildOS:MayCreateEvents() and self:KindOpenToMembers(kind)
end

-- The kinds this client creates, in KINDS order: the editor's pills.
function Calendar:CreatableKinds()
    local out = {}
    for _, k in ipairs(self.KINDS) do
        if self:MayCreateKind(k) then out[#out + 1] = k end
    end
    return out
end

-- Only an officer changes it; the stamp only moves forward. Whether it was taken.
function Calendar:SetMemberKinds(list)
    if not GuildOS:IsOfficer() then return false end
    local kinds = Calendar.CleanKinds(list)
    local s = settings()
    if not (kinds and s) then return false end
    s.eventKinds = kinds
    s.eventKindsAt = math.max(GetServerTime(), (s.eventKindsAt or 0) + 1)
    self:PublishMemberKinds()
    return true
end

-- To the guild when it changes, and on the officers' regular sync and their answer to a request. Only
-- a choice somebody made: a guild that never chose sends nothing.
function Calendar:PublishMemberKinds()
    local s = settings()
    local kinds = s and s.eventKindsAt and Calendar.CleanKinds(s.eventKinds)
    if not (kinds and GuildOS.SyncService and GuildOS:IsOfficer()) then return end
    GuildOS.SyncService:Publish("guildcfg", "eventkinds", { kinds = kinds }, { rev = s.eventKindsAt })
end

-- From an officer over GUILD (SyncService checked both). Two changes in the same second settle on the
-- fewer kinds, then on the list that, written in KINDS order and joined by commas, sorts first as text
-- ("DUNGEON" before "RAID"): the same answer on every client whatever the order.
function Calendar:OnMemberKindsSync(env)
    local data = type(env) == "table" and env.data
    local s = settings()
    if type(data) ~= "table" or not s then return end
    local kinds = Calendar.CleanKinds(data.kinds)
    local at = tonumber(env.rev)
    -- `at > 0` also turns away NaN, which compares false to everything.
    if not (kinds and at and at > 0 and at < math.huge) then return end
    at = math.min(at, GetServerTime() + KINDS_FUTURE_SLACK)
    local held, heldKinds = s.eventKindsAt, Calendar.CleanKinds(s.eventKinds)
    if held and at < held then return end
    if held and at == held and heldKinds then
        if #kinds > #heldKinds then return end
        if #kinds == #heldKinds and table.concat(kinds, ",") >= table.concat(heldKinds, ",") then return end
    end
    s.eventKinds, s.eventKindsAt = kinds, at
    self:Refresh()
end

-- The dungeons the editor offers for a Dungeon event (issue #308), as guildos.me offers them to book
-- (#491): the game's own that have a boss to clear, by name, then the classic ones guilds book most.
-- Names only: a pick becomes the title, and "Other" leaves the title to be typed. Empty where the game
-- has no catalogue (Anniversary, retail), where the title is typed as before.
function Calendar:DungeonChoices()
    local cat = GuildOS.ForeverDungeons
    if not cat then return {} end
    local out = {}
    for _, d in pairs(cat.byInstance or {}) do
        if type(d.name) == "string" and type(d.bosses) == "table" and #d.bosses > 0 then out[#out + 1] = d.name end
    end
    table.sort(out)
    for _, name in ipairs(cat.classic or {}) do out[#out + 1] = name end
    return out
end

function Calendar:Initialize()
    GuildOS.db.calendar = GuildOS.db.calendar or { events = {} }
    GuildOS.db.calendar.events = GuildOS.db.calendar.events or {}
    GuildOS.db.calendar.deleted = GuildOS.db.calendar.deleted or {}
    self:PruneTombstones()
    for _, e in pairs(GuildOS.db.calendar.events) do self:FoldAnswers(e) end
    if GuildOS.SyncService then
        GuildOS.SyncService:On("event", function(env, sender) Calendar:OnSync(env, sender) end)
    end
    -- Repeating events (#267): an officer's client fills the next weeks in from OFFICER_START
    -- (Core/Core.lua), which waits for the rank as long as it takes.

    -- Alliance wiring. Both are no-ops until this guild joins a pact.
    if GuildOS.Alliance then
        GuildOS.Alliance:RegisterOp("EVT", function(data, sender, guild)
            Calendar:OnAllianceEvent(data, sender, guild)
        end)
    end
    if GuildOS.AllianceSync then
        GuildOS.AllianceSync:Register("events", {
            priority = "NORMAL",
            cap = 50,
            build = function()
                return Calendar._BuildAllianceEvents(Calendar:GetEvents(), GetServerTime(), 50)
            end,
            -- A fresh allied calendar is exactly when a new collision can
            -- appear, so check right here instead of waiting for a panel open.
            apply = function()
                Calendar:_AnnounceNewConflicts()
            end,
        })
    end
    if C_Timer and C_Timer.NewTicker then
        GuildOS.Compat.NewTicker(60, function()
            Calendar:CheckReminders()
            GuildOS:SafeCall(Calendar.CheckReminderPrompts, Calendar)
        end)
        -- 1.51.54: a reminder posted by somebody else closes this client's prompt for the same event.
        local gf = CreateFrame("Frame")
        GuildOS.Compat.Share(gf, "CHAT_MSG_GUILD")
        gf:SetScript("OnEvent", function(_, _, msg) GuildOS:SafeCall(Calendar._SawGuildLine, Calendar, msg) end)
    end
    self:_RegisterTests()
end

function Calendar:_RegisterTests()
    if not GuildOS.SelfTest then
        return
    end

    GuildOS.SelfTest:Register("calendar.alliance_slot_decision", function()
        local D = Calendar._AllianceSlotDecision
        local future = { when = 2000, size = 10 }
        if D(future, 3, 1000) ~= "ok" then return false, "open event must be ok" end
        if D(future, 10, 1000) ~= "full" then return false, "at capacity must be full" end
        if D(future, 11, 1000) ~= "full" then return false, "over capacity must be full" end
        if D({ when = 500, size = 10 }, 0, 1000) ~= "past" then return false, "past event" end
        if D({ when = 2000, size = 10, canceled = true }, 0, 1000) ~= "canceled" then
            return false, "canceled event"
        end
        if D(nil, 0, 1000) ~= "gone" then return false, "missing event" end
        local def = GuildOS.Client.defaultRaidSize
        if D({ when = 2000 }, def, 1000) ~= "full" then return false, "an event with no size is full at the game's default" end
        if D({ when = 2000 }, def - 1, 1000) ~= "ok" then return false, "and open one below it" end
        return true
    end)

    GuildOS.SelfTest:Register("calendar.alliance_conflicts", function()
        local F = Calendar._FindConflicts
        local mine = {
            { id = "m1", title = "MC",   when = 100000, names = { "Ann", "Bob", "Cid" } },
            { id = "m2", title = "Kara", when = 500000, names = { "Ann" } },
        }
        local theirs = {
            { id = "t1", title = "BWL", when = 103000, guild = "G B", names = { "bob", "Cid", "Dan" } },
            { id = "t2", title = "ZG",  when = 900000, guild = "G C", names = { "Ann" } },
        }
        local out = F(mine, theirs, 7200)   -- 2h window
        if #out ~= 1 then return false, "expected 1 collision, got " .. #out end
        local c = out[1]
        if c.mine.id ~= "m1" or c.theirs.id ~= "t1" then return false, "wrong pair matched" end
        -- Name matching must be case insensitive: "bob" and "Bob" are one person.
        if c.sharedCount ~= 2 then return false, "expected 2 shared, got " .. c.sharedCount end
        if c.shared[1] ~= "Bob" or c.shared[2] ~= "Cid" then
            return false, "shared names wrong: " .. table.concat(c.shared, ",")
        end
        -- Outside the window nothing collides, however many names overlap.
        if #F(mine, theirs, 60) ~= 0 then return false, "narrow window still matched" end
        -- Most double-booked first.
        local many = {
            { id = "m9", title = "A", when = 100000, names = { "Ann", "Bob", "Cid" } },
        }
        local two = {
            { id = "t8", title = "B", when = 100100, guild = "G", names = { "Zed" } },
            { id = "t9", title = "C", when = 100200, guild = "G", names = { "Ann", "Bob", "Cid" } },
        }
        local ranked = F(many, two, 7200)
        if ranked[1].theirs.id ~= "t9" then return false, "not ranked by shared count" end
        if #F(nil, theirs, 7200) ~= 0 then return false, "nil must not error" end
        return true
    end)

    GuildOS.SelfTest:Register("calendar.alliance_events_build", function()
        local events = {
            a1 = { id = "a1", title = "MC",   when = 2000, size = 40, shareAlliance = true,
                   rsvps = { x = { status = "yes", name = "Ann" }, y = { status = "no" } } },
            a2 = { id = "a2", title = "Past", when = 500,  size = 10, shareAlliance = true },
            a3 = { id = "a3", title = "Gone", when = 3000, size = 10, shareAlliance = true, canceled = true },
            a4 = { id = "a4", title = "Kara", when = 2500, size = 10, shareAlliance = true },
        }
        local out = Calendar._BuildAllianceEvents(events, 1000, 50)
        if #out ~= 2 then return false, "expected 2 upcoming events, got " .. #out end
        if out[1].id ~= "a1" or out[2].id ~= "a4" then return false, "not sorted by id" end
        if out[1].yes ~= 1 then return false, "yes count wrong: " .. tostring(out[1].yes) end
        if type(out[1].names) ~= "table" then return false, "signup names missing" end
        if #Calendar._BuildAllianceEvents(events, 1000, 1) ~= 1 then return false, "cap not enforced" end
        if #Calendar._BuildAllianceEvents(nil, 1000, 50) ~= 0 then return false, "nil must not error" end
        return true
    end)

    GuildOS.SelfTest:Register("calendar.alliance_sharing_is_opt_in", function()
        local B = Calendar._BuildAllianceEvents
        -- An event with the flag missing entirely is PRIVATE. This is the
        -- migration case: everything created before the flag existed.
        local legacy = { a1 = { id = "a1", title = "Interno", when = 2000, size = 10 } }
        if #B(legacy, 1000, 50) ~= 0 then return false, "an event with no flag must stay private" end

        local off = { a1 = { id = "a1", title = "Interno", when = 2000, size = 10, shareAlliance = false } }
        if #B(off, 1000, 50) ~= 0 then return false, "shareAlliance=false must stay private" end

        local on = { a1 = { id = "a1", title = "Publico", when = 2000, size = 10, shareAlliance = true } }
        if #B(on, 1000, 50) ~= 1 then return false, "shareAlliance=true must be published" end

        -- Mixed: only the shared one crosses.
        local mixed = {
            a1 = { id = "a1", title = "Interno", when = 2000, size = 10 },
            a2 = { id = "a2", title = "Publico", when = 2100, size = 10, shareAlliance = true },
        }
        local out = B(mixed, 1000, 50)
        if #out ~= 1 or out[1].id ~= "a2" then return false, "the wrong event crossed the wire" end
        return true
    end)
end

function Calendar:GetEvents() return GuildOS.db.calendar.events end

-- Someone who left the guild (quit or kicked) comes off the sign-ups of every upcoming event, on this client.
-- Past events keep theirs, as history; an allied guild's seat is not a guildmate's and stays. Twelve or more
-- at once looks like a roster that has not loaded, so nothing is taken then.
function Calendar:DropDeparted(present)
    local cal = GuildOS.db and GuildOS.db.calendar
    if type(present) ~= "table" or not cal or type(cal.events) ~= "table" then return 0 end
    local now = (GetServerTime and GetServerTime()) or time()
    local plan = {}
    for _, e in pairs(cal.events) do
        if type(e) == "table" and type(e.rsvps) == "table" and (tonumber(e.when) or 0) > now then
            for key, r in pairs(e.rsvps) do
                if type(key) == "string" and not present[key] and not (type(r) == "table" and r.ally) then
                    plan[#plan + 1] = { e = e, key = key }
                end
            end
        end
    end
    if #plan == 0 or #plan > 12 then return 0 end
    for _, p in ipairs(plan) do p.e.rsvps[p.key] = nil end
    return #plan
end

-- Deletion tombstones: a small id->timestamp set so a hard delete cannot be
-- undone by a straggling create/update for the same event still in flight on
-- the guild channel, and so old events truly disappear instead of lingering
-- forever as canceled records. Pruned after TOMBSTONE_TTL.
local TOMBSTONE_TTL = 30 * 86400
local YEARLY_DAYS = 733   -- how far ahead a yearly series is filled in (#358)
function Calendar:Tombstones() return GuildOS.db.calendar.deleted end
function Calendar:IsDeleted(id) return self:Tombstones()[id] ~= nil end

-- Series ended (#267): series id -> when. Kept far longer than a tombstone, since a series can be
-- ended weeks before a stale officer's client tries to fill it in again.
local ENDED_TTL = 365 * 86400
function Calendar:EndedSeries()
    GuildOS.db.calendar.ended = GuildOS.db.calendar.ended or {}
    return GuildOS.db.calendar.ended
end
function Calendar:IsSeriesEnded(sid) return sid ~= nil and self:EndedSeries()[sid] ~= nil end

function Calendar:PruneTombstones()
    local now = GetServerTime()
    for id, ts in pairs(self:Tombstones()) do
        -- A series date deleted ahead of time stays deleted until its day has passed: a yearly date
        -- is filled in up to a year ahead, far past TOMBSTONE_TTL (#358).
        -- Only a real date, no further ahead than a series is ever filled in.
        local y, m, d = tostring(id):match(":(%d%d%d%d)(%d%d)(%d%d)$")
        y, m, d = tonumber(y), tonumber(m), tonumber(d)
        local dayOf = y and m >= 1 and m <= 12 and d >= 1 and d <= 31
            and time({ year = y, month = m, day = d, hour = 23, min = 59 })
        local ahead = dayOf and dayOf > now and dayOf <= now + YEARLY_DAYS * 86400
        if (ts or 0) < now - TOMBSTONE_TTL and not ahead then self:Tombstones()[id] = nil end
    end
    for sid, ts in pairs(self:EndedSeries()) do
        if (ts or 0) < now - ENDED_TTL then self:EndedSeries()[sid] = nil end
    end
end

local function newId()
    return string.format("%X%04X", GetServerTime(), math.random(0, 0xFFFF))
end

local function keyOf(name)
    local short = (name or ""):match("^([^-]+)") or name
    -- Retail: the sender's own realm, or two connected-realm namesakes are one person (ADR-0026).
    local realm = GuildOS.Client.isRetail and (name or ""):match("^[^-]+%-(.+)$") or GetRealmName()
    return GuildOS:GetPlayerKey(short, realm)
end

----------------------------------------------------------------------
-- Queries
----------------------------------------------------------------------
-- Upcoming events (not canceled; drops those >3h past), soonest first.
function Calendar:GetUpcoming(includePast)
    local nowT = GetServerTime()
    local list = {}
    for _, e in pairs(self:GetEvents()) do
        if not e.canceled and (includePast or (Calendar.EndOf(e) or (e.when or 0)) > nowT - 3 * 3600) and self:VisibleToGuild(e) then
            list[#list + 1] = e
        end
    end
    table.sort(list, function(a, b) return (a.when or 0) < (b.when or 0) end)
    return list
end

function Calendar:NextEvent()
    return self:GetUpcoming(false)[1]
end

-- Signup rollup for one event: status counts + role/class tallies over YES.
function Calendar:GetComposition(e)
    local comp = { yes = 0, tentative = 0, no = 0, roles = { TANK = 0, HEALER = 0, DPS = 0 }, classes = {} }
    -- A raid planned on the site counts the site's answers: nobody signs up for it in the game (#146).
    -- An allied seat is still approved in the game, and counts with them.
    local answers
    if self:IsWebEvent(e) then
        answers = self:WebSignups(e)
        for _, r in pairs(e.rsvps or {}) do
            if r.ally then answers[#answers + 1] = r end
        end
    else
        answers = e and e.rsvps or {}
    end
    for _, r in pairs(answers) do
        comp[r.status] = (comp[r.status] or 0) + 1
        if r.status == "yes" then
            if r.role then comp.roles[r.role] = (comp.roles[r.role] or 0) + 1 end
            if r.class then comp.classes[r.class] = (comp.classes[r.class] or 0) + 1 end
        end
    end
    return comp
end

-- Digest line when the next event is within the next 24h.
function Calendar:GetDigestLines()
    local e = self:NextEvent()
    if not e then return nil end
    local nowT = GetServerTime()
    local dt = (e.when or 0) - nowT
    if dt > 0 and dt < 24 * 3600 then
        return { string.format(L["%s soon: %s at %s"], self:KindLabel(e.kind), e.title, GuildOS:LocalDate("%a %H:%M", e.when)) }
    end
    return nil
end

----------------------------------------------------------------------
-- Mutations (officer: create/cancel · member: rsvp)
----------------------------------------------------------------------
-- The fields an event carries besides its core: what a member needs to know and what the sign-up
-- checks read (the editor's Location, Lead, Co-host, Min level, Spots, Sign-ups, Color, Reminder).
-- They travel with the event as `xv = 1`; a client from before them keeps what the event had.
local EXTRA_KEYS = { "level", "lead", "coHost", "location", "slots", "closeLead", "color", "remind", "noRole", "dur" }
Calendar.PALETTE_KEYS = { RED = true, ORANGE = true, GOLD = true, GREEN = true, BLUE = true, PURPLE = true }
local MAX_LEAD = 7 * 86400

-- Pure: the extras of `x`, cleaned like anything off the guild channel. A missing or junk value drops.
function Calendar.CleanExtra(x)
    local out = {}
    if type(x) ~= "table" then return out end
    local lvl = tonumber(x.level)
    if lvl and lvl >= 1 and lvl <= 80 then out.level = math.floor(lvl) end
    for _, k in ipairs({ "lead", "coHost", "location" }) do
        if type(x[k]) == "string" then
            local s = strtrim(x[k])
            if s ~= "" then out[k] = GuildOS:SanitizeUserText(s, k == "location" and 48 or k == "coHost" and 80 or 32) end
        end
    end
    if type(x.slots) == "table" then
        local s = {}
        for _, r in ipairs(Calendar.ROLES) do
            local n = tonumber(x.slots[r])
            if n and n >= 1 then s[r] = math.min(math.floor(n), 40) end
        end
        if next(s) then out.slots = s end
    end
    -- noRole: the event does not ask members for a role (a meet-up, a giveaway). Only true is kept.
    if x.noRole == true or x.noRole == 1 then out.noRole = true end
    if out.noRole then out.slots = nil end
    local cl = tonumber(x.closeLead)
    if cl and cl >= 0 and cl <= MAX_LEAD then out.closeLead = math.floor(cl) end
    local rm = tonumber(x.remind)
    if rm and rm >= 0 and rm <= MAX_LEAD then out.remind = math.floor(rm) end
    if type(x.color) == "string" and Calendar.PALETTE_KEYS[x.color] then out.color = x.color end
    -- dur: how long the event lasts, in seconds (15 minutes to 31 days). Missing: it has no set length.
    local du = tonumber(x.dur)
    if du and du >= 900 and du <= 31 * 86400 then out.dur = math.floor(du) end
    return out
end

-- How long an event can be set to last: the editor's list, in seconds. nil is "no set length".
Calendar.LENGTHS = { 1800, 3600, 5400, 7200, 10800, 14400, 21600, 43200, 86400, 172800, 259200, 604800, 1209600 }
local LENGTH_NAMES = {
    [1800] = "30 minutes", [3600] = "1 hour", [5400] = "1.5 hours", [7200] = "2 hours", [10800] = "3 hours",
    [14400] = "4 hours", [21600] = "6 hours", [43200] = "12 hours", [86400] = "All day", [172800] = "2 days",
    [259200] = "3 days", [604800] = "All week", [1209600] = "2 weeks",
}

-- Pure: a length in words ("2 hours", "All day", "All week", "5 days"), or nil when there is none.
function Calendar.LengthText(dur)
    dur = tonumber(dur)
    if not dur or dur <= 0 then return nil end
    if LENGTH_NAMES[dur] then return L[LENGTH_NAMES[dur]] end
    if dur % 86400 == 0 then return string.format(L["%d days"], math.floor(dur / 86400)) end
    if dur % 3600 == 0 then return string.format(L["%d hours"], math.floor(dur / 3600)) end
    return string.format(L["%d minutes"], math.floor(dur / 60 + 0.5))
end

-- Pure: the length as a fact line for an event's details: "All day", "All week", or "2 hours, until 22:00".
-- Nil with no set length.
function Calendar.LengthFact(e)
    local d = tonumber(e and e.dur)
    if not d or d <= 0 then return nil end
    if d == 86400 or d == 604800 then return Calendar.LengthText(d) end
    return Calendar.LengthText(d) .. ", " .. Calendar.UntilText(e)
end

-- The calendar days an event covers, as { year, month, day } for each, first day first: one for an event
-- with no set length or one that ends the day it starts, up to 32 for the longest.
function Calendar.DaysCovered(e)
    local en = Calendar.EndOf(e)
    local out = {}
    if not e or not e.when then return out end
    local t = date("*t", e.when)
    local cur = time({ year = t.year, month = t.month, day = t.day, hour = 12 })
    local last = en and (en - 1) or e.when
    while #out < 32 do
        local c = date("*t", cur)
        out[#out + 1] = { year = c.year, month = c.month, day = c.day }
        cur = cur + 86400
        if cur - 43200 > last then break end
    end
    return out
end

-- When the event ends, or nil when it has no set length.
function Calendar.EndOf(e)
    local d = tonumber(e and e.dur)
    if not d or d <= 0 or not e.when then return nil end
    return e.when + d
end

-- Pure: the end as a short phrase for a line under the title: "until 21:00" for a few hours, "until Sun 13 Dec
-- 20:00" when it runs past midnight. Nil with no set length.
function Calendar.UntilText(e)
    local en = Calendar.EndOf(e)
    if not en then return nil end
    local same = date("%Y%m%d", en) == date("%Y%m%d", e.when)
    if same then return string.format(L["until %s"], GuildOS:Clock(en)) end
    return string.format(L["until %s"], GuildOS:LocalDate("%a %d %b", en) .. " " .. GuildOS:Clock(en))
end

-- The extras an event carries, as a table of its own.
function Calendar.ExtraOf(e)
    local x = {}
    for _, k in ipairs(EXTRA_KEYS) do x[k] = e[k] end
    return x
end

local function setExtra(e, x)
    local c = Calendar.CleanExtra(x)
    for _, k in ipairs(EXTRA_KEYS) do e[k] = c[k] end
end

local function newEvent(title, when, size, note, kind, shareAlliance, extra)
    local e = {
        id = newId(), title = title, when = when, size = tonumber(size) or GuildOS.Client.defaultRaidSize,
        note = note or "", kind = normalizeKind(kind),
        author = GuildOS.Compat.PlayerName(), createdAt = GetServerTime(),
        canceled = false, rsvps = {},
        -- OPT IN. An event is private to the guild unless an officer says so,
        -- and a MISSING field means private, so every event that existed
        -- before this feature stays inside the guild.
        shareAlliance = shareAlliance and true or false,
        -- "only" is the third choice: posted to the alliance and kept off the guild's own calendar.
        allianceOnly = shareAlliance == "only",
    }
    if extra then setExtra(e, extra) end
    return e
end

-- Stores a new event and tells the guild.
function Calendar:_Add(e)
    self:GetEvents()[e.id] = e
    if GuildOS.SyncService then
        local rev = GuildOS.SyncService:NextRevision("event", e.id)
        GuildOS.SyncService:Publish("event", "create", { event = {
            id = e.id, title = e.title, when = e.when, size = e.size,
            note = e.note, kind = e.kind, author = e.author, createdAt = e.createdAt,
            shareAlliance = e.shareAlliance, allianceOnly = e.allianceOnly, series = e.series, xv = 1,
            level = e.level, lead = e.lead, coHost = e.coHost, location = e.location,
            slots = e.slots, closeLead = e.closeLead, color = e.color, remind = e.remind, noRole = e.noRole, dur = e.dur,
        } }, { rev = rev })
    end
end

-- The rank, the kind (issue #308) and the fields every new event needs; nil, with the reason said, when
-- one is missing.
local function validNew(title, when, kind, shareAlliance)
    -- An ambassador's event shared to the alliance needs no calendar rank (the alliance rule).
    local byAlliance = shareAlliance and Calendar:IsAllianceAmbassador()
    if not byAlliance then
        if not GuildOS:MayCreateEvents() then
            GuildOS:Print(L["|cffFF4444Your rank cannot create events.|r"])
            return nil
        end
        if not Calendar:MayCreateKind(kind) then
            GuildOS:Print(L["|cffFF4444Your rank cannot create this type of event.|r"])
            return nil
        end
    end
    title = strtrim(title or "")
    when = tonumber(when)
    if title == "" or not when then
        GuildOS:Print(L["An event needs a title and a date/time."])
        return nil
    end
    return title, when
end

function Calendar:Create(title, when, size, note, kind, shareAlliance, extra, id)
    title, when = validNew(title, when, kind, shareAlliance)
    if not title then return end
    local e = newEvent(title, when, size, note, kind, shareAlliance, extra)
    e.id = id or e.id
    self:_Add(e)
    if GuildOS.Aux then pcall(GuildOS.Aux.Ex, GuildOS.Aux, e) end
    self:Refresh()
    -- 1.51.53: a new event goes out twice more (20 s and 2 min later, at its same revision), so a message lost
    -- on the guild channel, or a guildmate mid-loading screen, does not leave the guild without it.
    if GuildOS.Compat and GuildOS.Compat.After then
        for _, t in ipairs({ 20, 120 }) do
            GuildOS.Compat.After(t, function() GuildOS:SafeCall(Calendar.ResendOne, Calendar, e.id) end)
        end
    end
    return e
end

----------------------------------------------------------------------
-- Events that repeat (#267). A series is plain events, one per date, each carrying the rule in
-- `series` = { id, rep, first, hour, min, untilT? }: a client from before this sees ordinary events,
-- every date keeps its own answers, and the id is the series' plus the date, so two officers filling
-- the same series in reach the same events. The calendar holds SERIES_DAYS ahead, and an officer's
-- client fills the rest in as days pass (TopUpSeries). A date deleted by hand leaves a tombstone, which
-- outlives the window, so it is not brought back.
----------------------------------------------------------------------
Calendar.REPEATS = { "none", "weekly", "biweekly", "daily", "everyother", "monthnth", "monthday", "yearly" }
local SERIES_DAYS = 28    -- under TOMBSTONE_TTL
local SERIES_CAP = 16     -- dates per fill, whatever the rule
local STEP_DAYS = { weekly = 7, biweekly = 14, daily = 1, everyother = 2 }
local MONTHLY = { monthnth = true, monthday = true }
-- A yearly date (#358) is a year apart: the window reaches two years and a fill makes the next two,
-- so a birthday is always on the calendar, and skipping one year (deleting that date) still leaves the
-- series a date to be found by and filled in from. A client from before this reads the rule as unknown
-- and keeps the date as an ordinary event.
local YEARLY_CAP = 2
local function knownRep(rep) return STEP_DAYS[rep] or MONTHLY[rep] or rep == "yearly" end

local function noonOf(y, m, d) return time({ year = y, month = m, day = d, hour = 12 }) end
local function daysIn(y, m) return date("*t", noonOf(y, m + 1, 0)).day end

-- What a repeat reads off its first date: the weekday, which one of the month it is, the day.
function Calendar.RepeatOf(rep, first)
    local t = date("*t", first)
    return { rep = rep, nth = math.floor((t.day - 1) / 7) + 1, wday = t.wday, day = t.day }
end

-- Pure: the dates of `rule` from `first`, within [fromT, toT], at most `cap`. On the wall clock: the
-- hour stays the hour across a summer-time change. A month without the day is skipped, never moved.
function Calendar._Occurrences(rule, first, fromT, toT, cap)
    local base = date("*t", first)
    local hour, min = rule.hour or base.hour, rule.min or base.min
    local out = {}
    local function keep(ts)
        if ts >= first and ts >= fromT and ts <= toT and #out < cap then out[#out + 1] = ts end
    end
    local step = STEP_DAYS[rule.rep]
    if step then
        -- One step early: a summer-time change can move a date an hour across fromT.
        local k = math.max(0, math.floor((fromT - first) / (step * 86400)) - 1)
        while #out < cap do
            local ts = time({ year = base.year, month = base.month, day = base.day + k * step, hour = hour, min = min })
            if ts > toT then break end
            keep(ts)
            k = k + 1
        end
    elseif MONTHLY[rule.rep] then
        local r = Calendar.RepeatOf(rule.rep, first)
        for k = 0, 600 do
            local m1 = date("*t", noonOf(base.year, base.month + k, 1))
            local day = rule.rep == "monthday" and r.day or (1 + (r.wday - m1.wday) % 7 + (r.nth - 1) * 7)
            if day <= daysIn(m1.year, m1.month) then
                local ts = time({ year = m1.year, month = m1.month, day = day, hour = hour, min = min })
                if ts > toT or #out >= cap then break end
                keep(ts)
            end
        end
    elseif rule.rep == "yearly" then
        -- The same day every year; 29 February falls on the 28th when the year has none.
        for k = 0, 200 do
            local y = base.year + k
            local day = math.min(base.day, daysIn(y, base.month))
            local ts = time({ year = y, month = base.month, day = day, hour = hour, min = min })
            if ts > toT or #out >= cap then break end
            keep(ts)
        end
    else
        keep(first)
    end
    return out
end

local function occurrenceId(sid, ts) return sid .. ":" .. date("%Y%m%d", ts) end
Calendar.OccurrenceId = occurrenceId

-- A series' rule, cleaned like anything off the guild channel, or nil.
local function cleanSeries(s)
    if type(s) ~= "table" or type(s.id) ~= "string" or not tonumber(s.first) then return nil end
    if not knownRep(s.rep) then return nil end
    local function n(v, lo, hi) v = tonumber(v); return (v and v >= lo and v <= hi) and math.floor(v) or nil end
    return { id = s.id:sub(1, 40), rep = s.rep, first = tonumber(s.first), hour = n(s.hour, 0, 23),
             min = n(s.min, 0, 59), untilT = tonumber(s.untilT) }
end

-- Creates the dates of `template`'s series from now (or its first date) to SERIES_DAYS on, the ones
-- not there yet and never deleted. Returns how many.
function Calendar:_FillSeries(template, now)
    local s = template.series
    local from = math.max(now, s.first)
    local yearly = s.rep == "yearly"
    local to = from + (yearly and YEARLY_DAYS or SERIES_DAYS) * 86400 - 1   -- four weeks, the fifth week's date not yet
    if s.untilT then to = math.min(to, s.untilT) end
    local n = 0
    for _, ts in ipairs(Calendar._Occurrences(s, s.first, from, to, yearly and YEARLY_CAP or SERIES_CAP)) do
        local id = occurrenceId(s.id, ts)
        if not self:GetEvents()[id] and not self:IsDeleted(id) then
            local e = newEvent(template.title, ts, template.size, template.note, template.kind,
                template.allianceOnly and "only" or template.shareAlliance, Calendar.ExtraOf(template))
            e.id = id
            e.series = cleanSeries(s)
            self:_Add(e)
            n = n + 1
        end
    end
    return n
end

-- An officer's event that repeats: `rep` one of REPEATS. "none" is an ordinary event. Returns how
-- many dates were created, nil when nothing could be.
function Calendar:CreateSeries(title, when, size, note, kind, shareAlliance, rep, extra, id, untilT)   -- `untilT`: no date after it
    if not knownRep(rep) then
        return self:Create(title, when, size, note, kind, shareAlliance, extra, id) and 1 or nil
    end
    title, when = validNew(title, when, kind, shareAlliance)
    if not title then return nil end
    local t = date("*t", when)
    local template = newEvent(title, when, size, note, kind, shareAlliance, extra)
    template.series = { id = id or newId(), rep = rep, first = when, hour = t.hour, min = t.min, untilT = tonumber(untilT) }
    local n = self:_FillSeries(template, GetServerTime())
    self:Refresh()
    return n
end

-- An officer's client fills every series in up to SERIES_DAYS ahead, from its latest date (whose
-- title, hour and the rest the new ones copy). An ended series is never filled in, and one that
-- stops at a date stops there. Only a client on the series' own clock fills it in: the hour is a wall
-- clock, and an officer in another time zone would put the dates at their own 20:00 and name them
-- after their own calendar day. A date of the series that reads its hour here proves the clock.
-- Returns how many.
function Calendar:TopUpSeries()
    if not GuildOS:IsOfficer() then return 0 end
    local latest, untilT, sameClock = {}, {}, {}
    for _, e in pairs(self:GetEvents()) do
        local s = cleanSeries(e.series)
        if s and not self:IsSeriesEnded(s.id) then
            if s.untilT then untilT[s.id] = math.min(untilT[s.id] or s.untilT, s.untilT) end
            if not latest[s.id] or (e.when or 0) > (latest[s.id].when or 0) then latest[s.id] = e end
            local t = date("*t", e.when or 0)
            if s.hour == nil or (t.hour == s.hour and t.min == (s.min or 0)) then sameClock[s.id] = true end
        end
    end
    local n = 0
    for sid, e in pairs(latest) do
        if sameClock[sid] then
            local template = { title = e.title, size = e.size, note = e.note, kind = e.kind,
                               shareAlliance = e.shareAlliance, allianceOnly = e.allianceOnly, series = cleanSeries(e.series) }
            template.series.untilT = untilT[sid]
            for k, v in pairs(Calendar.ExtraOf(e)) do template[k] = v end
            n = n + self:_FillSeries(template, GetServerTime())
        end
    end
    if n > 0 then self:Refresh() end
    return n
end

local function sameSeries(e, sid) return type(e.series) == "table" and e.series.id == sid end

-- An officer's edit of one date and every later one of its series: each keeps its own day and takes
-- the new hour, title and the rest. Earlier dates stay; answers survive. Not a series: Update.
function Calendar:UpdateSeries(id, title, when, size, note, kind, shareAlliance, extra)
    local e = self:GetEvents()[id]
    if not e or type(e.series) ~= "table" or not self:MayManage(e) then
        return self:Update(id, title, when, size, note, kind, shareAlliance, extra)
    end
    when = tonumber(when) or e.when
    local t = date("*t", when)
    local sid, from = e.series.id, e.when
    local later = {}
    for oid, o in pairs(self:GetEvents()) do
        if sameSeries(o, sid) and (o.when or 0) >= from and not o.canceled then later[#later + 1] = oid end
    end
    for _, oid in ipairs(later) do
        local o = self:GetEvents()[oid]
        local d = date("*t", o.when)
        local at = oid == id and when or time({ year = d.year, month = d.month, day = d.day, hour = t.hour, min = t.min })
        o.series.hour, o.series.min = t.hour, t.min
        self:Update(oid, title, at, size, note, kind, shareAlliance, extra)
    end
end

-- An officer ends a series from one date on: that date and every later one go, and the series is
-- marked ended for every client, a `delete` of the series' own id (a client before this keeps it as a
-- harmless tombstone). The latest date before the end also says where it ended. Not a series: Delete.
function Calendar:EndSeries(id)
    local e = self:GetEvents()[id]
    if not e or type(e.series) ~= "table" or not self:MayManage(e) then return self:Delete(id) end
    local sid, cut = e.series.id, e.when
    local drop, last = {}, nil
    for oid, o in pairs(self:GetEvents()) do
        if sameSeries(o, sid) then
            if (o.when or 0) >= cut then
                drop[#drop + 1] = oid
            elseif not o.canceled and (not last or (o.when or 0) > (last.when or 0)) then
                last = o
            end
        end
    end
    for _, oid in ipairs(drop) do self:Delete(oid) end
    self:EndedSeries()[sid] = GetServerTime()
    if GuildOS.SyncService then
        local rev = GuildOS.SyncService:NextRevision("event", sid)
        GuildOS.SyncService:Publish("event", "delete", { id = sid, series = true }, { rev = rev })
    end
    if last then
        last.series.untilT = cut - 1
        self:Update(last.id, last.title, last.when, last.size, last.note, last.kind, last.allianceOnly and "only" or last.shareAlliance)
    end
end

----------------------------------------------------------------------
-- A raid planned on the website, as one guild event.
--
-- The id is derived from the site's raidId rather than minted, and that
-- is the whole point: Calendar:Create mints a random one and publishes
-- it, so every officer running the companion would have turned the same
-- night into a different event and broadcast it. Sharing the id lets the
-- sync converge on one, whoever gets there first.
--
-- Officers only, like every other write here. A member running the
-- companion simply does not publish; the event reaches them the ordinary
-- way, from an officer who did.
----------------------------------------------------------------------
local WEB_ID_PREFIX = "web:"

-- A raid planned on the site. Its id is the site's, so every client can tell, whoever imported it;
-- `e.web` only ever existed on the importing officer's (#146).
function Calendar:IsWebEvent(e)
    return type(e) == "table" and type(e.id) == "string" and e.id:sub(1, #WEB_ID_PREFIX) == WEB_ID_PREFIX
end

-- Who answered on the site, as the guild's calendar shows it (#146): a copy for reading, since
-- signing up happens there. Built from the companion's roster on an officer's client, and cleaned
-- wherever it is read, like anything off the guild channel: the names end up in text, and a client
-- from before this kept what it was sent as it came.
local WEB_STATUS = { yes = true, pending = true, tentative = true, wait = true, no = true }
local WEB_ROLE = { TANK = "TANK", HEALER = "HEALER", DPS = "DPS", MELEE = "DPS", RANGED = "DPS" }
local WEB_SIGNUPS_MAX = 80

local function cleanWebSignups(list)
    local out = {}
    if type(list) ~= "table" then return out end
    for _, s in ipairs(list) do
        if #out >= WEB_SIGNUPS_MAX then break end
        if type(s) == "table" and type(s.name) == "string" and WEB_STATUS[s.status] then
            local name = GuildOS:SanitizeUserText(s.name, 48)
            if name ~= "" then
                out[#out + 1] = {
                    name = name,
                    class = type(s.class) == "string" and GuildOS:SanitizeUserText(s.class, 16) or "",
                    role = WEB_ROLE[s.role] or "DPS",
                    status = s.status,
                }
            end
        end
    end
    return out
end

--- The site's answers on a web raid, cleaned; an empty list for any other event.
function Calendar:WebSignups(e)
    return self:IsWebEvent(e) and cleanWebSignups(e.signups) or {}
end

-- The site's answers grouped the way the raid's Discord post groups them: late is coming, somebody
-- waiting for the officers' approval is not counted until approved, the waitlist is its own line,
-- and somebody the officers refused is out. A roster from a site before v2 has only the invitable,
-- all of them coming.
local function webSignupsOf(roster)
    local list = {}
    for _, s in ipairs(roster.signups or roster.members or {}) do
        local status = "yes"
        if s.status == "no" or s.why == "refused" then status = "no"
        elseif s.status == "tentative" then status = "tentative"
        elseif s.why == "wait" then status = "wait"
        elseif s.why == "pending" then status = "pending" end
        list[#list + 1] = { name = s.name, class = s.class, role = s.slot, status = status }
    end
    return cleanWebSignups(list)
end

local function signupsKey(list)
    local t = {}
    for _, s in ipairs(list or {}) do t[#t + 1] = s.name .. ":" .. s.status .. ":" .. s.role end
    return table.concat(t, ",")
end

-- An event as it goes out on the guild channel: everything a create or an update replaces on every
-- client. Left out, a field goes: the site's list once did, and what the raid was put in the game's
-- calendar as would (#263).
local function wireOf(e)
    local w = {
        id = e.id, title = e.title, when = e.when, size = e.size,
        note = e.note, kind = e.kind, author = e.author, createdAt = e.createdAt,
        shareAlliance = e.shareAlliance, allianceOnly = e.allianceOnly, signups = e.signups, signupsAt = e.signupsAt,
        game = e.game, gameAt = e.gameAt, clock = e.clock, series = e.series,
        xv = 1, cx = e.canceled and true or false,   -- canceled: a client that missed the cancel learns it
    }
    for _, k in ipairs(EXTRA_KEYS) do w[k] = e[k] end
    return w
end

-- The raid's time on the clock it was created on (guildos-web #411): { year, month, day, hour, minute },
-- a real date and time, else nil. The game's calendar shows the raid as these numbers.
local function cleanClock(c)
    if type(c) ~= "table" then return nil end
    local y, m, d, h, mi = tonumber(c.year), tonumber(c.month), tonumber(c.day), tonumber(c.hour), tonumber(c.minute)
    local whole = function(v, lo, hi) return v and v == math.floor(v) and v >= lo and v <= hi end
    if not (whole(y, 2000, 2200) and whole(m, 1, 12) and whole(d, 1, 31) and whole(h, 0, 23) and whole(mi, 0, 59)) then return nil end
    return { year = y, month = m, day = d, hour = h, minute = mi }
end

local function sameClock(a, b)
    if a == nil or b == nil then return a == b end
    return a.year == b.year and a.month == b.month and a.day == b.day and a.hour == b.hour and a.minute == b.minute
end

-- What a site raid was put in the game's calendar as, cleaned like anything off the guild channel:
-- { title, at }, false once taken out of it, nil when unknown.
local function cleanGame(g)
    if g == false then return false end
    if type(g) ~= "table" or type(g.title) ~= "string" or not tonumber(g.at) then return nil end
    return { title = GuildOS:SanitizeUserText(g.title, 64), at = tonumber(g.at) }
end

function Calendar:WebEventId(roster)
    if not roster or roster.raidId == nil or roster.raidId == "" then return nil end
    return WEB_ID_PREFIX .. tostring(roster.raidId)
end

--- Create or refresh the guild event for a roster that came from the site.
--- Returns the event, or nil when there is nothing to publish.
---
--- `answeredAt` is when the site gave this roster (the companion's ack). The list of answers only
--- moves forward: an officer whose companion stopped, with an old Inbox.lua left behind, would
--- otherwise send the guild old answers at every login, and a fresher officer send them back at
--- theirs (#146; ADR-0025 does the same for cores). Clamped to now, so a PC clock running ahead
--- cannot freeze the list.
function Calendar:UpsertWebRaid(roster, answeredAt)
    local id = self:WebEventId(roster)
    if not id or self:IsDeleted(id) then return nil end      -- deleted here: the companion's list doesn't bring it back (3.14.01)
    if not GuildOS:IsOfficer() then return nil end

    local when = tonumber(roster.startsAt) or 0
    if when <= 0 then return nil end
    local clock = cleanClock(roster.clock)

    local title = strtrim(roster.title or "")
    if title == "" then title = roster.instance or L["Raid"] end
    local size = tonumber(roster.size) or 0               -- the site's capacity for the raid
    if size < 1 then size = #(roster.members or {}) end
    if size < 1 then size = GuildOS.Client.defaultRaidSize end

    local events = self:GetEvents()
    local e = events[id]
    answeredAt = math.min(tonumber(answeredAt) or 0, GetServerTime())
    local signups, signupsAt = webSignupsOf(roster), answeredAt
    if e and e.signups and (e.signupsAt or 0) >= answeredAt then
        signups, signupsAt = self:WebSignups(e), e.signupsAt or 0
    end

    -- Nothing moved: republishing would only churn the guild channel and bump
    -- a revision for a change nobody made.
    if e and not e.canceled and e.title == title and e.when == when and e.size == size and sameClock(e.clock, clock)
        and signupsKey(self:WebSignups(e)) == signupsKey(signups) then
        -- The same answers, said again later: the time moves here and nothing goes out. The
        -- companion rewrites its inbox every hour whether or not anybody answered.
        e.signupsAt = math.max(e.signupsAt or 0, signupsAt)
        return e
    end

    local isNew = (e == nil)
    if isNew then
        e = {
            id = id, author = GuildOS.Compat.PlayerName(), createdAt = GetServerTime(),
            canceled = false, rsvps = {},
            -- Private to the guild, like anything else born here. The site
            -- hands over a roster; it does not get to widen the audience.
            shareAlliance = false,
        }
        events[id] = e
    end

    e.canceled = false
    e.title = title
    e.when  = when
    e.clock = clock
    e.size  = size
    e.kind  = "RAID"
    e.note  = L["Planned on the website."]
    -- Signing up happens on the site; the guild reads the list where it looks (#146).
    e.signups, e.signupsAt = signups, signupsAt

    if GuildOS.SyncService then
        local rev = GuildOS.SyncService:NextRevision("event", id)
        GuildOS.SyncService:Publish("event", isNew and "create" or "update", { event = wireOf(e) }, { rev = rev })
    end
    self:Refresh()
    return e
end

--- What a site raid was put in the game's calendar as ({ title, at }), or false once taken out of it,
--- shared with the other officers (#263). Stamped with the time, so on another client the newer
--- answer wins and an update from a client before this, which carries none, takes nothing back.
function Calendar:SetGameEvent(id, game)
    local e = self:GetEvents()[id]
    if not e or not self:IsWebEvent(e) then return end
    e.game = game or false
    e.gameAt = GetServerTime()
    if GuildOS.SyncService then
        local rev = GuildOS.SyncService:NextRevision("event", id)
        GuildOS.SyncService:Publish("event", "update", { event = wireOf(e) }, { rev = rev })
    end
    self:Refresh()
end

function Calendar:Cancel(id)
    local e = self:GetEvents()[id]
    if not self:MayManage(e) then return end
    if not e then return end
    e.canceled = true
    if GuildOS.SyncService then
        local rev = GuildOS.SyncService:NextRevision("event", id)
        GuildOS.SyncService:Publish("event", "cancel", { id = id }, { rev = rev })
    end
    self:Refresh()
end

-- Officer edit of an existing event (title / date+time / size / description).
-- RSVPs are preserved; a fresh revision makes the change win on every client.
function Calendar:Update(id, title, when, size, note, kind, shareAlliance, extra)
    if not self:MayEdit(self:GetEvents()[id]) then
        GuildOS:Print(L["|cffFF4444Officers only.|r"])
        return
    end
    local e = self:GetEvents()[id]
    if not e or e.canceled then return end
    -- An event becomes only a kind its creator may create (#308). Kept as it is, it stays theirs to edit,
    -- reschedule and end, whatever the officers closed since.
    if normalizeKind(kind) ~= normalizeKind(e.kind) and not (e.shareAlliance and self:IsAllianceAmbassador())
        and not self:MayCreateKind(kind) then
        GuildOS:Print(L["|cffFF4444Your rank cannot create this type of event.|r"])
        return
    end
    title = strtrim(title or "")
    when = tonumber(when)
    if title == "" or not when then
        GuildOS:Print(L["An event needs a title and a date/time."])
        return
    end
    e.title = title
    e.when  = when
    e.size  = tonumber(size) or e.size or GuildOS.Client.defaultRaidSize
    e.note  = note or ""
    e.kind  = normalizeKind(kind)
    -- nil leaves the current setting alone, so a caller that does not know
    -- about sharing can never silently expose an event.
    if shareAlliance ~= nil then
        e.shareAlliance = shareAlliance and true or false
        e.allianceOnly = shareAlliance == "only"
    end
    -- nil extras leave the event's own alone, so a caller that does not know about them cannot clear them.
    if extra ~= nil then setExtra(e, extra) end
    if GuildOS.SyncService then
        local rev = GuildOS.SyncService:NextRevision("event", id)
        -- An edit replaces the event on every client: wireOf leaves nothing behind.
        GuildOS.SyncService:Publish("event", "update", { event = wireOf(e) }, { rev = rev })
    end
    self:Refresh()
    return e
end

-- Officer removal of an event. Unlike Cancel (which only hides it), this drops
-- the record and records a tombstone so it cannot be resurrected by a create/
-- update that is still propagating on the guild channel.
function Calendar:Delete(id)
    local e = self:GetEvents()[id]
    if not self:MayManage(e) then return end
    if not e then return end
    self:GetEvents()[id] = nil
    self:Tombstones()[id] = GetServerTime()
    if GuildOS.SyncService then
        local rev = GuildOS.SyncService:NextRevision("event", id)
        GuildOS.SyncService:Publish("event", "delete", { id = id }, { rev = rev })
    end
    self:Refresh()
end

-- When this answer took its place in the queue of its role (2.13.00): a member who stays in, or on standby, in the same
-- role keeps the place they had; a new role, or coming back after "can't", goes to the end.
local function queueTime(had, status, role, at)
    if status ~= "yes" and status ~= "wait" then return nil end
    if had and (had.status == "yes" or had.status == "wait") and had.role == role then return had.q or tonumber(had.ts) or at end
    return at
end

-- The rest of an answer (2.30.00): also = other roles they can play ("TH"), key = holds the raid's key or attunement
-- (nil: not asked), first = first time in this raid, job = what the leader gave them to do. Cleaned as they are stored.
Calendar.JOBS = { MT = "Main tank", OT = "Off tank", TH = "Tank healer", RH = "Raid healer", CC = "Crowd control", IN = "Interrupts", PU = "Puller", SU = "Summons" }
local function rest(r, also, key, first, job)
    r.also = type(also) == "string" and also:match("^[THD][THD]?$") or nil
    if key == true or key == false then r.key = key else r.key = nil end
    r.first = first == true or nil
    r.job = Calendar.JOBS[job or ""] and job or nil
    return r
end
-- A new answer of a member's own over the one held: the leader's job stays while the role does, and so does a place on
-- standby the leader gave them.
local function carry(had, r)
    if had and had.role == r.role and (r.status == "yes" or r.status == "wait") and (had.status == "yes" or had.status == "wait") then
        r.job = had.job
        if had.by and had.status == "wait" then r.status, r.by = "wait", had.by end
    end
    return r
end

-- Set the local player's RSVP. status = "yes"/"tentative"/"no"; role optional.
-- opts (2.13.00): late = coming late; promoted = moving up from standby, so a full role does not send them back.
function Calendar:Rsvp(id, status, role, opts)
    local e = self:GetEvents()[id]
    if not e or e.canceled then return end
    if e.noRole then role = nil end   -- this event asks for no role
    if status ~= "no" then
        local why = self:SignupBlock(e)
        if why then GuildOS:Print(why); return end
        -- A role whose spots are taken waits in standby, not in the raid.
        if status == "yes" and not (opts and opts.promoted) and role and e.slots and e.slots[role] and self:TakenSpots(e, role) >= e.slots[role] then
            status = "wait"
            GuildOS:Print(L["The spots for this role are full: you are on standby."])
        end
        -- 2.30.00: a locked roster takes no more; a new sign-up waits.
        local mine = self:MyRsvp(e)
        if status == "yes" and Calendar.IsLocked(e) and not (mine and (mine.status == "yes" or mine.status == "wait") and mine.role == role) then
            status = "wait"
            GuildOS:Print("The roster is locked: you are on standby.")
        end
    end
    e.rsvps = e.rsvps or {}
    local _, class = UnitClass("player")
    local k, at = keyOf(GuildOS.Compat.PlayerName()), GetServerTime()
    local q = queueTime(e.rsvps[k], status, role, at)
    local late = status == "yes" and opts and opts.late and true or nil
    local had = e.rsvps[k]
    local also, key, first = had and had.also, had and had.key, had and had.first
    if opts and opts.full then also, key, first = opts.also, opts.key, opts.first end
    local r = carry(had, rest({ status = status, role = role, class = class,
        name = GuildOS.Compat.PlayerName(), ts = at, q = q, late = late }, also, key, first))
    e.rsvps[k] = r
    if GuildOS.SyncService then
        GuildOS.SyncService:Publish("event", "rsvp", { id = id, status = status, role = role, class = class, at = at, q = q, late = late,
            a = r.also, k = r.key, f = r.first })
    end
    self:Refresh()
end

-- Who may put somebody else on an event's list, or take them off (2.13.00): an officer, the event's creator, its lead
-- and its co-host. For members who cannot use OutlawOS.
function Calendar:MaySeat(e, name)
    if type(e) ~= "table" or e.canceled or self:IsWebEvent(e) then return false end
    if name then
        if GuildOS:IsOfficerByName(name) then return true end
    else
        if GuildOS:IsOfficer() then return true end
        name = GuildOS.Compat.PlayerName()
        if sameName(e.author, name) then return GuildOS:MayCreateEvents() and true or false end   -- the others' clients ask the same of a sender
    end
    return sameName(e.author, name) or Calendar.Runs(e, name)
end

-- The leader's lock (2.30.00): who signs up after it waits on standby. The newest stamp wins everywhere.
function Calendar.IsLocked(e) return type(e) == "table" and type(e.lock) == "table" and e.lock.on == true end
function Calendar:_TakeLock(e, on, at)
    at = tonumber(at)
    if not at or at > GetServerTime() + 60 or (type(e.lock) == "table" and (tonumber(e.lock.at) or 0) >= at) then return false end
    e.lock = { on = on == true, at = at }
    return true
end
function Calendar:Lock(id, on)
    local e = self:GetEvents()[id]
    if not e or not self:MaySeat(e) then return false end
    local at = math.max(GetServerTime(), type(e.lock) == "table" and (tonumber(e.lock.at) or 0) + 1 or 0)
    self:_TakeLock(e, on and true or false, at)
    if GuildOS.SyncService then GuildOS.SyncService:Publish("event", "lock", { id = id, on = on and true or false, at = at }) end
    self:Refresh()
    return true
end

-- How a raid went (2.30.00): a, z = first pull and last kill, b = bosses, p = who was there, l = loot; names joined with
-- ";", one text each, so a night is a few hundred bytes. The fuller of two reports is kept.
local function count(s) local n = 0; for _ in s:gmatch("[^;]+") do n = n + 1 end return n end
function Calendar:_TakeRecap(e, d)
    if type(d) ~= "table" or type(d.b) ~= "string" or type(d.p) ~= "string" or #d.b > 600 or #d.p > 1600 then return false end
    local a, z = tonumber(d.a), tonumber(d.z)
    if not a or not z or z < a or z > GetServerTime() + 60 then return false end
    local had = e.recap
    if had then
        local x, y = count(d.b), count(had.b)
        if x < y or (x == y and count(d.p) <= count(had.p)) then return false end
    end
    e.recap = { a = a, z = z, b = GuildOS:SanitizeUserText(d.b, 600), p = GuildOS:SanitizeUserText(d.p, 1600),
        l = type(d.l) == "string" and #d.l <= 700 and GuildOS:SanitizeUserText(d.l, 700) or nil }
    return true
end

-- Answers for `who` ("yes", or "no" to take them off). A later answer of their own replaces it.
-- status "wait" holds them on standby until a leader moves them. opts (2.30.00): q = the place in line, job = a job, or false
-- to take it away.
function Calendar:Seat(id, who, role, status, class, opts)
    local e = self:GetEvents()[id]
    who = type(who) == "string" and strtrim(who) or ""
    if who == "" or not self:MaySeat(e) then return false end
    status = (status == "no" or status == "wait") and status or "yes"
    e.rsvps = e.rsvps or {}
    local k, at = keyOf(who), GetServerTime()
    local had = e.rsvps[k]
    if had and (tonumber(had.ts) or 0) >= at then at = had.ts + 1 end
    local q = opts and opts.q or queueTime(had, status, role, at)
    local me = GuildOS.Compat.PlayerName()
    local job = had and had.role == role and had.job or nil
    if opts and opts.job ~= nil then job = opts.job or nil end
    if status == "no" then job = nil end
    local r = rest({ status = status, role = role, class = class or (had and had.class), name = who:match("^([^-]+)") or who, ts = at, q = q, by = me,
        late = had and had.late or nil }, had and had.also, had and had.key, had and had.first, job)
    e.rsvps[k] = r
    if GuildOS.SyncService then
        GuildOS.SyncService:Publish("event", "seat", { id = id, name = who, role = role, class = r.class, status = status, at = at, q = q, j = r.job })
    end
    self:Refresh()
    return true
end

-- Whether an event is a raid for Raids > Raid Night (2.13.02): the Raid kind, or a dungeon for more than a party (a
-- ten-player Upper Blackrock Spire is often saved as one).
function Calendar.IsRaid(e)
    if type(e) ~= "table" then return false end
    local kind = e.kind or "RAID"
    if kind == "RAID" then return true end
    if kind ~= "DUNGEON" then return false end
    local n = 0
    for _, r in ipairs(Calendar.ROLES) do n = n + (type(e.slots) == "table" and tonumber(e.slots[r]) or 0) end
    return math.max(n, tonumber(e.size) or 0) > 5
end

-- Who is in and who waits, worked out from the answers and the order they came in, so everybody sees the same list and a
-- free spot goes to the first in line by itself. { TANK, HEALER, DPS = lists of answers, wait = list, maybe, no = lists,
-- cap = { TANK = n or nil, ... }, total, size }. Each answer in a list also has `key`.
-- 2.30.00: the lists and their entries are the same tables every time, filled again, so a redraw leaves nothing for the
-- memory cleanup. Read it at once: the next call, for any event, writes over it. (Keep a name or a key, never an entry.)
local LINE = { TANK = {}, HEALER = {}, DPS = {}, wait = {}, maybe = {}, no = {}, cap = {}, total = 0, size = 0 }
local pool, sorted = {}, {}
local LISTS = { LINE.TANK, LINE.HEALER, LINE.DPS, LINE.wait, LINE.maybe, LINE.no, LINE.cap, sorted }
local function addTo(n, k, r)
    local x = pool[n]
    if not x then x = {}; pool[n] = x end
    x.key, x.status, x.role, x.class = k, r.status, Calendar.ROLE_SET[r.role or ""] and r.role or "DPS", r.class
    x.name, x.q = r.name or k:match("^([^-]+)") or k, tonumber(r.q) or tonumber(r.ts) or 0
    x.late, x.by, x.also, x.holds, x.first, x.job = r.late, r.by, r.also, r.key, r.first, r.job
    sorted[n] = x
end
local function earlier(a, b) if a.q ~= b.q then return a.q < b.q end return a.key < b.key end
function Calendar:Lineup(e)
    local out = LINE
    for i = 1, #LISTS do wipe(LISTS[i]) end
    out.total, out.size = 0, tonumber(e and e.size) or 0
    if type(e) ~= "table" then return out end
    local slots = type(e.slots) == "table" and e.slots or {}
    for _, r in ipairs(Calendar.ROLES) do out.cap[r] = tonumber(slots[r]) end
    -- 2.13.02: spots set for all three roles say how many can come, also where the size was left at another number.
    local c = out.cap
    if c.TANK and c.HEALER and c.DPS then out.size = c.TANK + c.HEALER + c.DPS end
    local list, web, n = sorted, self:IsWebEvent(e), 0
    local lockAt = Calendar.IsLocked(e) and tonumber(e.lock.at) or nil
    if web then for i, r in ipairs(self:WebSignups(e)) do n = i; addTo(n, tostring(r.name) .. "-" .. i, r) end
    elseif e.rsvps then for k, r in pairs(e.rsvps) do if type(r) == "table" and type(k) == "string" then n = n + 1; addTo(n, k, r) end end end
    table.sort(list, earlier)
    for _, r in ipairs(list) do
        if r.status == "tentative" then out.maybe[#out.maybe + 1] = r
        elseif r.status == "no" then out.no[#out.no + 1] = r
        elseif r.status == "yes" or r.status == "wait" then
            local cap = out.cap[r.role]
            local full = (cap and #out[r.role] >= cap) or (out.size > 0 and out.total >= out.size)
            if web then full = r.status == "wait"
            elseif (r.status == "wait" and r.by) or (lockAt and r.q > lockAt) then full = true end   -- held by the leader, or after the lock
            if full then out.wait[#out.wait + 1] = r
            else out[r.role][#out[r.role] + 1] = r; out.total = out.total + 1 end
        end
    end
    return out
end

function Calendar:MyRsvp(e)
    return e and e.rsvps and e.rsvps[keyOf(GuildOS.Compat.PlayerName())] or nil
end

-- Why this member may not sign up to `e` now, or nil when they may: the sign-ups closed, or below the
-- event's required level.
function Calendar:SignupBlock(e)
    if e.closeLead and GetServerTime() >= (e.when or 0) - e.closeLead then
        return L["Sign-ups for this event are closed."]
    end
    if e.level and (UnitLevel("player") or 0) < e.level then
        return string.format(L["This event needs level %d or higher."], e.level)
    end
    return nil
end

-- How many others are going in `role` (this member's own answer is not counted, so a repeat click
-- does not fill its own spot twice).
function Calendar:TakenSpots(e, role)
    local me, n = keyOf(GuildOS.Compat.PlayerName()), 0
    for k, r in pairs(e.rsvps or {}) do
        if k ~= me and r.status == "yes" and r.role == role then n = n + 1 end
    end
    return n
end

-- The events of this guild that start within the conflict window of `when`, soonest first. `id` is
-- the event being made or edited, and is left out.
-- 2.46.00: `like` (kind, title, dur) says how long it lasts, so a raid still going when a movie starts is a clash too. A
-- festival or anything else of half a day or more runs beside everything, so it never clashes.
local LONG = 12 * 3600
function Calendar.LastsFor(e)
    local d = tonumber(e.dur)
    if d and d > 0 then return d end
    if (e.kind or "RAID") == "RAID" then return 3 * 3600 end
    if tostring(e.title or ""):lower():find("movie night", 1, true) then return 2.5 * 3600 end
    return Calendar.CONFLICT_WINDOW
end
function Calendar:ConflictsFor(when, id, like)
    local out = {}
    local mine = like and Calendar.LastsFor(like) or Calendar.CONFLICT_WINDOW
    if mine >= LONG then return out end
    when = when or 0
    for _, o in pairs(self:GetEvents()) do
        local at, long = o.when or 0, Calendar.LastsFor(o)
        if o.id ~= id and not o.canceled and long < LONG
            and (math.abs(at - when) < Calendar.CONFLICT_WINDOW or (like and at < when + mine and when < at + long)) then
            out[#out + 1] = o
        end
    end
    table.sort(out, function(a, b) return (a.when or 0) < (b.when or 0) end)
    return out
end

-- Asks before an event that clashes is made. `fn` runs at once with no clash.
GuildOS.Dialogs["OUTLAWOS_EVENT_CLASH"] = {
    text = "%s", button1 = "Make it anyway", button2 = "Go back",
    OnAccept = function(_, d) if d and d.run then d.run() end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
function Calendar:AskClash(when, id, like, fn)
    local clash = self:ConflictsFor(when, id, like)
    if #clash == 0 then return fn() end
    local parts = {}
    for i = 1, math.min(3, #clash) do parts[i] = (clash[i].title or "?") .. ", " .. GuildOS:Stamp(clash[i].when, "%a %b %d,") end
    GuildOS:ShowDialog("OUTLAWOS_EVENT_CLASH", string.format("%s overlaps with:\n\n%s\n\nMembers would have to pick one.", like.title or "This event", table.concat(parts, "\n")), nil, { run = fn })
end

-- Event reminders: a member signed up yes or tentative gets a line in chat before an event that asks
-- for one (`remind`, seconds before the start). Each event reminds once per session.
Calendar._reminded = {}
function Calendar:CheckReminders()
    local now = GetServerTime()
    local me = keyOf(GuildOS.Compat.PlayerName())
    for id, e in pairs(self:GetEvents()) do
        local mine = e.rsvps and e.rsvps[me]
        if e.remind and not e.canceled and e.when and not e.allianceOnly and now < e.when and now >= e.when - e.remind
            and not self._reminded[id] and mine and (mine.status == "yes" or mine.status == "tentative") then
            self._reminded[id] = true
            local mins = math.max(1, math.ceil((e.when - now) / 60))
            GuildOS:Print(string.format(L["Reminder: %s starts in %d min."], e.title or "?", mins))
        end
        if mine and mine.status == "yes" and e.when and now < e.when and now >= e.when - 1800 and not e.canceled and GuildOS.RaidNight and Calendar.IsRaid(e) then
            GuildOS:SafeCall(GuildOS.RaidNight.Soon, GuildOS.RaidNight, e)
        end
    end
end

----------------------------------------------------------------------
-- 1.51.54: event reminders in guild chat. When an event's reminder time comes (its own reminder, or 30 minutes
-- before when it has none), its creator and the guild's Event Organizers get a prompt to post a reminder line in
-- /g. Sending is their click, which WoW: Forever asks for. The first to post closes the prompt for the others,
-- who see the line arrive. A Post to guild chat button on each event's card sends the same line at any time.
----------------------------------------------------------------------
Calendar.PROMPT_LEAD = 1800
Calendar._prompted, Calendar._postedSeen = {}, {}

local function myShort() local n = GuildOS.Compat.PlayerName() or ""; return n:match("^([^-]+)") or n end

-- Whether this character is one of the guild's Event Organizers (EKO.LEADERS).
function Calendar:IsEventOrganizer()
    local me = myShort()
    for _, l in ipairs((GuildOS.EKO and GuildOS.EKO.LEADERS) or {}) do
        if type(l) == "table" and l.name == me and l.role == "Event Organizer" then return true end
    end
    return false
end

-- Who may post an event's reminder: its creator and the Event Organizers; and, for the button, officers.
function Calendar:MayPostReminder(e, forPrompt)
    if type(e) ~= "table" or e.canceled or e.allianceOnly or self:IsWebEvent(e) then return false end
    if sameName(e.author, GuildOS.Compat.PlayerName()) or self:IsEventOrganizer() then return true end
    return not forPrompt and GuildOS:IsOfficer() and true or false
end

-- A time as the realm's clock reads it, 12-hour ("8:00 PM").
local function serverClock(ts)
    local off = 0
    if GetGameTime then
        local sh, sm = GetGameTime()
        local lt = date("*t", GetServerTime())
        off = (sh * 60 + sm) - (lt.hour * 60 + lt.min)
        if off > 720 then off = off - 1440 elseif off < -720 then off = off + 1440 end
        off = math.floor(off / 30 + 0.5) * 30
    end
    local t = date("*t", ts)
    local mins = (t.hour * 60 + t.min + off) % 1440
    local h, m = math.floor(mins / 60), mins % 60
    local h12 = h % 12; if h12 == 0 then h12 = 12 end
    return string.format("%d:%02d %s", h12, m, h < 12 and "AM" or "PM"), (t.hour * 60 + t.min + off) >= 1440, (t.hour * 60 + t.min + off) < 0
end

-- The line the reminder posts. Pure apart from the clock; at most 255 characters.
function Calendar.ReminderLine(e, now)
    now = now or GetServerTime()
    local title = tostring(e.title or "Event"):gsub("[|%c]", "")
    local clock = serverClock(e.when)
    local left = (tonumber(e.when) or now) - now
    local when
    if left <= 0 then
        when = "is starting now"
    elseif left < 3600 then
        when = string.format("starts in %d min (%s server time)", math.max(1, math.ceil(left / 60)), clock)
    elseif left < 86400 and date("%d", e.when) == date("%d", now) then
        when = string.format("starts today at %s server time", clock)
    else
        when = string.format("is %s at %s server time", date("%a %b ", e.when) .. tonumber(date("%d", e.when)), clock)
    end
    local line = string.format("Reminder: %s %s. Sign up in OutlawOS > %s!", title, when, Calendar.IsRaid(e) and "Raids" or "Calendar")
    -- 2.30.00: a raid's line ends in its name in brackets, which OutlawOS turns into a link to it (Modules/RaidNight.lua).
    if Calendar.IsRaid(e) and not title:find("]", 1, true) then
        local linked = string.format("Reminder: %s %s. Sign up in OutlawOS: [Raid: %s]", title, when, title)
        if #linked <= 255 then line = linked end
    end
    if #line > 255 then line = line:sub(1, 255) end
    return line
end

-- Posts an event's reminder in guild chat. Call it from a click.
function Calendar:PostReminder(e)
    if not (e and SendChatMessage) then return false end
    SendChatMessage(Calendar.ReminderLine(e), "GUILD")
    self._postedSeen[e.id] = GetServerTime()
    return true
end

-- Somebody posted a reminder line for an event: no prompt for it here any more, and an open one closes.
function Calendar:_SawGuildLine(msg)
    if GuildOS.Compat.IsSecret(msg) or type(msg) ~= "string" or msg:sub(1, 10) ~= "Reminder: " then return end
    for id, e in pairs(self:GetEvents()) do
        local title = type(e.title) == "string" and e.title or nil
        if title and title ~= "" and msg:sub(11, 10 + #title) == title then
            self._postedSeen[id] = GetServerTime()
            if StaticPopup_Visible and StaticPopup_Visible("OUTLAWOS_EVENT_REMINDER") then
                local d = self._promptFor
                if d == id and StaticPopup_Hide then StaticPopup_Hide("OUTLAWOS_EVENT_REMINDER") end
            end
        end
    end
end

-- Runs with the reminders: the prompt for the creator and the Event Organizers. One prompt per event at
-- 1 hour, 30 minutes and 15 minutes before, and at the start (an event with its own reminder lead gets that
-- one and the start). Each is shown once, kept across reloads, and a stage already passed is skipped.
Calendar.PROMPT_STAGES = { 3600, 1800, 900, 0 }
function Calendar:_PromptStages(e)
    local r = tonumber(e.remind)
    if r and r > 0 then return { r, 0 } end
    return self.PROMPT_STAGES
end

function Calendar:CheckReminderPrompts()
    if not (StaticPopupDialogs and StaticPopup_Show) then return end
    local now = GetServerTime()
    GuildOS.db.calendarPrompted = GuildOS.db.calendarPrompted or {}
    local done = GuildOS.db.calendarPrompted
    for id, e in pairs(self:GetEvents()) do
        if e.when and now < e.when + 120 and now >= e.when - 3600 and not self:IsDeleted(id) and not e.canceled then
            local stages, cur = self:_PromptStages(e), nil
            for _, lead in ipairs(stages) do
                if now >= e.when - lead then cur = lead end   -- the latest stage reached
            end
            local key = tostring(id) .. ":" .. tostring(e.when)
            if cur and done[key] ~= cur and not (done[key] and done[key] < cur) then
                local recent = self._postedSeen[id] and now - self._postedSeen[id] < 600
                local seenOnce = done[key]
                done[key] = cur
                if not recent and self:MayPostReminder(e, true) then
                    if not StaticPopupDialogs.OUTLAWOS_EVENT_REMINDER then
                        StaticPopupDialogs.OUTLAWOS_EVENT_REMINDER = {
                            text = "%s", button1 = "Post to guild chat", button2 = "Not now",
                            OnAccept = function()
                                local ev = Calendar:GetEvents()[Calendar._promptFor or ""]
                                if ev then Calendar:PostReminder(ev) end
                            end,
                            timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
                        }
                    end
                    self._promptFor = id
                    local title = (tostring(e.title or "?"):gsub("[|%c]", ""))
                    local mins = math.ceil((e.when - now) / 60)
                    local when = mins <= 0 and "is starting now" or string.format("starts in %d min", mins)
                    StaticPopup_Show("OUTLAWOS_EVENT_REMINDER",
                        string.format("|cffd9a94f%s|r %s.\n\nPost a reminder to guild chat?", title, when))
                    return   -- one prompt at a time; the next check brings the next
                end
            end
        end
    end
end

-- Officer templates: a saved event's shape (kind, size, note and extras) under its name. Kept on this
-- account, not synced: a template is a shortcut for the one who writes the events.
local TEMPLATE_MAX = 30
function Calendar:Templates()
    GuildOS.db.calendarTemplates = GuildOS.db.calendarTemplates or {}
    return GuildOS.db.calendarTemplates
end

function Calendar:SaveTemplate(name, data)
    name = GuildOS:SanitizeUserText(strtrim(tostring(name or "")), 48)
    if name == "" then return nil end
    local all = self:Templates()
    local count = 0
    for _ in pairs(all) do count = count + 1 end
    if not all[name] and count >= TEMPLATE_MAX then
        GuildOS:Print(string.format(L["You can keep %d templates. Delete one first."], TEMPLATE_MAX))
        return nil
    end
    data = data or {}
    all[name] = {
        kind = normalizeKind(data.kind),
        size = tonumber(data.size),
        note = tostring(data.note or ""):sub(1, 500),
        extra = Calendar.CleanExtra(data.extra),
    }
    return all[name]
end

function Calendar:DeleteTemplate(name)
    self:Templates()[name] = nil
end

----------------------------------------------------------------------
-- Sync
----------------------------------------------------------------------
-- The event writes a creator who is not an officer may send (SyncService.RANKED_ACTIONS).
local function rankedAct(act)
    local ranked = GuildOS.SyncService and GuildOS.SyncService.RANKED_ACTIONS
    return ranked ~= nil and ranked.event ~= nil and ranked.event[act] == true
end

-- An event of the series `sid`, for a write that names the series rather than a date.
function Calendar:AnyOfSeries(sid)
    for _, e in pairs(self:GetEvents()) do
        if type(e.series) == "table" and e.series.id == sid then return e end
    end
end

-- Officers answer a member's login pull with the upcoming events (CommSystem answers it), so a client
-- that was offline when an event was made converges on login. Each event goes with its own stored
-- revision: a receiver applies it only if it is newer than what it holds. Events from two days back
-- on, capped, and never the web's; the list is what the guild reads, not the whole history.
local SNAPSHOT_MAX = 25
local SNAPSHOT_BACK = 2 * 86400
local GONE_BACK, GONE_MAX = 14 * 86400, 40

-- The sign-ups of an event as the snapshot carries them, newest answer per member; guild members only
-- (an allied seat is an officer's decision and goes its own way).
local RSVP_STATUS = { yes = true, no = true, tentative = true, wait = true }
function Calendar.RsvpsOut(e)
    if type(e.rsvps) ~= "table" then return nil end
    local out, n = {}, 0
    for k, r in pairs(e.rsvps) do
        if type(r) == "table" and not r.ally and RSVP_STATUS[r.status] and n < 80 then
            out[k] = { s = r.status, r = r.role, c = r.class, n = r.name, t = r.ts, q = r.q, l = r.late, b = r.by,
                a = r.also, k = r.key, f = r.first, j = r.job }
            n = n + 1
        end
    end
    return n > 0 and out or nil
end

-- 2.45.01: answers saved twice for one member, under two realm names, made one (the newer stands). An allied seat keeps its key.
function Calendar:FoldAnswers(e)
    if type(e) ~= "table" or type(e.rsvps) ~= "table" then return 0 end
    local allies
    for k, r in pairs(e.rsvps) do if type(r) ~= "table" or r.ally then allies = allies or {}; allies[k] = r end end
    for k in pairs(allies or {}) do e.rsvps[k] = nil end
    local n = GuildOS:FoldKeys(e.rsvps, function(_, r) return tonumber(r.ts) end)
    for k, r in pairs(allies or {}) do e.rsvps[k] = r end
    return n
end

-- Sign-ups from a snapshot: for each member, the newer answer wins. Whatever the event's revision, since an
-- answer does not change it.
function Calendar:MergeRsvps(id, rs)
    local e = self:GetEvents()[id]
    if type(e) ~= "table" or e.canceled or type(rs) ~= "table" then return false end
    e.rsvps = e.rsvps or {}
    local now, changed = GetServerTime(), false
    for k, r in pairs(rs) do
        if type(k) == "string" and type(r) == "table" and RSVP_STATUS[r.s] then
            local t = math.min(tonumber(r.t) or 0, now)
            k = GuildOS:HereKey(k)
            local had = e.rsvps[k]
            if t > 0 and not (had and (tonumber(had.ts) or 0) >= t) then
                e.rsvps[k] = rest({ status = r.s, role = type(r.r) == "string" and r.r or nil, class = type(r.c) == "string" and r.c or nil,
                    name = type(r.n) == "string" and r.n:sub(1, 48) or nil, ts = t,
                    q = tonumber(r.q) and math.min(tonumber(r.q), t) or nil, late = r.l == true or nil, by = type(r.b) == "string" and r.b:sub(1, 48) or nil }, r.a, r.k, r.f, r.j)
                changed = true
            end
        end
    end
    return changed
end

-- What an officer's snapshot said, kept light: each event's revision and its sign-ups' times, and the deletes.
function Calendar:NoteSnapshot(d)
    local h = { at = GetTime and GetTime() or 0, ev = {}, rs = {}, gone = {} }
    for _, item in ipairs(d.events) do
        local id = type(item) == "table" and type(item.event) == "table" and item.event.id
        if id then
            h.ev[id] = tonumber(item.rev) or 0
            local t = {}
            for k, r in pairs(type(item.rs) == "table" and item.rs or {}) do
                k = GuildOS:HereKey(k)
                t[k] = math.max(t[k] or 0, type(r) == "table" and tonumber(r.t) or 0)
            end
            h.rs[id] = t
        end
    end
    for id, rev in pairs(type(d.gone) == "table" and d.gone or {}) do h.gone[id] = tonumber(rev) or 0 end
    self._snapHeard = h
end

-- 2.13.01: a sign-up made while no officer was online reached only who was there. An officer's snapshot shows what that
-- officer holds, so a client whose own answer (or somebody it put on the list) is missing from it, or older there, sends
-- just that again, with its own time and place in line. Everybody online takes it, and the newest answer stands.
function Calendar:OfferMissing()
    if self._offering or not (GuildOS.Compat and GuildOS.Compat.After) then return end
    self._offering = true
    GuildOS.Compat.After(3 + math.random() * 17, function()
        self._offering = nil
        GuildOS:SafeCall(Calendar._OfferNow, Calendar)
    end)
end
function Calendar:_OfferNow()
    local h, SS = self._snapHeard, GuildOS.SyncService
    if not (h and SS) then return 0 end
    self._offered = self._offered or {}
    local me = GuildOS.Compat.PlayerName()
    local mine, now, t, n = keyOf(me), GetServerTime(), GetTime and GetTime() or 0, 0
    for id, rs in pairs(h.rs) do
        local e = self:GetEvents()[id]
        if type(e) == "table" and not e.canceled and (e.when or 0) > now and not self:IsWebEvent(e) then
            for k, r in pairs(e.rsvps or {}) do
                local seat = r.by and sameName(r.by, me)
                if ((k == mine and not r.by) or (seat and self:MaySeat(e))) and (tonumber(r.ts) or 0) > (rs[k] or 0) and n < 40 then
                    local tag = id .. k .. r.ts
                    if not self._offered[tag] or t - self._offered[tag] > 600 then
                        self._offered[tag] = t; n = n + 1
                        if seat then SS:Publish("event", "seat", { id = id, name = r.name or k, role = r.role, class = r.class, status = r.status, at = r.ts, q = r.q, j = r.job })
                        else SS:Publish("event", "rsvp", { id = id, status = r.status, role = r.role, class = r.class, at = r.ts, q = r.q, late = r.late, a = r.also, k = r.key, f = r.first }) end
                    end
                end
            end
        end
    end
    return n
end

-- Does the last snapshot heard since `since` already tell the guild everything ours would?
function Calendar:SnapshotCovered(out, gone, since)
    local h = self._snapHeard
    if not (since and h and h.at >= since) then return false end
    for _, o in ipairs(out) do
        local id = o.event.id
        if not h.ev[id] or h.ev[id] < (tonumber(o.rev) or 0) then return false end
        for k, r in pairs(o.rs or {}) do
            if not h.rs[id][k] or h.rs[id][k] < (tonumber(r.t) or 0) then return false end
        end
    end
    for id, rev in pairs(gone or {}) do
        if not h.gone[id] or h.gone[id] < rev then return false end
    end
    return true
end

-- The name without its realm goes in, since the realm differs from client to client (2.45.01).
-- One number for all an event holds that a snapshot carries (2.33.00): its revision, every answer's time, the lock
-- and the report. Two clients with the same number hold the same event.
local function eventSum(e)
    local hash = GuildOS.LoginSync.Hash
    local sum = math.max(GuildOS.SyncService:GetRevision("event", e.id), 1)
    for k, r in pairs(type(e.rsvps) == "table" and e.rsvps or {}) do
        if type(r) == "table" and not r.ally and RSVP_STATUS[r.status] then sum = (sum + hash(tostring(k):match("^([^-]+)") or tostring(k), (tonumber(r.ts) or 0) % 2147483647)) % 2147483647 end
    end
    if type(e.lock) == "table" then sum = (sum * 31 + (tonumber(e.lock.at) or 0)) % 2147483647 end
    if type(e.recap) == "table" then sum = (sum * 31 + #tostring(e.recap.b) * 7 + #tostring(e.recap.p)) % 2147483647 end
    return sum
end
-- What this client holds of the coming events, for LoginSync: { [hash of the id] = eventSum }.
function Calendar:Digest()
    local out, cutoff = {}, GetServerTime() - SNAPSHOT_BACK
    for id, e in pairs(self:GetEvents()) do
        local when = type(e) == "table" and tonumber(e.when)
        if when and when >= cutoff and not self:IsWebEvent(e) and not self:IsDeleted(id) then out[GuildOS.LoginSync.Hash(tostring(id))] = eventSum(e) end
    end
    return out
end

-- `since`: not sent when another officer's snapshot since then says as much (2.12.05).
-- `have` (2.33.00): what the one asking holds: only events that differ there go, and only deletes of events it has.
function Calendar:Backfill(since, have)
    if not GuildOS:IsOfficer() or not GuildOS.SyncService then return end
    local cutoff = GetServerTime() - SNAPSHOT_BACK
    local picked = {}
    local theirs = have and have.e
    local hash = GuildOS.LoginSync and GuildOS.LoginSync.Hash
    for id, e in pairs(self:GetEvents()) do
        local when = type(e) == "table" and tonumber(e.when)
        if when and when >= cutoff and not self:IsWebEvent(e) and not self:IsDeleted(id)
            and not (theirs and theirs[hash(tostring(id))] == eventSum(e)) then
            picked[#picked + 1] = e
        end
    end
    table.sort(picked, function(a, b) return (tonumber(a.when) or 0) < (tonumber(b.when) or 0) end)
    local out = {}
    for i = 1, math.min(#picked, SNAPSHOT_MAX) do
        local e = picked[i]
        out[#out + 1] = { event = wireOf(e), rev = math.max(GuildOS.SyncService:GetRevision("event", e.id), 1),
            rs = Calendar.RsvpsOut(e), lk = e.lock, rc = e.recap }
    end
    -- Events deleted in the last two weeks, at the revision of the delete: a member who was offline for it
    -- still holds the event, and would keep it until its day passed.
    local gone, ng = {}, 0
    for id, ts in pairs(self:Tombstones()) do
        if (tonumber(ts) or 0) >= GetServerTime() - GONE_BACK and ng < GONE_MAX and (not theirs or theirs[hash(tostring(id))]) then
            local rev = GuildOS.SyncService:GetRevision("event", id)
            if rev > 0 then gone[id] = rev; ng = ng + 1 end
        end
    end
    if #out == 0 and ng == 0 then return end
    if self:SnapshotCovered(out, gone, since) then return end
    GuildOS.SyncService:Publish("event", "snapshot", { events = out, gone = ng > 0 and gone or nil }, { target = have and have.direct })
end

-- 1.51.53: one event again, at the revision it has: nobody who holds it takes it twice, anybody who missed it
-- gets it. Only this client's own events, or any for an officer.
function Calendar:ResendOne(id)
    local e = self:GetEvents()[id or ""]
    if not (e and GuildOS.SyncService) or self:IsWebEvent(e) or self:IsDeleted(id) then return false end
    if not (GuildOS:IsOfficer() or sameName(e.author, GuildOS.Compat.PlayerName())) then return false end
    local rev = math.max(GuildOS.SyncService:GetRevision("event", e.id), 1)
    GuildOS.SyncService:Publish("event", "update", { event = wireOf(e) }, { rev = rev })
    return true
end

-- 1.51.53: every upcoming event this client made, sent again (the members who create events are not officers,
-- so until now nobody re-sent theirs to a guildmate who missed it). Returns how many went.
function Calendar:ResendOwn()
    if not (GuildOS.SyncService and GuildOS:MayCreateEvents()) then return 0 end
    local me, cutoff, n = GuildOS.Compat.PlayerName(), GetServerTime() - SNAPSHOT_BACK, 0
    for id, e in pairs(self:GetEvents()) do
        local when = type(e) == "table" and tonumber(e.when)
        if when and when >= cutoff and sameName(e.author, me) and not self:IsWebEvent(e) and not self:IsDeleted(id) then
            if self:ResendOne(id) then n = n + 1 end
            if n >= SNAPSHOT_MAX then break end
        end
    end
    return n
end

-- 1.51.53: Sync on the calendar. This client sends its own events again, and asks the guild for theirs: every
-- officer online answers with the upcoming calendar, and every member who makes events with their own.
Calendar.PULL_GAP = 30
function Calendar:SyncNow()
    local t = GetTime and GetTime() or 0
    if self._pulledAt and t - self._pulledAt < self.PULL_GAP then
        GuildOS:Print(string.format("Calendar sync: asked %d seconds ago. Try again in a moment.", math.floor(t - self._pulledAt)))
        return false
    end
    self._pulledAt = t
    local own = self:ResendOwn()
    if GuildOS:IsOfficer() then self:Backfill() end
    local before = 0
    for _ in pairs(self:GetEvents()) do before = before + 1 end
    if GuildOS.SyncService then GuildOS.SyncService:Publish("event", "pull", {}) end
    GuildOS:Print("Calendar sync: asked the guild for its events" .. (own > 0 and string.format(" and sent your %d again", own) or "") .. ". Results in about 10 seconds...")
    if GuildOS.Compat and GuildOS.Compat.After then
        GuildOS.Compat.After(10, function()
            local after = 0
            for _ in pairs(self:GetEvents()) do after = after + 1 end
            local got = after - before
            GuildOS:Print(got > 0 and string.format("|cff6fdc6fCalendar sync:|r %d new event(s) arrived.", got)
                or "|cff6fdc6fCalendar sync:|r done, nothing was missing.")
            self:Refresh()
        end)
    end
    return true
end

-- Somebody asked (Sync on their calendar): officers answer with the calendar, members who make events with
-- their own. A short random wait, and at most once a PULL_GAP, so a guild full of answers does not arrive at once.
function Calendar:OnPull()
    local t = GetTime and GetTime() or 0
    if self._answeredAt and t - self._answeredAt < self.PULL_GAP then return end
    self._answeredAt = t
    local wait = 1 + math.random() * 4
    if GuildOS.Compat and GuildOS.Compat.After then
        GuildOS.Compat.After(wait, function()
            if GuildOS:IsOfficer() then GuildOS:SafeCall(Calendar.Backfill, Calendar) end
            GuildOS:SafeCall(Calendar.ResendOwn, Calendar)
        end)
    end
end

function Calendar:OnSync(env, sender)
    local d = env.data
    if env.act == "pull" then self:OnPull(); return end
    -- A snapshot from an officer (SyncService checked it came over GUILD from one): each event applies
    -- as an update under its own revision, through the same checks as a live one.
    if env.act == "snapshot" then
        if type(d) == "table" and type(d.events) == "table" then
            self:NoteSnapshot(d)
            if env.whisper then self._snapHeard.at = -1e9 end   -- the others have not heard it
            self:OfferMissing()
            local merged = false
            for _, item in ipairs(d.events) do
                if type(item) == "table" and type(item.event) == "table" then
                    local id = item.event.id
                    self:OnSync({ act = "update", rev = item.rev, data = { event = item.event } }, sender)
                    if item.rs and id and self:MergeRsvps(id, item.rs) then merged = true end
                    local ev = id and self:GetEvents()[id]
                    if ev and type(item.lk) == "table" and self:_TakeLock(ev, item.lk.on, item.lk.at) then merged = true end
                    if ev and item.rc and self:_TakeRecap(ev, item.rc) then merged = true end
                end
            end
            -- deletes this client missed, each under the revision it was made at
            if type(d.gone) == "table" then
                for id, rev in pairs(d.gone) do
                    if type(id) == "string" and type(rev) == "number" and self:GetEvents()[id] then
                        self:OnSync({ act = "delete", rev = rev, data = { id = id } }, sender)
                    end
                end
            end
            if merged then self:Refresh() end
        end
        return
    end
    -- 2.30.00: the lock and the report of a raid, from who runs it; and a raider's stars, kept only where a leader reads them.
    if env.act == "lock" or env.act == "recap" then
        local e = type(d) == "table" and type(d.id) == "string" and self:GetEvents()[d.id]
        if not e or not self:MaySeat(e, sender) then return end
        if env.act == "lock" then if self:_TakeLock(e, d.on, d.at) then self:Refresh() end
        elseif self:_TakeRecap(e, d) then self:Refresh() end
        return
    end
    if env.act == "rate" then
        local e = type(d) == "table" and type(d.id) == "string" and self:GetEvents()[d.id]
        local n = type(d) == "table" and tonumber(d.n)
        if e and n and n >= 1 and n <= 5 and self:MaySeat(e) then
            e.rate = type(e.rate) == "table" and e.rate or {}
            e.rate[keyOf(sender)] = math.floor(n)
            self:Refresh()
        end
        return
    end
    -- Somebody put on the list, or taken off it, by who runs the event (2.13.00).
    if env.act == "seat" then
        local e = type(d) == "table" and type(d.id) == "string" and self:GetEvents()[d.id]
        if not e or type(d.name) ~= "string" or not self:MaySeat(e, sender) then return end
        local who = GuildOS:SanitizeUserText(strtrim(d.name), 48)
        if not who or who == "" then return end
        e.rsvps = e.rsvps or {}
        local at = math.min(tonumber(d.at) or 0, GetServerTime())
        local k = keyOf(who)
        local had = e.rsvps[k]
        if at > 0 and not (had and (tonumber(had.ts) or 0) >= at) then
            local status = (d.status == "no" or d.status == "wait") and d.status or "yes"
            e.rsvps[k] = rest({ status = status, role = Calendar.ROLE_SET[d.role or ""] and d.role or nil, class = type(d.class) == "string" and d.class or nil,
                name = who:match("^([^-]+)") or who, ts = at, q = status ~= "no" and math.min(tonumber(d.q) or at, at) or nil,
                late = had and had.late or nil, by = (sender or ""):match("^([^-]+)") or sender }, had and had.also, had and had.key, had and had.first, d.j)
            if k == keyOf(GuildOS.Compat.PlayerName()) then
                local by, title, job = e.rsvps[k].by or "?", tostring(e.title or "a raid"), e.rsvps[k].job
                if job and job ~= (had and had.job) then GuildOS:Print(string.format("%s gave you a job for %s: %s.", by, title, Calendar.JOBS[job]))
                elseif not had or had.status ~= status or had.role ~= e.rsvps[k].role then
                    GuildOS:Print(string.format(status == "yes" and "%s put you on the list for %s." or status == "wait" and "%s put you on standby for %s."
                        or "%s took you off the list for %s.", by, title))
                end
            end
            self:Refresh()
        end
        return
    end
    -- A creator who is not an officer passed the wire for their own events only (issue #283).
    if rankedAct(env.act) and not GuildOS:IsOfficerByName(sender) then
        local id = type(d) == "table" and (d.id or (type(d.event) == "table" and d.event.id))
        local existing = id and (self:GetEvents()[id] or (d.series and self:AnyOfSeries(id))) or nil
        local incoming = type(d) == "table" and d.event or nil
        if not Calendar.MayWriteRemote(existing, incoming, sender, false) then return end
        -- And only a kind the officers opened to them (#308), unless the event is one this client holds
        -- already and keeps its kind: editing, rescheduling, ending, cancelling or deleting it stays theirs.
        local keeps = type(existing) == "table" and type(incoming) == "table"
            and normalizeKind(existing.kind) == normalizeKind(incoming.kind)
        if type(incoming) == "table" and not keeps and not Calendar.AllianceWrite(existing, incoming, sender)
            and not self:KindOpenToMembers(incoming.kind) then return end
    end
    if (env.act == "create" or env.act == "update") and d and d.event then
        local e = d.event
        local existing = self:GetEvents()[e.id]
        -- #267: a client before this edits a date without its rule: the date keeps the rule it had.
        local had = existing and cleanSeries(existing.series)
        if e.series == nil and had and type(e.id) == "string" and e.id:sub(1, #had.id + 1) == had.id .. ":" then
            e.series = existing.series
        end
        local series = cleanSeries(e.series)
        -- A new date of a series this client knows is ended: a stale officer filled it in. Dropped.
        local ended = series and not existing and self:IsSeriesEnded(series.id)
        if not ended and not self:IsDeleted(e.id) and GuildOS.SyncService:ShouldApply("event", e.id, env.rev) then
            e.rsvps    = (existing and existing.rsvps) or {}
            e.lock, e.recap, e.rate = existing and existing.lock or nil, existing and existing.recap or nil, existing and existing.rate or nil
            -- A current client's copy says whether it is canceled (cx); an older one's says nothing.
            if e.cx ~= nil then e.canceled = e.cx == true else e.canceled = (existing and existing.canceled) or false end
            e.cx = nil
            e.shareAlliance = e.shareAlliance and true or false
            e.allianceOnly = (e.shareAlliance and e.allianceOnly == true) or false
            -- A current client's extras are cleaned as they arrive; an older one's edit carries none,
            -- and keeps what the event had.
            if e.xv then
                setExtra(e, e)
            else
                for _, k in ipairs(EXTRA_KEYS) do e[k] = existing and existing[k] or nil end
            end
            if self:IsWebEvent(e) then
                -- Forward only here too: an officer's old inbox, or an edit from a client before
                -- this one that sends no list, does not take back what the guild already has.
                local at = math.min(tonumber(e.signupsAt) or 0, GetServerTime())
                if existing and existing.signups and (existing.signupsAt or 0) > at then
                    e.signups, e.signupsAt = existing.signups, existing.signupsAt
                else
                    e.signups, e.signupsAt = cleanWebSignups(e.signups), at
                end
                -- What it was put in the game's calendar as (#263): the newer answer wins, held to now
                -- like the list, and an update that carries none (a client before this) takes nothing back.
                local gameAt = tonumber(e.gameAt)
                if gameAt then gameAt = math.min(gameAt, GetServerTime()) end
                if gameAt and (not existing or (tonumber(existing.gameAt) or 0) <= gameAt) then
                    e.game, e.gameAt = cleanGame(e.game), gameAt
                else
                    e.game, e.gameAt = existing and existing.game, existing and existing.gameAt
                end
                e.clock = cleanClock(e.clock)
            else
                e.signups, e.signupsAt = nil, nil
                e.game, e.gameAt, e.clock = nil, nil, nil
            end
            e.series = cleanSeries(e.series)   -- #267: the rule of a repeating event, checked
            self:GetEvents()[e.id] = e
            GuildOS.SyncService:SetRevision("event", e.id, env.rev)
            self:Refresh()
        end
    elseif env.act == "delete" and d and d.id then
        if GuildOS.SyncService:ShouldApply("event", d.id, env.rev) then
            -- #267: the end of a whole series, kept so no date of it is filled in or taken in again.
            if d.series then self:EndedSeries()[d.id] = GetServerTime() end
            self:GetEvents()[d.id] = nil
            self:Tombstones()[d.id] = GetServerTime()
            GuildOS.SyncService:SetRevision("event", d.id, env.rev)
            self:Refresh()
        end
    elseif env.act == "cancel" and d and d.id then
        if GuildOS.SyncService:ShouldApply("event", d.id, env.rev) then
            local e = self:GetEvents()[d.id]
            if e then e.canceled = true end
            GuildOS.SyncService:SetRevision("event", d.id, env.rev)
            self:Refresh()
        end
    elseif env.act == "allyRsvp" and d and d.id and d.key then
        -- Officer-gated by SyncService (allyRsvp is not a MEMBER_ACTION), so
        -- only an officer can seat an allied player. Clears the same pending
        -- entry on every other officer's queue.
        local e = self:GetEvents()[d.id]
        if e and not e.canceled then
            e.rsvps = e.rsvps or {}
            e.rsvps[d.key] = {
                status = "yes", role = d.role, class = d.class,
                name = d.name, guild = d.guild, ally = true, ts = GetServerTime(),
            }
            if e.allyPending then e.allyPending[d.key] = nil end
            self:Refresh()
        end
    elseif env.act == "allyDecline" and d and d.id and d.key then
        local e = self:GetEvents()[d.id]
        if e and e.allyPending then
            e.allyPending[d.key] = nil
            self:Refresh()
        end
    elseif env.act == "rsvp" and d and d.id and d.status then
        local e = self:GetEvents()[d.id]
        if e and not e.canceled then
            e.rsvps = e.rsvps or {}
            local at = tonumber(d.at)
            at = (at and at > 0) and math.min(at, GetServerTime()) or GetServerTime()
            local k = keyOf(sender)
            local had = e.rsvps[k]
            if not (had and (tonumber(had.ts) or 0) > at) then
                e.rsvps[k] = carry(had, rest({
                    status = d.status, role = d.role, class = d.class,
                    name = (sender or ""):match("^([^-]+)") or sender, ts = at,
                    q = tonumber(d.q) and math.min(tonumber(d.q), at) or nil, late = d.late == true or nil,
                }, d.a, d.k, d.f))
            end
            self:Refresh()
        end
    end
end

function Calendar:Refresh()
    if self.uiRefresh then GuildOS:SafeCall(self.uiRefresh) end
    if GuildOS.RaidNight then GuildOS:SafeCall(GuildOS.RaidNight.Changed, GuildOS.RaidNight) end
end

----------------------------------------------------------------------
-- Cross-guild signups (alliance)
--
-- Policy chosen in the design round: an allied player signs up freely and lands
-- in a PENDING queue that an officer of the owning guild approves one by one.
--
-- WHERE THE QUEUE LIVES: only on the ambassador clients of the owning guild.
-- The signer whispers the ambassadors it can see online, so the request only
-- ever reaches officers and its author is the unforgeable envelope sender. That
-- is simpler and tighter than fanning unapproved requests through the guild
-- channel, where any guildmate could have forged one. The cost is that a
-- request needs at least one ambassador online, which the UI says plainly.
--
-- Approval publishes "allyRsvp", an OFFICER action (SyncService gates it), so
-- the accepted signup reaches every guildmate and clears the other officers'
-- queues.
----------------------------------------------------------------------
Calendar.ALLY_NOTE_MAX = 60
Calendar.ALLY_MAX_PENDING = 30
-- Confirmed signup names shipped per event. A raid is 40, and the payload is
-- names * events, so this is the knob that keeps the events domain small.
Calendar.ALLY_NAME_CAP = 40

-- Pure. Can this event still take an alliance signup right now?
-- Returns "ok" | "gone" | "canceled" | "past" | "full".
function Calendar._AllianceSlotDecision(event, yesCount, now)
    if type(event) ~= "table" then
        return "gone"
    end
    if event.canceled then
        return "canceled"
    end
    if (tonumber(event.when) or 0) <= (tonumber(now) or 0) then
        return "past"
    end
    local cap = tonumber(event.size) or GuildOS.Client.defaultRaidSize
    if cap > 0 and (tonumber(yesCount) or 0) >= cap then
        return "full"
    end
    return "ok"
end

-- Compact upcoming-events snapshot for the alliance `events` domain. Past and
-- canceled events are dropped, so the payload shrinks on its own over time.
-- Sorted by id so the change fingerprint is stable.
function Calendar._BuildAllianceEvents(events, now, cap)
    local out = {}
    if type(events) ~= "table" then
        return out
    end
    cap = tonumber(cap) or 50
    local ids = {}
    for id, e in pairs(events) do
        -- The whole point of the flag: an unshared event never leaves the
        -- guild, so it is filtered HERE, at the only place that builds the
        -- outbound payload, rather than anywhere it could be forgotten.
        if type(id) == "string" and type(e) == "table" and not e.canceled
            and e.shareAlliance
            and (tonumber(e.when) or 0) > (tonumber(now) or 0) then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        if #out >= cap then
            break
        end
        local e = events[id]
        local yes = 0
        -- Names of the confirmed signups, sorted, capped. These are what makes
        -- cross-guild conflict detection able to say "and 4 of these people are
        -- signed to both", instead of only "these two raids collide in time".
        -- Guild rosters are public in-game, so this exposes nothing new.
        local names = {}
        for _, r in pairs(e.rsvps or {}) do
            if r.status == "yes" then
                yes = yes + 1
                if r.name then
                    names[#names + 1] = r.name
                end
            end
        end
        table.sort(names)
        while #names > Calendar.ALLY_NAME_CAP do
            table.remove(names)
        end
        out[#out + 1] = {
            id = id, title = e.title, when = e.when, size = e.size,
            kind = e.kind, note = e.note, author = e.author, yes = yes, names = names,
        }
    end
    return out
end

-- This guild's own events shared to the alliance, live now or still running, in the shape the Events
-- tab reads: the seats taken and the requests waiting for an answer.
function Calendar:OwnAllianceEvents()
    local out = {}
    local ally = GuildOS.Alliance
    local mine = ally and ally:MyGuildName()
    if not mine then
        return out
    end
    local now = GetServerTime()
    for _, e in pairs(self:GetEvents()) do
        if type(e) == "table" and e.shareAlliance and not e.canceled and not self:IsWebEvent(e)
            and (tonumber(e.when) or 0) + 4 * 3600 > now then
            local pending = {}
            for key, p in pairs(e.allyPending or {}) do
                pending[#pending + 1] = { key = key, name = p.name, role = p.role, guild = p.guild }
            end
            table.sort(pending, function(a, b) return tostring(a.name) < tostring(b.name) end)
            out[#out + 1] = {
                id = e.id, title = e.title, when = e.when, size = e.size, kind = e.kind, note = e.note,
                yes = self:GetComposition(e).yes, guild = mine, own = true, pending = pending, allianceOnly = e.allianceOnly,
            }
        end
    end
    table.sort(out, function(a, b) return (a.when or 0) < (b.when or 0) end)
    return out
end

-- Upcoming events published by ALLIED guilds, soonest first.
function Calendar:AllianceEvents()
    local sync, ally = GuildOS.AllianceSync, GuildOS.Alliance
    local pact = ally and ally:Get()
    local out = {}
    if not sync or not pact then
        return out
    end
    local mine = ally:MyGuildName()
    local now = GetServerTime()
    for guildName in pairs(pact.guilds) do
        if guildName ~= mine and not ally:IsBlocked(guildName) then
            local entry = sync:Remote(guildName, "events")
            if entry and type(entry.data) == "table" then
                for _, e in ipairs(entry.data) do
                    if (tonumber(e.when) or 0) > now then
                        out[#out + 1] = {
                            id = e.id, title = e.title, when = e.when, size = e.size,
                            kind = e.kind, note = e.note, yes = e.yes,
                            names = e.names, guild = guildName,
                        }
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.when or 0) ~= (b.when or 0) then return (a.when or 0) < (b.when or 0) end
        return tostring(a.id) < tostring(b.id)
    end)
    return out
end

----------------------------------------------------------------------
-- Conflict detection
--
-- With seven guilds the hard part is not sharing calendars, it is noticing
-- that two raids collide AND that the same people signed up for both. This is
-- pure computation over data already synced: no new domain, no new traffic.
----------------------------------------------------------------------
Calendar.CONFLICT_WINDOW = 2 * 3600   -- events starting within 2h of each other

-- Pure. `mine` and `theirs` are arrays of { id, title, when, guild, names },
-- where `names` is the array of short names signed up "yes". Returns one row
-- per colliding pair, worst overlap first.
function Calendar._FindConflicts(mine, theirs, window)
    local out = {}
    if type(mine) ~= "table" or type(theirs) ~= "table" then
        return out
    end
    window = tonumber(window) or Calendar.CONFLICT_WINDOW

    for _, a in ipairs(mine) do
        for _, b in ipairs(theirs) do
            local gap = math.abs((tonumber(a.when) or 0) - (tonumber(b.when) or 0))
            if gap <= window then
                local inB = {}
                for _, n in ipairs(b.names or {}) do
                    inB[tostring(n):lower()] = n
                end
                local shared = {}
                for _, n in ipairs(a.names or {}) do
                    if inB[tostring(n):lower()] then
                        shared[#shared + 1] = n
                    end
                end
                table.sort(shared)
                out[#out + 1] = {
                    mine = a, theirs = b, gap = gap,
                    shared = shared, sharedCount = #shared,
                }
            end
        end
    end

    -- Most people double-booked first; then the tightest collision; then a
    -- stable id tie-break so the list never reshuffles between repaints.
    table.sort(out, function(x, y)
        if x.sharedCount ~= y.sharedCount then return x.sharedCount > y.sharedCount end
        if x.gap ~= y.gap then return x.gap < y.gap end
        return tostring(x.mine.id) .. tostring(x.theirs.id)
             < tostring(y.mine.id) .. tostring(y.theirs.id)
    end)
    return out
end

-- Announce collisions that are NEW to this session, so an allied guild
-- scheduling on top of us surfaces the moment their snapshot lands instead of
-- waiting for somebody to open the panel. Session-scoped on purpose: repeating
-- the same warning on every login would train people to ignore it.
Calendar._seenConflicts = {}

function Calendar:_AnnounceNewConflicts()
    local chat = GuildOS.AllianceChat
    if not chat then
        return
    end
    for _, c in ipairs(self:AllianceConflicts()) do
        local key = tostring(c.mine.id) .. "|" .. tostring(c.theirs.id)
        if not Calendar._seenConflicts[key] then
            Calendar._seenConflicts[key] = true
            local text
            if c.sharedCount > 0 then
                text = string.format(L["Conflict: your %s clashes with %s of %s, %d signed to both"],
                    c.mine.title or "?", c.theirs.title or "?", c.theirs.guild or "?", c.sharedCount)
            else
                text = string.format(L["Conflict: your %s clashes with %s of %s"],
                    c.mine.title or "?", c.theirs.title or "?", c.theirs.guild or "?")
            end
            chat:AddSystem(text, "warn")
        end
    end
end

-- Live wrapper: our upcoming events against every allied guild's.
function Calendar:AllianceConflicts()
    local ally = GuildOS.Alliance
    if not ally or not ally:Get() then
        return {}
    end
    local now = GetServerTime()
    local mine = {}
    for _, e in ipairs(self:GetUpcoming()) do
        if not e.canceled and (tonumber(e.when) or 0) > now then
            local names = {}
            for _, r in pairs(e.rsvps or {}) do
                if r.status == "yes" and r.name then
                    names[#names + 1] = r.name
                end
            end
            mine[#mine + 1] = { id = e.id, title = e.title, when = e.when, names = names }
        end
    end
    local theirs = {}
    for _, e in ipairs(self:AllianceEvents()) do
        theirs[#theirs + 1] = {
            id = e.id, title = e.title, when = e.when, guild = e.guild,
            names = e.names or {},
        }
    end
    return Calendar._FindConflicts(mine, theirs, Calendar.CONFLICT_WINDOW)
end

function Calendar:AlliancePending(e)
    local out = {}
    for key, p in pairs((e and e.allyPending) or {}) do
        out[#out + 1] = {
            key = key, name = p.name, guild = p.guild, role = p.role,
            note = p.note, class = p.class, level = p.level, ts = p.ts,
        }
    end
    table.sort(out, function(a, b) return (a.ts or 0) < (b.ts or 0) end)
    return out
end

----------------------------------------------------------------------
-- Signer side
----------------------------------------------------------------------
function Calendar:RequestAllianceSlot(eventId, guildName, role, note)
    local ally = GuildOS.Alliance
    if not ally or not ally:Get() then
        return false, L["This guild is not in an alliance yet."]
    end
    if not eventId or not guildName then
        return false, L["Pick an alliance event first."]
    end
    local sent = ally:SendToAmbassadors(guildName, "EVT", {
        kind    = "signup",
        eventId = eventId,
        role    = (role == "TANK" or role == "HEALER" or role == "DPS") and role or "DPS",
        note    = GuildOS:SanitizeUserText(note, Calendar.ALLY_NOTE_MAX),
    })
    if sent == 0 then
        return false, L["No officer of that guild is online right now. Try the alliance channel."]
    end
    -- A request that gets no answer used to vanish without a word. Remember it, and say so if nothing
    -- comes back in three minutes (an answer, yes or no, clears it in _ReceiveSignupResult).
    Calendar._asked = Calendar._asked or {}
    local token = GetServerTime()
    Calendar._asked[eventId] = { guild = guildName, at = token }
    GuildOS.Compat.After(180, function()
        local a = Calendar._asked and Calendar._asked[eventId]
        if a and a.at == token then
            Calendar._asked[eventId] = nil
            GuildOS:Print(string.format(L["No answer yet from %s to your slot request. Their officers may be away: try the alliance chat, or ask again later."], guildName))
        end
    end)
    return true
end

----------------------------------------------------------------------
-- Receiving side (the ChehulAlly "EVT" op)
----------------------------------------------------------------------
function Calendar:OnAllianceEvent(data, sender, senderGuild)
    if type(data) ~= "table" then
        return
    end
    if data.kind == "signup" then
        self:_ReceiveSignup(data, sender, senderGuild)
    elseif data.kind == "result" then
        self:_ReceiveSignupResult(data, senderGuild)
    end
end

local function allyKey(name)
    local short = (name or ""):match("^([^-]+)") or name
    return "ally:" .. tostring(short)
end

function Calendar:_ReceiveSignup(data, sender, senderGuild)
    local ally = GuildOS.Alliance
    local e = self:GetEvents()[data.eventId or ""]
    -- An ally could hold a snapshot from before the event was un-shared, so
    -- refuse here too rather than trusting that they cannot see it.
    if e and not e.shareAlliance then
        ally:Send("EVT", { kind = "result", eventId = data.eventId, ok = false, why = "gone" }, sender)
        return
    end
    local comp = e and self:GetComposition(e)
    local decision = Calendar._AllianceSlotDecision(e, comp and comp.yes, GetServerTime())
    if decision ~= "ok" then
        ally:Send("EVT", { kind = "result", eventId = data.eventId, ok = false, why = decision }, sender)
        return
    end

    e.allyPending = e.allyPending or {}
    local count = 0
    for _ in pairs(e.allyPending) do count = count + 1 end
    if count >= Calendar.ALLY_MAX_PENDING and not e.allyPending[allyKey(sender)] then
        ally:Send("EVT", { kind = "result", eventId = data.eventId, ok = false, why = "full" }, sender)
        return
    end

    -- Class and level come from the synced allied roster, never from the
    -- payload, exactly like the guild map takes class from the roster.
    local class, level
    local sync = GuildOS.AllianceSync
    local snap = sync and sync:Remote(senderGuild, "roster")
    local short = (sender or ""):match("^([^-]+)") or sender
    if snap and type(snap.data) == "table" then
        for _, row in ipairs(snap.data) do
            if row.n == short then
                class, level = row.c, row.l
                break
            end
        end
    end

    e.allyPending[allyKey(sender)] = {
        name  = short,
        guild = senderGuild,
        role  = (data.role == "TANK" or data.role == "HEALER" or data.role == "DPS") and data.role or "DPS",
        note  = GuildOS:SanitizeUserText(data.note, Calendar.ALLY_NOTE_MAX),
        class = class,
        level = level,
        ts    = GetServerTime(),
    }
    GuildOS:Print(string.format(L["%s of %s wants a slot in %s."], short, senderGuild, e.title or "?"))
    if GuildOS.AllianceChat then
        GuildOS.AllianceChat:AddSystem(
            string.format(L["%s of %s wants a slot in %s."], short, senderGuild, e.title or "?"), "warn")
    end
    self:Refresh()
end

function Calendar:_ReceiveSignupResult(data, senderGuild)
    if Calendar._asked then Calendar._asked[data.eventId or ""] = nil end   -- answered, so no reminder
    local why = data.why
    if data.ok then
        GuildOS:Print(string.format(L["%s approved your slot request."], senderGuild or "?"))
    elseif why == "full" then
        GuildOS:Print(L["That event filled up before your request arrived."])
    elseif why == "past" or why == "gone" or why == "canceled" then
        GuildOS:Print(L["That event is no longer open."])
    else
        GuildOS:Print(string.format(L["%s declined your slot request."], senderGuild or "?"))
    end
    self:Refresh()
end

----------------------------------------------------------------------
-- Officer decisions
----------------------------------------------------------------------
function Calendar:ApproveAlliance(eventId, key)
    if not self:CanAnswerAlliance() then
        return false, L["Only an alliance ambassador can do that."]
    end
    local e = self:GetEvents()[eventId or ""]
    local p = e and e.allyPending and e.allyPending[key or ""]
    if not p then
        return false
    end
    local comp = self:GetComposition(e)
    if Calendar._AllianceSlotDecision(e, comp.yes, GetServerTime()) ~= "ok" then
        return self:DeclineAlliance(eventId, key, "full")
    end

    e.rsvps = e.rsvps or {}
    e.rsvps[key] = {
        status = "yes", role = p.role, class = p.class,
        name = p.name, guild = p.guild, ally = true, ts = GetServerTime(),
    }
    e.allyPending[key] = nil

    if GuildOS.SyncService then
        GuildOS.SyncService:Publish("event", "allyRsvp", {
            id = eventId, key = key, name = p.name, guild = p.guild,
            role = p.role, class = p.class,
        })
    end
    local ally = GuildOS.Alliance
    if ally then
        ally:SendToAmbassadors(p.guild, "EVT", { kind = "result", eventId = eventId, ok = true })
        ally:Send("EVT", { kind = "result", eventId = eventId, ok = true }, p.name)
    end
    self:Refresh()
    return true
end

function Calendar:DeclineAlliance(eventId, key, why)
    if not self:CanAnswerAlliance() then
        return false, L["Only an alliance ambassador can do that."]
    end
    local e = self:GetEvents()[eventId or ""]
    local p = e and e.allyPending and e.allyPending[key or ""]
    if not p then
        return false
    end
    e.allyPending[key] = nil
    if GuildOS.SyncService then
        GuildOS.SyncService:Publish("event", "allyDecline", { id = eventId, key = key })
    end
    local ally = GuildOS.Alliance
    if ally then
        ally:Send("EVT", { kind = "result", eventId = eventId, ok = false, why = why }, p.name)
    end
    self:Refresh()
    return true
end
