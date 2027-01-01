----------------------------------------------------------------------
-- OutlawOS - Officer Activity and the meeting report (2.35.00). Inner Circle > People > Officer Activity.
--   * What each officer did in the last 7 or 30 days, an officer's characters counted as one person. The Guild Master
--     sees everyone; any other officer sees only their own line.
--   * One page with the guild's numbers for a staff meeting, read when it is opened and ready to copy.
--   * A click on an officer lists what was counted, with dates (3.00.22).
-- Counted from what this client already holds; nothing is sent. The numbers show work OutlawOS can see: whispers,
-- running a group or helping on Discord is not in them, and the page says so.
----------------------------------------------------------------------
local S = {}
GuildOS.StaffReport = S

local function now() return GetServerTime() end
local function short(n) return type(n) == "string" and (n:match("^([^%-]+)") or n) or nil end
local function me() return short(GuildOS.Compat.PlayerName()) end
function S:SeesAll() return GuildOS.EKO and GuildOS.EKO.IsGMAccount and GuildOS.EKO.IsGMAccount() or false end

-- { key, column, what it counts, how early it goes when the window is narrow }
S.COLS = {
    { "days", "Days seen", "Days somebody saw them online. OutlawOS keeps the last 30." },
    { "talk", "Talked", "Days they wrote in guild chat while this computer was online. Counted since version 3.00.09; what they wrote is not kept.", 5 },
    { "joins", "Recruited", "Members who joined through them and are credited in the join log." },
    { "stay", "Stayed", "How many of those are still in the guild." },
    { "trials", "Trials", "Trials they approved or declined." },
    { "ranks", "Ranks", "Promotions and demotions." },
    { "kicks", "Removed", "Members they removed from the guild." },
    { "notes", "Notes", "Officer notes, trial notes and strikes they wrote.", 4 },
    { "events", "Events", "Calendar events they made, with a date in this time." },
    { "plan", "Planned", "Events they have on the calendar from now on, whatever the time picked above.", 6 },
    { "raids", "Raids", "Guild raids they came to, from the raid reports." },
    { "mentor", "Mentoring", "Members they mentor now, or began to mentor in this time.", 3 },
    { "prizes", "Prizes", "Raffle, crate and Location prizes they marked paid. Raffle and crate prizes count by the day they were won." },
    { "polls", "Polls", "Polls they made.", 1 },
    { "reports", "Reports", "Member and problem reports they closed.", 2 },
    { "last", "Last on", "When somebody last saw one of their characters online." },
}
local LABEL = {}
for _, c in ipairs(S.COLS) do LABEL[c[1]] = c[2] end

