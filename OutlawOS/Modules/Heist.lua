----------------------------------------------------------------------
-- OutlawOS - The Great Heist (Jan 4 to 18, 2027), on FestKit (Modules/FestKit.lua). The screen is UI/HeistPanel.lua.
--
--   Role       Lockpick, Lookout, Muscle or Getaway Driver. Three small jobs a day, one of them the role's mini-game. All
--              of them tick themselves.
--   Crew       up to four people. Everybody in it (three or more) did a job that day: a bonus for the vault.
--   Doors      everything everybody does counts toward the next of five doors; a door also has a day on which it opens
--              anyway. Each has something for everybody who did at least one job.
--   Big Score  Sat Jan 16, 9 PM Eastern: the sixth door, live and by the clock. Four locks, the Warden, the vault.
--   Getaway    after it, jobs cool the Heat down. The cooler, the bigger everybody's cut once the event is over.
-- One player is one entry, whatever character they are on (the main's name). A day is one number: the jobs done (1, 2, 4)
-- plus eight times the points for other things, so what is heard twice or late only ever adds up to the same.
-- Wire (domain "heist", guild only): "p" one player's entry, "go" their part in the finale; "ask" and "part" to catch up.
-- Catching up goes both ways: who logs in tells the guild the sums of what they have, in 24 heaps. Somebody whose sums
-- differ sends only the heaps that do, and whoever asked sends back what was newer on their side. So what somebody did
-- while you were away reaches you even when they are offline by now, and nobody sends what the others have already.
----------------------------------------------------------------------
local K = GuildOS.FestKit
if not K then return end
local floor, max, min = math.floor, math.max, math.min
local H
H = K.New({
    id = "heist", domain = "heist", dbKey = "heist", cmd = "heist",
    label = "The Great Heist", dates = "Jan 4 to 18", YEAR = 2027,
    SHOW_FROM  = 1799042400,   -- Mon Jan 4 2027 00:00 server
    CLOSE_AT   = 1800338400,   -- Tue Jan 19 00:00 server (the end of Mon Jan 18)
    SHOW_UNTIL = 1800943200,   -- Tue Jan 26 00:00 server: the tab goes
    FINALE_AT  = 1800151200,   -- Sat Jan 16, 8 PM server (9 PM Eastern)
    DAYS = 15, FINALE_DAY = 13, PRIZES = {},
})
GuildOS.Heist = H
function H:MayDraw() return false end      -- no gold raffle here

H.ROLES = {
    { id = "lock",   name = "Lockpick",       text = "Patient hands and a good ear. Cracks the locks nobody else can.", game = "Crack the day's lock", keep = "htlock" },
    { id = "look",   name = "Lookout",        text = "Sees everything, forgets nothing. Keeps the crew out of trouble.", game = "Remember the guards' rounds", keep = "htlook" },
    { id = "muscle", name = "Muscle",         text = "When the door says no, the Muscle says yes.", game = "Break the ice", keep = "htmuscle" },
    { id = "drive",  name = "Getaway Driver", text = "Knows every road and two that are not on the map.", game = "Practice the sled run", keep = "htdrive" },
}
-- What ticks a job: { event, how many, what to do }. Two a day besides the mini-game, one from each list.
H.JOBS = {
    { { { "craft", 5, "Make 5 things with a profession" }, { "quest", 3, "Finish 3 quests" }, { "petwin", 1, "Win a pet battle" } },
      { { "boss", 1, "Beat a dungeon boss" }, { "craft", 3, "Make 3 things with a profession" }, { "quest", 2, "Finish 2 quests" } } },
    { { { "hello", 1, "Say something in guild chat" }, { "treat", 1, "Give a guildmate's pet a treat" }, { "quest", 3, "Finish 3 quests" } },
      { { "quest", 2, "Finish 2 quests" }, { "thanks", 1, "Thank a guildmate" }, { "petwin", 1, "Win a pet battle" } } },
    { { { "boss", 2, "Beat 2 dungeon bosses" }, { "petwin", 2, "Win 2 pet battles" }, { "quest", 4, "Finish 4 quests" } },
      { { "petwin", 1, "Win a pet battle" }, { "gboss", 1, "Hit the guild pet boss" }, { "boss", 1, "Beat a dungeon boss" } } },
    { { { "zone", 3, "Visit 3 different zones" }, { "quest", 3, "Finish 3 quests" }, { "boss", 1, "Beat a dungeon boss" } },
      { { "together", 1, "Quest or beat a boss in a group with a guildmate" }, { "zone", 2, "Visit 2 different zones" }, { "petwin", 1, "Win a pet battle" } } },
}
H.JOB_PTS, H.CREW_PTS, H.EXTRA_MAX, H.CREW_MAX, H.CREW_MIN = 10, 10, 30, 4, 3
-- Points for other things, and the day's tip: that one counts double.
H.EXTRA = { boss = 5, petwin = 3, gboss = 3, thanks = 3, treat = 3, together = 2, quest = 1, craft = 1 }
H.EXTRA_NAME = { boss = "Dungeon bosses", petwin = "Pet battles won", gboss = "The guild pet boss", thanks = "Thanks to guildmates", treat = "Treats for guildmates' pets", together = "Playing with guildmates", quest = "Quests", craft = "Crafting" }
H.TIPS = { "quest", "boss", "petwin", "boss", "together", "craft", "quest", "petwin", "thanks", "boss", "quest", "petwin", "boss", "together", "quest" }
-- The doors: points for all of them so far, the first day it can open, and the day by whose morning it is open anyway.
H.DOORS = {
    { name = "The Ice Gate",        goal = 1500,  from = 1, by = 4,  gift = "25 Marks", icon = "Interface\\Icons\\Spell_Frost_FrostNova" },
    { name = "The Guard Hall",      goal = 4400,  from = 3, by = 7,  gift = "Three pet treats", icon = "Interface\\Icons\\INV_Shield_06" },
    { name = "The Clockwork Lock",  goal = 7600,  from = 6, by = 9,  gift = "A Frozen Vault room for your pets' home", icon = "Interface\\Icons\\INV_Misc_Gear_01" },
    { name = "The Beast Pen",       goal = 10800, from = 8, by = 11,  gift = "A free Pet Crate", icon = "Interface\\Icons\\Ability_Hunter_BeastCall" },
    { name = "The Hall of Mirrors", goal = 14000, from = 10, by = 13, gift = "A heist mask for your pets", icon = "Interface\\Icons\\INV_Misc_Gem_Diamond_01" },
    { name = "The Frozen Vault",    gift = "100 Marks, a free Pet Crate and the Heart of the Vault", icon = "Interface\\Icons\\INV_Misc_Gem_Sapphire_01" },
}
H.DAY_GIFTS = { { 3, "Your role's keepsake" }, { 5, "50 Marks and the title \"the Safecracker\"" }, { 10, "The Vault Penguin, a new pet" } }
H.CUT = { { 0, 60 }, { 50, 40 }, { 100, 20 } }      -- Heat up to, Marks

local function short(n) return K.short(n) end
local function famOf(n)
    local s = short(n); if not s then return nil end
    local M = GuildOS.Marks
    local f = M and M.Fam and M:Fam(s)
    return f or s:lower()
end
function H:Key() return self.demo and self.KeyOf(self.Me()) or famOf(self.Me()) or "?" end
local function mainName(k) local M = GuildOS.Marks; local m = M and M.Member and M:Member(k); return m and m.name end
-- What somebody is called; looking it up goes through the whole guild, so it is kept for five minutes.
local called, calledAt = {}, 0
function H:Called(k)
    if self:Now() - calledAt > 300 or self:Now() < calledAt then called, calledAt = {}, self:Now() end
    local n = called[k]
    if not n then n = mainName(k) or (self:NameOf(k)) or k; if k then called[k] = n end end
    return n
end

----------------------------------------------------------------------
-- What is kept
----------------------------------------------------------------------
function H:Data()
    local s = self:Store()
    s.p, s.doors, s.fin, s.got, s.own, s.x = s.p or {}, s.doors or {}, s.fin or {}, s.got or {}, s.own or {}, s.x or {}
    return s
end
-- What was worked out from it (the crews, their points, the total), until something changes.
local memo = {}
H:Listen(function() memo = {} end)
local function kept(what, fn)
    local p = H:Data().p
    if memo.of ~= p then memo = { of = p } end
    local v = memo[what]
    if v == nil and fn then v = fn(); memo[what] = v end
    return v
end
H.Kept = kept
-- What was worked out from one record (a player's days, their part in the finale, their extras): the points of each day and the
-- sum for catching up. Whoever changes a record calls stale() on it. So news about one player costs one player, not the guild.
local worked = setmetatable({}, { __mode = "k" })
local function of(rec) local c = worked[rec]; if not c then c = {}; worked[rec] = c end return c end
local function stale(rec) if rec then worked[rec] = nil end end
local num = H.Num
local function bits(a, b) local r, p = 0, 1; for _ = 1, 3 do if a % 2 == 1 or b % 2 == 1 then r = r + p end a, b, p = floor(a / 2), floor(b / 2), p * 2 end return r end
local function jobs(n) n = (n or 0) % 8; return n % 2 + floor(n / 2) % 2 + floor(n / 4) % 2 end
H.JobCount = jobs
local function key(k) return type(k) == "string" and #k > 0 and #k <= 48 and k or nil end
local function line(t, n) local ok, x = H.Clean(t, n); return ok and x ~= "" and x or nil end
-- One player's entry, from them or passed on. Days only grow; role and crew are whatever was chosen last.
local function takeP(k, x)
    if not key(k) or type(x) ~= "table" then return false end
    local s, t = H:Data(), H:Now()
    local p = s.p[k] or { d = {} }
    local any = s.p[k] == nil
    for d, n in pairs(type(x.d) == "table" and x.d or {}) do
        d, n = num(d), num(n)
        if d and n and d == floor(d) and n == floor(n) and d >= 1 and d <= H.DAYS and n > 0 and n < 8 * (H.EXTRA_MAX + 1) and t >= H:DayStart(d) - H.SKEW then
            local was = p.d[d] or 0
            local now_ = bits(was % 8, n % 8) + 8 * max(floor(was / 8), floor(n / 8))
            if now_ ~= was then p.d[d] = now_; any = true end
        end
    end
    local v = num(x.v) or 0
    if v > (p.v or 0) and v <= t + 600 then
        p.v, any = v, true
        local r = num(x.r); p.r = r and H.ROLES[r] and r or p.r
        p.rt = num(x.rt) or p.rt
        p.c, p.ct = key(x.c), num(x.ct)
        p.cn = line(x.cn, 24)
        p.cp = x.cp and true or nil
        p.iv = nil
        if type(x.iv) == "table" then p.iv = {}; for i = 1, min(8, #x.iv) do p.iv[i] = key(x.iv[i]) end end
    end
    if any then s.p[k] = p; stale(p) end
    return any
end
local function takeFin(k, x)
    if not key(k) or type(x) ~= "table" then return false end
    local s = H:Data()
    local f, any = s.fin[k] or { l = 0, w = 0 }, s.fin[k] == nil
    for _, n in ipairs({ "l", "w" }) do local v = num(x[n]); if v and v == floor(v) and v > f[n] and v <= (n == "l" and 60 or 4000) then f[n] = v; any = true end end
    local r = num(x.r); if r and H.ROLES[r] and f.r ~= r then f.r = r; any = true end
    if any then s.fin[k] = f; stale(f); stale(s.p[k]) end
    return any
end
H._takeP, H._takeFin = takeP, takeFin
-- The extras of a player (Modules/HeistExtra.lua): b[game] = { day, that day's best, best of all } (less is better), and,
-- whatever was chosen last, the crew's crest (em, co) and who they think the traitor is (tv).
local function takeX(k, x)
    if not key(k) or type(x) ~= "table" then return false end
    local s, t = H:Data(), H:Now()
    local o, any = s.x[k] or { b = {} }, false
    for g, b in pairs(type(x.b) == "table" and x.b or {}) do
        g = num(g)
        if g and H.ROLES[g] and type(b) == "table" then
            local d, v, best = num(b[1]), num(b[2]), num(b[3])
            if d and v and best and d == floor(d) and v == floor(v) and best == floor(best) and d >= 1 and d <= H.DAYS and t >= H:DayStart(d) - H.SKEW and best >= 1 and v >= best and v < 100000 then
                local was = o.b[g]
                local n = was and { was[1], was[2], was[3] } or { d, v, best }
                if d > n[1] then n[1], n[2] = d, v elseif d == n[1] then n[2] = min(n[2], v) end
                n[3] = min(n[3], best)
                if not was or was[1] ~= n[1] or was[2] ~= n[2] or was[3] ~= n[3] then o.b[g] = n; any = true end
            end
        end
    end
    local v = num(x.v) or 0
    if v > (o.v or 0) and v <= t + 600 then
        local function pick(n, top) n = num(n); return n and n == floor(n) and n >= 1 and n <= top and n or nil end
        o.v, o.em, o.co, o.tv, any = v, pick(x.em, 10), pick(x.co, 8), pick(x.tv, 4), true
    end
    if any then s.x[k] = o; stale(o) end
    return any
end
H._takeX = takeX

-- Invitations that came while I was away, each told once.
function H:ToldInvites()
    local s = self:Data()
    if self:Mine().c or not self:Open() then return end
    s.told = s.told or {}
    for k, p in pairs(s.p) do
        local id = "iv" .. k
        if p.iv and p.c == k and not s.told[id] and self:Invited(p) then s.told[id] = true; GuildOS:Print("|cffffd200The Great Heist:|r " .. self:Called(k) .. " wants you in their crew, " .. self:CrewName(k) .. ". See Crews on the Heist page.") end
    end
end
-- The sums. A player always falls in the same heap; the last one holds the doors.
local HEAPS = 24
local function sum(t, h) for i = 1, #t do h = (h * 31 + t:byte(i)) % 2147483629 end return h end
local function heapOf(k) return sum(k, 7) % HEAPS + 1 end
-- The extras have four heaps of their own, after the doors'.
local XH = 4
local function xheapOf(k) return HEAPS + 2 + sum(k, 11) % XH end
local function sumOfX(k, x)
    local l = { k }
    for g = 1, 4 do local b = x.b and x.b[g]; l[#l + 1] = type(b) == "table" and table.concat({ tostring(b[1]), tostring(b[2]), tostring(b[3]) }, ",") or "" end
    for _, n in ipairs({ "v", "em", "co", "tv" }) do l[#l + 1] = tostring(x[n]) end
    return sum(table.concat(l, "|"), 5)
end
local function sumOf(k, p, f)
    local l = { k }
    if p then
        for d = 1, H.DAYS do l[#l + 1] = p.d[d] or "" end
        for _, n in ipairs({ "v", "r", "rt", "c", "ct", "cn" }) do l[#l + 1] = tostring(p[n]) end
        l[#l + 1] = p.cp and "1" or "0"; l[#l + 1] = p.iv and table.concat(p.iv, ",") or ""
    end
    if f then l[#l + 1] = f.l; l[#l + 1] = f.w; l[#l + 1] = tostring(f.r) end
    return sum(table.concat(l, "|"), 5)
end
-- The same for what is kept here, worked out once until it changes.
local function mySum(k, p, f) local c = of(p or f); if not c.sum then c.sum = sumOf(k, p, f) end return c.sum end
local function mySumX(k, x) local c = of(x); if not c.sum then c.sum = sumOfX(k, x) end return c.sum end
local heaps, xheaps = {}, {}      -- which heap a name is in never changes
local function myHeap(k) local h = heaps[k]; if not h then h = heapOf(k); heaps[k] = h end return h end
local function myXheap(k) local h = xheaps[k]; if not h then h = xheapOf(k); xheaps[k] = h end return h end
function H:Sums()
    local s, out = self:Data(), {}
    for i = 1, HEAPS + 1 do out[i] = 0 end
    for k, p in pairs(s.p) do local h = myHeap(k); out[h] = (out[h] + mySum(k, p, s.fin[k])) % 2147483629 end
    for k, f in pairs(s.fin) do if not s.p[k] then local h = myHeap(k); out[h] = (out[h] + mySum(k, nil, f)) % 2147483629 end end
    for i = 1, 5 do out[HEAPS + 1] = sum(tostring(s.doors[i]), out[HEAPS + 1] + i) end
    for i = 1, XH do out[HEAPS + 1 + i] = 0 end
    for k, x in pairs(s.x) do local h = myXheap(k); out[h] = (out[h] + mySumX(k, x)) % 2147483629 end
    return out
end
-- What is in these heaps (set[i] = true), with the names.
function H:Part(set)
    local s, o = self:Data(), { p = {}, fin = {}, n = {} }
    local function put(k) o.p[k], o.fin[k], o.n[k] = s.p[k], s.fin[k], s.names[k] end
    for k in pairs(s.p) do if set[heapOf(k)] then put(k) end end
    for k in pairs(s.fin) do if set[heapOf(k)] then put(k) end end
    if set[HEAPS + 1] then o.o = s.doors end
    for k, x in pairs(s.x) do if set[xheapOf(k)] then o.x = o.x or {}; o.x[k], o.n[k] = x, s.names[k] end end
    return o
end
local askAt, heardAt, lastPart = nil, -1, -1000
local function clock() return GetTime and GetTime() or 0 end
function H:Pull()
    if self.demo or not GuildOS.SyncService then return end
    askAt = clock()
    worked = setmetatable({}, { __mode = "k" })      -- now and then from scratch, to be safe
    self:Publish("ask", { s = self:Sums(), to = GuildOS.SyncService:PickOne(nil, "3.13.00") })      -- somebody who knows of the extras too
end
-- Somebody asked: what differs, unless somebody else was quicker.
local function answer(d)
    if type(d.s) ~= "table" then return end
    local theirs, at = d.s, clock()
    GuildOS.Compat.After(GuildOS.SyncService:WaitFor(d.to, 2, 8), function()
        if H.demo or heardAt >= at or clock() - lastPart < 20 then return end
        local mine, set, any = H:Sums(), {}, false
        for i = 1, HEAPS + 1 do if mine[i] ~= num(theirs[i]) then set[i] = true; any = true end end      -- also one I have nothing in: then theirs comes back
        for i = HEAPS + 2, HEAPS + 1 + XH do if theirs[i] ~= nil and mine[i] ~= num(theirs[i]) then set[i] = true; any = true end end      -- an older version has none of these
        if not any then return end
        lastPart = clock()
        H:Publish("part", { x = H:Part(set), h = set, to = d.k })
    end)
end
-- A part came in: take it, and when I was the one who asked, send back what I still have on top of it.
local function takePart(d)
    local x = type(d.x) == "table" and d.x or {}
    heardAt = clock()
    for k, n in pairs(type(x.n) == "table" and x.n or {}) do if key(k) and type(n) == "table" and not H:Data().names[k] then H._take.name(k, n.fn, n.fc) end end
    local any = H:extTakeSnapshot(x)
    if any then H:ToldInvites() end
    if askAt and not d.back then
        askAt = nil
        local s, o, more = H:Data(), { p = {}, fin = {}, n = {} }, false
        local set = type(d.h) == "table" and d.h or {}
        local px, fx = type(x.p) == "table" and x.p or {}, type(x.fin) == "table" and x.fin or {}
        local function look(k)
            if not set[heapOf(k)] then return end
            local p, f = type(px[k]) == "table" and type(px[k].d) == "table" and px[k] or nil, type(fx[k]) == "table" and fx[k] or nil
            if sumOf(k, s.p[k], s.fin[k]) ~= sumOf(k, p, f) then o.p[k], o.fin[k], o.n[k] = s.p[k], s.fin[k], s.names[k]; more = true end
        end
        for k in pairs(s.p) do look(k) end
        for k in pairs(s.fin) do if not s.p[k] then look(k) end end
        local xx = type(x.x) == "table" and x.x or {}
        for k, v in pairs(s.x) do if set[xheapOf(k)] and (type(xx[k]) ~= "table" or sumOfX(k, v) ~= sumOfX(k, xx[k])) then o.x = o.x or {}; o.x[k], o.n[k] = v, s.names[k]; more = true end end
        for i = 1, 5 do if set[HEAPS + 1] and s.doors[i] ~= (type(x.o) == "table" and x.o[i] or nil) then o.o = s.doors; more = true end end
        if more then GuildOS.Compat.After(1 + math.random() * 2, function() if not H.demo then H:Publish("part", { x = o, h = set, back = true }) end end) end
    end
    return any
end

function H:extEveryone(set) for k in pairs(self:Data().p) do set[k] = true end end
function H:extHasData() return next(self:Data().p) ~= nil end
function H:extSnapshot() local s = self:Data(); return { p = s.p, fin = s.fin, o = s.doors, x = s.x } end
function H:extTakeSnapshot(x)
    local any = false
    for k, p in pairs(type(x.p) == "table" and x.p or {}) do any = takeP(k, p) or any end
    for k, f in pairs(type(x.fin) == "table" and x.fin or {}) do any = takeFin(k, f) or any end
    for k, v in pairs(type(x.x) == "table" and x.x or {}) do any = takeX(k, v) or any end
    local s = self:Data()
    for i, at in pairs(type(x.o) == "table" and x.o or {}) do
        i, at = num(i), num(at)
        local D = i and self.DOORS[i]
        if D and i <= 5 and at and at >= self:DayStart(D.from) and at <= self:Now() + 600 and (not s.doors[i] or at < s.doors[i]) then s.doors[i] = at; any = true end
    end
    return any
end
function H:onAct(act, d, sender)
    if act == "ask" then answer(d) return false end
    if act == "part" then return takePart(d) end
    if act ~= "p" and act ~= "go" and act ~= "x" then return false end
    local k = famOf(sender)
    if not k or d.k ~= k then return false end
    if d.fn then self._take.name(k, d.fn, d.fc) end
    if act == "go" then return takeFin(k, d.x) end
    if act == "x" then return takeX(k, d.x) end
    local was = self:Data().p[k]
    local hadMe = was and was.iv and self:Invited(was)
    local any = takeP(k, d.x)
    local p = self:Data().p[k]
    if any and p and p.iv and not hadMe and self:Invited(p) and not self:Mine().c then
        GuildOS:Print("|cffffd200The Great Heist:|r " .. self:Called(k) .. " wants you in their crew, " .. self:CrewName(k) .. ". See Crews on the Heist page.")
    end
    return any
end

local sendAt
function H:Send(soon)
    if self.demo or sendAt then return end
    sendAt = true
    GuildOS.Compat.After(soon and 1 or 6, function()
        sendAt = nil
        if H.demo then return end
        local k = H:Key()
        local p = H:Data().p[k]
        if p then H:Publish("p", { k = k, x = p, fn = mainName(k) or H.Me(), fc = H.MyClass() }) end
    end)
end

local sendX
function H:SendX()
    if self.demo or sendX then return end
    sendX = true
    GuildOS.Compat.After(5, function()
        sendX = nil
        if H.demo then return end
        local k = H:Key()
        local x = H:Data().x[k]
        if x then H:Publish("x", { k = k, x = x, fn = mainName(k) or H.Me(), fc = H.MyClass() }) end
    end)
end
-- Changes my extras. chosen: it was something I picked, so the newest counts.
function H:TouchX(fn, chosen)
    local s, k = self:Data(), self:Key()
    local x = s.x[k] or { b = {} }
    s.x[k] = x
    fn(x); stale(x)
    if chosen then x.v = max(self:Now(), (x.v or 0) + 1) end
    self._take.name(k, mainName(k) or self.Me(), self.MyClass())
    self:SendX(); self:Changed()
end

----------------------------------------------------------------------
-- Me
----------------------------------------------------------------------
function H:Mine() return self:Data().p[self:Key()] or { d = {} } end
local function touch(fn)
    local s, k = H:Data(), H:Key()
    local p = s.p[k] or { d = {} }
    s.p[k] = p
    fn(p); stale(p)
    p.v = max(H:Now(), (p.v or 0) + 1)
    H._take.name(k, mainName(k) or H.Me(), H.MyClass())
    H:Send(true); H:Changed()
end
function H:SetRole(r)
    if not self.ROLES[r] then return false, "Pick one of the four." end
    if not self:Open() then return false, self:Closed() and "The heist is over." or "The heist starts Jan 4." end
    local p = self:Mine()
    if p.r == r then return true end
    local d = self:Day()
    if p.r and d and (p.d[d] or 0) % 8 > 0 then return false, "You already did a job today. Change your role tomorrow." end
    if p.r and self:DaysDone() >= 3 then return false, "You're known as the " .. self.ROLES[p.r].name .. " by now. That one stays." end
    touch(function(q) q.r = r; q.rt = q.rt or H:Now() end)
    local s = self:Data(); s.own = {}
    return true
end
function H:DaysDone(k) local p = self:Data().p[k or self:Key()]; return p and self:Days(p).n or 0 end
-- The day somebody had done n days of jobs, as a time; for keepsakes.
function H:DayAt(k, n)
    local p, l = self:Data().p[k], {}
    if not p then return nil end
    for d, v in pairs(p.d) do if jobs(v) > 0 then l[#l + 1] = d end end
    table.sort(l)
    return l[n] and self:DayStart(l[n]) + 43200 or nil
end
-- Today's three: { { event, count, text, have, done }, ... }. The first is the mini-game.
function H:Jobs()
    local p, d = self:Mine(), self:Day()
    if not (p.r and d) then return {} end
    local own = self:Own()
    local done, out = (p.d[d] or 0) % 8, {}
    out[1] = { "game", 1, self.ROLES[p.r].game, done % 2, done % 2 == 1 }
    local day_ = {}
    for i = 1, 2 do local pool = self.JOBS[p.r][i]; day_[i] = pool[(d + p.r + i) % #pool + 1] end
    if own.sw and day_[own.sw] then day_[own.sw] = self:Other(p.r, own.sw, day_[own.sw], day_[3 - own.sw]) end
    for i = 1, 2 do
        local j = day_[i]
        local on = floor(done / 2 ^ i) % 2 == 1
        out[i + 1] = { j[1], j[2], j[3], on and j[2] or min(j[2], own.n[j[1]] or 0), on }
    end
    return out
end
-- Once a day one of the two can be traded for another from the same list: never the same thing twice.
function H:Other(r, i, was, beside)
    local pool, at_ = self.JOBS[r][i], 1
    for n, j in ipairs(pool) do if j == was then at_ = n end end
    for n = 1, #pool - 1 do local j = pool[(at_ + n - 1) % #pool + 1]; if j[1] ~= beside[1] then return j end end
    return pool[at_ % #pool + 1]
end
function H:MaySwap(i)      -- i: 2 or 3, as they are listed
    local j = (i == 2 or i == 3) and self:Jobs()[i]
    return j and not j[5] and self:Own().sw == nil or false
end
function H:Swap(i)
    if not self:MaySwap(i) then return false, self:Own().sw and "You already swapped a job today." or "That one can't be swapped." end
    self:Own().sw = i - 1
    local j = self:Jobs()[i]
    self:Note(j[1], 0)      -- perhaps it is done already
    self:Changed()
    return true, "Swapped. Your new job: " .. j[3] .. "."
end
-- What a job is worth that day. On one day, the same for everybody and not told before, the mini-game pays triple.
H.GOLD_DAY = 10
function H:JobPts(i, d) return self.JOB_PTS * (i == 1 and (d or self:Day()) == self.GOLD_DAY and 3 or 1) end
-- What I did today, counted here.
function H:Own()
    local s, d = self:Data(), self:Day()
    local o = s.own
    if o.d ~= d then s.own = { d = d, n = {}, x = 0 }; o = s.own end
    o.n, o.x = o.n or {}, o.x or 0
    return o
end
function H:Tip() return self.TIPS[self:Day() or 1] end
function H:Note(ev, n)
    local d = self:Day()
    local p = self:Mine()
    if not d or not p.r then return end
    n = n or 1
    local o = self:Own()
    o.n[ev] = (o.n[ev] or 0) + n
    local val = p.d[d] or 0
    local done, extra = val % 8, floor(val / 8)
    for i, j in ipairs(self:Jobs()) do
        if not j[5] and j[1] == ev and (o.n[ev] or 0) >= j[2] then
            done = bits(done, 2 ^ (i - 1))
            GuildOS:Print("|cffffd200The Great Heist:|r job done: " .. j[3] .. ". +" .. self:JobPts(i, d) * self:Boost(self:Key(), d, true) .. " for the vault.")
            if jobs(done) == 3 then GuildOS:Print("|cffffd200The Great Heist:|r all three jobs done for today. Nice work, " .. self.ROLES[p.r].name .. "!") end
            if self.onJob then pcall(self.onJob, i) end
        end
    end
    if self.EXTRA[ev] then extra = min(self.EXTRA_MAX, extra + self.EXTRA[ev] * n * (self:Tip() == ev and 2 or 1)) end
    local now_ = done + 8 * extra
    if now_ ~= val then
        local mine = self:Data().p[self:Key()]; mine.d[d] = now_; stale(mine)
        self:Send(); self:Changed(); self:Check()
    end
end

-- The mini-game was won on the phone at that time (Modules/AppLink.lua): it counts for that day, like one won here, once.
function H:PhoneGame(at)
    local p, d = self:Mine(), self:Day(min(tonumber(at) or self:Now(), self:Now()))
    if not p.r then return false, "Pick your role first." end
    if not self:Open() then return false, self:Closed() and "The heist is over." or "The heist starts Jan 4." end
    if not d then return false, "There was no job that day." end
    local val = p.d[d] or 0
    if val % 2 == 1 then return false, "That day's mini-game is done already." end
    touch(function(q) q.d[d] = val + 1 end)
    self:Check()
    return true, "Your mini-game counts: +" .. self:JobPts(1, d) .. " for the vault."
end
function H:CollectAll()
    local got, why = {}, nil
    for _, i in ipairs({ 1, 2, 3, 4, 5, 6, "d3", "d5", "d10", "cut" }) do
        if not self:Got(i) and self:MayCollect(i) then local ok, t = self:Collect(i); if ok then got[#got + 1] = t else why = t end end
    end
    if #got == 0 then return false, why or "Nothing to collect right now." end
    return true, table.concat(got, " ")
end

----------------------------------------------------------------------
-- Crews. A crew is the key of whoever started it; the first four to join are in it.
----------------------------------------------------------------------
function H:CrewName(c) local p = self:Data().p[c or ""]; return p and p.cn or (self:Called(c) .. "'s crew") end
function H:Crews() return kept("crews", function() return self:_Crews() end) end
function H:_Crews()
    local s, by, out = self:Data(), {}, {}
    for k, p in pairs(s.p) do if p.c then by[p.c] = by[p.c] or {}; table.insert(by[p.c], k) end end
    for c, l in pairs(by) do
        table.sort(l, function(a, b) if (a == c) ~= (b == c) then return a == c end local x, y = s.p[a].ct or 0, s.p[b].ct or 0; if x ~= y then return x < y end return a < b end)
        for i = #l, self.CREW_MAX + 1, -1 do l[i] = nil end
        out[#out + 1] = { id = c, who = l, name = self:CrewName(c), private = s.p[c] and s.p[c].cp or nil }
    end
    return out
end
function H:CrewDay(c, d)      -- everybody in it did a job that day
    if #c.who < self.CREW_MIN then return false end
    for _, k in ipairs(c.who) do if jobs(self:Data().p[k].d[d]) == 0 then return false end end
    return true
end
function H:CrewPoints(c) return kept(c, function() return self:_CrewPoints(c) end) end
function H:_CrewPoints(c)
    local n = 0
    for _, k in ipairs(c.who) do for d = 1, self.DAYS do n = n + self:Points(k, d) end end
    for d = 1, self.DAYS do n = n + self:CrewBonus(c, d) end
    return n
end
-- All four roles in one crew: a bit more on every day on which everybody did a job.
H.FULL_PTS = 20
function H:FullCrew(c)
    local has, n = {}, 0
    for _, k in ipairs(c.who) do local r = (self:Data().p[k] or {}).r; if r and not has[r] then has[r] = true; n = n + 1 end end
    return n == 4, has
end
function H:CrewBonus(c, d) return self:CrewDay(c, d) and self.CREW_PTS * #c.who + (kept("full" .. c.id, function() return (self:FullCrew(c)) end) and self.FULL_PTS or 0) or 0 end
function H:MyCrew() local k = self:Key(); for _, c in ipairs(self:Crews()) do for _, w in ipairs(c.who) do if w == k then return c end end end end
function H:Invited(p) local k = self:Key(); for _, n in ipairs(p and p.iv or {}) do if n == k then return true end end return false end
function H:MayJoin(c)
    if #c.who >= self.CREW_MAX then return false, "That crew is full." end
    if c.private and not self:Invited(self:Data().p[c.id]) then return false, "That crew is invite only." end
    return true
end
local function joinable() if not H:Open() then return false, H:Closed() and "The heist is over." or "The heist starts Jan 4." end if not H:Mine().r then return false, "Pick a role first." end return true end
function H:Join(id)
    local ok, why = joinable(); if not ok then return false, why end
    for _, c in ipairs(self:Crews()) do
        if c.id == id then
            ok, why = self:MayJoin(c); if not ok then return false, why end
            touch(function(p) p.c, p.ct, p.cn, p.cp, p.iv = id, H:Now(), nil, nil, nil end)
            return true, "You're in! Welcome to " .. c.name .. "."
        end
    end
    return false, "That crew is gone."
end
H.CREW_NAMES = { "The Cold Hands", "The Quiet Boots", "The Frostbite Four", "The Icepick Club", "The Midnight Sled", "The Brass Keys", "The Snowblind Gang", "The Loose Hinges", "The Velvet Crowbars", "The Last Lantern" }
function H:Start(name, private)
    local ok, why = joinable(); if not ok then return false, why end
    if name and name ~= "" then ok, name = self.Clean(name, 24); if not ok then return false, name end
    else name = self.CREW_NAMES[math.random(#self.CREW_NAMES)] end
    local k = self:Key()
    touch(function(p) p.c, p.ct, p.cn, p.cp, p.iv = k, H:Now(), name, private and true or nil, private and {} or nil end)
    return true, name .. " is open for business."
end
function H:Leave() touch(function(p) p.c, p.ct, p.cn, p.cp, p.iv = nil, nil, nil, nil, nil end) return true, "You left the crew." end
function H:Invite(name)
    local k = self:Key()
    if self:Mine().c ~= k then return false, "Only whoever started the crew can invite." end
    local full = self:Guildmate(name)
    if not full then return false, "That name isn't in the guild." end
    local f = self.demo and full:lower() or famOf(full)
    if f == k then return false, "You're already in it." end
    touch(function(p) p.iv = p.iv or {}; for _, n in ipairs(p.iv) do if n == f then return end end; table.insert(p.iv, 1, f); p.iv[9] = nil end)
    return true, full .. " is invited."
end
-- The crew that could use me most: one without my role, the fuller the better; else a new one.
function H:Match()
    local ok, why = joinable(); if not ok then return false, why end
    local r, best, bs = self:Mine().r, nil, -1
    for _, c in ipairs(self:Crews()) do
        if self:MayJoin(c) then
            local has = false
            for _, k in ipairs(c.who) do if self:Data().p[k].r == r then has = true end end
            local sc = (has and 0 or 10) + #c.who + (self:Invited(self:Data().p[c.id]) and 20 or 0)
            if sc > bs then best, bs = c, sc end
        end
    end
    if best then return self:Join(best.id) end
    return self:Start()
end

----------------------------------------------------------------------
-- The doors
----------------------------------------------------------------------
-- Whoever starts late (the first job on day six or after) counts double on their first two days of jobs. first: also when that
-- job is only just being done.
H.LATE = 6
function H:Boost(k, d, first)
    local p = self:Data().p[k]
    if not p then return 1 end
    local a, b
    if first then for i = 1, self.DAYS do if jobs(p.d[i]) > 0 or i == d then if not a then a = i else b = i break end end end
    else local c = self:Days(p); a, b = c.a, c.b end
    return a and a >= self.LATE and (d == a or d == b) and 2 or 1
end
function H:Worth(v, d) return jobs(v) * self.JOB_PTS + (v % 2 == 1 and self:JobPts(1, d) - self.JOB_PTS or 0) + floor(v / 8) end
-- A player's days: the points of each, how many had a job, and the first two of those.
function H:Days(p)
    local c = of(p)
    if c.n then return c end
    c.n = 0
    for d = 1, self.DAYS do if jobs(p.d[d]) > 0 then c.n = c.n + 1; if not c.a then c.a = d elseif not c.b then c.b = d end end end
    for d = 1, self.DAYS do local v = p.d[d]; if v and v > 0 then c[d] = self:Worth(v, d) * (c.a and c.a >= self.LATE and (d == c.a or d == c.b) and 2 or 1) end end
    return c
end
function H:Points(k, d) local p = self:Data().p[k]; return p and self:Days(p)[d] or 0 end
function H:Total(from, to) return kept(from * 100 + to, function() return self:_Total(from, to) end) end
function H:_Total(from, to)
    local s, n = self:Data(), 0
    for _, p in pairs(s.p) do local c = self:Days(p); for d = from, min(to, self.DAYS) do n = n + (c[d] or 0) end end
    for _, c in ipairs(self:Crews()) do for d = from, to do n = n + self:CrewBonus(c, d) end end
    return n
end
function H:DoorOpen(i)
    local t, D = self:Now(), self.DOORS[i]
    if i == 6 then return t >= self.FINALE_AT + self.OPEN_SEC end
    return self:Data().doors[i] ~= nil or t >= self:DayStart(D.by)
end
function H:DoorNow() for i = 1, 6 do if not self:DoorOpen(i) then return i end end return 7 end
-- Opens what is due. quiet: nothing is announced (at login, or a preview).
function H:Check(quiet)
    local day = self:Day()
    if not day or day > self.FINALE_DAY then return end
    local s, sum = self:Data(), self:Total(1, day)
    for i = 1, 5 do
        local D = self.DOORS[i]
        if not s.doors[i] and day >= D.from and (i == 1 or self:DoorOpen(i - 1)) and (sum >= D.goal or day >= D.by) then
            s.doors[i] = sum >= D.goal and self:Now() or self:DayStart(D.by)
            if not quiet and not self.demo and self:Now() - s.doors[i] < 7200 then
                GuildOS:Print("|cffffd200The Great Heist:|r " .. D.name .. " is open! Inside for everybody: " .. D.gift .. ". Collect it on the Heist page, under The Big Score.")
                if self.onDoor then pcall(self.onDoor, i) end
            end
            self:Changed()
        end
    end
end

----------------------------------------------------------------------
-- The Getaway: Heat from 100 down to 0. Every outlaw in it is good for 60 points over the last five days.
----------------------------------------------------------------------
function H:Heat() return kept("heat", function() return self:_Heat() end) end
function H:_Heat()
    local n = 0
    for k in pairs(self:Data().p) do if self:DaysDone(k) > 0 then n = n + 1 end end
    local goal = max(240, n * 24)
    return max(0, 100 - floor(100 * self:Total(self.FINALE_DAY + 1, self.DAYS) / goal))
end
function H:Cut() local h = self:Heat(); for _, c in ipairs(self.CUT) do if h <= c[1] then return c[2] end end return 20 end
function H:TopCrews(n)      -- three people or more
    local l = {}
    for _, c in ipairs(self:Crews()) do if #c.who >= self.CREW_MIN then l[#l + 1] = c end end
    for _, c in ipairs(l) do c.pts = self:CrewPoints(c) end
    table.sort(l, function(a, b) if a.pts ~= b.pts then return a.pts > b.pts end return a.id < b.id end)
    for i = #l, (n or 5) + 1, -1 do l[i] = nil end
    return l
end

----------------------------------------------------------------------
-- The Big Score. Everything runs by the clock, the same for everybody; what people do fills the bars. Seconds after the start.
----------------------------------------------------------------------
H.MUSTER = 900
H.PHASES = { { 0, "lights" }, { 45, "locks" }, { 300, "warden" }, { 540, "vault" }, { 660, "done" } }
H.OPEN_SEC = 540
H.LOCK_EACH, H.WARDEN_EACH = 3, 250
function H:Phase()
    local u = self:Now() - self.FINALE_AT
    if u < -self.MUSTER then return "wait", -u end
    if u < 0 then return "muster", -u end
    local cur = "lights"
    for i, p in ipairs(self.PHASES) do if u >= p[1] then cur = p[2]; if not self.PHASES[i + 1] then return cur, 0, u end elseif p[1] > u then return cur, p[1] - u, u end end
    return cur, 0, u
end
function H:Live() local p = self:Phase(); return p ~= "wait" and p ~= "done" end
function H:FinState()
    local s = self:Data()
    local o = { n = 0, lock = {}, goal = {}, dmg = 0 }
    for r = 1, 4 do o.lock[r], o.goal[r] = 0, 0 end
    for k, f in pairs(s.fin) do
        o.n = o.n + 1
        local r = f.r or (s.p[k] and s.p[k].r) or 1
        o.goal[r] = o.goal[r] + self.LOCK_EACH; o.lock[r] = o.lock[r] + f.l; o.dmg = o.dmg + f.w
    end
    o.hp = max(1, o.n) * self.WARDEN_EACH
    local sum = 0
    for r = 1, 4 do sum = sum + (o.goal[r] == 0 and 1 or min(1, o.lock[r] / o.goal[r])) end
    o.grade = (sum / 4 + min(1, o.dmg / o.hp)) / 2
    return o
end
function H:GradeText(g) return g >= 0.99 and "A perfect job. They'll sing about this one." or g >= 0.7 and "A clean job, with one or two dropped coins." or g >= 0.35 and "A loud job. But a job!" or "We had to blow it open. Nobody tell the Warden." end
local goAt
function H:Go(what, n)      -- what: nil (I'm here), "l" one lock, "w" damage
    if not self:Live() then return false end
    local k, s = self:Key(), self:Data()
    local p = self:Mine()
    if not p.r then return false, "Pick a role first." end
    local f = s.fin[k] or { l = 0, w = 0 }
    takeFin(k, { l = what == "l" and f.l + (n or 1) or f.l, w = what == "w" and f.w + n or f.w, r = p.r })
    self:Changed()
    if not goAt and not self.demo then
        goAt = true
        GuildOS.Compat.After(what and 7 or 0.5, function() goAt = nil; if H.demo then return end H:Publish("go", { k = k, x = H:Data().fin[k], fn = mainName(k) or H.Me(), fc = H.MyClass() }) end)
    end
    return true
end
function H:PetHit()
    local P = GuildOS.Pets
    local d = P and P:DB()
    local lv = d and d.pal and d.own[d.pal] and P:Level(d.pal) or 1
    return math.random(8, 12) + floor(lv / 3)
end

----------------------------------------------------------------------
-- The loot. s.got[i]: what this account has collected; Marks and crates are checked by everybody (Modules/Marks.lua).
----------------------------------------------------------------------
function H:MayCollect(i)
    if self:DaysDone() < 1 then return false, "Do at least one job first." end
    if i == "cut" then if not self:Closed() then return false, "The loot is split on Jan 19." end
    elseif type(i) == "string" then local n = tonumber(i:match("^d(%d+)$")); if not n or self:DaysDone() < n then return false, "Do jobs on " .. (n or "?") .. " days." end
    elseif not self:DoorOpen(i) then return false, self.DOORS[i].name .. " is still shut." end
    return true
end
function H:Got(i) return self:Data().got[tostring(i)] ~= nil end
local function marks(c, amt) local M = GuildOS.Marks; if not (M and M.ClaimHeist) then return false, "Marks are not ready yet." end return M:ClaimHeist(c, amt) end
function H:Collect(i)
    local ok, why = self:MayCollect(i)
    if not ok then return false, why end
    if self:Got(i) then return false, "You have that already." end
    local P, Sl, text = GuildOS.Pets, GuildOS.PetSolo, nil
    if self.demo then text = "Collected (preview)."
    elseif i == 1 then ok, why = marks("heist1", 25); text = "25 Marks are yours."
    elseif i == 2 then if not (Sl and P and P:DB()) then return false, "Your pets are still loading." end text = "You found " .. Sl:Treats(3) .. "."
    elseif i == 3 then text = "The Frozen Vault is yours. Move in under My Pets, Home."
    elseif i == 4 or i == 6 then
        if i == 6 then ok, why = marks("heist6", 100); if not ok then return false, why end end
        text = (i == 6 and "100 Marks and a" or "A") .. " free Pet Crate! Open it under My Pets, or with /petcrate."
    elseif i == 5 then text = "The heist mask is yours. Put it on under My Pets, Dress Up, Face."
    elseif i == "d3" then text = "The keepsake is in your collection."
    elseif i == "d5" then ok, why = marks("heistd5", 50); text = "50 Marks, and you're \"the Safecracker\" now. Wear the title under Customize Profile."
    elseif i == "d10" then
        if not (P and P.SPECIES.penguin) then return false, "The penguin is still packing its bags. It comes with an update." end
        P:Earned("penguin"); text = "A Vault Penguin has joined you! See it on My Pets."
    elseif i == "cut" then local n = self:Cut(); ok, why = marks("heistcut", n); text = "Your cut: " .. n .. " Marks." end
    if ok == false then return false, why end
    self:Data().got[tostring(i)] = self:Now()
    self:Changed()
    return true, text
end
-- For the pets' home, Dress Up and the free crates.
function H:Owns(what)
    if self.demo or not GuildOS.db then return false end
    local all = GuildOS.db[self.dbKey]
    for _, s in pairs(type(all) == "table" and all or {}) do if type(s) == "table" and type(s.got) == "table" and s.got[what] then return true end end
    return false
end

----------------------------------------------------------------------
-- What counts, as it happens
----------------------------------------------------------------------
local function withGuildmate()
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if n < 2 or not UnitIsInMyGuild then return false end
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and n or n - 1 do local u = (raid and "raid" or "party") .. i; if UnitExists(u) and not UnitIsUnit(u, "player") and UnitIsInMyGuild(u) then return true end end
    return false
end
local function wire()
    local C = GuildOS.Compat
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "ENCOUNTER_END", "QUEST_TURNED_IN", "CHAT_MSG_LOOT", "CHAT_MSG_GUILD", "ZONE_CHANGED_NEW_AREA" }) do pcall(C.RegisterEvent, f, e) end
    f:SetScript("OnEvent", function(_, e, a, b, _, _, x)
        if not H:Open() or H.demo then return end
        GuildOS:SafeCall(function()
            if e == "ENCOUNTER_END" then
                if (C.IsSecret and C.IsSecret(x)) or (x ~= 1 and x ~= true) then return end
                H:Note("boss"); if withGuildmate() then H:Note("together") end
            elseif e == "QUEST_TURNED_IN" then H:Note("quest"); if withGuildmate() then H:Note("together") end
            elseif e == "ZONE_CHANGED_NEW_AREA" then
                local z = GetRealZoneText and GetRealZoneText()
                local o = H:Own(); o.z = o.z or {}
                if z and z ~= "" and not o.z[z] then o.z[z] = true; H:Note("zone") end
            elseif C.IsSecret and C.IsSecret(a) or type(a) ~= "string" then return
            elseif e == "CHAT_MSG_GUILD" then if type(b) == "string" and short(b) == H.Me() and #a >= 2 then H:Note("hello") end
            else
                local pre = LOOT_ITEM_CREATED_SELF and LOOT_ITEM_CREATED_SELF:match("^([^%%]+)")
                if pre and #pre > 2 and a:sub(1, #pre) == pre then H:Note("craft", min(20, tonumber(a:match("|h|rx(%d+)")) or 1)) end
            end
        end)
    end)
    -- pets: battles won, treats given, the guild boss; and the thanks
    local P, R, T = GuildOS.Pets, GuildOS.PetRank, GuildOS.ThankYou
    if P and P.Note then
        local note = P.Note
        P.Note = function(me_, ev, n) note(me_, ev, n); if ev == "win" then H:Note("petwin", n) elseif ev == "gift" then H:Note("treat", n) end end
    end
    if R and R.BossHit then local hit = R.BossHit; function R:BossHit(b) local r = hit(self, b); GuildOS:SafeCall(H.Note, H, "gboss"); return r end end
    if T and T.Send then local send = T.Send; function T:Send(...) local a, b = send(self, ...); if a then GuildOS:SafeCall(H.Note, H, "thanks") end return a, b end end
end

local init = H.Initialize
function H:Initialize()
    init(self)
    wire()
    local After = GuildOS.Compat.After
    if self:Visible() then
        After(20, function() GuildOS:SafeCall(H.Check, H, true) end)
        -- now and then again, in case something got lost on the way; it costs next to nothing when all is well
        if C_Timer and C_Timer.NewTicker then GuildOS.Compat.NewTicker(1500 + math.random(0, 900), function() if H:Visible() and not (IsInInstance and IsInInstance()) then GuildOS:SafeCall(H.Pull, H) end end) end
        After(50 + math.random() * 20, function() GuildOS:SafeCall(function() if H:Data().p[H:Key()] then H:Send(true) end end) end)
    end
    if C_Timer and C_Timer.NewTicker then
        GuildOS.Compat.NewTicker(60, function() if H:Open() then GuildOS:SafeCall(H.Check, H) end end)
        GuildOS.Compat.NewTicker(5, function() if H.Remind then GuildOS:SafeCall(H.Remind, H) end end)
    end
end
function H:loginHint()
    if not self:Mine().r then return "|cffffd200The Great Heist|r is on: pick your role and help rob the Frozen Vault. /heist" end
    local n = 0
    for _, j in ipairs(self:Jobs()) do if not j[5] then n = n + 1 end end
    if n > 0 then return "|cffffd200The Great Heist:|r " .. n .. (n == 1 and " job" or " jobs") .. " left today, and " .. (self:DoorNow() <= 6 and self.DOORS[self:DoorNow()].name .. " to open" or "the Heat to cool down") .. ". /heist" end
end
H.slashExtra = {
    report = function()
        if H.Report then H:Report() return end
        local st, L = H:FinState(), {}
        L[1] = "**The Great Heist**"
        local n, days = 0, 0
        for k in pairs(H:Data().p) do local d = H:DaysDone(k); if d > 0 then n = n + 1; days = days + d end end
        L[#L + 1] = n .. " Outlaws did jobs on " .. days .. " days in all. At the Big Score: " .. st.n .. ". " .. H:GradeText(st.grade)
        L[#L + 1] = "Heat at the end: " .. H:Heat() .. "%. Everybody's cut: " .. H:Cut() .. " Marks."
        for i, c in ipairs(H:TopCrews(3)) do local w = {}; for j, k in ipairs(c.who) do w[j] = H:Called(k) end L[#L + 1] = i .. ". **" .. c.name .. "** (" .. c.pts .. "): " .. table.concat(w, ", ") end
        local MP = GuildOS.MarksPanel
        if MP and MP.Info then MP:Info("The Great Heist", table.concat(L, "\n")) else for _, l in ipairs(L) do GuildOS:Print(l) end end
    end,
}

----------------------------------------------------------------------
-- The Guild Master's preview
----------------------------------------------------------------------
H.previewOrder = { "plan", "break", "muster", "locks", "warden", "vault", "getaway", "closed" }
H.previews = { plan = H.SHOW_FROM + 3600 * 15, ["break"] = H.SHOW_FROM + 86400 * 7 + 3600 * 18, muster = H.FINALE_AT - 120, locks = H.FINALE_AT + 50, warden = H.FINALE_AT + 302, vault = H.FINALE_AT + 541,
    getaway = H.SHOW_FROM + 86400 * 13 + 3600 * 15, closed = H.CLOSE_AT + 3600 * 12 }
function H:demoSeed(d, k, n, i, mk, today)
    d.p, d.doors, d.fin, d.got, d.own, d.x = d.p or {}, d.doors or {}, d.fin or {}, d.got or {}, d.own or {}, d.x or {}
    local days = {}
    for s = 1, today do if (i + s) % 5 ~= 0 then days[s] = ((i + s) % 3 == 0 and 7 or 3) + 8 * ((i * 7 + s * 5) % 31) end end
    d.p[k] = { r = (i - 1) % 4 + 1, rt = self.SHOW_FROM + 3600 * i, d = days, v = self.SHOW_FROM + 3600 * i }
    self.demoFirst = i == 1 and k or self.demoFirst
    if i <= 3 then d.p[k].c, d.p[k].ct = self.demoFirst, self.SHOW_FROM + i; if i == 1 then d.p[k].cn = "The Cold Hands" end
    elseif i <= 7 then self.demoB = i == 4 and k or self.demoB; d.p[k].c, d.p[k].ct = self.demoB, self.SHOW_FROM + i; if i == 4 then d.p[k].cn = "The Brass Keys" end end
    if self:Now() >= self.FINALE_AT - 300 then d.fin[k] = { r = d.p[k].r, l = self:Now() > self.FINALE_AT + 200 and 3 or i % 2, w = self:Now() > self.FINALE_AT + 500 and 260 or 0 } end
    if not d.p[mk] and today > 1 then d.p[mk] = { r = 1, rt = self.SHOW_FROM + 99, d = { [1] = 7 + 80, [2] = 3 + 40 }, v = self.SHOW_FROM + 99, c = self.demoFirst, ct = self.SHOW_FROM + 9 } end
    if self.demoExtra then self:demoExtra(d, k, i, mk, today) end
    for j = 1, 5 do if today >= self.DOORS[j].from + 1 then d.doors[j] = self:DayStart(self.DOORS[j].from) + 72000 end end
end

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("heist.rules", function()
        for r = 1, 4 do for i = 1, 2 do for _, j in ipairs(H.JOBS[r][i]) do if type(j[2]) ~= "number" or not j[3] then return false, "job " .. r end end end end
        if #H.TIPS ~= H.DAYS then return false, "tips" end
        for _, t in ipairs(H.TIPS) do if not H.EXTRA[t] then return false, "tip " .. t end end
        if H:Worth(7 + 80, 1) ~= 40 or H:Worth(3, H.GOLD_DAY) ~= 40 then return false, "worth" end
        if bits(5, 3) ~= 7 or bits(4, 1) ~= 5 or jobs(7 + 80) ~= 3 or jobs(8) ~= 0 then return false, "bits" end
        return true
    end)
end
