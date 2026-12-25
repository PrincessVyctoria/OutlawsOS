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

-- The raids to step through, soonest first: those ahead (one that started stays three hours) and, before them, the ones of
-- the last three days that have a report. Always the same table, filled again: read it at once. Second: the first one ahead.
local raids = {}
local PAST = 3 * 86400
local function sooner(a, b) if (a.when or 0) ~= (b.when or 0) then return (a.when or 0) < (b.when or 0) end return tostring(a.id) < tostring(b.id) end
function RN.IsPast(e) return GetServerTime() > (e.when or 0) + 3 * 3600 or (e.recap ~= nil and GetServerTime() > (e.recap.z or 0) + 1800) end
function RN:Raids()
    wipe(raids)
    if not (cal() and GuildOS.db and GuildOS.db.calendar) then return raids, nil end
    local now, C, first = GetServerTime(), cal(), nil
    for _, e in pairs(C:GetEvents()) do
        local w = tonumber(e.when) or 0
        if not e.canceled and w > now - PAST and (e.recap or w > now - 3 * 3600) and C.IsRaid(e) and C:VisibleToGuild(e) then raids[#raids + 1] = e end
    end
    table.sort(raids, sooner)
    for i = 1, #raids do if not RN.IsPast(raids[i]) then first = raids[i] break end end
    return raids, first
end

----------------------------------------------------------------------
-- The raids of WoW: Forever: who gets in, and a line for each boss (2.30.00)
----------------------------------------------------------------------
-- has = what opens it; one = one in the group is enough. notes: "Boss|what to do", a line each; read only when the window
-- for them opens.
RN.INFO = {
    { find = { "onyxia" }, level = 60, size = 40, item = 16309, has = "Drakefire Amulet", more = "Fire resistance helps.", bosses = 1, notes = [[
Onyxia, on the ground|Only the tank in front. Everyone else at her sides, never at the tail, and away from the eggs.
Onyxia, in the air|Spread out. Move out of the line she faces when she takes a deep breath. Kill the whelps.
Onyxia, landed again|Fear every 20 seconds or so: Fear Ward and Tremor Totem. Stay off the cracks in the floor.]] },
    { find = { "upper blackrock", "ubrs", "blackrock spire" }, level = 58, size = 10, item = 12344, has = "Seal of Ascension", one = true, notes = [[
Pyroguard Emberseer|Kill the guards one by one first. Second tank taunts when the fire stacks get high.
Solakar Flamewreath|Pull each wave to the middle and kill it together. Don't touch the eggs.
Goraluk Anvilcrack|Clear the guards around him first. Then tank and hit.
Gyth and Rend Blackhand|Point Gyth away from the group. Second tank grabs Rend when he lands.
The Beast|Tank with your back to a wall. Fear Ward or Tremor Totem for the roar.
General Drakkisath|Two people pull his guards away and they die first. Stay out of the fire.]] },
    { find = { "barrow" }, level = 60, size = 10, more = "The last 3 bosses need the Brooch of the Wardens.", bosses = 8, notes = [[
Chillhowl|Stay 5 yards apart. Swap tanks at about 10 stacks of Bitter Cold.
Elder Tangleclaw|Everyone on his totems, the fire one first. Save cooldowns for 30%.
Khalith the Dreadspinner|Khalith can't be tanked: keep her slowed. Both spiders die together.
Well of Sorrow|Someone always in melee range. It's a race, so save cooldowns.
Amethrax|Tank against a wall, away from the group. Taunt after every Crystal Breaker.
Del'lynar Songwood|Behind the locked door. Soak the orb in two groups, away from his images.
Ravus and Darlissa|Behind the locked door. A tank on each, more than 30 yards apart.
Sonya Darkhallow|Last boss, behind the locked door. No tested plan yet: read her abilities first.]] },
    { find = { "hyjal" }, level = 60, size = 20, bosses = 13, notes = [[
Bandalar|Face him away. Marked by lightning? Run out. Second tank picks up the treants.
Ancient of Decay|Carry the disease to the edge before it's cured. Move together when mushrooms grow.
Time-Lost Battalion|Three commanders in turn, then all at once. Never stand in front of Basaltus.
Sylvestris Dusksong|She and the bird share health: hit the one without the shield. Stay spread.
Old Gloomlurker|Find and kill the hidden Horrors fast. Keep both tanks high on threat.
Gharalis the Abyssal|Collect the three pearls. Save cooldowns for the ghost.
Kathris the Haunted|Interrupt every Shriek. Kill the ghosts before they reach her.
Anara Chillwind|Only dispel a mark once that player is at the edge.
Elder Minderel|Kill the two Huntresses apart from each other, then heal Ala'ro to full.
Tracker Stillwind|Stay near the middle so the wind can't blow you off. Swap tanks.
Council of Thorns|Interrupt every Tranquility. Pull them apart.
Nythus the Dreambound|Face the breath away. Kill the brambles before they finish casting.
The Wild King|Break cocoons, then kill spirits. If a spirit follows you, run.]] },
}
function RN.Info(name)
    if type(name) ~= "string" then return nil end
    name = name:lower()
    for _, i in ipairs(RN.INFO) do for _, f in ipairs(i.find) do if name:find(f, 1, true) then return i end end end
end

-- Whether this character has what opens the raid: true in the bags, "bank", false; nil where nothing is asked.
function RN:Key(e)
    local i = RN.Info(e and e.title)
    if not (i and i.item) then return nil, i end
    if (GuildOS.Compat.GetItemCount(i.item) or 0) > 0 then return true, i end
    return (GuildOS.Compat.GetItemCount(i.item, true) or 0) > 0 and "bank" or false, i
end

-- Another event this member said yes to that starts within three hours of this one.
function RN:Overlap(e)
    for _, o in pairs(cal():GetEvents()) do
        if o.id ~= e.id and not o.canceled and math.abs((o.when or 0) - (e.when or 0)) < 3 * 3600 then
            local r = cal():MyRsvp(o)
            if r and r.status == "yes" then return o end
        end
    end
end

-- Class buffs nobody on the list brings, as text, or nil. `line` = Calendar:Lineup.
local BUFFS = { { "PRIEST", "Priest" }, { "MAGE", "Mage" }, { "DRUID", "Druid" }, { "PALADIN", "Paladin" }, { "WARLOCK", "Warlock" } }
RN.BUFF_TIP = "Priest: Fortitude. Mage: Intellect. Druid: Mark of the Wild. Paladin: blessings. Warlock: summons and Healthstones."
local seen = {}
function RN:MissingBuffs(line)
    if line.total < 5 then return nil end
    wipe(seen)
    for _, role in ipairs(cal().ROLES) do for _, r in ipairs(line[role]) do if r.class then seen[r.class] = true end end end
    local s
    for _, b in ipairs(BUFFS) do if not seen[b[1]] then s = s and (s .. ", " .. b[2]) or ("No " .. b[2]) end end
    return s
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

-- also, first (2.30.00): other roles they can play, and whether it is their first time; nil leaves them as they were.
local opts = { full = true }
function RN:Answer(e, status, role, late, also, first)
    if role then store().role[me()] = role end
    local had = cal():MyRsvp(e)
    local key = self:Key(e)
    opts.late, opts.also, opts.first = late, had and had.also, had and had.first
    if key == nil then opts.key = nil else opts.key = key == true end
    if also ~= nil then opts.also = also or nil end
    if first ~= nil then opts.first = first or nil end
    cal():Rsvp(e.id, status, role, opts)
end

-- The key came into the bags, or left them, since the answer: say so once.
function RN:RefreshKeys()
    for _, e in ipairs(self:Raids()) do
        local mine = not RN.IsPast(e) and cal():MyRsvp(e)
        if mine and not mine.by and (mine.status == "yes" or mine.status == "wait") then
            local key = self:Key(e)
            if key ~= nil and (key == true) ~= (mine.key == true) then self:Answer(e, "yes", mine.role, mine.late) return end
        end
    end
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
    for _, e in ipairs((self:Raids())) do
        local role = want[weeklyKey(e)]
        if role and (e.when or 0) > now and (e.when or 0) - now <= WEEKLY_AHEAD and not cal():MyRsvp(e)
            and not cal():IsWebEvent(e) and not cal():SignupBlock(e) then
            self:Answer(e, "yes", role, nil, nil, self.LooksFirst and self:LooksFirst(e) or nil)
            GuildOS:Print(string.format("You are signed up for %s on %s, as you asked for every week. Change it in Raids > Raid Night.",
                tostring(e.title or "the raid"), date("%A", e.when)))
        end
    end
end

-- A spot opened and this member was next in line: their own client says so to them, and to clients that do not work the
-- list out themselves.
function RN:MoveUp()
    local now = GetServerTime()
    for _, e in ipairs((self:Raids())) do
        local mine = cal():MyRsvp(e)
        if mine and mine.status == "wait" and (e.when or 0) > now and not cal():IsWebEvent(e) and self:Spot(e) == "in" then
            cal():Rsvp(e.id, "yes", mine.role, { promoted = true, late = mine.late })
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
        GuildOS:SafeCall(RN.ClaimMarks, RN)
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
            GuildOS:SafeCall(RN.RefreshKeys, RN)
            GuildOS:SafeCall(RN.Tidy, RN)
            GuildOS:SafeCall(RN.ClaimMarks, RN)
        end)
    end)
