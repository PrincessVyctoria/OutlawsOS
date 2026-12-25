----------------------------------------------------------------------
-- OutlawOS - The Now tab by rank (2.41.00). The same page for everybody: what matters to your rank and roles comes
-- first, then what fits the interests you picked. Nothing is hidden and nothing new is sent or saved, but your choice.
--   V:Roles()      the views that are yours, from your rank and the roles you were given (two roles: both)
--   V:Lines()      a few live lines for the top of "Needs me", each a way in
--   V:Arrange(l)   the to-dos themselves, your role's first
--   V:Sections()   the order of the left column; V:CardFirst() the card that leads the right one
-- The switch under the list shows another of your views; leadership can look at every view.
----------------------------------------------------------------------
local V = {}
GuildOS.NowView = V

-- `first`: tags of Agora:NeedsMe, most important first. Activity in the middle shows five rows; last, it fills the tab.
V.DEF = {
    gm        = { label = "Guild Master", first = { "mentorapp", "away", "soon", "trials", "joins" }, order = { "needs", "feed", "up", "raffle" } },
    officer   = { label = "Officer", first = { "joins", "soon", "trials", "inactive" }, order = { "needs", "feed", "up", "raffle" } },
    marshal   = { label = "Raid Marshal", first = { "answer" }, order = { "needs", "up", "feed", "raffle" } },
    recruiter = { label = "Recruiter", first = { "applicants", "joins", "soon", "trials" }, order = { "needs", "feed", "up", "raffle" } },
    organizer = { label = "Event Organizer", first = { "answer" }, order = { "up", "needs", "raffle", "feed" }, card = "events" },
    mentor    = { label = "Mentor", first = { "mentee", "answer" }, order = { "needs", "up", "feed", "raffle" }, card = "chat" },
    veteran   = { label = "Veteran Outlaw", first = { "mentee", "answer" }, order = { "needs", "up", "raffle", "feed" }, card = "events" },
    recruit   = { label = "Recruit", first = { "answer" }, order = { "needs", "up", "feed", "raffle" }, card = "chat" },
    outlaw    = { label = "Outlaw", first = { "answer" }, order = { "needs", "up", "raffle", "feed" } },
}
V.ALL = { "gm", "officer", "marshal", "recruiter", "organizer", "mentor", "veteran", "outlaw", "recruit" }
local BY_RANK = { ["guild master"] = "gm", ["gm alt"] = "gm", ["co-guild master"] = "gm", ["officer"] = "officer",
    ["raid marshal"] = "marshal", ["veteran outlaw"] = "veteran", ["recruit"] = "recruit" }
local BY_ROLE = { ["Recruiter"] = "recruiter", ["Event Organizer"] = "organizer", ["Raid Leader"] = "marshal", ["Officer"] = "officer", ["Mentor"] = "mentor" }
local LINES, EXTRA = 3, 2

local function now() return GetServerTime() end

