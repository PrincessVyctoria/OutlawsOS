----------------------------------------------------------------------
-- OutlawOS - Staff Kit (2.46.00): what leadership needs in one place. Inner Circle > People > Staff Kit, or
-- /outlawos staff for leaders who have no Inner Circle.
--   * How-to: each staff job, step by step, with a button to the page it is done on.
--   * First week: a checklist for a new leader, by role.
--   * Events: how well each kind of event is attended, and which raid nights fill best.
--   * Gold (officers): the month's prize budget, gold in and out, what is owed, and withdrawals worth a look.
--   * One member's history on one page (officers).
-- Everything is worked out when its page is opened, from what this client already holds. The drawing is in
-- UI/StaffKitPanel.lua.
----------------------------------------------------------------------
local K = {}
GuildOS.StaffKit = K

local DAY = 86400
local function now() return GetServerTime() end
local function short(n) return type(n) == "string" and (n:match("^([^%-]+)") or n) or nil end
local function eko() return GuildOS.EKO end
function K:Can() return GuildOS:InEKO() and GuildOS:MyLeaderRole() ~= nil end
local function store()
    local db = GuildOS.db
    db.staffKit = db.staffKit or {}
    return db.staffKit
end
local function try(what, fn, ...)
    local ok, a, b = pcall(fn, ...)
    if not ok then GuildOS:RecordError("staff kit, " .. what .. ": " .. tostring(a)) return nil end
    return a, b
end
local function gold(c) return GuildOS.Toolkit.MoneyText(math.floor((c or 0) + 0.5)) end
K.Gold = gold

