-- Raids > Raid Night, the part without a window (2.13.00): which raids it shows, the weekly sign-up, moving up from
-- standby, who has not answered, inviting everybody, and the text for Discord. The answers themselves live in the
-- calendar's events (Modules/Calendar.lua: Rsvp, Seat, Lineup). The page is UI/RaidNightPanel.lua.
local GuildOS = _G.GuildOS
local RN = {}
GuildOS.RaidNight = RN

local SETTLE = 75            -- seconds after login before anything is answered: the raids and answers arrive first
local WEEKLY_AHEAD = 8 * 86400
local INVITE_EVERY = 0.4
local INVITE_WAIT = 90       -- how long the invites wait for the first person to join, so the party can become a raid
RN.ROLE_NAME = { TANK = "Tank", HEALER = "Healer", DPS = "Damage" }

local function cal() return GuildOS.Calendar end
local function short(n) return type(n) == "string" and (n:match("^([^-]+)") or n) or "" end
local function me() return GuildOS.Compat.PlayerName() end

-- What this account remembers, by character: weekly[character][raid] = role, and the role last picked.
local function store()
    local c = GuildOS.db and GuildOS.db.calendar
    if not c then return { weekly = {}, role = {} } end
    c.night = type(c.night) == "table" and c.night or {}
    c.night.weekly = type(c.night.weekly) == "table" and c.night.weekly or {}
    c.night.role = type(c.night.role) == "table" and c.night.role or {}
    return c.night
end

-- The raids still ahead, soonest first; one that started stays until the calendar lets it go.
function RN:Raids()
    local out = {}
    if not (cal() and GuildOS.db and GuildOS.db.calendar) then return out end
    for _, e in ipairs(cal():GetUpcoming(false)) do
        if (e.kind or "RAID") == "RAID" then out[#out + 1] = e end
    end
    return out
end

----------------------------------------------------------------------
-- The member's own spot
----------------------------------------------------------------------
function RN:LastRole()
    local r = store().role[me()]
    if r then return r end
    local mine = GuildOS.RaidSignup and GuildOS.RaidSignup.Mine and GuildOS.RaidSignup:Mine()
    return type(mine) == "table" and ({ tank = "TANK", healer = "HEALER", mdps = "DPS", rdps = "DPS" })[mine.role] or nil
end

-- where = "in" (n-th of its role), "wait" (n-th in line for its role), "maybe", "no", or nil without an answer.
function RN:Spot(e, line)
    local mine = cal():MyRsvp(e)
    if not mine then return nil end
    if mine.status == "tentative" then return "maybe", nil, mine end
    if mine.status == "no" then return "no", nil, mine end
    line = line or cal():Lineup(e)
    for _, role in ipairs(cal().ROLES) do
        for i, r in ipairs(line[role]) do if e.rsvps[r.key] == mine then return "in", i, mine end end
    end
    local n = 0
    for _, r in ipairs(line.wait) do
        if r.role == (mine.role or "DPS") then n = n + 1 end
        if e.rsvps[r.key] == mine then return "wait", n, mine end
    end
end

function RN:Answer(e, status, role, late)
    if role then store().role[me()] = role end
    cal():Rsvp(e.id, status, role, { late = late })
end

----------------------------------------------------------------------
-- Sign me up every week
----------------------------------------------------------------------
local function weeklyKey(e)
    if type(e.series) == "table" and e.series.id then return "s:" .. tostring(e.series.id) end
    return "t:" .. strtrim(tostring(e.title or "")):lower()
end
function RN:IsWeekly(e) return (store().weekly[me()] or {})[weeklyKey(e)] ~= nil end
function RN:SetWeekly(e, role)
    local s = store()
    s.weekly[me()] = s.weekly[me()] or {}
    s.weekly[me()][weeklyKey(e)] = role
    if next(s.weekly[me()]) == nil then s.weekly[me()] = nil end
end

-- Answers the raids of the next week this character asked to be in every week. One that has an answer is left alone, so
-- "Can't" for one week stays, and so does being taken off by the raid's leader.
function RN:RunWeekly()
    local want = store().weekly[me()]
    if not want then return end
    local now = GetServerTime()
    for _, e in ipairs(self:Raids()) do
        local role = want[weeklyKey(e)]
        if role and (e.when or 0) > now and (e.when or 0) - now <= WEEKLY_AHEAD and not cal():MyRsvp(e)
            and not cal():IsWebEvent(e) and not cal():SignupBlock(e) then
            cal():Rsvp(e.id, "yes", role)
            GuildOS:Print(string.format("You are signed up for %s on %s, as you asked for every week. Change it in Raids > Raid Night.",
                tostring(e.title or "the raid"), date("%A", e.when)))
        end
    end
end

-- A spot opened and this member was next in line: their own client says so to them, and to clients that do not work the
-- list out themselves.
function RN:MoveUp()
    local now = GetServerTime()
    for _, e in ipairs(self:Raids()) do
        local mine = cal():MyRsvp(e)
        if mine and mine.status == "wait" and (e.when or 0) > now and not cal():IsWebEvent(e) and self:Spot(e) == "in" then
            cal():Rsvp(e.id, "yes", mine.role, { promoted = true })
            local now2 = cal():MyRsvp(e)
            if now2 and now2.status == "yes" then
                GuildOS:Print(string.format("A spot opened up: you are in for %s on %s!", tostring(e.title or "the raid"), date("%A", e.when)))
            end
        end
    end
end

-- The calendar changed. The page is drawn at once; the rest waits a moment, so a burst of answers counts once.
function RN:Changed()
    if self.uiRefresh then GuildOS:SafeCall(self.uiRefresh) end
    if not self.settled or self.waiting then return end
    self.waiting = true
    GuildOS.Compat.After(5, function()
        RN.waiting = nil
        GuildOS:SafeCall(RN.MoveUp, RN)
    end)
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        GuildOS.Compat.After(SETTLE + math.random(0, 45), function()
            RN.settled = true
            GuildOS:SafeCall(RN.RunWeekly, RN)
            GuildOS:SafeCall(RN.MoveUp, RN)
        end)
    end)