-- [short name] = the person's row. An officer's alts, by the guild's alt list, share it.
-- Also: every name in the guild, and [first name] = the row, when only one member has that first name (mentors sign so).
local function people()
    local rows, by, roster, firsts = {}, {}, {}, {}
    local max = GuildOS.db.settings and GuildOS.db.settings.officerMaxRank or 1
    for i = 1, GetNumGuildMembers() or 0 do
        local full, rank, index, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
        if full then
            local s = short(full)
            roster[s] = true
            local first = s:match("^%S+")
            if first then firsts[first] = (firsts[first] or 0) + 1 end
            if index and index <= max then
                local row = by[s]
                if not row then
                    row = { name = s, rank = rank, index = index, class = class, seen = {}, items = {}, chars = {}, last = 0 }
                    for _, c in ipairs(S.COLS) do row[c[1]] = 0 end
                    for _, k in ipairs(GuildOS:GetLinkedChars(GuildOS:KeyOfRosterName(full)) or {}) do by[short(k)] = by[short(k)] or row end
                    by[s] = row
                    rows[#rows + 1] = row
                elseif index < row.index then row.name, row.rank, row.index, row.class = s, rank, index, class end
            end
        end
        local row = full and by[short(full)]
        if row and online then row.online = true end
    end
    local first = {}
    for name, row in pairs(by) do
        row.chars[#row.chars + 1] = name
        local f = name:match("^%S+")
        if f and firsts[f] == 1 then first[f] = row end
    end
    return rows, by, roster, first
end

-- The rows for the last `days` days, or (`back`) the same number of days that ended `back` days ago. Each row has a
-- number for every column and `items`: what was counted, { at, column, text }, newest first.
function S:Officers(days, back)
    local rows, by, roster, first = people()
    local to = now() - (back or 0) * 86400
    local from = to - days * 86400
    local db, E = GuildOS.db, GuildOS.EKO
    local function add(who, what, at, text)
        who = short(who)
        local r = who and (by[who] or first[who])
        if not r then return end
        r[what] = r[what] + 1
        if text then r.items[#r.items + 1] = { at = at, what = what, text = text } end
        return r
    end
    local function inTime(at) at = tonumber(at) or 0; return at >= from and at <= to end
    -- one source that fails leaves the others standing
    local function part(what, fn)
        local ok, err = pcall(fn)
        if not ok then GuildOS:RecordError("officer activity, " .. what .. ": " .. tostring(err)) end
    end

    part("days", function()
        if not db.ekoDaysPacked and db.ekoDaily then GuildOS:PackDays() end
        local today, off = math.floor(now() / 86400), back or 0
        local talk = db.staffTalk or {}
        for name, r in pairs(by) do
            local e, t = db.ekoLastOnline and db.ekoLastOnline[name], talk[name]
            if e and (tonumber(e.lastOnline) or 0) > r.last then r.last = tonumber(e.lastOnline) end
            for i = off, off + math.min(days, 30) - 1 do
                if e and GuildOS.DaySeen(e, today - i) and not r.seen[i] then r.seen[i] = true; r.days = r.days + 1 end
                if t and GuildOS.DaySeen(t, today - i) and not r.seen["t" .. i] then r.seen["t" .. i] = true; r.talk = r.talk + 1 end
            end
        end
    end)
    part("guild log", function()
        local WHAT = { join = "joins", promote = "ranks", demote = "ranks", kick = "kicks" }
        local WORD = { join = "Recruited ", promote = "Promoted ", demote = "Demoted ", kick = "Removed " }
        for _, e in ipairs(db.rosterLog and db.rosterLog.events or {}) do
            local what = WHAT[e.action]
            if what and e.author and inTime(e.timestamp) then
                local who = short(e.target) or "?"
                local here = roster[who]
                local r = add(e.author, what, e.timestamp, WORD[e.action] .. who .. ((what == "ranks" and e.detail) and " to " .. e.detail or "") .. (what == "joins" and not here and ", not in the guild any more" or ""))
                if r and what == "joins" and here then r.stay = r.stay + 1 end
            end
        end
    end)
    part("trials", function()
        for key, t in pairs(db.trials or {}) do
            if type(t) == "table" then
                if inTime(t.resolvedDate) and (t.status == "approved" or t.status == "denied") then
                    add(t.resolvedBy, "trials", t.resolvedDate, (t.status == "approved" and "Approved " or "Declined ") .. (short(key) or "?")
                        .. (type(t.resolveReason) == "string" and t.resolveReason ~= "" and ": " .. t.resolveReason or ""))
                end
                for _, n in ipairs(t.notes or {}) do if inTime(n.timestamp) then add(n.author, "notes", n.timestamp, "Trial note on " .. (short(key) or "?")) end end
            end
        end
    end)
    part("notes", function()
        for key, rec in pairs(db.officerNotes or {}) do
            for _, n in ipairs(type(rec) == "table" and rec.notes or {}) do if inTime(n.timestamp) then add(n.author, "notes", n.timestamp, "Note on " .. (short(key) or "?")) end end
        end
        for who, list in pairs(E and E.Strikes and E:Strikes() or {}) do
            for _, x in ipairs(list) do if inTime(x.at) then add(x.by, "notes", x.at, (E.STRIKE_LEVELS and E.STRIKE_LEVELS[x.level] or "Strike") .. " for " .. (short(who) or "?")) end end
        end
    end)
    part("events", function()
        local Cal, RN = GuildOS.Calendar, GuildOS.RaidNight
        for _, e in pairs(Cal and Cal:GetEvents() or {}) do
            if type(e) == "table" and not e.canceled then
                local title = tostring(e.title or "Event")
                if inTime(e.when) then
                    add(e.author, "events", e.when, "Held " .. title)
                    if e.recap and Cal.IsRaid(e) then
                        for _, r in ipairs(rows) do
                            for _, name in ipairs(r.chars) do if RN.WasThere(e, name) then add(name, "raids", e.when, "Came to " .. title) break end end
                        end
                    end
                elseif (e.when or 0) > now() then add(e.author, "plan", e.when, "Coming up: " .. title) end
            end
        end
    end)
    part("mentoring", function()
        for _, p in pairs(db.mentorship and db.mentorship.pairs or {}) do
            if type(p) == "table" and (p.st == "active" or inTime(p.at)) and (tonumber(p.at) or 0) <= to then add(p.mentor, "mentor", tonumber(p.at) or 0, "Mentor of " .. tostring(p.mentee)) end
        end
    end)
    part("prizes", function()
        local function paid(list, marks, at)
            for i, w in ipairs(list or {}) do
                local who = type(marks) == "table" and marks[tostring(i)]
                if type(w) == "table" and type(who) == "string" and inTime(at) then add(who, "prizes", at, "Paid the raffle prize of " .. tostring(w.name)) end
            end
        end
        local r = E:Raffle()
        if #r.winners > 0 then paid(r.winners, r.paid, r.drawnAt) end
        for _, h in ipairs(r.history) do paid(h.winners, h.paid, tonumber(h.drawnAt) or h.week) end
        local M = GuildOS.Marks
        for _, v in ipairs(M:Vouchers() or {}) do if v.paid and v.by and inTime(v.at) then add(v.by, "prizes", v.at, "Paid the crate voucher of " .. M:Proper(v.fam) .. ", " .. M:GoldText(v.amt)) end end
        for key, f in pairs(GuildOS.Toolkit:Log().flags) do
            if type(f) == "table" and f.mailed and f.mailedBy and inTime(f.mailedAt) then add(f.mailedBy, "prizes", f.mailedAt, "Paid the Location prize of " .. (key:match("([^|]+)$") or "?"):gsub("%f[%a]%l", string.upper)) end
        end
    end)
    part("polls", function()
        for _, p in pairs(db.polls and db.polls.list or {}) do if type(p) == "table" and inTime(p.ts) then add(p.author, "polls", tonumber(p.ts), "Made the poll " .. tostring(p.question or p.title or "")) end end
    end)
    part("reports", function()
        for _, r in pairs(db.reports and db.reports.list or {}) do
            if (r.status == "actioned" or r.status == "dismissed") and inTime(r.decidedAt) then add(r.by, "reports", r.decidedAt, "Closed a member report") end
        end
        for _, t in pairs(db.problems and db.problems.tickets or {}) do if inTime(t.done) then add(t.by, "reports", t.done, "Closed the bug report " .. tostring(t.title or "")) end end
    end)

    for _, r in ipairs(rows) do table.sort(r.items, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.text < b.text end) end
    local mine = by[me()]
    if not self:SeesAll() then rows = { mine } end
    table.sort(rows, function(a, b) if a.index ~= b.index then return a.index < b.index end return a.name < b.name end)
    return rows
end

-- When the guild log on this computer starts later than `days` ago: since when it can count.
function S:LogSince(days)
    local lo
    local L = GuildOS.db.rosterLog and GuildOS.db.rosterLog.events or {}
    for _, e in ipairs(L) do if e.timestamp and (not lo or e.timestamp < lo) then lo = e.timestamp end end
    return lo and #L >= 900 and lo > now() - (days - 1) * 86400 and lo or nil
end

function S:LastText(r)
    if r.online then return "Now" end
    if r.last <= 0 then return "\226\128\147" end
    local d = math.floor((now() - r.last) / 86400)
    return d <= 0 and "Today" or d == 1 and "Yesterday" or d .. " days"
end

-- One line for each officer, ready to paste.
function S:OfficersText(days)
    local out = { "**Officer activity, the last " .. days .. " days**" }
    for _, r in ipairs(self:Officers(days)) do
        local l = {}
        for _, c in ipairs(S.COLS) do if c[1] ~= "last" and r[c[1]] > 0 then l[#l + 1] = c[2] .. " " .. r[c[1]] end end
        out[#out + 1] = "**" .. r.name .. "** (" .. tostring(r.rank) .. "): " .. (#l > 0 and table.concat(l, ", ") or "nothing OutlawOS can see")
    end
    return table.concat(out, "\n")
end

----------------------------------------------------------------------
-- Talked (3.00.22): the days an officer wrote in guild chat, a bit a day like the days seen. Never what was written.
-- The Guild Master's client keeps it for every officer, any other officer's only for themselves.
----------------------------------------------------------------------
local known, knownAt
function S:Heard(author)
    if type(author) ~= "string" or not GuildOS.db or not GuildOS:IsOfficer() then return end
    local who = short(author)
    if who ~= me() then
        if not self:SeesAll() then return end
        if not known or GetTime() - knownAt > 600 then local _, by = people(); known, knownAt = by, GetTime() end
        if not known[who] then return end
    end
    local d = GuildOS.db
    d.staffTalk = d.staffTalk or {}
    d.staffTalk[who] = d.staffTalk[who] or {}
    GuildOS.DayMark(d.staffTalk[who], math.floor(now() / 86400))
end
do
    local f = CreateFrame("Frame")
    GuildOS.Compat.Share(f, "CHAT_MSG_GUILD")
    f:SetScript("OnEvent", function(_, _, _, author)
        if GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(author) then return end
        GuildOS:SafeCall(S.Heard, S, author)
    end)
end

----------------------------------------------------------------------
-- The meeting report
----------------------------------------------------------------------
-- { { title, { line, ... } }, ... }: each part on its own, so one that fails leaves the rest.
function S:Meeting(days)
    local out, from, db = {}, now() - days * 86400, GuildOS.db
    local E = GuildOS.EKO
    local function part(title, fn)
        local lines = {}
        local function add(fmt, ...) lines[#lines + 1] = select("#", ...) > 0 and string.format(fmt, ...) or fmt end
        local ok, err = pcall(fn, add)
        if not ok then GuildOS:RecordError("meeting report, " .. title .. ": " .. tostring(err)) end
        if #lines > 0 then out[#out + 1] = { title, lines } end
    end
    local c = { join = 0, leave = 0, kick = 0, promote = 0, demote = 0 }
    local by = {}
    for _, e in ipairs(db.rosterLog and db.rosterLog.events or {}) do
        if (e.timestamp or 0) >= from and c[e.action] then
            c[e.action] = c[e.action] + 1
            if e.action == "join" and e.author then by[e.author] = (by[e.author] or 0) + 1 end
        end
    end

    part("Members", function(add)
        local total, online, sixty = 0, 0, 0
        for i = 1, GetNumGuildMembers() or 0 do
            local n, _, _, level, _, _, _, _, on = GetGuildRosterInfo(i)
            if n then total = total + 1; if on then online = online + 1 end if level == 60 then sixty = sixty + 1 end end
        end
        add("%d characters in the guild, %d at level 60, %d online now", total, sixty, online)
        add("%d joined, %d left, %d removed: %s%d in %d days", c.join, c.leave, c.kick, c.join - c.leave - c.kick >= 0 and "+" or "", c.join - c.leave - c.kick, days)
        local log = db.rosterLog and db.rosterLog.events or {}
        if #log >= 900 and log[1] and (log[1].timestamp or 0) > from then add("(the join log on this computer goes back to %s)", date("%b %d", log[1].timestamp)) end
        local pct = GuildOS.EKOActivityAverage and GuildOS:EKOActivityAverage(7)
        if pct then add("%d%% of the guild online on an average day this week", pct) end
        local away = GuildOS.Leave and GuildOS.Leave.List() or {}
        if #away > 0 then add("%d on a time-away notice", #away) end
    end)
    part("Recruiting and trials", function(add)
        local list = {}
        for n, k in pairs(by) do list[#list + 1] = { n, k } end
        table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
        local top = {}
        for i = 1, math.min(3, #list) do top[i] = list[i][1] .. " (" .. list[i][2] .. ")" end
        if #top > 0 then add("Top recruiters: %s", table.concat(top, ", ")) end
        local st, TT = { trial = 0, review = 0 }, GuildOS.TrialTracker
        local yes, no = 0, 0
        for k, t in pairs(db.trials or {}) do
            local s = TT and TT:GetState(k)
            if st[s] then st[s] = st[s] + 1 end
            if type(t) == "table" and (tonumber(t.resolvedDate) or 0) >= from then if t.status == "approved" then yes = yes + 1 elseif t.status == "denied" then no = no + 1 end end
        end
        add("Trials: %d running, %d ready to review, %d approved and %d declined in this time", st.trial, st.review, yes, no)
        add("%d promotions, %d demotions", c.promote, c.demote)
    end)
    part("Raids and dungeons", function(add)
        local held, listed, came, nextRaid = 0, 0, 0, nil
        local RN, Cal = GuildOS.RaidNight, GuildOS.Calendar
        for _, e in pairs(Cal and Cal:GetEvents() or {}) do
            if type(e) == "table" and not e.canceled and Cal.IsRaid(e) then
                if e.recap and (e.when or 0) >= from then
                    held = held + 1
                    for _, n in ipairs(RN:ListOf(e)) do listed = listed + 1; if RN.WasThere(e, n) then came = came + 1 end end
                elseif (e.when or 0) > now() and (not nextRaid or e.when < nextRaid.when) then nextRaid = e end
            end
        end
        if held > 0 then add("%d raids with a report; %d of %d people on the lists came%s", held, came, listed, listed > 0 and string.format(" (%d%%)", came * 100 / listed + 0.5) or "") end
        if nextRaid then add("Next raid: %s, %s", tostring(nextRaid.title), date("%A %b %d", nextRaid.when)) end
        local b = GuildOS.Drake and GuildOS.Drake:Board()
        if b and #b.have + #b.bank + b.n > 0 then add("Drakefire Amulet: %d have it, %d still need it", #b.have + #b.bank, b.n) end
        if E and E.VerifiedClears then add("Bounty Board: %d clears this week", #E:VerifiedClears()) end
    end)
    part("Community", function(add)
        local ev, polls, thanks = 0, 0, 0
        for _, e in pairs(GuildOS.Calendar and GuildOS.Calendar:GetEvents() or {}) do
            if type(e) == "table" and not e.canceled and not GuildOS.Calendar.IsRaid(e) and (e.when or 0) >= from and e.when <= now() then ev = ev + 1 end
        end
        for _, p in pairs(db.polls and db.polls.list or {}) do if type(p) == "table" and (tonumber(p.ts) or 0) >= from then polls = polls + 1 end end
        for _, n in pairs(db.thanks or {}) do if not n.off and n.at >= from then thanks = thanks + 1 end end
        add("%d events held, %d polls, %d thank-you notes", ev, polls, thanks)
        local r = E and E.Raffle and E:Raffle()
        if r and E.ParseRaffle then local entries, total = E:ParseRaffle(r.text or ""); if type(entries) == "table" and #entries > 0 then add("Raffle this week: %d tickets from %d people", tonumber(total) or #entries, #entries) end end
    end)
    part("OutlawOS", function(add)
        if E and E.PatchUsers then
            local week, on, newest, v = 0, 0, 0, nil
            local function num(x) local a, b2, c2 = tostring(x):match("(%d+)%.(%d+)%.(%d+)"); return a and a * 1e6 + b2 * 1e3 + c2 or 0 end
            for _, u in ipairs(E:PatchUsers()) do
                if (tonumber(u.at) or 0) >= now() - 7 * 86400 then week = week + 1; if num(u.v) > num(v) then v = u.v end end
            end
            for _, u in ipairs(E:PatchUsers()) do if (tonumber(u.at) or 0) >= now() - 7 * 86400 and u.v == v then newest = newest + 1 end end
            if week > 0 then add("%d characters used OutlawOS this week, %d of them on the newest version (%s)", week, newest, tostring(v)) end
        end
        local P = GuildOS.Problems
        if P and P:IsStaff() then
            local open, fixed = 0, 0
            for _, t in pairs(P:DB().tickets) do if t.st == "fixed" and (t.done or 0) >= from then fixed = fixed + 1 elseif t.st ~= "fixed" and t.st ~= "wont" then open = open + 1 end end
            add("Problem reports: %d open, %d fixed in this time", open, fixed)
        end
    end)
    part("Waiting for an officer", function(add)
        local TT = GuildOS.TrialTracker
        local n = TT and TT.CountReady and TT:CountReady() or 0
        if n > 0 then add("%d trials ready to review", n) end
        n = GuildOS.Reports and GuildOS.Reports:NewCount() or 0
        if n > 0 then add("%d new member reports", n) end
        n = GuildOS.Leave and GuildOS.Leave.UnseenCount and GuildOS.Leave.UnseenCount() or 0
        if n > 0 then add("%d time-away notices nobody has looked at", n) end
        n = GuildOS.Marks and GuildOS.Marks.Vouchers and #(GuildOS.Marks:Vouchers() or {}) or 0
        if n > 0 then add("%d crate gold vouchers to pay", n) end
    end)
    return out
end

function S:MeetingText(days)
    local out = { string.format("**Eastern Kingdoms Outlaws: the last %d days**", days), date("%A, %B %d, %Y") }
    for _, p in ipairs(self:Meeting(days)) do
        out[#out + 1] = ""
        out[#out + 1] = "**" .. p[1] .. "**"
        for _, l in ipairs(p[2]) do out[#out + 1] = "- " .. l end
    end
    return table.concat(out, "\n")
end

----------------------------------------------------------------------
-- Versions (2.36.00): who runs which OutlawOS, from the check-ins of the last two weeks. Newest first.
-- Returns rows { v, n, online, who }, how many checked in, how many of them are behind the newest, and the guild's size.
----------------------------------------------------------------------
function S:Versions()
    local E = GuildOS.EKO
    local by, rows, seen, total = {}, {}, 0, 0
    if not (E and E.Roster) then return rows, 0, 0, 0 end
    local db = E:DB()
    local cut = GetServerTime() - (E.PATCH_RECENT_DAYS or 14) * 86400
    local roster = E:Roster()
    for name, m in pairs(roster) do
        total = total + 1
        local u = db and db.patchUsers and db.patchUsers[name]
        if type(u) == "table" and u.v and (tonumber(u.at) or 0) >= cut then
            local v = tostring(u.v)
            local r = by[v]
            if not r then r = { v = v, num = E.ParseVersion(v) or 0, n = 0, online = 0, who = {} }; by[v] = r; rows[#rows + 1] = r end
            r.n, seen = r.n + 1, seen + 1
            if m.online then r.online = r.online + 1 end
            r.who[#r.who + 1] = m
        end
    end
    table.sort(rows, function(a, b) if a.num ~= b.num then return a.num > b.num end return a.v > b.v end)
    for _, r in ipairs(rows) do
        table.sort(r.who, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
    end
    return rows, seen, seen - (rows[1] and rows[1].n or 0), total
end

local function nameList(who)
    local out = {}
    for i, m in ipairs(who) do out[i] = m.name .. (m.online and " (online)" or "") end
    return table.concat(out, "\n")
end

----------------------------------------------------------------------
-- The page
----------------------------------------------------------------------
function S:BuildSub(panel)
    local UI, C = GuildOS.UI, GuildOS.Colors
    local st = { days = 30, view = "people" }
    local refresh
    local b = {}
    local function button(key, label, w, x, fn)
        local k = UI:CreateButton(panel, label, w, 24); k:SetPoint("TOPLEFT", x, 0); k:SetScript("OnClick", function() fn(); refresh() end); b[key] = k
        return k
    end
    button("people", "Officer Activity", 140, 0, function() st.view = "people"; st.who = nil end)
    button("meeting", "Meeting report", 140, 146, function() st.view = "meeting" end)
    button("likes", "Interests", 110, 292, function() st.view = "likes" end)
    button("versions", "Versions", 110, 408, function() st.view = "versions" end)
    button("d7", "7 days", 74, 536, function() st.days = 7 end)
    button("d30", "30 days", 74, 616, function() st.days = 30 end)
    local copy = UI:CreateButton(panel, "Copy for Discord", 140, 24); copy:SetPoint("TOPRIGHT", 0, 0)
    copy:SetScript("OnClick", function()
        if st.view == "people" then GuildOS:ShowExportPopup("Officer activity", S:OfficersText(st.days), 380) else GuildOS:ShowExportPopup("Meeting report", S:MeetingText(st.days), 380) end
    end)
    local note = UI:CreateText(panel, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b); note:SetPoint("TOPLEFT", 0, -32)
    note:SetPoint("RIGHT", panel, "RIGHT", 0, 0); note:SetJustifyH("LEFT"); note:SetWordWrap(false)
    local scroll, child = UI:CreateScrollFrame(panel, "GuildOSStaffReportScroll")
    scroll:SetPoint("TOPLEFT", 0, -54); scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    UI:BindScrollChildWidth(scroll, child)

    local X0 = 230
    local reuse = UI:CreateReuse(child)
    local head
    local function line(y, i)
        local r = reuse:Row(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("TOPRIGHT", 0, -y); r:SetHeight(28)
        local c = i % 2 == 0 and C.row1 or C.row2; r:SetBackdropColor(c.r, c.g, c.b, c.a or 1)
        return r
    end
    local function text(p, s, size, x, col, y)
        local f = reuse:Text(p, s, size, col and col[1] or C.text.r, col and col[2] or C.text.g, col and col[3] or C.text.b)
        if y then f:SetPoint("TOPLEFT", x, -y) else f:SetPoint("LEFT", x, 0) end
        return f
    end
    -- A row with a bar as long as its share of `most`; a click opens its names, ready to copy.
    local function barRow(y, i, r, title, right, most, col, click)
        local f = line(y, i)
        text(f, title, 13, 10, col)
        text(f, right, 12, 200, { C.textSoft.r, C.textSoft.g, C.textSoft.b })
        if not f.bar then
            f.bar = f:CreateTexture(nil, "ARTWORK"); f.bar:SetTexture("Interface\\Buttons\\WHITE8x8"); f.bar:SetPoint("LEFT", 360, 0); f.bar:SetHeight(10)
        end
        if not f.hit then
            f.hit = CreateFrame("Button", nil, f); f.hit:SetAllPoints()
            local hl = f.hit:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.9, 0.6, 0.07)
        end
        f.bar:SetVertexColor(col[1], col[2], col[3], 0.8)
        f.bar:SetWidth(math.max(2, 420 * r / math.max(1, most)))
        f.bar:Show(); f.hit:Show()
        f.hit:SetScript("OnClick", click)
    end

    local DASH = "\226\128\147"
    local SOFT = { C.textSoft.r, C.textSoft.g, C.textSoft.b }
    local GOLD = { C.gold.r, C.gold.g, C.gold.b }
    -- the columns there is room for: the ones that matter least go first in a narrow window
    local function columns()
        local w = (child:GetWidth() or 0) > 1 and child:GetWidth() or 1000
        local list = {}
        for i, c in ipairs(S.COLS) do list[i] = c end
        while #list * 66 > w - X0 - 6 do
            local out
            for i, c in ipairs(list) do if c[4] and (not out or c[4] < list[out][4]) then out = i end end
            if not out then break end
            table.remove(list, out)
        end
        return list, math.min(92, math.floor((w - X0 - 6) / #list))
    end
    local function drawAll()
        local cols, step = columns()
        local since = S:LogSince(st.days)
        note:SetText((S:SeesAll() and "Only you see everyone; each officer sees their own line. " or "Only you and the Guild Master see this. ")
            .. (since and "The guild log here starts " .. date("%b %d", since) .. ", so Recruited, Ranks and Removed count from then. " or "")
            .. "Click a line for the details, a column to sort. Whispers, groups and help on Discord are not in it.")
        if not head then
            head = CreateFrame("Frame", nil, child); head:SetPoint("TOPLEFT", 0, 0); head:SetPoint("TOPRIGHT", 0, 0); head:SetHeight(26)
            UI:CreateText(head, "Officer", 11, C.gold.r, C.gold.g, C.gold.b):SetPoint("LEFT", 10, 0)
            head.cols = {}
            for _, c in ipairs(S.COLS) do
                local hit = CreateFrame("Button", nil, head)
                hit.t = UI:CreateText(hit, c[2], 11, C.gold.r, C.gold.g, C.gold.b); hit.t:SetPoint("LEFT", 0, 0); UI:AddTooltip(hit, c[2], { c[3], "Click to sort by it, and again for the usual order." })
                hit:SetScript("OnClick", function() st.sort = st.sort ~= c[1] and c[1] or nil; refresh() end)
                head.cols[c[1]] = hit
            end
        end
        head:Show()
        for _, h in pairs(head.cols) do h:Hide() end
        for j, c in ipairs(cols) do
            local h = head.cols[c[1]]
            h:SetSize(step - 4, 26); h:ClearAllPoints(); h:SetPoint("LEFT", X0 + (j - 1) * step, 0); h:Show()
            h.t:SetText(c[2] .. (st.sort == c[1] and " v" or ""))
        end
        local y, rows, sum = 28, S:Officers(st.days), {}
        if st.sort then
            local at = {}
            for i, r in ipairs(rows) do at[r] = i end
            local function v(r) return st.sort == "last" and r.online and math.huge or r[st.sort] end
            table.sort(rows, function(a, b) if v(a) ~= v(b) then return v(a) > v(b) end return at[a] < at[b] end)
        end
        for i, r in ipairs(rows) do
            local f = line(y, i)
            local nm = text(f, "|cff" .. (r.class and GuildOS:GetClassColorHex(r.class) or "ffffff") .. r.name .. "|r", 12, 10); nm:SetWidth(132); nm:SetWordWrap(false)
            local rk = text(f, r.rank or "", 10, 144, SOFT); rk:SetWidth(82); rk:SetWordWrap(false); rk:SetJustifyH("LEFT")
            for j, c in ipairs(cols) do
                local k = c[1]
                local n = r[k]
                local s = k == "last" and S:LastText(r) or n > 0 and tostring(n) or DASH
                if k == "stay" and n > 0 then s = n .. " |cffa89878" .. math.floor(100 * n / math.max(1, r.joins) + 0.5) .. "%|r" end
                text(f, s, 12, X0 + (j - 1) * step, n == 0 and SOFT or nil)
                if k ~= "last" then sum[k] = (sum[k] or 0) + n end
            end
            if not f.hit then
                f.hit = CreateFrame("Button", nil, f); f.hit:SetAllPoints()
                local hl = f.hit:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.9, 0.6, 0.07)
            end
            f.hit:Show(); f.hit:SetScript("OnClick", function() st.who = r.name; st.kind = nil; refresh(); scroll:SetVerticalScroll(0) end)
            y = y + 30
        end
        if #rows > 1 then
            local f = line(y, #rows + 1)
            text(f, "All together", 12, 10, GOLD)
            for j, c in ipairs(cols) do
                local k = c[1]
                if k ~= "last" and k ~= "days" and k ~= "talk" and k ~= "raids" then text(f, tostring(sum[k] or 0), 12, X0 + (j - 1) * step, GOLD) end
            end
            y = y + 30
        end
        return y
    end
    -- One officer: the numbers (a click shows only those), beside the week before, and what was counted.
    local function drawOne()
        local one, old
        for _, r in ipairs(S:Officers(st.days)) do if r.name == st.who then one = r end end
        if not one then st.who = nil; return drawAll() end
        if st.days == 7 then for _, r in ipairs(S:Officers(7, 7)) do if r.name == st.who then old = r end end end
        note:SetText("What was counted for " .. one.name .. " in the last " .. st.days .. " days. Click a number to see only that, or press Officer Activity to go back.")
        text(child, one.name .. "  |cffa89878" .. tostring(one.rank) .. ", last on: " .. S:LastText(one) .. "|r", 16, 10, GOLD, 4)
        local y, w = 34, (child:GetWidth() or 0) > 1 and child:GetWidth() or 1000
        local per = math.max(1, math.floor((w - 10) / 200))
        local n, f = 0, nil
        for _, c in ipairs(S.COLS) do
            local k = c[1]
            if k ~= "last" then
                if n % per == 0 then f = nil end
                local x = 10 + (n % per) * 200
                local v = one[k]
                local s = c[2] .. ": |cffffffff" .. v .. "|r" .. ((old and k ~= "plan" and k ~= "mentor" and k ~= "stay" and (k ~= "talk" or old[k] > 0)) and "  |cffa89878(before: " .. old[k] .. ")|r" or "")
                local b = st.chips and st.chips[k]
                if not b then
                    b = CreateFrame("Button", nil, child); st.chips = st.chips or {}; st.chips[k] = b
                    b:SetSize(190, 20); b.t = UI:CreateText(b, "", 12); b.t:SetPoint("LEFT", 0, 0)
                    b:SetScript("OnClick", function() st.kind = st.kind ~= k and k or nil; refresh() end)
                    UI:AddTooltip(b, c[2], { c[3] })
                end
                b.t:SetText(s)
                local col = st.kind == k and GOLD or v == 0 and SOFT or { C.text.r, C.text.g, C.text.b }
                b.t:SetTextColor(col[1], col[2], col[3])
                b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -(y + math.floor(n / per) * 22)); b:Show()
                n = n + 1
            end
        end
        y = y + math.ceil(n / per) * 22 + 12
        local list = {}
        for _, e in ipairs(one.items) do if not st.kind or e.what == st.kind then list[#list + 1] = e end end
        text(child, st.kind and LABEL[st.kind] or "Everything, newest first", 15, 10, GOLD, y); y = y + 26
        if #list == 0 then
            text(child, (st.kind == "days" or st.kind == "talk") and "Only the number of days is kept." or st.kind == "stay" and "Look under Recruited: it says who is not in the guild any more." or "Nothing in this time.", 13, 10, SOFT, y); y = y + 24
        end
        for i = 1, math.min(200, #list) do
            local e = list[i]
            f = line(y, i); f:SetHeight(24)
            text(f, e.at > 0 and date("%b %d", e.at) or "", 12, 12, SOFT); text(f, LABEL[e.what], 12, 80, GOLD)
            local t = text(f, e.text, 13, 170); t:SetWidth(math.max(200, w - 190)); t:SetWordWrap(false)
            y = y + 26
        end
        if #list > 200 then text(child, "and " .. (#list - 200) .. " more", 12, 12, SOFT, y); y = y + 22 end
        return y
    end

    refresh = function()
        reuse:Clear()
        for _, c in pairs(st.chips or {}) do c:Hide() end
        for _, r in ipairs(reuse.rows) do if r.bar then r.bar:Hide() end if r.hit then r.hit:Hide() end end
        local dated = st.view == "people" or st.view == "meeting"
        b.d7:SetShown(dated); b.d30:SetShown(dated)
        for k, k2 in pairs(b) do UI:SetSelected(k2, k == st.view or k == "d" .. st.days) end
        copy:SetShown(st.view == "meeting" or (st.view == "people" and not st.who))
        if head then head:SetShown(st.view == "people" and not st.who) end
        local y = 0
        if st.view == "people" then
            y = st.who and drawOne() or drawAll()
        elseif st.view == "versions" then
            local rows, seen, behind, total = S:Versions()
            note:SetText(string.format("%d of %d members checked in with OutlawOS in the last two weeks; %d are not on the newest version seen. Click a row for the names.", seen, total, behind))
            y = 4
            local most = 1
            for _, r in ipairs(rows) do most = math.max(most, r.n) end
            for i, r in ipairs(rows) do
                local col = i == 1 and { C.ok.r, C.ok.g, C.ok.b } or i <= 3 and { C.gold.r, C.gold.g, C.gold.b } or { C.warn.r, C.warn.g, C.warn.b }
                barRow(y, i, r.n, r.v, string.format("%d (%d online)", r.n, r.online), most, col, function()
                    GuildOS:ShowExportPopup("OutlawOS " .. r.v, nameList(r.who), 380)
                end)
                y = y + 30
            end
            if #rows == 0 then text(child, "Nobody has checked in yet.", 12, 10, nil, y); y = y + 24 end
        elseif st.view == "likes" then
            local I = GuildOS.Interests
            local rows, answered, total = {}, 0, 0
            if I then rows, answered, total = I:Board() end
            note:SetText(string.format("%d of %d members told us what they enjoy. They pick it in the welcome steps or in Settings > Profile. Click a row for the names.", answered, total))
            y = 4
            for i, r in ipairs(rows) do
                barRow(y, i, #r.who, r.name, string.format("%d (%d online)", #r.who, r.online), answered, { C.gold.r, C.gold.g, C.gold.b }, function()
                    GuildOS:ShowExportPopup(r.name, nameList(r.who), 380)
                end)
                y = y + 30
            end
        else
            note:SetText("Read from this computer just now. Copy it, or show it on stream.")
            for _, p in ipairs(S:Meeting(st.days)) do
                text(child, p[1], 15, 10, { C.gold.r, C.gold.g, C.gold.b }, y); y = y + 24
                for _, l in ipairs(p[2]) do text(child, l, 13, 24, nil, y); y = y + 20 end
                y = y + 10
            end
        end
        child:SetHeight(y + 10)
    end
    return refresh
end