-- Kept until the rank or a role changes; asked for on every repaint.
local roles, rolesFor, rolesAt
function V:Roles()
    local _, rank, idx = GetGuildInfo("player")
    local sig = tostring(rank) .. tostring(idx)
    if roles and rolesFor == sig and GetTime() - rolesAt < 60 then return roles end
    local got, E = {}, GuildOS.EKO
    local me = GuildOS.Compat.PlayerName()
    local names = { me }
    local main = E and E.MainOf and E:MainOf(me)
    if main and main ~= me then names[2] = main end
    rank = tostring(rank or ""):lower()
    if BY_RANK[rank] then got[BY_RANK[rank]] = true end
    if idx == 0 then got.gm = true end
    for _, n in ipairs(names) do
        local r = GuildOS.AssignedRole and BY_ROLE[GuildOS:AssignedRole(n) or ""]
        if r then got[r] = true end
        for _, l in ipairs(E and E.LEADERS or {}) do if l.name == n and BY_ROLE[l.role] then got[BY_ROLE[l.role]] = true end end
    end
    if got.gm then got.officer = nil end   -- the Guild Master's view holds the officers' already
    if rank == "herald" and not got.recruiter and not got.organizer and not got.mentor then
        got[GuildOS.IsRecruiterPlayer and GuildOS:IsRecruiterPlayer(me) and "recruiter" or "organizer"] = true
    end
    -- Heralds and Raid Marshals may do officer work too, but their own role is their view; their to-dos stay in it.
    if not next(got) and GuildOS:IsOfficer() then got.officer = true end
    roles = {}
    for _, k in ipairs(self.ALL) do if got[k] then roles[#roles + 1] = k end end
    if #roles == 0 then roles[1] = "outlaw" end
    rolesFor, rolesAt = sig, GetTime()
    return roles
end

-- What the switch goes through: nil (your own, combined), then one view at a time.
function V:Choices()
    local mine, out, seen = self:Roles(), {}, {}
    if #mine == 1 then seen[mine[1]] = true end   -- the same as "your own"
    local function add(k) if not seen[k] then seen[k] = true; out[#out + 1] = k end end
    local lead = GuildOS:IsOfficer()
    if #mine > 1 or lead then for _, k in ipairs(mine) do add(k) end end
    if lead then for _, k in ipairs(self.ALL) do add(k) end
    elseif mine[1] ~= "outlaw" and mine[1] ~= "recruit" then add("outlaw") end
    return out
end
local function profile()
    GuildOS.db.profile = GuildOS.db.profile or {}
    return GuildOS.db.profile
end
function V:Active()
    local pick = GuildOS.db and profile().nowView
    if pick then
        for _, k in ipairs(self:Choices()) do if k == pick then return { k }, true end end
    end
    return self:Roles(), false
end
function V:Next()
    local list, pick = self:Choices(), profile().nowView
    local at = 0
    for i, k in ipairs(list) do if k == pick then at = i end end
    profile().nowView = list[at + 1]
end
function V:Label()
    local act, picked = self:Active()
    if not picked and #act > 1 then return self.DEF[act[1]].label .. " + " .. self.DEF[act[2]].label .. (#act > 2 and " +" .. (#act - 2) or "") end
    return self.DEF[act[1]].label .. (picked and " view" or "")
end

local DEFAULT = { "needs", "up", "raffle", "feed" }
function V:Sections() return self.DEF[self:Active()[1]].order or DEFAULT end
function V:CardFirst()
    for _, k in ipairs(self:Active()) do if self.DEF[k].card then return self.DEF[k].card end end
    return nil
end

-- The to-dos in your roles' order (one from each role in turn, so two roles share the top); the rest as they came.
function V:Arrange(list)
    local act, out, used, by = self:Active(), {}, {}, {}
    for _, item in ipairs(list) do if item.tag and not by[item.tag] then by[item.tag] = item end end
    for i = 1, 6 do
        for _, k in ipairs(act) do
            local item = by[self.DEF[k].first[i] or ""]
            if item and not used[item] then used[item] = true; out[#out + 1] = item end
        end
    end
    for _, item in ipairs(list) do if not used[item] then out[#out + 1] = item end end
    return out
end

----------------------------------------------------------------------
-- The lines
----------------------------------------------------------------------
local function allowed(id) return GuildOS.UI:IsFeatureAllowed(GuildOS.UI:GetFeature(id)) end
local function line(text, id, sub, filter) return { text = text, id = id, sub = sub, filter = filter } end
local function clean(s) return GuildOS.SanitizeUserText and GuildOS:SanitizeUserText(s or "?") or s or "?" end

local function nextOf(raids)
    local cal = GuildOS.Calendar
    for _, e in ipairs(cal and cal:GetUpcoming(false) or {}) do
        if (cal.IsRaid(e) and true or false) == raids then return e end
    end
end
local function eventLine(e, raids)
    if not e then return nil end
    local cal = GuildOS.Calendar
    local c = cal:GetComposition(e)
    local text = string.format("%d going: %s", c.yes, clean(e.title))   -- the count first: a long title is cut
    if raids and not cal:IsWebEvent(e) then return line(text, "raids", "raidnight", e.id) end
    return line(text, "guild", "calendar", e.when)
end
local function mentorLine()
    local M = GuildOS.Mentorship
    if not M then return nil end
    local pair, as = M:MyActivePair()
    if pair and as == "mentee" then return line("Your Mentor: " .. clean(pair.mentor), "mentorship") end
    if pair then return nil end
    return line(M:MyRequest() and "You asked for a Mentor" or "Find a Mentor", "mentorship")
end
local function askingLine()
    local M = GuildOS.Mentorship
    if not M or M:IsMentor(UnitName("player")) then return nil end   -- a Mentor has it among the to-dos
    local n = #M:OpenRequests()
    return n > 0 and line(string.format("%d waiting for a Mentor", n), "mentorship") or nil
end
local function raffleLine()
    local E = GuildOS.EKO
    if not (E and E.NextDrawAt and E.Until) then return nil end
    return line("Raffle draw in " .. (E.Until(E:NextDrawAt()):gsub(" %d+h$", "")), "guild", "raffle")
end
local function trialLine()
    local T = GuildOS.TrialTracker
    local key = GuildOS:GetPlayerKey(GuildOS.Compat.PlayerName(), GetRealmName())
    local left = T and GuildOS.db.trials and GuildOS.db.trials[key] and T:GetDaysRemaining(key)
    if not left then return nil end
    return line(left == 0 and "Your trial is ready for review" or string.format("Your trial: %d day%s left", left, left == 1 and "" or "s"), "mychar")
end
local function signupLine()
    local n = 0
    for _, core in pairs(GuildOS.db.cores or {}) do
        for _ in pairs(type(core) == "table" and type(core.signups) == "table" and core.signups or {}) do n = n + 1 end
    end
    return n > 0 and line(string.format("%d core sign-up%s waiting", n, n == 1 and "" or "s"), "raids", "cores") or nil
end
local function joinLine()
    if GuildOS:IsOfficer() then return nil end   -- among an officer's to-dos already
    local n = GuildOS.JoinRequests and GuildOS.JoinRequests:OpenCount("guild") or 0
    return n > 0 and line(string.format("%d open join request%s", n, n == 1 and "" or "s"), "recruitment") or nil
end
local function applicantLine()
    if GuildOS:IsOfficer() then return nil end
    local n = GuildOS.Agora and GuildOS.Agora.ApplicantsWaiting and GuildOS.Agora:ApplicantsWaiting() or 0
    return n > 0 and line(string.format("%d applicants waiting", n), "recruitment", "scanner") or nil
end
local function weekLine()
    local n, limit = 0, now() + 7 * 86400
    for _, e in ipairs(GuildOS.Calendar and GuildOS.Calendar:GetUpcoming(false) or {}) do if e.when <= limit then n = n + 1 end end
    return line(string.format("%d event%s in the next 7 days", n, n == 1 and "" or "s"), "guild", "calendar")
end
local function groupLine()
    local G = GuildOS.Groups
    if not (G and G.ActiveList) then return nil end
    local n = 0
    for _ in ipairs(G:ActiveList(GuildOS.db.lfgGroups, now()) or {}) do n = n + 1 end
    return line(n > 0 and string.format("%d group%s forming now", n, n == 1 and "" or "s") or "Start a dungeon group", "groups")
end
local function craftLine()
    local C = GuildOS.CraftOrders
    local n = C and C.InboxCount and C:InboxCount() or 0
    return n > 0 and line(string.format("%d craft order%s you can fill", n, n == 1 and "" or "s"), "recipes") or nil
end

local raidLine = function() return eventLine(nextOf(true), true) end
local funLine = function() return eventLine(nextOf(false), false) end
V.LINES = {
    recruit = { trialLine, mentorLine },
    outlaw = {},
    veteran = { askingLine },
    recruiter = { applicantLine, joinLine },
    marshal = { raidLine, signupLine },
    organizer = { funLine, weekLine, raffleLine },
    mentor = { function()
        local M = GuildOS.Mentorship
        local n = M and #M:MenteesOf(GuildOS.Compat.PlayerName()) or 0
        return n > 0 and line(string.format("%d member%s you mentor", n, n == 1 and "" or "s"), "mentorship") or nil
    end },
    officer = {}, gm = {},
}
-- By the interest's place in GuildOS.Interests.LIST; the four without a line change nothing.
V.BY_INTEREST = { raidLine, groupLine, nil, craftLine, funLine, nil, mentorLine, askingLine }

-- Your roles' lines, then your interests': each to one screen, no line twice.
function V:Lines()
    local role, extra, seen = {}, {}, {}
    local function take(fn, list, max)
        if #list >= max or seen[fn] then return end
        seen[fn] = true
        local ok, l = GuildOS:SafeCall(fn)
        if ok and type(l) == "table" and allowed(l.id) then list[#list + 1] = l end
    end
    local act, picked = self:Active()
    for i = 1, 3 do for _, k in ipairs(act) do local fn = self.LINES[k][i]; if fn then take(fn, role, LINES) end end end
    local I = GuildOS.Interests
    local mask = not picked and I and I:Mine()
    if mask and mask > 0 then
        for i = 1, #I.LIST do if I.Has(mask, i) and self.BY_INTEREST[i] then take(self.BY_INTEREST[i], extra, EXTRA) end end
    end
    return role, extra
end