end

----------------------------------------------------------------------
-- For who leads
----------------------------------------------------------------------
-- The guild roster by name: { full, class, online }.
function RN:Roster()
    local out = {}
    for i = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do
        local name, _, _, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
        if type(name) == "string" then out[short(name)] = { name = short(name), full = name, class = class, online = online and true or false, level = level } end
    end
    return out
end

-- Raiders (on a core, or on the raid sign-up list) nobody has an answer from, by name; an answer from another character
-- of theirs counts.
function RN:NoAnswer(e)
    if not e or cal():IsWebEvent(e) then return {} end
    -- 2.13.01: kept for a minute, or until an answer comes in; the names are only looked up, never copied.
    local count, newest = 0, 0
    for _, r in pairs(e.rsvps or {}) do count = count + 1; newest = math.max(newest, tonumber(r.ts) or 0) end
    local c, now = self._none, GetTime and GetTime() or 0
    if c and c.id == e.id and c.count == count and c.newest == newest and now - c.at < 60 then return c.list end
    local want, answered = {}, {}
    local CM = GuildOS.CoreManager
    if CM and CM.GetSortedNames then
        for _, core in ipairs(CM:GetSortedNames() or {}) do
            for _, m in pairs(CM:GetMembers(core)) do if type(m) == "table" and type(m.name) == "string" then want[short(m.name)] = true end end
        end
    end
    if GuildOS.RaidSignup and GuildOS.RaidSignup.List then
        for _, r in ipairs(GuildOS.RaidSignup:List()) do want[short(r.name)] = true end
    end
    for k in pairs(e.rsvps or {}) do
        for _, c in ipairs(GuildOS:GetLinkedChars(k)) do answered[short(c)] = true end
        answered[short(k)] = true
    end
    local out = {}
    for n in pairs(answered) do want[n] = nil end
    if next(want) then
        for i = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do
            local name = GetGuildRosterInfo(i)
            local n = short(name)
            if want[n] then out[#out + 1] = n; want[n] = nil end
        end
    end
    table.sort(out)
    self._none = { id = e.id, count = count, newest = newest, at = now, list = out }
    return out
end

-- Invites everybody who is in and online. The party becomes a raid as soon as somebody joins, and the rest follow.
function RN:InviteAll(e)
    if self.inviting then GuildOS:Print("The invites are still going out.") return end
    if not GuildOS.Compat.CanInvite() then GuildOS:Print("Only the group's leader or an assistant can invite.") return end
    local C, roster, line = GuildOS.Compat, self:Roster(), cal():Lineup(e)
    local queue, off = {}, {}
    local inside = C.GroupRoster()
    for _, role in ipairs(cal().ROLES) do
        for _, r in ipairs(line[role]) do
            local g = roster[short(r.name)]
            if short(r.name) == me() or C.InGroup(inside, r.key) then -- already here
            elseif g and g.online then queue[#queue + 1] = g.full
            else off[#off + 1] = short(r.name) end
        end
    end
    if #queue > 0 then GuildOS:Print(string.format("Inviting %d raider%s.", #queue, #queue == 1 and "" or "s"))
    else GuildOS:Print("Nobody left to invite: everyone who is online is already here.") end
    if #off > 0 then GuildOS:Print("Not online: " .. table.concat(off, ", ")) end
    if #queue == 0 then return end
    self.inviting = true
    local sent, waited = 0, 0
    local function step()
        local count = select(2, C.GroupRoster()) or 0
        local raid = IsInRaid and IsInRaid()
        if not raid and count >= 2 and count + #queue > 5 then C.ConvertToRaid(); raid = IsInRaid and IsInRaid() end
        if #queue == 0 then RN.inviting = nil return end
        if not raid and sent + math.max(count, 1) >= 5 then
            waited = waited + INVITE_EVERY
            if waited > INVITE_WAIT then
                RN.inviting = nil
                GuildOS:Print(string.format("Nobody has joined yet, so %d invites are waiting. Press Invite All again once somebody is in.", #queue))
                return
            end
        else
            C.InviteUnit(table.remove(queue, 1)); sent = sent + 1
        end
        C.After(INVITE_EVERY, step)
    end
    step()
end

-- The raid as a Discord message: the time as Discord shows it to each reader.
function RN:DiscordText(e)
    local line, t = cal():Lineup(e), {}
    local when = math.floor(tonumber(e.when) or 0)
    t[#t + 1] = "**" .. tostring(e.title or "Raid") .. "**"
    t[#t + 1] = string.format("<t:%d:F> (<t:%d:R>)", when, when)
    t[#t + 1] = "Raid leader: " .. short(e.lead or e.author or "?")
    t[#t + 1] = string.format("Signed up: %d%s", line.total, line.size > 0 and (" / " .. line.size) or "")
    for _, r in ipairs({ { "TANK", "Tanks" }, { "HEALER", "Healers" }, { "DPS", "Damage" } }) do
        local names = {}
        for i, x in ipairs(line[r[1]]) do names[i] = short(x.name) .. (x.late and " (late)" or "") end
        local cap = line.cap[r[1]]
        t[#t + 1] = ""
        t[#t + 1] = string.format("**%s** %d%s", r[2], #names, cap and (" / " .. cap) or "")
        t[#t + 1] = #names > 0 and table.concat(names, ", ") or "Nobody yet"
    end
    local function more(label, list)
        if #list == 0 then return end
        local names = {}
        for i, x in ipairs(list) do names[i] = short(x.name) end
        t[#t + 1] = ""; t[#t + 1] = "**" .. label .. "** " .. table.concat(names, ", ")
    end
    more("Standby", line.wait); more("Maybe", line.maybe)
    t[#t + 1] = ""; t[#t + 1] = "Sign up in game: OutlawOS > Raids > Raid Night"
    return table.concat(t, "\n")
end
