----------------------------------------------------------------------
-- OutlawOS - Raid care (2.34.00): three small things around Raid Night, all worked out from what is already here.
--   * Drake:    how far each member is on the way to the Drakefire Amulet. Every client reads its own quests and adds
--               one number to the member data it sends anyway. The board is Raids > Audit > Attunement.
--   * First:    a raid this character has no kill or report of starts with "My first time" ticked; unticking it once
--               is remembered for that raid.
--   * Shows:    for raid leaders only, how often somebody on the list was not there. From the raid reports on this
--               computer; never sent anywhere and never shown to anyone else.
----------------------------------------------------------------------
local RN = GuildOS.RaidNight
local function short(n) return n and (tostring(n):match("^([^%-]+)") or n) end
local function me() return GuildOS.Compat.PlayerName() end

----------------------------------------------------------------------
-- The Drakefire Amulet
----------------------------------------------------------------------
local D = {}
GuildOS.Drake = D
D.ITEM, D.LEVEL, D.HAVE, D.BANK = 16309, 48, 99, 98
-- The Alliance chain, in order. A step is known by its quest being done, or by having it in the quest log now.
D.STEPS = {
    { "Dragonkin Menace", 4182, where = "Burning Steppes" },
    { "The True Masters", 4224, where = "Redridge, Stormwind, Burning Steppes" },
    { "Marshal Windsor", 4241, where = "Blackrock Depths" },
    { "Abandoned Hope", 4242, where = "Burning Steppes" },
    { "A Crumpled Up Note", 4264, where = "Blackrock Depths" },
    { "A Shred of Hope", 4282, where = "Blackrock Depths: Angerforge and Argelmach" },
    { "Jail Break!", 4322, where = "Blackrock Depths, needs a group" },
    { "Stormwind Rendezvous", 6402, where = "Stormwind" },
    { "The Great Masquerade", 6403, where = "Stormwind" },
    { "The Dragon's Eye", 6501, where = "Winterspring" },
    { "Drakefire Amulet", 6502, where = "Upper Blackrock Spire: Drakkisath" },
}

-- 99 with the amulet, 98 with it in the bank, else the step this character is on (1 to 11), 0 below level 48.
function D:Step()
    local count = GuildOS.Compat.GetItemCount
    if (count(self.ITEM) or 0) > 0 then return self.HAVE end
    if (count(self.ITEM, true) or 0) > 0 then return self.BANK end
    if (UnitLevel("player") or 0) < self.LEVEL then return 0 end
    local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted or IsQuestFlaggedCompleted
    local at = 0
    if done then for i, s in ipairs(self.STEPS) do local ok, yes = pcall(done, s[2]); if ok and yes then at = i end end end
    if at == #self.STEPS then return self.HAVE end   -- done, and the amulet is not where we can see it
    -- The quest log knows better than a quest id this client numbers differently.
    if GetNumQuestLogEntries and GetQuestLogTitle then
        for i = 1, (GetNumQuestLogEntries() or 0) do
            local title = GetQuestLogTitle(i)
            for n, s in ipairs(self.STEPS) do if title == s[1] and n > at + 1 then at = n - 1 end end
        end
    end
    return at + 1
end