end

----------------------------------------------------------------------
-- For who leads
----------------------------------------------------------------------
-- Who is online, and which raiders have no answer, read from the guild roster in one pass: once a minute while the page is
-- open, or when an answer changes who is missing. Both tables are filled again, never made again.
RN.online, RN.missing = {}, {}
local want, answered, at, seenId, seenN, seenT = {}, {}, -99, nil, 0, 0
function RN:Scan(e, force)
    local n, newest = 0, 0
    for _, r in pairs(e.rsvps or seen) do if type(r) == "table" then n = n + 1; if (tonumber(r.ts) or 0) > newest then newest = tonumber(r.ts) or 0 end end end
    local now = GetTime and GetTime() or 0
    if not force and seenId == e.id and now - at < 60 then
        if seenN == n and seenT == newest then return end
        if now - at < 15 then   -- answers coming in one after another: only who just answered leaves the list
            seenN, seenT = n, newest
            for i = #self.missing, 1, -1 do
                local k = GuildOS:GetPlayerKey(self.missing[i])
                if k and e.rsvps and e.rsvps[k] then table.remove(self.missing, i) end
            end
            return
        end
    end
    seenId, seenN, seenT, at = e.id, n, newest, now
    wipe(want); wipe(answered); wipe(self.online); wipe(self.missing)
    if not cal():IsWebEvent(e) then
        local CM, RS = GuildOS.CoreManager, GuildOS.RaidSignup
        if CM and CM.GetSortedNames then
            for _, core in ipairs(CM:GetSortedNames() or {}) do
                for _, m in pairs(CM:GetMembers(core)) do if type(m) == "table" and type(m.name) == "string" then want[short(m.name)] = true end end
            end
        end
        if RS and RS.List then for _, r in ipairs(RS:List()) do want[short(r.name)] = true end end
        for k in pairs(e.rsvps or answered) do
            for _, c in ipairs(GuildOS:GetLinkedChars(k)) do want[short(c)] = nil end
            want[short(k)] = nil
            answered[short(k)] = true
        end
    end
    for i = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do
        local name, _, _, _, _, _, _, _, on = GetGuildRosterInfo(i)
        name = short(name)
        if on and answered[name] then self.online[name] = true end
        if want[name] then self.missing[#self.missing + 1] = name; want[name] = nil end
    end
    table.sort(self.missing)
end

-- Invites everybody who is in and online. The party becomes a raid as soon as somebody joins, and the rest follow.
function RN:InviteAll(e)
    if self.inviting then GuildOS:Print("The invites are still going out.") return end
    if not GuildOS.Compat.CanInvite() then GuildOS:Print("Only the group's leader or an assistant can invite.") return end
    local C, line, roster = GuildOS.Compat, cal():Lineup(e), {}
    for _, role in ipairs(cal().ROLES) do for _, r in ipairs(line[role]) do roster[short(r.name)] = false end end
    for i = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do   -- only who is on the list
        local full, _, _, _, _, _, _, _, on = GetGuildRosterInfo(i)
        if on and roster[short(full)] == false then roster[short(full)] = full end
    end
    local queue, off = {}, {}
    local inside = C.GroupRoster()
    for _, role in ipairs(cal().ROLES) do
        for _, r in ipairs(line[role]) do
            local g = roster[short(r.name)]
            if short(r.name) == me() or C.InGroup(inside, r.key) then -- already here
            elseif g then queue[#queue + 1] = g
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

----------------------------------------------------------------------
-- 2.30.00: links, the half-hour reminder, what happened, stars and Marks
----------------------------------------------------------------------
-- Opens the window on a raid.
function RN:Open(id)
    self.want = id
    GuildOS.UI:OpenWindow("raids", "raidnight", id)
end

-- "[Raid: Onyxia's Lair]" in chat, made a link while it is shown; nothing but plain text is ever sent.
local function linkify(title) return "|cffffc040|Haddon:outlawos:raid:" .. title .. "|h[Raid: " .. title .. "]|h|r" end
local function filter(_, _, msg, author, ...)
    if GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(msg) then return false end
    if type(msg) ~= "string" or not msg:find("[Raid: ", 1, true) or msg:find("|H", 1, true) then return false end
    local new, n = msg:gsub("%[Raid: ([^%]|]+)%]", linkify)
    if n > 0 then return false, new, author, ... end
    return false
end
local lastLink, lastAt = nil, 0
local function onLink(link)
    if type(link) ~= "string" or link:sub(1, 20) ~= "addon:outlawos:raid:" then return end
    local t = GetTime and GetTime() or 0
    if link == lastLink and t - lastAt < 0.2 then return end   -- both hooks fire for one click
    lastLink, lastAt = link, t
    if ItemRefTooltip and ItemRefTooltip:IsShown() then ItemRefTooltip:Hide() end
    local title = link:sub(21):lower()
    for _, e in ipairs((RN:Raids())) do
        if not RN.IsPast(e) and tostring(e.title):gsub("[|%c]", ""):lower() == title then RN:Open(e.id) return end
    end
    RN:Open(nil)
end
do
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then for _, ev in ipairs({ "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM" }) do pcall(add, ev, filter) end end
    if EventRegistry and EventRegistry.RegisterCallback then pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", function(_, link) onLink(link) end, RN) end
    if hooksecurefunc and SetItemRef then pcall(hooksecurefunc, "SetItemRef", onLink) end
end
RN._filter, RN._onLink = filter, onLink

-- Half an hour before a raid this member is in, once. The calendar's minute tick calls it.
function RN:Soon(e)
    local s = store()
    s.told = type(s.told) == "table" and s.told or {}
    if s.told[e.id] == e.when or self:Spot(e) ~= "in" then return end
    s.told[e.id] = e.when
    local mins = math.max(1, math.ceil((e.when - GetServerTime()) / 60))
    local mine, key, info = cal():MyRsvp(e), self:Key(e)
    local text = string.format("%s starts in %d minutes.\nYou're in as %s%s.", tostring(e.title or "The raid"), mins, RN.ROLE_NAME[mine.role or "DPS"] or "Damage",
        mine.job and (", " .. cal().JOBS[mine.job]:lower()) or "")
    if info and info.item and key ~= true and not info.one then text = text .. "\n\n" .. (key == "bank" and "Your " .. info.has .. " is in the bank!" or "You don't have the " .. info.has .. "!") end
    GuildOS.Dialogs["OUTLAWOS_RAID_SOON"] = GuildOS.Dialogs["OUTLAWOS_RAID_SOON"] or { text = "%s", button1 = "Open Raid Night", button2 = "Okay",
        OnAccept = function(_, id) RN:Open(id) end, timeout = 0, whileDead = true, hideOnEscape = true }
    if PlaySound then pcall(PlaySound, 8959) end
    GuildOS:Print((text:gsub("\n+", " ")))
    if not (InCombatLockdown and InCombatLockdown()) then GuildOS:ShowDialog("OUTLAWOS_RAID_SOON", text, nil, e.id) end
end

-- What this account keeps by raid goes with the raid.
function RN:Tidy()
    local s, ev = store(), cal():GetEvents()
    for _, k in ipairs({ "told", "rate" }) do if type(s[k]) == "table" then for id in pairs(s[k]) do if not ev[id] then s[k][id] = nil end end end end
    if s.live and GetServerTime() - (s.live.z or s.live.a or 0) > 600 then self:Report() end
    -- Stars given while no leader was on are sent again, for three days.
    for id, n in pairs(type(s.rate) == "table" and s.rate or {}) do
        if (ev[id].when or 0) > GetServerTime() - PAST and GuildOS.SyncService then GuildOS.SyncService:Publish("event", "rate", { id = id, n = n }) end
    end
end

-- The raid being played now, by its time and, where the instance is known, its name; nil in any other group.
function RN:Live()
    local size = GetNumGroupMembers and GetNumGroupMembers() or 0
    if size < 5 then return nil end
    local zone = GetInstanceInfo and GetInstanceInfo()
    if GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(zone) then return nil end
    local here, now, best = RN.Info(zone), GetServerTime(), nil
    if here and here.size == 10 and size < 6 then return nil end   -- five in Blackrock Spire: the lower half
    for _, e in pairs(cal():GetEvents()) do
        local w = tonumber(e.when) or 0
        if not e.canceled and now > w - 2 * 3600 and now < w + 6 * 3600 and cal().IsRaid(e) then
            local i = RN.Info(e.title)
            if (not i or not here or i == here) and (not best or math.abs(now - w) < math.abs(now - best.when)) then best = e end
        end
    end
    return best
end

local function join(have, one)
    if type(one) ~= "string" or one == "" then return have end
    one = one:gsub("[;|%c]", "")
    if have and (";" .. have .. ";"):find(";" .. one .. ";", 1, true) then return have end
    return have and (have .. ";" .. one) or one
end
RN._join = join

-- Loot is read from the chat only between the first pull and the report.
local loot = CreateFrame("Frame")
loot:SetScript("OnEvent", function(_, _, msg, who)
    local L = store().live
    if not L or type(msg) ~= "string" or (GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(msg, who)) then return end
    local item = (msg:find("a335ee", 1, true) or msg:find("ff8000", 1, true) or msg:find("cnIQ4", 1, true) or msg:find("cnIQ5", 1, true)) and msg:match("|h%[(.-)%]|h")
    if not item or #(L.l or "") > 600 then return end
    who = type(who) == "string" and who ~= "" and short(who) or me()
    L.l = join(L.l, item .. " > " .. who)
end)

function RN:Pull()
    local e = self:Live()
    if not e then return end
    local s = store()
    if s.live and s.live.id ~= e.id then self:Report() end
    s.live = s.live or { id = e.id, a = GetServerTime() }
    loot:RegisterEvent("CHAT_MSG_LOOT")
end

function RN:Kill(name)
    self:Pull()
    local L = store().live
    if not L then return end
    if type(name) == "string" and not (GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(name)) then L.b = join(L.b, name) end
    L.z = GetServerTime()
    L.p = join(L.p, short(me()))
    local raid = IsInRaid and IsInRaid()
    for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do
        local n = GuildOS.Compat.UnitIdentity((raid and "raid" or "party") .. i)
        if type(n) == "string" and not (GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(n)) and n ~= (UnitName and UnitName("player")) then L.p = join(L.p, short(n)) end
    end
    local mark = L.z
    GuildOS.Compat.After(600, function() local l = store().live; if l and l.z == mark then GuildOS:SafeCall(RN.Report, RN) end end)
end

-- Ten minutes after the last kill: the report goes on the raid, and to the guild from whoever runs it.
function RN:Report()
    local s = store()
    local L = s.live
    s.live = nil
    loot:UnregisterAllEvents()
    local e = L and cal():GetEvents()[L.id]
    if not (e and L.b and L.p and L.z) then return end
    cal():_TakeRecap(e, L)
    if cal():MaySeat(e) and GuildOS.SyncService then
        GuildOS.SyncService:Publish("event", "recap", { id = e.id, a = L.a, z = L.z, b = L.b, p = L.p, l = L.l })
    end
    cal():Refresh()
end

do
    local f = CreateFrame("Frame")
    if GuildOS.Compat.RegisterEvent then
        GuildOS.Compat.RegisterEvent(f, "ENCOUNTER_START"); GuildOS.Compat.RegisterEvent(f, "ENCOUNTER_END")
    end
    f:SetScript("OnEvent", function(_, ev, _, name, _, _, won)
        if ev == "ENCOUNTER_START" then GuildOS:SafeCall(RN.Pull, RN) elseif won == 1 then GuildOS:SafeCall(RN.Kill, RN, name) end
    end)
end

-- A group member's name can come without the surname on WoW: Forever, so the first name alone counts too.
local function listed(p, name) return (";" .. p .. ";"):find(";" .. name .. ";", 1, true) ~= nil end
function RN.WasThere(e, name)
    if not e.recap then return false end
    name = short(name)
    return listed(e.recap.p, name) or listed(e.recap.p, name:match("^%S+") or name)
end

-- Fair standby (2.43.00): who waited on standby at the last raid of the same kind, or of the same series, in the last three weeks and did
-- not get to play. { [name] = title }, worked out once per raid: a past raid's list does not change. Call it before
-- the Lineup you draw from: it reads the older raid's.
RN.SAT_BACK = 21 * 86400
local satOf, satIn = nil, nil
local NOBODY = {}
function RN:SatOut(e)
    if not e or RN.IsPast(e) then return NOBODY end
    local last
    local sid = type(e.series) == "table" and e.series.id
    local title = strtrim(tostring(e.title or "")):lower()
    for _, o in pairs(cal():GetEvents()) do
        if type(o) == "table" and o.recap and not o.canceled and o ~= e and (o.when or 0) < (e.when or 0) and (e.when or 0) - (o.when or 0) < self.SAT_BACK
            and ((sid and type(o.series) == "table" and o.series.id == sid) or strtrim(tostring(o.title or "")):lower() == title)
            and (not last or o.when > last.when) then last = o end
    end
    if not last then return NOBODY end
    if satOf == last then return satIn end
    local out = {}
    for _, r in ipairs(cal():Lineup(last).wait) do
        local n = short(r.name)
        if not RN.WasThere(last, n) then out[n] = last.title or "the last raid" end
    end
    satOf, satIn = last, out
    return out
end

-- Marks for a raid signed up for a day ahead and played. The ledger counts it once.
function RN:ClaimMarks()
    local M = GuildOS.Marks
    if not (M and M.ClaimRaid) then return end
    for _, e in ipairs((self:Raids())) do
        local mine = e.recap and cal():MyRsvp(e)
        if mine and not mine.by and mine.status == "yes" and (tonumber(mine.q) or tonumber(mine.ts) or 0) <= (e.when or 0) - 86400 and RN.WasThere(e, me()) then
            if M:ClaimRaid(e.id, e.title) then GuildOS:Print(string.format("|cffffd070Marks:|r +%d for signing up early and showing up to %s!", M.RAID_MARKS, tostring(e.title or "the raid"))) end
        end
    end
end

-- One to five stars, from who was there; only who runs the raid keeps them.
function RN:MyStars(e) local r = store().rate; return type(r) == "table" and r[e.id] or nil end
function RN:Rate(e, n)
    local s = store()
    s.rate = type(s.rate) == "table" and s.rate or {}
    s.rate[e.id] = n
    if GuildOS.SyncService then GuildOS.SyncService:Publish("event", "rate", { id = e.id, n = n }) end
    if cal():MaySeat(e) then e.rate = type(e.rate) == "table" and e.rate or {}; e.rate[GuildOS:GetPlayerKey(short(me()))] = n end
    if self.uiRefresh then self.uiRefresh() end
end
function RN.Stars(e)
    local n, sum = 0, 0
    for _, v in pairs(type(e.rate) == "table" and e.rate or {}) do n, sum = n + 1, sum + v end
    if n > 0 then return sum / n, n end
end
