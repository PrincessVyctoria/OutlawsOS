----------------------------------------------------------------------
-- OutlawOS - Officer Activity and the meeting report (2.35.00). Inner Circle > People > Officer Activity.
--   * What each officer did in the last 7 or 30 days, an officer's characters counted as one person. The Guild Master
--     sees everyone; any other officer sees only their own line.
--   * One page with the guild's numbers for a staff meeting, read when it is opened and ready to copy.
-- Counted from what this client already holds; nothing is sent. The numbers show work OutlawOS can see: talking to
-- people, running a group or helping on Discord is not in them, and the page says so.
----------------------------------------------------------------------
local S = {}
GuildOS.StaffReport = S

local function now() return GetServerTime() end
local function short(n) return type(n) == "string" and (n:match("^([^%-]+)") or n) or nil end
local function me() return short(GuildOS.Compat.PlayerName()) end
function S:SeesAll() return GuildOS.EKO and GuildOS.EKO.IsGMAccount and GuildOS.EKO.IsGMAccount() or false end

S.COLS = {
    { "days", "Days seen", "Days somebody saw them online. OutlawOS keeps the last 30." },
    { "joins", "Recruited", "Members who joined through them and are credited in the join log." },
    { "trials", "Trials", "Trials they approved or declined." },
    { "ranks", "Ranks", "Promotions and demotions." },
    { "kicks", "Removed", "Members they removed from the guild." },
    { "events", "Events", "Calendar events they made, with a date in this time." },
    { "polls", "Polls", "Polls they made." },
    { "reports", "Reports", "Member and problem reports they closed." },
}