----------------------------------------------------------------------
-- How-to. { title, roles (nil: officers), { step, ... }, tab, sub }
----------------------------------------------------------------------
local ALL = { ["Officer"] = true, ["Raid Leader"] = true, ["Event Organizer"] = true, ["Recruiter"] = true }
local RL, EO, RC = { ["Officer"] = true, ["Raid Leader"] = true }, { ["Officer"] = true, ["Event Organizer"] = true }, { ["Officer"] = true, ["Recruiter"] = true }
K.GUIDES = {
    { "Promote a Recruit", nil, { "Open Ready for Review. It lists who meets the rules and says what the others still need.",
        "Click a name and check the card: OutlawOS installed, in the Discord, seen in the last two days, three levels gained.",
        "Press Promote. If the game asks, confirm it in its own guild window.", "Say congratulations in guild chat." }, "management", "ready" },
    { "Decide a trial", nil, { "Open Trials and look at the ones marked Ready to review.", "Read the notes, and ask the sponsor if you are unsure.",
        "Approve it, give it more days, or end it. Write one line about why, so the next officer knows." }, "recruitment", "trials" },
    { "Look after inactive members", nil, { "Open Inactive. Members on time away are marked: leave them be.",
        "Whisper or mail anyone you know before their time runs out.", "Remove only who is past the limit and gave no notice.", "Not sure? Ask the Guild Master first." }, "management", "tk:inactive" },
    { "Give a strike", nil, { "Talk to the member first. Most things end there.", "Open the Outlaw Desk and find Strikes.",
        "Type the name, pick verbal, written or removal, and write what happened in one sentence.",
        "Removing someone on the spot is only for slurs and harassment. Everything else goes to the Guild Master or Co-GM." }, "management", "desk" },
    { "Handle a member report", nil, { "Open Member Reports and read all of it.", "Hear both sides, one at a time, in whispers.",
        "Mark the report handled or dismissed. The member is told, not what you decided about the other person.", "Keep it between staff." }, "management", "reports" },
    { "Read time-away requests", nil, { "Open Leave Reports.", "Requests are always approved. Mark it as seen so the next officer does not have to.",
        "The member is left out of the inactive list until they are back." }, "management", "leave" },
    { "Post Location of the Week", EO, { "Take the three pictures and write the riddles before Friday.", "Open Wanted and press Edit Spots & Prizes.",
        "Fill in each spot and its three prizes, then save. Everyone sees it.", "Copy the post for Discord." }, "guild", "wanted" },
    { "Pay out prizes", nil, { "Open Gold here in the Staff Kit: Still to pay lists everyone who is owed.", "Take the gold from the guild bank and mail or trade it.",
        "Press Mark paid on that line. It counts everywhere else too.", "Mark it at once, so nobody is paid twice." }, "staffkit", "gold" },
    { "Draw the raffle", nil, { "Check that Sunday's clears are all in.", "Open the Raffle and press Draw. The game rolls for each place.",
        "Copy the winners for Discord.", "Mail the prizes and mark each one paid." }, "guild", "raffle" },
    { "Run a movie night", EO, { "Open Movies. The Officer Tools at the bottom do the setting up: date, genre, vote, calendar event.",
        "Start the vote a few days before and end it on the day.", "Copy the Discord post.", "Afterwards press Mark watched, so it goes on the list." }, "guild", "movies" },
    { "Make an event", ALL, { "Open the Calendar and click the day.", "Set the time, the length and the kind. The length is how OutlawOS warns about clashes.",
        "Say what to bring and who it is for.", "Share the reminder in guild chat when OutlawOS offers it." }, "calendar" },
    { "Run a raid", RL, { "Make it on the Calendar as a Raid, with the spots for each role.", "Open Raid Night to see who is in and what is missing.",
        "Click a name to change a role or give a job. Someone who cannot use OutlawOS can sign up on Discord: Add by Name > From Discord.",
        "Half an hour before, press Invite All.", "The report fills itself in after the last kill." }, "raids", "raidnight" },
    { "Build a raid core", RL, { "Open Cores and make the team, or pick the one with open slots.", "Add people from the suggestions, or from their card with Add to core.",
        "Check that each night has enough Tanks and Healers.", "Tell them the days and times. Everyone sees the change." }, "raids", "cores" },
    { "Fix a clash between two events", ALL, { "OutlawOS warns when a new event overlaps another. Go back, and look at the day on the Calendar.",
        "Talk to whoever made the other one before moving anything.", "Move the smaller event, and post the new time on Discord." }, "calendar" },
    { "Look after somebody you recruited", RC, { "Open Trials and Claim them, so staff know they are yours.", "Whisper them on the next day: did they find a group, do they need anything?",
        "Point them to Mentorship if they are new to the game.", "Tell an officer when they are ready for Outlaw." }, "recruitment", "trials" },
    { "Bring in a new member", RC, { "Whisper them back within a few minutes. Quick answers matter more than long ones.", "Tell them about our events, then invite them.",
        "Give them the Discord link and ask them to register there once they are in the guild.", "Check on them the next day, and after a week." }, "recruitment", "recruiting" },
    { "Set up a Mentor", nil, { "Open Mentorship > Pairings.", "Pick someone waiting and a Mentor with a free slot who plays at the same hours.", "Assign them. Both are told." }, "mentorship" },
    { "Bring back lost data", nil, { "Open Health in the Toolkit. It keeps daily snapshots of the guild's data.", "Pick the last day it was right.",
        "Restore it, and tell the other officers, as it goes out to them too." }, "management", "tk:health" },
}
function K:Guides(role)
    local out = {}
    for _, g in ipairs(self.GUIDES) do if role == "Officer" or (g[2] and g[2][role]) then out[#out + 1] = g end end
    return out
end

----------------------------------------------------------------------
-- First week
----------------------------------------------------------------------
-- { key, text, roles, how-to title, tab, sub, done() when OutlawOS can tell by itself }
local function me() return short(GuildOS.Compat.PlayerName()) end
local function mine(list, field, from) for _, x in pairs(list or {}) do if type(x) == "table" and short(x[field]) == me() and (tonumber(x.timestamp or x.createdAt or x.resolvedDate) or 0) >= from then return true end end end
K.WEEK = {
    { "oath", "Read your role in #the-oath on Discord and sign it", ALL },
    { "res", "Read #staff-resources on Discord", ALL },
    { "hello", "Say hello in the staff channel", ALL },
    { "tour", "Take the tour of your role", ALL, "tour", nil, nil, function(_, role) return GuildOSDB.roleToursSeen and GuildOSDB.roleToursSeen[role] end },
    { "howto", "Read two of the how-tos", ALL, "howto" },
    { "note", "Leave a note on a member's card", { ["Officer"] = true }, nil, "roster", nil, function(from)
        for _, rec in pairs(GuildOS.db.officerNotes or {}) do if type(rec) == "table" and mine(rec.notes, "author", from) then return true end end end },
    { "trial", "Decide a trial together with another officer", { ["Officer"] = true }, nil, "recruitment", "trials", function(from) return mine(GuildOS.db.trials, "resolvedBy", from) end },
    { "group", "Run a dungeon with a Recruit", ALL, nil, "groups" },
    { "raid", "Watch or help run one raid from start to finish", { ["Raid Leader"] = true }, nil, "raids", "raidnight" },
    { "rroster", "Look through the raiders and cores", { ["Raid Leader"] = true }, nil, "raids", "cores" },
    { "event", "Put your first event on the Calendar", { ["Raid Leader"] = true, ["Event Organizer"] = true }, nil, "calendar", nil,
        function(from) return mine(GuildOS.Calendar and GuildOS.Calendar:GetEvents(), "author", from) end },
    { "help", "Help at an event somebody else runs", { ["Event Organizer"] = true }, nil, "calendar" },
    { "recruit", "Bring in your first new member", { ["Recruiter"] = true }, nil, "recruitment", "recruiting", function(from)
        for _, e in ipairs(GuildOS.db.rosterLog and GuildOS.db.rosterLog.events or {}) do if e.action == "join" and short(e.author) == me() and (e.timestamp or 0) >= from then return true end end end },
    { "check", "Check on somebody you brought in", { ["Recruiter"] = true }, nil, "recruitment", "trials" },
    { "talk", "Tell the Guild Master how the week went", ALL },
}
function K:Week(role)
    local s = store()
    local w = s.week
    if not w or w.role ~= role then return nil end
    local out, done = {}, 0
    for _, t in ipairs(self.WEEK) do
        if t[3][role] then
            local auto = t[7] and try("first week", t[7], w.at, role) and true or false
            local ok = w.done[t[1]] or auto
            if ok then done = done + 1 end
            out[#out + 1] = { t = t, done = ok and true or false, auto = auto }
        end
    end
    return out, done, w.at
end
function K:StartWeek(role, at) store().week = { role = role, at = at or now(), done = {} } end
function K:Tick(key, on) local w = store().week; if w then w.done[key] = on or nil end end

-- A new leader gets the checklist once. One who already led when this version came does not, unless the promotion is
-- at most two weeks old.
function K:NoticeRole()
    local role, s = GuildOS:MyLeaderRole(), store()
    if s.role == role then return end
    local first = s.role == nil and not s.looked
    s.role, s.looked = role, true
    if not role then return end
    local at = now()
    if first then
        at = nil
        for _, e in ipairs(GuildOS.db.rosterLog and GuildOS.db.rosterLog.events or {}) do
            if e.action == "promote" and short(e.target) == me() and (e.timestamp or 0) > now() - 14 * DAY then at = math.max(at or 0, e.timestamp) end
        end
        if not at then return end
    end
    self:StartWeek(role, at)
    GuildOS:Print(string.format("|cffffd070Welcome to staff!|r Your first-week checklist as %s is ready: type /outlawos staff.", role))
end

----------------------------------------------------------------------
-- Leaders who have gone quiet, for the Guild Master: once for each, when a week is up
----------------------------------------------------------------------
K.QUIET = 7
function K:QuietLeaders()
    local E, out = eko(), {}
    if not (E and E.ActiveLeaders) then return out end
    local roster = E:Roster()
    for _, l in ipairs(E:ActiveLeaders(roster)) do
        local m = roster[l.name]
        if m and l.name ~= me() then
            -- Any of their characters counts.
            local off, on = m.hoursOff or 0, m.online
            for _, k in ipairs(GuildOS:GetLinkedChars(GuildOS:KeyOfRosterName(m.full or l.name)) or {}) do
                local a = roster[short(k)]
                if a then on = on or a.online; off = math.min(off, a.hoursOff or 0) end
            end
            if not on and off >= self.QUIET * 24 and not (GuildOS.Leave and GuildOS.Leave.Of(l.name)) then out[#out + 1] = { name = l.name, role = l.role, days = math.floor(off / 24) } end
        end
    end
    table.sort(out, function(a, b) if a.days ~= b.days then return a.days > b.days end return a.name < b.name end)
    return out
end
function K:TellQuiet()
    local E = eko()
    if not (E and E.IsGMAccount and E.IsGMAccount()) then return end
    local s, list = store(), self:QuietLeaders()
    local told, new = s.quiet or {}, {}
    s.quiet = {}
    for _, l in ipairs(list) do
        if not told[l.name] then new[#new + 1] = string.format("%s (%s, %d days)", l.name, l.role or "leader", l.days) end
        s.quiet[l.name] = true
    end
    if #new > 0 then GuildOS:Print("|cffffb347Quiet for a week or more, with no time away:|r " .. table.concat(new, ", ") .. ".") end
end

----------------------------------------------------------------------
-- Events: how each kind does, and the raid nights
----------------------------------------------------------------------
K.EVENT_DAYS = 90
local WORDS = { SOCIAL = "Social events", DUNGEON = "Dungeon runs", PVP = "PvP", FARM = "Farming", OTHER = "Other events" }
local function kindOf(e)
    if GuildOS.Calendar.IsRaid(e) then return "Raids" end
    if tostring(e.title or ""):lower():find("movie night", 1, true) then return "Movie nights" end
    return WORDS[e.kind] or "Other events"
end
-- kinds: { name, n, yes (average), most, best (title), came (average, raids with a report) }; nights: { day 1-7, n, yes, came }.
function K:Events(days)
    local from, t = now() - (days or self.EVENT_DAYS) * DAY, now()
    local kinds, byKind, nights = {}, {}, {}
    local function add(r, yes, came, title)
        r.n, r.sum = r.n + 1, r.sum + yes
        if yes > r.most then r.most, r.best = yes, title end
        if came then r.reports, r.cameSum = r.reports + 1, r.cameSum + came end
    end
    local function new(name) return { name = name, n = 0, sum = 0, most = 0, reports = 0, cameSum = 0 } end
    for _, e in pairs(GuildOS.Calendar:GetEvents()) do
        local when = type(e) == "table" and tonumber(e.when)
        if when and when >= from and when < t and not e.canceled and not e.allianceOnly then
            local yes = 0
            for _, r in pairs(e.rsvps or {}) do if type(r) == "table" and (r.status == "yes" or r.status == "wait") then yes = yes + 1 end end
            local came
            if e.recap and type(e.recap.p) == "string" and e.recap.p ~= "" then came = select(2, e.recap.p:gsub("[^;]+", "")) end
            local k = kindOf(e)
            if not byKind[k] then byKind[k] = new(k); kinds[#kinds + 1] = byKind[k] end
            add(byKind[k], yes, came, e.title)
            if k == "Raids" then
                local d = tonumber(date("%w", when)) + 1
                nights[d] = nights[d] or new(d)
                add(nights[d], yes, came, e.title)
            end
        end
    end
    local list = {}
    for _, r in pairs(nights) do list[#list + 1] = r end
    for _, l in ipairs({ kinds, list }) do
        for _, r in ipairs(l) do r.yes = r.sum / r.n; r.came = r.reports > 0 and r.cameSum / r.reports or nil end
        table.sort(l, function(a, b) if a.yes ~= b.yes then return a.yes > b.yes end if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    end
    return kinds, list
end

----------------------------------------------------------------------
-- Gold (officers). All sums in copper.
----------------------------------------------------------------------
local function monthKey(t) return date("%Y-%m", t) end

-- Prizes given out since `from`, and what is not paid yet: { { at, who, what, g, paid, id } }. `id` is for K:SetPaid.
function K:Prizes(from)
    local out, E = {}, eko()
    local function add(at, who, what, g, paid, id) if g > 0 and (not paid or at >= from) then out[#out + 1] = { at = at, who = who, what = what, g = g, paid = paid and true or false, id = id } end end
    try("raffle prizes", function()
        local r = E:Raffle()
        local function draw(week, winners, paid, at, past)
            for i, w in ipairs(winners or {}) do
                if type(w) == "table" and w.name then add(tonumber(at) or tonumber(week) or 0, w.name, "Raffle", (tonumber(w.prize) or 0) * 10000, type(paid) == "table" and paid[tostring(i)], { "raffle", past and week or false, i }) end
            end
        end
        if #r.winners > 0 then draw(r.week, r.winners, r.paid, r.drawnAt) end
        for _, h in ipairs(r.history) do if not (#r.winners > 0 and h.winners == r.winners) then draw(h.week, h.winners, h.paid, h.drawnAt, true) end end
    end)
    try("location prizes", function()
        local T = GuildOS.Toolkit
        local texts, cur = {}, E:Lotw()
        for w, text in pairs(T:Log().weeks) do texts[tostring(w)] = { w, text } end
        if cur then texts[tostring(cur.week)] = { cur.week, cur.text } end
        for _, x in pairs(texts) do
            for _, e in ipairs(T:EntriesOf(x[1], x[2])) do add(tonumber(x[1]) or now(), e.name, "Location of the Week", T.ParseMoney(e.prize), e.mailed, { "lotw", e.key }) end
        end
    end)
    try("vouchers", function()
        local M = GuildOS.Marks
        for _, v in ipairs(M:Vouchers()) do add(v.at, M:Proper(v.fam), "Crate voucher", (tonumber(v.amt) or 0) * 100, v.paid, { "voucher", v.key }) end
    end)
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.who < b.who end)
    return out
end

-- Officers: a prize from the list above is paid, or (`on` false) was not after all. It is the same mark as on the page the
-- prize belongs to (the Raffle, the Toolkit, Shop > Admin), so it counts everywhere. Returns ok, or false and why.
function K:SetPaid(p, on)
    if not GuildOS:IsOfficer() then return false, "Only officers can do this." end
    local id, cur = p and p.id, nil
    if not id then return false, "This prize can't be marked here." end
    -- as it stands now: another officer may have marked it since the page was drawn
    for _, x in ipairs(self:Prizes(0)) do
        if x.id and x.id[1] == id[1] and x.id[2] == id[2] and x.id[3] == id[3] and x.who == p.who then cur = x end
    end
    if not cur then return false, "That prize isn't on the list any more." end
    if cur.paid == on then return false, on and (p.who .. "'s prize is already marked paid.") or (p.who .. "'s prize isn't marked paid.") end
    local E, ok, why = eko(), false, nil
    if id[1] == "raffle" then
        if id[2] then ok = E:SetPastRafflePaid(id[2], id[3], on) else ok = E:SetRafflePaid(id[3], on) end
    elseif id[1] == "lotw" then ok = GuildOS.Toolkit:SetFlag(id[2], "mailed", on)
    elseif id[1] == "voucher" then ok, why = GuildOS.Marks:PayVoucher(id[2], not on) end
    if not ok then return false, why or "Could not save." end
    return true
end

-- What this week can still cost: the raffle places open now and not drawn, and this week's unclaimed spots.
function K:StillOpen()
    local E, sum = eko(), 0
    try("open raffle", function()
        local r = E:Raffle()
        if #r.winners > 0 then return end
        local entries = E:ParseRaffle(r.text or "")
        local n = type(entries) == "table" and #entries or 0
        for i, p in ipairs(r.prizes) do if n >= (E.RAFFLE_MIN_ENTRANTS[i] or 0) and i <= n then sum = sum + p * 10000 end end
    end)
    try("open spots", function()
        local cur, T = E:Lotw(), GuildOS.Toolkit
        if not cur then return end
        local all, taken = 0, 0
        for _, s in pairs(E:ParseLotw(cur.text)) do if type(s) == "table" and s.prizes then all = all + T.ParseMoney(s.prizes) end end
        for _, e in ipairs(T:EntriesOf(cur.week, cur.text)) do taken = taken + T.ParseMoney(e.prize) end
        sum = sum + math.max(0, all - taken)
    end)
    return sum
end

-- The month's budget: { gold, extra = { { at, g, note, by } } }, shared between officers.
function K:Budget()
    local b = eko():GetShared("prizebudget")
    return type(b) == "table" and b or {}
end
local function saveBudget(change)
    local b, extra = K:Budget(), {}
    local cut = now() - 100 * DAY
    for _, x in ipairs(b.extra or {}) do if (x.at or 0) > cut then extra[#extra + 1] = x end end
    local rec = { gold = b.gold, extra = extra }
    change(rec)
    return eko():SetShared("prizebudget", rec, "NORMAL")
end
function K:SetBudget(copper) return saveBudget(function(b) b.gold = copper > 0 and copper or nil end) end
function K:AddSpent(copper, note)
    if copper <= 0 then return false end
    return saveBudget(function(b)
        table.insert(b.extra, { at = now(), g = copper, note = GuildOS:SanitizeUserText(note or "", 60), by = me() })
        while #b.extra > 60 do table.remove(b.extra, 1) end
    end)
end
function K:DropSpent(at) return saveBudget(function(b) for i = #b.extra, 1, -1 do if b.extra[i].at == at then table.remove(b.extra, i) end end end) end

-- { budget, spent, extra, owed, owedList, open, bank, bankAt }
function K:GoldNow()
    local t = now()
    local d = date("*t", t)
    local from = time({ year = d.year, month = d.month, day = 1, hour = 0 })
    local g = { spent = 0, owed = 0, owedList = {}, extra = {} }
    for _, p in ipairs(self:Prizes(from)) do
        if p.at >= from then g.spent = g.spent + p.g end
        if not p.paid then g.owed = g.owed + p.g; g.owedList[#g.owedList + 1] = p end
    end
    local b = self:Budget()
    g.budget = b.gold
    for _, x in ipairs(b.extra or {}) do if (x.at or 0) >= from then g.spent = g.spent + (x.g or 0); g.extra[#g.extra + 1] = x end end
    g.open = self:StillOpen()
    local s = GuildOS.GuildBank:Store()
    g.bank, g.bankAt = tonumber(s.moneyNow), tonumber(s.moneyTs)
    return g
end

-- The last `n` months from the bank's gold log, newest first: { key, at, inn, out, repair }.
function K:Months(n)
    local by, out = {}, {}
    local s = GuildOS.GuildBank:Store()
    for _, e in ipairs(s.ledger) do
        if e.k == 0 and (e.g or 0) > 0 and e.t then
            local key = monthKey(e.t)
            local r = by[key]
            if not r then r = { key = key, at = e.t, inn = 0, out = 0, repair = 0 }; by[key] = r; out[#out + 1] = r end
            if e.ty == "d" or e.ty == "s" then r.inn = r.inn + e.g else r.out = r.out + e.g; if e.ty == "r" then r.repair = r.repair + e.g end end
        end
    end
    table.sort(out, function(a, b) return a.key > b.key end)
    while #out > n do out[#out] = nil end
    return out, tonumber(s.ledgerSince)
end

-- Withdrawals worth a look. The rules are plain, so a hit is a reason to ask, not proof of anything:
--   gold: 5g or more at once; items: ten or more withdrawals by one person in a day; anything at all in the week before
--   they left the guild. The Guild Master's own are left out. { sig, at, who, why, rank }
K.BIG, K.MANY = 50000, 10
function K:Unusual(days)
    local from, out, okd = now() - days * DAY, {}, store().okd or {}
    local ranks, gm, left = {}, {}, {}
    for i = 1, GetNumGuildMembers() or 0 do
        local full, rank, index = GetGuildRosterInfo(i)
        if full then local s = short(full); ranks[s] = rank; if index == 0 or rank == "GM Alt" then gm[s] = true end end
    end
    for _, e in ipairs(GuildOS.db.rosterLog and GuildOS.db.rosterLog.events or {}) do
        local s = (e.action == "leave" or e.action == "kick") and short(e.target)
        if s and not ranks[s] then left[s] = math.max(left[s] or 0, e.timestamp or 0) end
    end
    local function add(sig, at, who, why) if not okd[sig] then out[#out + 1] = { sig = sig, at = at, who = who, why = why, rank = ranks[who] or "left the guild" } end end
    local perDay = {}
    for _, e in ipairs(GuildOS.GuildBank:Store().ledger) do
        local who = short(e.n)
        if who and (e.t or 0) >= from and (e.ty == "w" or e.ty == "r") and not gm[who] then
            local day = date("%Y%m%d", e.t)
            if e.k == 0 then
                if e.ty == "w" and (e.g or 0) >= self.BIG then add(string.format("g%s%s%d", who, day, e.g), e.t, who, "took " .. gold(e.g) .. " at once") end
            end
            if e.ty == "w" then
                local key = who .. day
                local r = perDay[key]
                if not r then r = { who = who, day = day, at = e.t, n = 0, c = 0, g = 0 }; perDay[key] = r end
                r.at = math.max(r.at, e.t)
                if e.k == 0 then r.g = r.g + (e.g or 0) else r.n, r.c = r.n + 1, r.c + (e.c or 1) end
            end
        end
    end
    for key, r in pairs(perDay) do
        if r.n >= self.MANY then add("i" .. key, r.at, r.who, string.format("took items %d times in one day (%d items)", r.n, r.c)) end
        local gone = left[r.who]
        if gone and gone >= r.at - DAY and gone - r.at < 7 * DAY then
            add("l" .. key, r.at, r.who, string.format("took %s, then left the guild", r.g > 0 and gold(r.g) or r.c .. " item" .. (r.c == 1 and "" or "s")))
        end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.sig < b.sig end)
    return out
end
-- "Looked at": off this officer's list. Kept while the line could still show.
function K:Looked(sig)
    local s, cut = store(), now() - 60 * DAY
    s.okd = s.okd or {}
    for k, at in pairs(s.okd) do if at < cut then s.okd[k] = nil end end
    s.okd[sig] = now()
end

-- One line at login, once a day, when more is promised than the bank holds.
function K:TellGold()
    if not GuildOS:IsOfficer() or not GuildOS.GuildBank then return end
    local s, today = store(), date("%Y%m%d")
    if s.goldTold == today then return end
    local g = self:GoldNow()
    if not g.bank or g.owed + g.open <= g.bank then return end
    s.goldTold = today
    GuildOS:Print(string.format("|cffff8060Prizes:|r %s is promised (%s owed now, %s for this week), but the guild bank held %s when it was last opened. See /outlawos staff > Gold.",
        gold(g.owed + g.open), gold(g.owed), gold(g.open), gold(g.bank)))
end

----------------------------------------------------------------------
-- One member's history (officers): every character of theirs, newest first. { at, text, kind }
----------------------------------------------------------------------
K.HISTORY_KINDS = { guild = "Guild", trial = "Trial", note = "Note", strike = "Strike", raid = "Raid", away = "Away", prize = "Prize" }
function K:History(name)
    if not GuildOS:IsOfficer() then return {} end
    name = short(name)
    local out, fam, shown = {}, { [name] = true }, {}
    for _, k in ipairs(GuildOS:GetLinkedChars(GuildOS:KeyOfRosterName(name)) or {}) do fam[short(k)] = true end
    local many = next(fam, next(fam)) ~= nil
    local function add(at, kind, who, text)
        at = tonumber(at) or 0
        if at <= 0 then return end
        out[#out + 1] = { at = at, kind = kind, text = (many and who and who ~= name) and (text .. " (" .. who .. ")") or text }
    end
    local db, E = GuildOS.db, eko()
    try("history: guild", function()
        local WORD = { join = "Joined the guild", leave = "Left the guild", kick = "Removed from the guild", promote = "Promoted", demote = "Demoted" }
        for _, e in ipairs(db.rosterLog and db.rosterLog.events or {}) do
            local who = short(e.target)
            if fam[who] and WORD[e.action] then
                local t = WORD[e.action]
                if e.detail and (e.action == "promote" or e.action == "demote") then t = t .. " to " .. e.detail end
                if e.author then t = t .. (e.action == "join" and ", invited by " or " by ") .. short(e.author) end
                if e.action == "join" then shown[who] = true end
                add(e.timestamp, "guild", who, t)
            end
        end
        -- Older than the log: the join date alone.
        local at = E and E.JoinedAt and E:JoinedAt(name)
        if at and not next(shown) then add(at, "guild", nil, "Joined the guild") end
    end)
    try("history: trials", function()
        for key, t in pairs(db.trials or {}) do
            local who = short(key)
            if fam[who] and type(t) == "table" then
                add(t.startDate, "trial", who, "Trial started" .. (t.sponsor and t.sponsor ~= "" and ", sponsored by " .. short(t.sponsor) or ""))
                if t.resolvedDate then add(t.resolvedDate, "trial", who, (t.status == "approved" and "Trial approved" or "Trial ended") .. (t.resolvedBy and " by " .. short(t.resolvedBy) or "")
                    .. (type(t.resolveReason) == "string" and t.resolveReason ~= "" and ": " .. t.resolveReason or "")) end
                for _, n in ipairs(t.notes or {}) do add(n.timestamp, "note", who, tostring(n.text) .. " - " .. (short(n.author) or "?")) end
            end
        end
    end)
    try("history: notes", function()
        for key, rec in pairs(db.officerNotes or {}) do
            local who = short(key)
            if fam[who] and type(rec) == "table" then for _, n in ipairs(rec.notes or {}) do add(n.timestamp, "note", who, tostring(n.text) .. " - " .. (short(n.author) or "?")) end end
        end
    end)
    try("history: strikes", function()
        for who, list in pairs(E:Strikes()) do
            if fam[short(who)] then for _, s in ipairs(list) do add(s.at, "strike", short(who), (E.STRIKE_LEVELS[s.level] or "Strike") .. (s.reason and s.reason ~= "" and ": " .. s.reason or "") .. " - " .. (s.by or "?")) end end
        end
    end)
    try("history: raids", function()
        local Cal, RN = GuildOS.Calendar, GuildOS.RaidNight
        for _, e in pairs(Cal:GetEvents()) do
            if type(e) == "table" and not e.canceled and (e.when or 0) < now() and Cal.IsRaid(e) then
                for who in pairs(fam) do
                    local r = (e.rsvps or {})[GuildOS:GetPlayerKey(who)]
                    local signed = r and r.status == "yes"
                    local title = tostring(e.title or "Raid")
                    if e.recap then
                        if RN.WasThere(e, who) then add(e.when, "raid", who, "Raided: " .. title) elseif signed then add(e.when, "raid", who, "Signed up but was not there: " .. title) end
                    elseif signed then add(e.when, "raid", who, "Signed up: " .. title) end
                end
            end
        end
    end)
    try("history: time away", function()
        local v = GuildOS.Leave and GuildOS.Leave.Of(name)
        if v then add(v.at, "away", nil, "Asked for time away" .. (tonumber(v.u) and " until " .. GuildOS:DateText(v.u) or "") .. (v.n and v.n ~= "" and ": " .. v.n or "")) end
    end)
    try("history: prizes", function()
        for _, p in ipairs(self:Prizes(0)) do if fam[short(p.who)] then add(p.at, "prize", short(p.who), p.what .. ": " .. gold(p.g) .. (p.paid and "" or ", not paid yet")) end end
    end)
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.text < b.text end)
    return out
end

----------------------------------------------------------------------
-- Raid sign-ups from Discord: OutlawBot's "Copy for OutlawOS" gives one line, pasted in Raid Night > Add by Name.
--   EKORAID1|event id|Name:T:1797000000|Name:N|...|#how many
-- T, H, D (the role) or N (can't come), and when they pressed it, which is their place in line. OutlawOS comes first:
-- an answer the member gave here is never changed.
----------------------------------------------------------------------
K.ROLE = { T = "TANK", H = "HEALER", D = "DPS" }
function K.ParseSignups(text)
    local id, body, n = strtrim(tostring(text or "")):gsub("[`\r\n]", ""):match("^%s*EKORAID1|(%x+)|(.-)|?#(%d+)%s*$")
    if not id then return nil, "That is not a whole sign-up list. Press Copy for OutlawOS on Discord and copy all of it." end
    local list = {}
    for part in body:gmatch("[^|]+") do
        local name, r, at = part:match("^([^:]+):([THDN]):?(%d*)$")
        if not name or #name > 48 then return nil, "Part of that list can't be read. Copy it again." end
        list[#list + 1] = { name = strtrim(name), role = r, at = tonumber(at) }
    end
    if #list ~= tonumber(n) or #list > 60 then return nil, "Some names are missing. Copy the whole list again." end
    return id, list
end
function K:TakeSignups(text, wantId)
    local Cal = GuildOS.Calendar
    local id, list = K.ParseSignups(text)
    if not id then return nil, list end
    if wantId and id ~= wantId then
        local o = Cal:GetEvents()[id]
        return nil, "That list is for another raid" .. (o and (": " .. tostring(o.title)) or "") .. "."
    end
    local e = Cal:GetEvents()[id]
    if not e or not Cal:MaySeat(e) then return nil, "Only who runs the raid, or an officer, can add these." end
    local members = {}
    for i = 1, GetNumGuildMembers() or 0 do
        local full, _, _, _, _, _, _, _, _, _, class = GetGuildRosterInfo(i)
        if full then members[short(full):lower()] = { full, class } end
    end
    local r = { added = 0, off = 0, same = 0, own = 0, unknown = {} }
    for _, p in ipairs(list) do
        local m = members[p.name:lower()]
        if not m then r.unknown[#r.unknown + 1] = p.name
        else
            local had = e.rsvps and e.rsvps[GuildOS:KeyOfRosterName(m[1])]
            local role = K.ROLE[p.role]
            if had and not had.by then r.own = r.own + 1
            elseif p.role == "N" then
                if had and had.status ~= "no" then Cal:Seat(id, m[1], had.role, "no", m[2]); r.off = r.off + 1 else r.same = r.same + 1 end
            elseif had and had.status ~= "no" and had.role == role then r.same = r.same + 1
            else
                local q = p.at and math.min(p.at, now()) or nil
                Cal:Seat(id, m[1], not e.noRole and role or nil, Cal.IsLocked(e) and "wait" or "yes", m[2], { q = q })
                r.added = r.added + 1
            end
        end
    end
    local parts = { r.added .. " added" }
    if r.off > 0 then parts[#parts + 1] = r.off .. " taken off" end
    if r.same > 0 then parts[#parts + 1] = r.same .. " already right" end
    if r.own > 0 then parts[#parts + 1] = r.own .. " answered in OutlawOS, left as is" end
    if #r.unknown > 0 then parts[#parts + 1] = "not in the guild: " .. table.concat(r.unknown, ", ") end
    return r, "From Discord: " .. table.concat(parts, "; ") .. "."
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        C_Timer.After(100, function()
            if not (GuildOS.db and GuildOS:InEKO()) then return end
            for _, k in ipairs({ "NoticeRole", "TellQuiet", "TellGold" }) do GuildOS:SafeCall(K[k], K) end
        end)
    end)
end
