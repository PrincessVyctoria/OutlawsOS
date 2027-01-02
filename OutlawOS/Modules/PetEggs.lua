-- Modules/PetEggs.lua: pet eggs. A dungeon boss leaves one 3 times in 100, a raid boss 10 times in 100, and every recruit of
-- yours who is still in the guild after a week brings one (the Marks claim). The first egg in the
-- nest warms up with every battle won and every boss beaten, and then it hatches into a pet with a trait and numbers of its own.
local GuildOS = _G.GuildOS
local P, S = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetSolo
if not (P and S) then return end
local E = {}
GuildOS.PetEggs = E

local min, random = math.min, math.random
local function now() return (GetServerTime and GetServerTime()) or time() end
local function say(m) if GuildOS.Print then GuildOS:Print(m) end end

E.CHANCE = { party = 3, raid = 10 }
E.NEST = 5
E.KIND = { party = { "Dungeon Egg", need = 20 }, raid = { "Raid Egg", need = 30 }, recruit = { "Recruit Egg", need = 20 } }
E.WARM = { win = 3, practice = 1, boss = 3 }
E.PRACTICE_DAY = 10                                  -- from practice, in one day
-- How often each group comes out, and who is in it. Festival, raid and secret pets are never in an egg.
E.POOL = {
    party = { { 50, { "coon", "duck", "dillo" } }, { 25, { "cat", "crow", "turtle" } }, { 25, { "fox", "owl", "hog" } } },
    raid = { { 30, { "coon", "duck", "dillo" } }, { 45, { "fox", "owl", "hog" } }, { 17, { "wolf", "gryphon", "drake", "toad", "whelp" } }, { 8, { "pup" } } },
}

E.POOL.recruit = E.POOL.party

function E:DB()
    local d = P:DB()
    if not d then return nil end
    d.eggs = type(d.eggs) == "table" and d.eggs or {}
    if type(d.eggs.list) ~= "table" then d.eggs.list = {} end
    for i = #d.eggs.list, 1, -1 do local e = d.eggs.list[i]; if type(e) ~= "table" or not E.KIND[e.k or ""] then table.remove(d.eggs.list, i) end end
    return d.eggs
end
function E:Need(e) return E.KIND[e.k].need end
function E:Ready(e) return (e.p or 0) >= self:Need(e) end
local function changed()
    if GuildOS.PetsPage and GuildOS.PetsPage.IsOpen and GuildOS.PetsPage:IsOpen() then GuildOS.PetsPage:Paint() end
    if E.onChange then E.onChange() end