-- Who is where: { have, bank, [step] = { names } , n = still need it }, for members of level 48 and up seen lately.
function D:Board()
    local out = { have = {}, bank = {}, unknown = {}, n = 0 }
    for i = 1, #self.STEPS do out[i] = {} end
    local members = GuildOS.db.members or {}
    for i = 1, GetNumGuildMembers() or 0 do
        local full, _, _, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
        if full and (level or 0) >= self.LEVEL then
            local m = members[GuildOS:KeyOfRosterName(full)]
            local s = short(full) == short(me()) and self:Step() or m and tonumber(m.drake)
            local list = s == self.HAVE and out.have or s == self.BANK and out.bank or s and out[s] or nil
            local row = { name = short(full), class = class, online = online, level = level }
            if list then
                list[#list + 1] = row
                if s < self.BANK then out.n = out.n + 1 end
            elseif level == 60 then out.unknown[#out.unknown + 1] = row end
        end
    end
    local function by(a, b) if (a.online and 1 or 0) ~= (b.online and 1 or 0) then return a.online and true or false end return a.name < b.name end
    for _, l in pairs(out) do if type(l) == "table" then table.sort(l, by) end end
    return out
end

function D:Text()
    local b = self:Board()
    local out = { "**Drakefire Amulet: who still needs it**", string.format("%d have it, %d still need it.", #b.have + #b.bank, b.n), "" }
    for i, s in ipairs(self.STEPS) do
        if #b[i] > 0 then
            local names = {}
            for _, r in ipairs(b[i]) do names[#names + 1] = r.name end
            out[#out + 1] = string.format("**%s** (%s): %s", s[1], s.where, table.concat(names, ", "))
        end
    end
    return table.concat(out, "\n")
end

----------------------------------------------------------------------
-- First time in a raid
----------------------------------------------------------------------
local function raidKey(e) local i = RN.Info(e.title); return i and i.find[1] or strtrim(tostring(e.title or "")):lower() end

-- Whether this looks like the character's first time: only for a raid with boss notes, so its bosses are known.
function RN:LooksFirst(e)
    local info = RN.Info(e and e.title)
    if not info or RN.IsPast(e) then return false end
    local db = GuildOS.db
    db.raidSeen = db.raidSeen or {}
    local mine = db.raidSeen[me()]
    local k = raidKey(e)
    if mine and mine[k] then return false end
    for _, o in pairs(GuildOS.Calendar:GetEvents()) do
        if type(o) == "table" and o.recap and raidKey(o) == k and RN.WasThere(o, me()) then self:NotFirst(e) return false end
    end
    local log = GuildOS.BossLog and GuildOS.BossLog.Kills and GuildOS.BossLog:Kills()
    if log and info.notes then
        for name in info.notes:gmatch("([^|\n]+)|") do if log[name:gsub(",.*", ""):lower()] then self:NotFirst(e) return false end end
    end
    return true
end
function RN:NotFirst(e)
    local db = GuildOS.db
    db.raidSeen = db.raidSeen or {}
    db.raidSeen[me()] = db.raidSeen[me()] or {}
    db.raidSeen[me()][raidKey(e)] = true
end

----------------------------------------------------------------------
-- Who was on the list and did not come (raid leaders only)
----------------------------------------------------------------------
RN.SHOW_DAYS = 90
-- raids with a report they had a spot in, how many of those they missed, and the titles missed. An alt of theirs who
-- was there counts as them; so does a leader's excuse.
function RN:Shows(name)
    local n, miss, last = 0, 0, nil
    local s = short(name)
    local who = { [s] = true }
    for _, k in ipairs(GuildOS:GetLinkedChars(GuildOS:GetPlayerKey(s)) or {}) do who[short(k)] = true end
    local ok = GuildOS.db.raidExcused or {}
    for id, e in pairs(GuildOS.Calendar:GetEvents()) do
        if type(e) == "table" and e.recap and not e.canceled and (e.when or 0) > GetServerTime() - self.SHOW_DAYS * 86400 then
            local listed, there = false, false
            for _, r in ipairs(self:ListOf(e)) do if who[r] then listed = true end end
            if listed then
                for w in pairs(who) do if RN.WasThere(e, w) then there = true end end
                n = n + 1
                if not there and not ok[id .. s] then
                    miss = miss + 1
                    if not last or e.when > last.when then last = e end
                end
            end
        end
    end
    return n, miss, last
end

-- The names that had a spot, read once an event and kept: a past list does not change.
local spots = setmetatable({}, { __mode = "k" })
function RN:ListOf(e)
    if spots[e] then return spots[e] end
    local out = {}
    local line = GuildOS.Calendar:Lineup(e)
    for _, role in ipairs(GuildOS.Calendar.ROLES) do for _, r in ipairs(line[role]) do out[#out + 1] = short(r.name or r.key) end end
    spots[e] = out
    return out
end

function RN:Excuse(name)
    local _, _, last = self:Shows(name)
    if not last then return end
    GuildOS.db.raidExcused = GuildOS.db.raidExcused or {}
    GuildOS.db.raidExcused[last.id .. short(name)] = true
end

----------------------------------------------------------------------
-- A Bounty Board clear, ready to claim: the text for Discord with the dungeon, the tier, the day and who was there
----------------------------------------------------------------------
local C = {}
GuildOS.BountyClaim = C

-- The guildmates in the group right now, me first.
local function party()
    local out, seen = { short(me()) }, { [short(me())] = true }
    for i = 1, 4 do
        local n = GuildOS.Compat.UnitIdentity("party" .. i)
        if type(n) == "string" and not (GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(n)) then
            local rec = GuildOS:GetMemberRecord(short(n))
            local nm = rec and short(rec.name) or nil
            if nm and not seen[nm] then seen[nm] = true; out[#out + 1] = nm end
        end
    end
    return out
end

-- DungeonLog calls this as a board clear with three or more Outlaws is written. Everyone keeps it; only the group
-- leader is asked, once the fight is over, so a party gets one claim and not five.
function C:Cleared(name, outlaws)
    local tier
    local E = GuildOS.EKO
    for _, b in ipairs(E and E.ParseBounties and E:ParseBounties((E:Bounties() or {}).text or "") or {}) do
        local a, d = tostring(b.name):lower():gsub("^the ", ""), tostring(name):lower():gsub("^the ", "")
        if a == d or a:find(d, 1, true) or d:find(a, 1, true) then tier = b.tier end
    end
    GuildOS.db.bountyClaim = { name = name, tier = tier, who = party(), n = outlaws, at = GetServerTime(), by = me() }
    if UnitIsGroupLeader and not UnitIsGroupLeader("player") then return end
    local tries = 0
    local function ask()
        tries = tries + 1
        if InCombatLockdown and InCombatLockdown() and tries < 20 then GuildOS.Compat.After(15, ask) return end
        GuildOS:ShowDialog("OUTLAWOS_BOUNTY_CLAIM", string.format("Bounty Board clear: %s!\n\nThe claim is filled in and ready to paste in Discord. (It already counts here.)", name))
    end
    GuildOS.Compat.After(20, ask)
end

function C:Text()
    local c = GuildOS.db.bountyClaim
    if not c then return nil end
    return string.format("**Bounty Board claim**\nDungeon: %s%s\nOutlaws (%d): %s\nCleared: %s", c.name, c.tier and " (" .. c.tier .. ")" or "",
        #c.who, table.concat(c.who, ", "), date("%A, %b %d", c.at))
end

function C:Open()
    local t = self:Text()
    if not t then GuildOS:Print("No Bounty Board clear with three or more Outlaws on this character yet.") return end
    GuildOS:ShowExportPopup("Bounty Board claim", t, 180)
end

GuildOS.Dialogs = GuildOS.Dialogs or {}
GuildOS.Dialogs["OUTLAWOS_BOUNTY_CLAIM"] = {
    text = "%s", button1 = "Copy the claim", button2 = "Not now",
    OnAccept = function() C:Open() end, timeout = 120, whileDead = true, hideOnEscape = true,
}