-- [short name] = the person's row. An officer's alts, by the guild's alt list, share it.
local function people()
    local rows, by = {}, {}
    local max = GuildOS.db.settings and GuildOS.db.settings.officerMaxRank or 1
    for i = 1, GetNumGuildMembers() or 0 do
        local full, rank, index, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
        if full and index and index <= max then
            local s = short(full)
            local row = by[s]
            if not row then
                row = { name = s, rank = rank, index = index, class = class, seen = {} }
                for _, c in ipairs(S.COLS) do row[c[1]] = 0 end
                for _, k in ipairs(GuildOS:GetLinkedChars(GuildOS:KeyOfRosterName(full)) or {}) do by[short(k)] = by[short(k)] or row end
                by[s] = row
                rows[#rows + 1] = row
            elseif index < row.index then row.name, row.rank, row.index, row.class = s, rank, index, class end
            row.online = row.online or online
        end
    end
    return rows, by
end

function S:Officers(days)
    local rows, by = people()
    local from = now() - days * 86400
    local db = GuildOS.db
    local function add(who, what) local r = who and by[short(who)]; if r then r[what] = r[what] + 1 end end

    for i = 0, math.min(days, 30) - 1 do
        local rec = db.ekoDaily and db.ekoDaily[date("!%Y-%m-%d", now() - i * 86400)]
        for name in pairs(rec and rec.who or {}) do
            local r = by[name]
            if r and not r.seen[i] then r.seen[i] = true; r.days = r.days + 1 end
        end
    end
    local WHAT = { join = "joins", promote = "ranks", demote = "ranks", kick = "kicks" }
    for _, e in ipairs(db.rosterLog and db.rosterLog.events or {}) do
        if (e.timestamp or 0) >= from and WHAT[e.action] then add(e.author, WHAT[e.action]) end
    end
    for _, t in pairs(db.trials or {}) do
        if type(t) == "table" and (tonumber(t.resolvedDate) or 0) >= from and (t.status == "approved" or t.status == "denied") then add(t.resolvedBy, "trials") end
    end
    for _, e in pairs(GuildOS.Calendar and GuildOS.Calendar:GetEvents() or {}) do
        if type(e) == "table" and not e.canceled and (e.when or 0) >= from and (e.when or 0) <= now() then add(e.author, "events") end
    end
    for _, p in pairs(db.polls and db.polls.list or {}) do if type(p) == "table" and (tonumber(p.ts) or 0) >= from then add(p.author, "polls") end end
    for _, r in pairs(db.reports and db.reports.list or {}) do
        if (r.status == "actioned" or r.status == "dismissed") and (r.decidedAt or 0) >= from then add(r.by, "reports") end
    end
    for _, t in pairs(db.problems and db.problems.tickets or {}) do if (t.done or 0) >= from then add(t.by, "reports") end end

    local mine = by[me()]
    if not self:SeesAll() then rows = { mine } end
    table.sort(rows, function(a, b) if a.index ~= b.index then return a.index < b.index end return a.name < b.name end)
    return rows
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
    button("people", "Officer Activity", 140, 0, function() st.view = "people" end)
    button("meeting", "Meeting report", 140, 146, function() st.view = "meeting" end)
    button("d7", "7 days", 74, 310, function() st.days = 7 end)
    button("d30", "30 days", 74, 390, function() st.days = 30 end)
    local copy = UI:CreateButton(panel, "Copy for Discord", 140, 24); copy:SetPoint("TOPRIGHT", 0, 0)
    copy:SetScript("OnClick", function() GuildOS:ShowExportPopup("Meeting report", S:MeetingText(st.days), 380) end)
    local note = UI:CreateText(panel, "", 11, C.textSoft.r, C.textSoft.g, C.textSoft.b); note:SetPoint("TOPLEFT", 0, -32)
    note:SetPoint("RIGHT", panel, "RIGHT", 0, 0); note:SetJustifyH("LEFT"); note:SetWordWrap(false)
    local scroll, child = UI:CreateScrollFrame(panel, "GuildOSStaffReportScroll")
    scroll:SetPoint("TOPLEFT", 0, -54); scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    UI:BindScrollChildWidth(scroll, child)

    local X0, STEP = 230, 92
    local function line(y, i)
        local r = CreateFrame("Frame", nil, child, "BackdropTemplate"); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("TOPRIGHT", 0, -y); r:SetHeight(28)
        r:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8" })
        local c = i % 2 == 0 and C.row1 or C.row2; r:SetBackdropColor(c.r, c.g, c.b, c.a or 1)
        return r
    end
    local function text(p, s, size, x, col, y)
        local f = UI:CreateText(p, s, size, col and col[1] or C.text.r, col and col[2] or C.text.g, col and col[3] or C.text.b)
        if y then f:SetPoint("TOPLEFT", x, -y) else f:SetPoint("LEFT", x, 0) end
        return f
    end
    refresh = function()
        for _, c in pairs({ child:GetChildren() }) do c:Hide(); c:SetParent(nil) end
        for k, k2 in pairs(b) do UI:SetSelected(k2, k == st.view or k == "d" .. st.days) end
        copy:SetShown(st.view == "meeting")
        local y = 0
        if st.view == "people" then
            note:SetText((S:SeesAll() and "Only you see everyone. Each officer sees their own line. " or "Only you and the Guild Master see this. ")
                .. "It counts what OutlawOS can see, so talking to people and helping on Discord is not in it.")
            local h = CreateFrame("Frame", nil, child); h:SetPoint("TOPLEFT", 0, 0); h:SetPoint("TOPRIGHT", 0, 0); h:SetHeight(26)
            text(h, "Officer", 11, 10, { C.gold.r, C.gold.g, C.gold.b })
            for i, c in ipairs(S.COLS) do
                local hit = CreateFrame("Frame", nil, h); hit:SetSize(STEP - 4, 26); hit:SetPoint("LEFT", X0 + (i - 1) * STEP, 0)
                text(hit, c[2], 11, 0, { C.gold.r, C.gold.g, C.gold.b }); UI:AddTooltip(hit, c[2], { c[3] })
            end
            y = 28
            for i, r in ipairs(S:Officers(st.days)) do
                local f = line(y, i)
                text(f, "|cff" .. (r.class and GuildOS:GetClassColorHex(r.class) or "ffffff") .. r.name .. "|r", 12, 10):SetWidth(130)
                local rk = text(f, r.rank or "", 10, 144, { C.textSoft.r, C.textSoft.g, C.textSoft.b }); rk:SetWidth(82); rk:SetWordWrap(false); rk:SetJustifyH("LEFT")
                for j, c in ipairs(S.COLS) do
                    local n = r[c[1]]
                    text(f, n > 0 and tostring(n) or "\226\128\147", 12, X0 + (j - 1) * STEP, n == 0 and { C.textSoft.r, C.textSoft.g, C.textSoft.b } or nil)
                end
                y = y + 30
            end
        else
            note:SetText("Read from this computer just now. Copy it, or show it on stream.")
            local f = CreateFrame("Frame", nil, child); f:SetPoint("TOPLEFT", 0, 0); f:SetPoint("TOPRIGHT", 0, 0)
            for _, p in ipairs(S:Meeting(st.days)) do
                text(f, p[1], 15, 10, { C.gold.r, C.gold.g, C.gold.b }, y); y = y + 24
                for _, l in ipairs(p[2]) do text(f, l, 13, 24, nil, y); y = y + 20 end
                y = y + 10
            end
            f:SetHeight(math.max(1, y))
        end
        child:SetHeight(y + 10)
    end
    return refresh
end