end
function E:Add(kind)
    local d = self:DB()
    if not d or not E.KIND[kind] then return false end
    if #d.list >= E.NEST then say("You saw a " .. E.KIND[kind][1] .. ", but your nest is full. Hatch one on My Pets first."); return false end
    d.list[#d.list + 1] = { k = kind, at = now(), p = 0 }
    say("You have a funny feeling you're being followed... You received a |cffffd070" .. E.KIND[kind][1] .. "|r! Win pet battles and beat bosses to hatch it. It waits on My Pets, under Eggs.")
    changed()
    if E.onEgg then GuildOS:SafeCall(E.onEgg, kind) end      -- UI/EggNotice.lua
    return true
end
-- One egg for each recruit who stayed a week. n: how many there are so far. The first look only takes a note, so nobody gets a
-- heap of eggs for the past; with a full nest the egg waits.
function E:Recruits(n)
    local d, own = self:DB(), P:DB()
    if not d or P.Off() then return end
    if not d.rec then d.rec = n; return end      -- it never goes down: the list may just not be all here yet
    if n > d.rec and next(own.own or {}) and #d.list < E.NEST and self:Add("recruit") then d.rec = d.rec + 1 end
end
-- Warmth for the egg in front.
function E:Warm(n)
    local d = self:DB()
    local e = d and d.list[1]
    if not e or n <= 0 or self:Ready(e) then return end
    e.p = min(self:Need(e), (e.p or 0) + n)
    if self:Ready(e) then say("Your " .. E.KIND[e.k][1] .. " is moving! Open My Pets, then Eggs, to hatch it.") end
    changed()
end
function E:Won(practice)
    local d = self:DB()
    if not d or not d.list[1] then return end
    local n = practice and E.WARM.practice or E.WARM.win
    if practice then
        local day = math.floor(now() / 86400)
        if d.pd ~= day then d.pd, d.pn = day, 0 end
        n = min(n, E.PRACTICE_DAY - (d.pn or 0)); d.pn = (d.pn or 0) + n
    end
    self:Warm(n)
end
-- A dungeon or raid boss is down.
function E:Boss(ok)
    if ok ~= 1 and ok ~= true or P.Off() then return end
    local kind
    if IsInInstance then local _, k = IsInInstance(); kind = k end
    if not E.CHANCE[kind or ""] or not next(P:DB() and P:DB().own or {}) then return end      -- the first pet is one you choose
    self:Warm(E.WARM.boss)
    if random(1, 100) <= E.CHANCE[kind] then self:Add(kind) end
end
function E:Roll(kind)
    local r = random(1, 100)
    for _, g in ipairs(E.POOL[kind]) do if r <= g[1] then return g[2][random(1, #g[2])] end; r = r - g[1] end
end
-- Returns the key of the new pet, or nil and why not.
function E:Hatch()
    local d = self:DB()
    local e = d and d.list[1]
    if not e or not self:Ready(e) then return nil, "Not yet." end
    local key = P:GiveMore(self:Roll(e.k))
    if not key then return nil, "You have " .. P.MOST .. " pets. Set one free first." end
    table.remove(d.list, 1)
    d.n = (d.n or 0) + 1
    if GuildOS.PetLife then GuildOS.PetLife:Write(key, "I hatched from a " .. E.KIND[e.k][1] .. ". The first thing I saw was you.") end
    if GuildOS.PetNews then GuildOS.PetNews:Changed() end
    if GuildOS.PetSolo then GuildOS:SafeCall(GuildOS.PetSolo.Check, GuildOS.PetSolo) end
    changed()
    return key, e.k
end
-- The egg you carry: that one goes to the front.
function E:Carry(i)
    local d = self:DB()
    local e = d and d.list[i]
    if e then table.remove(d.list, i); table.insert(d.list, 1, e); changed() end
end

-- One of several of a kind may go. Never the first of its kind, the companion, or one that is in a trade. It leaves treats behind.
function E:MaySetFree(id)
    if not (P:Own(id) and P.Base(id) ~= id) then return false, "Only hatched or traded pets can be set free." end
    if P:DB().pal == id then return false, P:Called(id) .. " is your companion. Send it home first." end
    if #P:All() < 2 then return false, "It's your only pet." end
    local t = GuildOS.PetTrade and GuildOS.PetTrade:DB().trade
    for _, w in pairs(t and t.wait or {}) do if w.give == id then return false, P:Called(id) .. " is in a trade." end end
    return true
end
function E:SetFree(id)
    local ok, why = self:MaySetFree(id)
    if not ok then return false, why end
    local d, name = P:DB(), P:Called(id)
    d.own[id] = nil
    for i = #(type(d.show) == "table" and d.show or {}), 1, -1 do if d.show[i] == id then table.remove(d.show, i) end end
    local got = GuildOS.PetSolo:Treats(3)
    say(name .. " ran off to see the world. It left you " .. got .. ".")
    if GuildOS.PetNews then GuildOS.PetNews:Changed() end
    return true
end

local learn = P.Learn
function P:Learn(id, won, practice, ...)
    if won then E:Won(practice) end
    return learn(self, id, won, practice, ...)
end
local boss = S.Boss
function S:Boss(ok) GuildOS:SafeCall(E.Boss, E, ok); return boss(self, ok) end

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("pets.eggs", function()
        for k, pool in pairs(E.POOL) do
            local n = 0
            for _, g in ipairs(pool) do n = n + g[1]; for _, id in ipairs(g[2]) do if not P.SPECIES[id] then return false, id end end end
            if n ~= 100 then return false, k end
        end
        for _ = 1, 50 do if not P.ReadGenes(P.RollGenes()) then return false, "genes" end end
        return true
    end)
end
