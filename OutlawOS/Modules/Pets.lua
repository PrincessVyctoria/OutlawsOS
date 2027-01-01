----------------------------------------------------------------------
-- OutlawOS - Outlaw Pets: the rules (species, levels, stats, moves, battles)
--
-- Everything here is pure: no frames, no saved data, no messages. Both players' clients work a battle out from the same
-- seed and the same moves, so they always agree, and neither can choose a roll.
--
--   Types       Fang beats Feather, Feather beats Shell, Shell beats Fang (+8%, and -3% the other way).
--   Levels      1 to 30. A level is worth half a percent of each stat, so a level 10 can still beat a level 20.
--   Evolution   at 10 and 25; the legendaries only at 25, and the Toad King not at all. It changes the look and the name, never the stats.
--   Moves       Strike; Heavy (hits harder, can miss, goes last); Guard (halves what comes in, the next hit is harder);
--               the type's own Special, ready from turn 2 and then every third turn; and the Ultimate, once it is charged.
----------------------------------------------------------------------
local GuildOS = _G.GuildOS
if not GuildOS then return end
local P = {}
GuildOS.Pets = P

local floor, min, max = math.floor, math.min, math.max
local function now() return (GetServerTime and GetServerTime()) or time() end

P.MAX_LEVEL, P.EVOLVE = 30, { 10, 25 }
P.PER_LEVEL, P.STRONG, P.WEAK = 0.005, 1.08, 0.97
P.CRIT, P.CRIT_MULT = 0.12, 1.6
P.MAX_TURNS = 20
P.SUDDEN = 15
P.BEATS = { fang = "feather", feather = "shell", shell = "fang" }
P.TYPE_NAME = { fang = "Fang", feather = "Feather", shell = "Shell" }

P.SPECIAL = { cat = "Ambush", penguin = "Snowball", crow = "Gale", turtle = "Bulwark", fox = "Fire Burst", owl = "Lantern Light", hog = "Thorn Burst", wolf = "Ghost Bite", gryphon = "Lightning", drake = "Crystal Burst", hare = "Firework Kick", dove = "Petal Storm", beetle = "Sunburst", bat = "Harvest Glow", golem = "Stone Slam", badger = "Banner Charge", stoat = "Falling Star", toad = "Royal Belly Flop", whelp = "Dragonfire", coon = "Pickpocket", duck = "Broadside", dillo = "Tumbleweed", pup = "Triple Bite", phoenix = "Royal Gale" }
P.SPECIAL_FX = { cat = "ambush", penguin = "crystal", crow = "gale", turtle = "bulwark", fox = "fire", owl = "lantern", hog = "thorn", wolf = "bite", gryphon = "lightning", drake = "crystal", hare = "fire", dove = "gale", beetle = "lantern", bat = "fire", golem = "bulwark", badger = "ambush", stoat = "crystal", toad = "bulwark", whelp = "fire", coon = "ambush", duck = "gale", dillo = "bulwark", pup = "bite", phoenix = "royal" }
P.SPECIAL_TIP = { fang = "Hits much harder than a Strike.", feather = "Hits, then dodges the next attack this turn.", shell = "Hits, blocks half, and throws some of it back." }


P.SPECIES = {
    cat     = { "fang",    { "Rogue Cat", "Shadow Lynx", "Masked Lion" },          102, 22.5, 10, 14, "starter" },
    crow    = { "feather", { "Crow", "Midnight Raven", "Stormwing" },              95, 20.5, 10, 17, "starter" },
    turtle  = { "shell",   { "Turtle", "Ironback", "Mountain Tortoise" },          112, 19.5, 12.5, 8,  "starter" },
    fox     = { "fang",    { "Ember Fox", "Blaze Fox", "Wildfire Fox" },                                        98, 23.5, 9, 16, "rare" },
    owl     = { "feather", { "Lantern Owl", "Watchman Owl", "Beacon Owl" },                                      101, 20.5, 10.5, 14, "rare" },
    hog     = { "shell",   { "Bramble Hedgehog", "Thornback", "Elder Briar" },                                 108, 20, 12, 10, "rare" },
    wolf    = { "fang",    { "Ghost Wolf", "Moonlit Direwolf" },                                       104, 22.5, 10, 13, "legendary" },
    gryphon = { "feather", { "Stormfeather Gryphon", "Tempest Gryphon" },                             98, 21, 10.5, 14, "legendary" },
    drake   = { "shell",   { "Crystal Drake", "Prism Dragon" },                                    110, 20, 12, 9,  "legendary" },
    hare    = { "fang",    { "Festival Hare", "Firework Hare" },                                   99, 23, 9.5, 16, "festival" },
    dove    = { "feather", { "Rosewing Dove", "Everrose Dove" },                                   98, 20.3, 10.5, 15, "festival" },
    beetle  = { "shell",   { "Sunshell Beetle", "Bonfire Scarab" },                                111, 19.7, 12.3, 8, "festival" },
    bat     = { "feather", { "Gourd Bat", "Midnight Gourdwing" },                                  96, 20.4, 10.4, 16, "festival" },
    golem   = { "shell",   { "Relic Golem", "Vault Colossus" },                                    113, 19.8, 12.2, 7, "raid" },
    badger  = { "fang",    { "Banner Badger", "Warbanner Badger" },                                103, 22.4, 10.2, 13, "recruit" },
    stoat   = { "fang",    { "Starlit Stoat", "Constellation Stoat" },                             97, 23.2, 9.4, 17, "secret" },
    phoenix = { "feather", { "Phoenix Empress" },                                                  99, 21, 10.4, 15, "matriarch" },
    whelp   = { "feather", { "Cinder Whelp", "Ashfire Drake", "Dreadfire Dragon" },                  97, 21.2, 10.4, 14.5, "legendary" },
    -- out of eggs only (3.00.34)
    coon    = { "fang",    { "Alley Raccoon", "Night Prowler", "Heist Master" },                       99, 21.8, 9.8, 15,  "dungeon" },
    duck    = { "feather", { "Dock Duck", "Deckhand Drake", "Captain Quackbeard" },                    101, 20.8, 10.6, 13, "dungeon" },
    dillo   = { "shell",   { "Dust Armadillo", "Canyon Roller", "Desert Marshal" },                    112, 20, 12.4, 8,   "dungeon" },
    pup     = { "fang",    { "Three-Headed Pup", "Gatekeeper Hound", "Hellgate Cerberus" },            104, 21.8, 10.2, 12.5, "legendary" },
    penguin = { "feather", { "Vault Penguin", "Safecracker Penguin", "Penguin Mastermind" },            101, 20.6, 10.7, 13, "heist" },
    toad    = { "shell",   { "Toad King" },                                                         112, 19.8, 12, 6,  "legendary" },
}
----------------------------------------------------------------------
-- More than one of a kind (3.00.33). The first of a species keeps its name as its key in d.own ("cat"); the next ones are
-- "cat_2", "cat_3". Everything that is looked up by species takes such a key too; what leaves this computer is P.Base(id).
----------------------------------------------------------------------
function P.Base(id) return type(id) == "string" and id:match("^(%l+)_%d+$") or id end
function P.PerKind(t) return setmetatable(t, { __index = function(_, k) local b = type(k) == "string" and k:match("^(%l+)_%d+$"); return b and rawget(t, b) or nil end }) end
P.PerKind(P.SPECIES); P.PerKind(P.SPECIAL); P.PerKind(P.SPECIAL_FX)
P.MOST = 40                                          -- pets in all
P.ORDER = { "cat", "crow", "turtle", "fox", "owl", "hog", "wolf", "gryphon", "drake", "hare", "dove", "beetle", "bat", "golem", "badger", "toad", "stoat", "phoenix", "whelp", "coon", "duck", "dillo", "pup", "penguin" }      -- new ones at the end: puzzles count from the front
P.WILD = 16                                          -- how many of them, from the front, turn up as opponents: not the secret one, not the Matriarch's


----------------------------------------------------------------------
-- Pet crates. What is in one is worked out from the purchase itself (Modules/Marks.lua, Calc), so nobody can pick or roll
-- again, and a new PC gets the pets back. Never a pet you already have from a crate.
--   3.00.27: crates bought by this version or later say so in their entry (b = P.CRATE_RULE) and go by newer rules. One that
--   was opened before keeps what was in it. The newer rules:
--     * 25 in 100 have something for the pets to wear or for their home (P.CRATE_LOOKS), never one that is owned
--     * with every rare pet found, only P.CRATE.hard in 100 of the lucky crates have a legendary (always the 5th without one).
--       The others have a dye or a look for certain, and three more treats when there is none left
--   Every crate has three treats. 35 in 100 also have a new pet, and the 4th without one always does. 12 in 100 have a dye
--   (Modules/PetWear.lua), 35 once every pet is found.
----------------------------------------------------------------------
P.CRATE = { price = 150, chance = 35, sure = 4, legend = 20, treats = 3, dye = 12, hard = 25, dry = 5, look = 25 }
P.THANKS = { n = 5, till = 1801457999 }      -- free crates for whoever has 3.00.31 or later, to open by Jan 31 2027
P.CRATE_RULE = "3"      -- "3" (3.00.28): the Cinder Whelp is in them too
P.CRATE_PETS = { "fox", "owl", "hog", "wolf", "gryphon", "drake", "toad", "whelp" }
local BEFORE = { "fox", "owl", "hog", "wolf", "gryphon", "drake", "toad" }      -- what was in the crates of rule "2" and older; never changed
P.TREATS = { "fish", "meat", "cookie", "berries", "cheese", "cupcake" }
P.TREAT_NAME = { fish = "Fish", meat = "Drumstick", cookie = "Cookie", berries = "Berries", cheese = "Cheese", cupcake = "Cupcake" }
-- got: { id = when } already from crates; miss: how many in a row had no pet; wear: { ["c:frost"] = when }. Returns the pet
-- (or nil), the treats and the dye (or nil); no treats when there is nothing left to find, and then the crate is not sold.
-- Written out, and never changed: which one a crate held is worked out from this list. More looks need a new rule with a list
-- of its own. (Left out: what is given as a gift, which only the owner's computer knows about. See Modules/PetSolo.lua, PetRank.lua.)
P.CRATE_LOOKS = {
    { "h:outlaw", "h:pirate", "h:winter", "h:party", "h:flowers", "h:top", "h:chef", "h:pumpkin", "h:wizard", "h:knight", "h:crown", "f:specs", "f:patch", "f:bandana", "f:shades", "f:monocle", "f:masque", "a:snow", "a:petal", "a:redleaf", "a:goldleaf", "a:bubble", "a:feather", "a:heart", "a:mist", "a:sparkle", "a:ember", "a:flame", "a:star", "r:wood", "r:iron", "r:bronze", "r:silver", "r:gold", "e:drop", "e:dash", "e:smoke", "e:stars", "e:storm", "v:bow", "v:leap", "v:spin", "v:moonwalk" },
    { "g:hideout", "g:clearing", "g:deck", "g:canyon", "g:snow", "g:forge", "g:grave", "g:vault", "d:cushion", "d:tomb", "d:banner", "d:chest", "d:fire", "d:rack", "d:owl", "d:gold" },
}
-- Returns the pet, the treats, the dye, the look, and whether it was a lucky one without a pet.
-- `rule`: the entry's; `dry`: how many of those in a row.
function P.CrateRoll(id, at, got, miss, wear, rule, dry)
    local rare, legend, new = {}, {}, rule == "2" or rule == P.CRATE_RULE
    for _, k in ipairs(rule == P.CRATE_RULE and P.CRATE_PETS or BEFORE) do if not got[k] then local l = P.SPECIES[k][7] == "legendary" and legend or rare; l[#l + 1] = k end end
    local none, dyes, looks = #rare + #legend == 0, {}, {}
    for _, k in ipairs(P.DYES or {}) do if not (wear and wear["c:" .. k]) then dyes[#dyes + 1] = k end end
    if new then
        for _, l in ipairs(P.CRATE_LOOKS) do
            local t = {}
            for _, k in ipairs(l) do if not (wear and wear[k]) then t[#t + 1] = k end end
            if #t > 0 then looks[#looks + 1] = t end
        end
    end
    if none and #dyes == 0 and #looks == 0 then return nil, nil end
    local h = (id * 69621 + (at % 2147483647) * 40692 + 777) % 2147483647
    local function nxt(n) h = (h * 48271 + 11) % 2147483647; h = (h * 16807 + 7) % 2147483647; return floor(h / 7) % n end
    nxt(2); nxt(2)
    local pet
    local yes, l, one = nxt(100) < P.CRATE.chance, nxt(100), nxt(5040)
    local lucky = yes or (miss or 0) >= P.CRATE.sure - 1
    if not none and lucky then
        local from = (#rare == 0 or (#legend > 0 and l < P.CRATE.legend)) and legend or rare
        pet = from[one % #from + 1]
    end
    local tr = {}
    for i = 1, P.CRATE.treats do tr[i] = P.TREATS[nxt(#P.TREATS) + 1] end
    local hit, which = nxt(100) < (none and not new and P.CRATE.chance or P.CRATE.dye), nxt(60)
    local dye = hit and #dyes > 0 and dyes[which % #dyes + 1] or nil
    if not new then return pet, tr, dye end
    local hard, some, home, n = nxt(100), nxt(100), nxt(2), nxt(5040)
    local more = lucky and #rare == 0 and (none or (hard >= P.CRATE.hard and (dry or 0) < P.CRATE.dry - 1))
    if more then pet = nil end
    local look
    if #looks > 0 and (some < P.CRATE.look or (more and not dye)) then local t = looks[home + 1] or looks[1]; look = t[n % #t + 1] end
    if more and not look and not dye then
        if #dyes > 0 then dye = dyes[which % #dyes + 1]
        else for i = 1, P.CRATE.treats do tr[#tr + 1] = P.TREATS[nxt(#P.TREATS) + 1] end end
    end
    return pet, tr, dye, look, more
end
-- My own crates, from the ledger: { got = {}, miss = n, treats = { fish = n }, last = {...} }
function P:Crates()
    local M = GuildOS.Marks
    local a = M and M.MyFam and M:MyFam() and M:Calc().fam[M:MyFam()]
    return a and a.petc or { got = {}, miss = 0, treats = {}, n = 0 }
end
function P:DyesLeft() local n = 0; for _, k in ipairs(P.DYES) do if not self:HasWear("c:" .. k) then n = n + 1 end end return n end
function P:RaresLeft() local got = self:Crates().got; for _, k in ipairs(P.CRATE_PETS) do if not got[k] and P.SPECIES[k][7] ~= "legendary" then return true end end return false end
-- Pieces a crate can still have for me: wearables and home items.
function P:LooksLeft()
    local w, n = self.WearOwned and self:WearOwned() or {}, 0
    for _, l in ipairs(P.CRATE_LOOKS) do for _, k in ipairs(l) do if not w[k] then n = n + 1 end end end
    return n
end
function P:CrateEmpty() return self:CrateLeft() == 0 and self:DyesLeft() == 0 and self:LooksLeft() == 0 end
function P:CrateLeft() local n, got = 0, self:Crates().got; for _, k in ipairs(P.CRATE_PETS) do if not got[k] then n = n + 1 end end return n end

----------------------------------------------------------------------
-- Care: treats, friendship, and a happy pet learns a little faster. Nothing ever goes down: a pet that is left alone is
-- never sad, hungry or less of a friend.
----------------------------------------------------------------------
P.FAV = { cat = "fish", crow = "berries", turtle = "berries", fox = "meat", owl = "cookie", hog = "cheese", wolf = "meat", gryphon = "fish", drake = "cupcake",
    hare = "berries", dove = "cookie", beetle = "cupcake", bat = "berries", golem = "cheese", badger = "meat", stoat = "cheese", toad = "cupcake", phoenix = "berries", whelp = "meat", coon = "cookie", duck = "berries", dillo = "cheese", pup = "meat", penguin = "fish" }
P.PerKind(P.FAV)
P.BOND = { 0, 20, 60, 130, 230, 360 }                -- friendship points for 0 to 5 hearts
P.BOND_NAME = { "New friend", "Friend", "Good friend", "Close friend", "Best friend", "Inseparable" }
P.CARE = { treat = 5, fav = 10, pet = 3, full = 5, happy = 86400, xp = 1.10, first = 30 }
local function today() return floor(now() / 86400) end
function P.BondOf(b)
    b = tonumber(b) or 0
    local n = 1
    for i, v in ipairs(P.BOND) do if b >= v then n = i end end
    return n - 1, P.BOND[n + 1] and (b - P.BOND[n]) / (P.BOND[n + 1] - P.BOND[n]) or 1, P.BOND_NAME[n]
end
function P:Treats()
    local d, c, out, n = self:DB(), self:Crates().treats, {}, 0
    for _, t in ipairs(P.TREATS) do
        out[t] = max(0, (c[t] or 0) + (d and d.tin and d.tin[t] or 0) - (d and d.tout and d.tout[t] or 0)); n = n + out[t]
    end
    return out, n
end
function P:AddTreat(t) local d = self:DB(); if not d then return end; d.tin = d.tin or {}; d.tin[t] = (d.tin[t] or 0) + 1; return t end
function P:Happy(id) local o = self:Own(id); return o and (o.hap or 0) > now() or false end
function P:Full(id) local o = self:Own(id); return o and type(o.fd) == "table" and o.fd.d == today() and o.fd.n >= P.CARE.full or false end
-- Returns the friendship it gained and whether it was the favourite; or nil and why not.
function P:Feed(id, t)
    local d, o = self:DB(), self:Own(id)
    if not (o and P.TREAT_NAME[t]) then return nil, "Pick a pet first." end
    if self:Full(id) then return nil, self:Called(id) .. " is full for today. Come back tomorrow!" end
    if self:Treats()[t] < 1 then return nil, "You have none of those. Pet crates have treats inside." end
    d.tout = d.tout or {}; d.tout[t] = (d.tout[t] or 0) + 1
    if type(o.fd) ~= "table" or o.fd.d ~= today() then o.fd = { d = today(), n = 0 } end
    o.fd.n = o.fd.n + 1
    local fav = P.FAV[id] == t
    local n = fav and P.CARE.fav or P.CARE.treat
    o.b, o.hap = (o.b or 0) + n, now() + P.CARE.happy
    if P.Note then P:Note("treat") end
    return n, fav
end
-- Petting: a little friendship once a day for each pet, and the first of the day finds a treat. Returns the friendship, the treat.
function P:Stroke(id)
    local d, o = self:DB(), self:Own(id)
    if not o or o.st == today() then return 0 end
    o.st, o.b = today(), (o.b or 0) + P.CARE.pet
    if P.Note then P:Note("stroke") end
    if d.st == today() then return P.CARE.pet end
    d.st = today()
    return P.CARE.pet, self:AddTreat(P.TREATS[math.random(1, #P.TREATS)])
end

-- Newer ones that stand in the collection next to their like: the dungeon pets after the rare ones, the dragons side by side.
local AFTER = { hog = { "coon", "duck", "dillo" }, drake = { "whelp", "pup" } }
local BESIDE = { coon = true, duck = true, dillo = true, whelp = true, pup = true }
function P:Listed()
    local d, out = self:DB(), {}
    for _, id in ipairs(P.ORDER) do
        local k = P.SPECIES[id][7]
        if ((k ~= "secret" and k ~= "matriarch" and k ~= "heist") or (d and d.own[id])) and not BESIDE[id] then out[#out + 1] = id end
        for _, k in ipairs(AFTER[id] or {}) do out[#out + 1] = k end
    end
    if d then      -- the others of its kind stand behind the first; one that is only there as a second takes its place
        local more = {}
        for id in pairs(d.own) do local b = P.Base(id); if b ~= id then more[b] = more[b] or {}; table.insert(more[b], id) end end
        local l = {}
        for _, id in ipairs(out) do
            local m = more[id]
            if m then table.sort(m, function(x, y) return tonumber(x:match("%d+$")) < tonumber(y:match("%d+$")) end) end
            if d.own[id] or not m then l[#l + 1] = id end
            for _, k in ipairs(m or {}) do l[#l + 1] = k end
        end
        out = l
    end
    return out
end


function P.Need(level) return 20 + 6 * level end
function P.LevelOf(xp)
    local lv = 1
    xp = max(0, floor(tonumber(xp) or 0))
    while lv < P.MAX_LEVEL and xp >= P.Need(lv) do xp = xp - P.Need(lv); lv = lv + 1 end
    return lv, xp, lv < P.MAX_LEVEL and P.Need(lv) or 0
end
function P.Stage(id, level)
    local sp = P.SPECIES[id]
    if not sp then return 1 end
    if #sp[2] == 2 then return level >= P.EVOLVE[2] and 2 or 1 end
    local n = 1
    for _, at in ipairs(P.EVOLVE) do if level >= at then n = n + 1 end end
    return min(n, #sp[2])
end
function P.NameOf(id, level) local sp = P.SPECIES[id]; return sp and sp[2][P.Stage(id, level or 1)] or "?" end
function P.Stats(id, level)
    local sp = P.SPECIES[id]
    if not sp then return nil end
    local k = 1 + P.PER_LEVEL * (max(1, min(P.MAX_LEVEL, level or 1)) - 1)
    return { hp = floor(sp[3] * k + 0.5), pow = sp[4] * k, grd = sp[5] * k, spd = sp[6] * k, type = sp[1] }
end


local function roll(b)
    if b.fixed then return 0.5 end                 -- a puzzle (Modules/PetSolo.lua): no luck
    b.rng = (b.rng * 16807) % 2147483647
    return b.rng / 2147483647
end


----------------------------------------------------------------------
-- Rules 5 (3.00.06: her own arena). Both clients must have the same ones: UI/PetBattle.lua sends P.RULES with every invite and pick.
--   Specials   every pet knows two, one of them picked before the battle. The second (from level 5) hits and leaves something
--              behind: Fang burns, Feather dizzies, Shell chills.
--   Burn       4% of its health at the end of a turn. Dizzy: 35% of attacks miss. Chill: a fifth weaker, and slower.
--   Ultimate   charges with every hit given or taken and every Guard. Full: twice a Strike, never misses, goes first.
--   Combos     three moves in a row that make the last one better.
--   Perks      one for each pet, from level 3.
--   Arenas     each has one small rule, the same for both.
--   Teams      two or three pets a side, one in front. "to1" to "to3" changes the one in front and takes the turn; when it is
--              knocked out the next one steps in. Whoever still has a pet standing wins.
--   Items      one a battle, instead of a move: a snack heals 22%, a smoke bomb makes their attack miss,
--              a horn fills the Ultimate and makes the next hit stronger.
----------------------------------------------------------------------
-- Rules 6 (3.00.33): traits, stats that differ a little, weather, and an Ultimate of its own for every legendary.
-- Rules 7 (3.00.43): more effects, bad and good, a second special for each pet instead of each type, and items to buy.
P.RULES = 8      -- 8 (3.00.44): a higher level counts for more (P.EDGE)
P.EDGE, P.EDGE_MAX = 0.006, 20      -- for every level it is ahead, a pet hits this much harder; one that is behind hits that much weaker
-- What a pet can be, in the order it is shown: { key, name, what it does, good }. The number on a pet is the turns left.
P.STATES = {
    { "burn", "Burning", "Loses 4% of its health at the end of each turn. Rain puts it out." }, { "bleed", "Bleeding", "Loses 7% of its health after every turn it attacks. Guarding is safe." },
    { "poison", "Poisoned", "Loses health every turn, and more each time: 2.5%, 5%, 7.5%..." }, { "dizzy", "Dizzy", "A third of its attacks miss." },
    { "chill", "Chilled", "Hits a fifth weaker, and moves slower." }, { "crack", "Exposed", "Takes 20% more damage." },
    { "tough", "Toughened", "Takes a third less damage.", true }, { "rage", "Fired Up", "Hits 30% harder.", true },
    { "regen", "Mending", "Heals 6% at the end of each turn.", true }, { "ember", "Phoenix Ember", "If it's knocked out, it gets back up with 30% health.", true },
}
P.STATE_BY = {}
for _, k in ipairs(P.STATES) do P.STATE_BY[k[1]] = k end
P.BLEED, P.POISON, P.CRACK, P.TOUGH, P.RAGE, P.REGEN, P.EMBER = 0.07, 0.025, 1.20, 0.68, 1.30, 0.06, 0.30
local TICKS = { burn = true, bleed = true, poison = true }      -- these count down as they hurt, the others at the end of the next turn
-- Traits: small, and one for each pet for good. { key, name, what it does, how it behaves }
P.TRAITS = {
    { "brave", "Brave", "Hits 8% harder when it is badly hurt.", "stands in front of you when something growls" }, { "sneaky", "Sneaky", "Critical hits come 3% more often.", "is never where you last saw it" },
    { "lazy", "Lazy", "Heals 3% whenever it guards.", "naps on your bags" }, { "stubborn", "Stubborn", "Takes 6% less from a Heavy or an Ultimate.", "won't leave until it wants to" },
    { "hasty", "Hasty", "6% more speed.", "is already at the door" }, { "careful", "Careful", "Guard blocks 4% more.", "looks twice before every step" },
    { "cheerful", "Cheerful", "The Ultimate charges 8% faster.", "hums on the road" }, { "grumpy", "Grumpy", "Strikes hit 4% harder.", "had a bad morning, every morning" },
}
P.TRAIT_BY = {}
for _, t in ipairs(P.TRAITS) do P.TRAIT_BY[t[1]] = t end
-- What sets one apart from the next of its kind: health, power, defense and speed, each -5 to 5 in a hundred, and together
-- always 0. Health and power win the most battles, so those two together stay within 5 too.
P.GENES = { "hp", "pow", "grd", "spd" }
function P.ReadGenes(s)
    if type(s) ~= "string" then return nil end
    local a, b, c, d = s:match("^(%-?%d),(%-?%d),(%-?%d),(%-?%d)$")
    a, b, c, d = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
    if not d or a + b + c + d ~= 0 or max(a, b, c, d) > 5 or min(a, b, c, d) < -5 or math.abs(a + b) > 5 then return nil end
    return { hp = a, pow = b, grd = c, spd = d }
end
function P.RollGenes()
    local r = math.random
    while true do
        local a, b, c = r(-5, 5), r(-5, 5), r(-5, 5)
        local d = -(a + b + c)
        if d >= -5 and d <= 5 and math.abs(a + b) <= 5 then return table.concat({ a, b, c, d }, ",") end
    end
end
-- Weather: four in ten battles have some, for three turns, the same for both. It comes from the battle's seed.
P.WEATHER = {
    rain = { "Rain", "Burns go out, and Heavy misses more often.", heavy = 0.08 }, fog = { "Fog", "Every attack misses more often.", miss = 0.08 },
    snow = { "Blizzard", "The slower pet goes first." }, sun = { "Blazing sun", "Ultimates charge a third faster.", charge = 1.33 },
}
P.WEATHERS = { "rain", "fog", "snow", "sun" }
function P.Weather(seed)
    local h = (floor(tonumber(seed) or 0) % 2147483647 * 48271 + 12345) % 2147483647
    if h % 100 >= 40 then return nil end
    local from = 3 + floor(h / 100) % 3
    return { k = P.WEATHERS[floor(h / 1000) % 4 + 1], from = from, to = from + 2 }
end
function P.WxNow(b) local w = b.wx; return w and b.turn >= w.from and b.turn <= w.to and P.WEATHER[w.k] or nil, w and w.k end
-- The legendaries' own Ultimates: a little weaker, and they leave something behind.
P.SIGN = P.PerKind({ wolf = { "Spirit Howl", "dizzy", "bite", "Leaves them dizzy." }, gryphon = { "Stormbreaker", "dizzy", "lightning", "Leaves them dizzy." }, drake = { "Prism Shatter", "crack", "crystal", "Leaves them exposed." },
    toad = { "Royal Cannonball", "chill", "bulwark", "Leaves them chilled." }, whelp = { "Inferno", "burn", "fire", "Sets them on fire." }, pup = { "Gates of Hellfire", "bleed", "bite", "Leaves them bleeding." }, phoenix = { "Dawn of the Empress" } })
function P.UltOf(id) return P.SIGN[id] and P.SIGN[id][1] or P.ULT[P.SPECIES[id][1]] end
-- A draft: five pets out of the battle's own number, the same for both players, all level 20.
P.DRAFT_LV = 20
function P.Draft(id)
    local h, out, used = 7, {}, {}
    for i = 1, #id do h = (h * 131 + id:byte(i)) % 2147483647 end
    while #out < 5 do h = (h * 48271 + 11) % 2147483647; local k = P.ORDER[floor(h / 7) % P.WILD + 1]; if not used[k] then used[k] = true; out[#out + 1] = k end end
    return out
end
function P.DraftFit(id) return { lv = P.DRAFT_LV, alt = nil, perk = "heart" } end
P.ALT_AT, P.PERK_AT = 5, 3
-- The second special, from level 5: { name, what it leaves behind, the effect on screen, how hard it hits for its type }.
P.SECOND = P.PerKind({
    cat = { "Raking Claws", "bleed", "bite", 0.77 }, fox = { "Searing Claws", "burn", "fire", 0.97 }, wolf = { "Grave Bite", "bleed", "bite", 0.77 }, hare = { "Firecracker Kick", "burn", "fire", 0.97 },
    badger = { "Rending Charge", "bleed", "bite", 0.77 }, stoat = { "Starfall Claws", "burn", "fire", 0.97 }, coon = { "Tin Lid Toss", "crack", "heavy", 1.03 }, pup = { "Triple Bite", "bleed", "bite", 0.77 },
    crow = { "Blackout Dive", "dizzy", "gale", 0.91 }, owl = { "Lantern Flash", "dizzy", "lantern", 0.91 }, gryphon = { "Static Dive", "dizzy", "lightning", 0.91 }, dove = { "Poisoned Rose", "poison", "thorn", 0.96 },
    bat = { "Tainted Bite", "poison", "bite", 0.96 }, phoenix = { "Dizzying Dive", "dizzy", "gale", 0.91 }, whelp = { "Cinder Breath", "burn", "fire", 1.22 }, duck = { "Bilge Splash", "poison", "gale", 0.96 },
    turtle = { "Frozen Slam", "chill", "crystal", 1.12 }, hog = { "Poison Quills", "poison", "thorn", 1.04 }, drake = { "Frost Shards", "chill", "crystal", 1.12 }, beetle = { "Shell Breaker", "crack", "heavy", 1.42 },
    golem = { "Rockfall", "crack", "heavy", 1.42 }, toad = { "Toxic Tongue", "poison", "thorn", 1.04 }, dillo = { "Rolling Crush", "crack", "heavy", 1.42 }, penguin = { "Cold Shoulder", "chill", "crystal", 0.94 },
})
P.EFFECT_TIP = { burn = "sets the other pet on fire for two more turns.", bleed = "leaves the other pet bleeding for two turns: attacking costs it health.", poison = "poisons the other pet for three turns. It gets worse each turn.",
    dizzy = "leaves the other pet dizzy: a third of its next two attacks miss.", chill = "chills the other pet: a fifth weaker and slower for two turns.", crack = "leaves the other pet exposed: it takes 20% more damage for two turns." }
local LASTS = { burn = 2, bleed = 2, poison = 3, dizzy = 2, chill = 2, crack = 2 }
P.PERKS = {
    { "claw", "Sharp Claws", "Strikes hit 8% harder.", "Strikes hit 8% harder" }, { "fist", "Steady Paws", "Heavy misses less often: 15% instead of 25%.", "Heavy misses 15%, not 25%" },
    { "shield", "Thick Hide", "Guard blocks 60% instead of half.", "Guard blocks 60%" }, { "heart", "Big Heart", "4% more health.", "4% more health" },
    { "clover", "Lucky Charm", "Critical hits come more often: 17% instead of 12%.", "17% critical hits, not 12%" }, { "bolt", "Fast Learner", "The Ultimate charges 20% faster.", "Ultimate charges 20% faster" },
    { "boot", "Light Feet", "8% more speed.", "8% more speed" }, { "moon", "Cool Head", "Bad effects wear off a turn sooner.", "Bad effects: one turn less" },
}
P.PERK_BY = {}
for _, k in ipairs(P.PERKS) do P.PERK_BY[k[1]] = k end
P.COMBOS = {
    { "Breaker", "strike", "strike", "heavy", "The Heavy can't miss and hits 15% harder." },
    { "Riposte", "strike", "guard", "strike", "The last Strike hits 20% harder." },
    { "Flurry", "heavy", "strike", "special", "The special hits 20% harder." },
}
P.ARENA = {
    clearing = { text = "Moonlight: critical hits come a little more often.", crit = 0.05 },
    deck     = { text = "Rolling waves: Heavy misses more often.", heavy = 0.10 },
    canyon   = { text = "Blowing sand: any attack can miss now and then.", sand = 0.05 },
    snow     = { text = "Deep snow: Guard blocks more.", guard = 0.10 },
    forge    = { text = "Forge heat: burns last a turn longer.", burn = 1 },
    grave    = { text = "Restless spirits: Ultimates charge faster.", charge = 1.15 },
    vault    = { text = "Gold fever: every hit is 10% harder.", all = 1.10 },
    throne   = { text = "Before the throne: no tricks, a plain, fair fight." },
}
P.CHARGE = { give = 15, take = 11, guard = 10 }
P.BURN, P.DIZZY, P.CHILL = 0.04, 0.35, 0.80

-- opt: { alt = true, perk = "claw" }, only what the level allows
function P.CleanOpt(level, alt, perk, q, g)
    return { q = P.TRAIT_BY[q or ""] and q or nil, g = P.ReadGenes(g) and g or nil, alt = (alt and level >= P.ALT_AT) or nil, perk = level >= P.PERK_AT and P.PERK_BY[perk or ""] and perk or nil }
end
local function side(id, level, opt)
    local s = P.Stats(id, level)
    local tough, from = opt and opt.hpk, opt and opt.from           -- only in Pet Adventures
    opt = P.CleanOpt(level, opt and opt.alt, opt and opt.perk, opt and opt.q, opt and opt.g)
    local g = P.ReadGenes(opt.g)
    if g then s.hp = floor(s.hp * (1 + g.hp / 100) + 0.5); for _, k in ipairs({ "pow", "grd", "spd" }) do s[k] = s[k] * (1 + g[k] / 100) end end
    if opt.q == "hasty" then s.spd = s.spd * 1.06 end
    if tough then s.hp = floor(s.hp * tough + 0.5) end
    s.id, s.level, s.alt, s.perk, s.q = P.Base(id), level, opt.alt, opt.perk, opt.q
    if s.perk == "heart" then s.hp = floor(s.hp * 1.04 + 0.5) elseif s.perk == "boot" then s.spd = s.spd * 1.08 end
    s.max, s.ready, s.charge, s.tox = s.hp, 2, 0, 0
    for _, k in ipairs(P.STATES) do s[k[1]] = 0 end
    if from then s.hp = max(1, floor(s.max * from + 0.5)) end
    return s
end
-- One item a battle, and it takes the turn. The first three are always in the bag; the rest cost Marks, each one once
-- (Modules/PetBag.lua keeps count). `to`: what they get, `me`: what it gets, and for how many turns; `heal`, `charge`, `cure`.
P.ITEMS = {
    { "snack", "Snack", "Heals 22% of its health.", heal = 0.22 }, { "smoke", "Smoke Bomb", "Their attack this turn misses, even an Ultimate." }, { "horn", "War Horn", "Fills the Ultimate, and your next hit is a quarter stronger.", charge = 100 },
    { "salve", "Soothing Salve", "Cures every bad effect and heals 24% of its health.", price = 10, heal = 0.24, cure = true },
    { "pepper", "Hot Pepper", "Sets the other pet on fire for 5 turns and leaves it exposed for 3.", price = 10, to = { burn = 5, crack = 3 } },
    { "herbs", "Mending Herbs", "Heals 6% at the end of each of the next 5 turns.", price = 25, me = { regen = 5 } },
    { "tonic", "Iron Tonic", "Heals 16%, and your pet takes a third less damage for 5 turns.", price = 25, heal = 0.16, me = { tough = 5 } },
    { "vial", "Venom Vial", "Poisons the other pet for 4 turns. It gets worse each turn.", price = 25, to = { poison = 4 } },
    { "drum", "War Drum", "Your pet hits 30% harder for 5 turns, and its Ultimate fills.", price = 50, charge = 100, me = { rage = 5 } },
    { "ember", "Phoenix Ember", "If your pet is knocked out in the next 5 turns, it gets back up with 30% health.", price = 50, me = { ember = 5 } },
    { "feast", "Royal Feast", "Heals 28%, cures every bad effect, and your pet takes a third less damage for 2 turns.", price = 100, heal = 0.28, cure = true, me = { tough = 2 } },
}
P.ITEM_BY = {}
for _, k in ipairs(P.ITEMS) do P.ITEM_BY[k[1]] = k end
-- Two or three pets a side: lists of { id, lv, alt, perk }.
function P.NewTeams(seed, A, D, arena)
    local b = P.NewBattle(seed, A[1].id, A[1].lv, D[1].id, D[1].lv, A[1], D[1], arena)
    if not b then return nil end
    b.team, b.at_ = { a = { b.a }, b = { b.b } }, { a = 1, b = 1 }
    for w, l in pairs({ a = A, b = D }) do for i = 2, #l do b.team[w][i] = P.Side(l[i].id, l[i].lv, l[i]) end end
    b.long = max(#A, #D)
    return b
end
local function enter(b, w, i, log, ko)
    b.at_[w] = i; b[w] = b.team[w][i]
    local s = b[w]
    s.ready = max(s.ready, b.turn + 1); s.m1, s.m2, s.wound = nil, nil, nil
    log[#log + 1] = { who = w, move = "enters", to = i, hp = s.hp, ko = ko or nil }
end
function P.NewBattle(seed, idA, lvA, idB, lvB, optA, optB, arena)
    if not (P.SPECIES[idA] and P.SPECIES[idB]) then return nil end
    local b = { turn = 1, edge = true, a = side(idA, lvA, optA), b = side(idB, lvB, optB), at = P.ARENA[arena or ""] or {} }
    b.rng = floor(tonumber(seed) or 1) % 2147483646 + 1
    for _ = 1, 3 do roll(b) end
    return b
end
P.Side = side
P.MOVES = { "strike", "heavy", "guard", "special", "ultimate" }
function P.CanUse(b, who, move)
    local to = b.team and move:match("^to([123])$")
    if to then to = tonumber(to); local s = b.team[who][to]; return s ~= nil and to ~= b.at_[who] and s.hp > 0 end
    if P.ITEM_BY[move] then return not b.noItems and not (b.used and b.used[who]) and not (b.plain and P.ITEM_BY[move].price) end      -- plain: even levels and drafts
    if move == "special" then return b.turn >= b[who].ready end
    if move == "ultimate" then return b[who].charge >= 100 end
    return move == "strike" or move == "heavy" or move == "guard"
end
-- The combo this move would finish, or nil.
function P.Combo(s, move)
    for _, c in ipairs(P.COMBOS) do if c[4] == move and c[3] == s.m1 and c[2] == s.m2 then return c end end
end
local function charge(b, s, n) s.charge = min(100, s.charge + n * (b.at.charge or 1) * (s.perk == "bolt" and 1.2 or 1) * (s.q == "cheerful" and 1.08 or 1) * ((P.WxNow(b) or b).charge or 1)) end
local function base(b, from, to, mult)
    local k = 1
    if P.BEATS[from.type] == to.type then k = P.STRONG elseif P.BEATS[to.type] == from.type then k = P.WEAK end
    local late = b.turn - P.SUDDEN * (b.long or 1)
    if late > 0 then mult = mult * (1 + 0.25 * late) end
    if from.chill > 0 then mult = mult * P.CHILL end
    if (from.rage or 0) > 0 then mult = mult * P.RAGE end
    if (to.crack or 0) > 0 then mult = mult * P.CRACK end
    if (to.tough or 0) > 0 then mult = mult * P.TOUGH end
    if b.edge and from.level and to.level then
        local n = max(-P.EDGE_MAX, min(P.EDGE_MAX, from.level - to.level))
        local w = from == b.a and "a" or "b"
        if b.edge == true or (b.edge == w) == (n > 0) then mult = mult * (1 + P.EDGE * n) end
    end
    if from.q == "brave" and from.hp < from.max * 0.4 then mult = mult * 1.08 end
    return from.pow * mult * k * (b.at.all or 1) * (30 / (30 + to.grd)), k
end
local function blocks(b, s) return 0.5 - (s.perk == "shield" and 0.1 or 0) - (s.q == "careful" and 0.04 or 0) - (b.at.guard or 0) end
-- What each move is worth against a full Strike.
local MULT = { strike = 1, heavy = 1.5, ultimate = 2 }
local function worth(s, move)
    local m = MULT[move]
    if move == "special" then
        if s.alt then m = (s.type == "fang" and 1.12 or s.type == "feather" and 0.92 or 0.8) * P.SECOND[s.id][4]
        else m = s.type == "fang" and 1.4 or s.type == "feather" and 0.8 or 0.75 end
    elseif move == "strike" then m = (s.perk == "claw" and 1.08 or 1) * (s.q == "grumpy" and 1.04 or 1)
    elseif move == "ultimate" and P.SIGN[s.id] and P.SIGN[s.id][2] then m = 1.85 end
    local c = P.Combo(s, move)
    if c then m = m * (move == "heavy" and 1.15 or 1.2) end
    return m, c
end
local function missChance(b, s, move, combo)
    if move == "ultimate" then return 0 end
    local wx = P.WxNow(b)
    local n = (b.at.sand or 0) + (wx and wx.miss or 0) + (wx and move == "heavy" and not combo and wx.heavy or 0)
    if move == "heavy" and not combo then n = n + (s.perk == "fist" and 0.15 or 0.25) + (b.at.heavy or 0) end
    if s.dizzy > 0 then n = n + P.DIZZY end
    return min(0.75, n)
end
-- For the tip on a move: the least and most it can do now, before a critical, and its chance to miss.
function P.Range(b, who, move)
    local s, t = b[who], b[who == "a" and "b" or "a"]
    if not (MULT[move] or move == "special") then return nil end
    local m, c = worth(s, move)
    if s.wound then m = m * 1.25 end
    local d = base(b, s, t, m)
    return floor(d * 0.8 + 0.5), floor(d * 1.2 + 0.5), missChance(b, s, move, c), c
end

-- What a pet's numbers come to, against an average pet of its level with neither type on top: for My Pets.
local FACTS = {}
function P.Facts(id, level, fit)
    local key = id .. level .. (fit and fit.alt and "a" or "") .. (fit and fit.perk or "") .. (fit and fit.q or "") .. (fit and fit.g or "")
    if FACTS.key == key then return FACTS.v end
    local s, n, pow, grd, spd = side(id, level, fit), 0, 0, 0, 0
    for k in pairs(P.SPECIES) do local q = P.Stats(k, level); n, pow, grd, spd = n + 1, pow + q.pow, grd + q.grd, spd + q.spd end
    pow, grd, spd = pow / n, grd / n, spd / n
    local b, foe = { turn = 1, at = {} }, { type = "", grd = grd }
    local v = { hp = s.hp, pow = s.pow, grd = s.grd, spd = s.spd, moves = {}, crit = P.CRIT + (s.perk == "clover" and 0.05 or 0) + (s.q == "sneaky" and 0.03 or 0), block = 1 - blocks(b, s), perk = s.perk }
    for _, m in ipairs({ "strike", "heavy", "special", "ultimate" }) do
        local d = base(b, s, foe, (worth(s, m)))
        v.moves[m] = { lo = floor(d * 0.8 + 0.5), hi = floor(d * 1.2 + 0.5), crit = floor(d * 1.2 * P.CRIT_MULT + 0.5), land = 1 - missChance(b, s, m) }
    end
    v.soak = 1 - 30 / (30 + s.grd)                                   -- how much its Defense takes off every hit
    v.lasts = s.hp / (pow * 30 / (30 + s.grd))                       -- average Strikes until it is out
    local first, all = 0, 0
    for x = 0, 20 do for y = 0, 20 do all = all + 1; if s.spd * (0.8 + 0.02 * x) >= spd * (0.8 + 0.02 * y) then first = first + 1 end end end
    v.first = first / all
    v.burn = max(1, floor(100 * P.BURN + 0.5))
    FACTS.key, FACTS.v = key, v
    return v
end

local function hit(b, from, to, move, log, who)
    local mult, combo = worth(from, move)
    local lost = roll(b) < missChance(b, from, move, combo)
    if from.wound then mult = mult * 1.25; from.wound = nil end
    local d, k = base(b, from, to, mult)
    d = d * (0.8 + 0.4 * roll(b))
    local guarded = to.guarding or nil
    if guarded then d = d * blocks(b, to) end
    if to.q == "stubborn" and (move == "heavy" or move == "ultimate") then d = d * 0.94 end
    if to.dodge and (move ~= "ultimate" or to.smoke) then to.dodge = nil; lost = true end
    local crit = roll(b) < P.CRIT + (from.perk == "clover" and 0.05 or 0) + (from.q == "sneaky" and 0.03 or 0) + (b.at.crit or 0)
    if crit then d = d * P.CRIT_MULT end
    d = lost and 0 or floor(d + 0.5)
    to.hp = max(0, to.hp - d)
    log[#log + 1] = { who = who, move = move, dmg = d, strong = k > 1 or nil, weak = k < 1 or nil, miss = d == 0 or nil, guarded = guarded, crit = crit and d > 0 or nil, combo = combo and d > 0 and combo[1] or nil, alt = move == "special" and from.alt or nil }
    if d > 0 then
        if move ~= "ultimate" then charge(b, from, P.CHARGE.give) end
        charge(b, to, P.CHARGE.take)
    end
    if to.thorns and d > 0 then
        local r = max(1, floor(d * 0.25 + 0.5))
        from.hp = max(0, from.hp - r)
        log[#log + 1] = { who = who == "a" and "b" or "a", move = "thorns", dmg = r }
    end
    return d > 0
end


function P.Stir(b, n)
    b.rng = (b.rng + floor(tonumber(n) or 0) % 2147483646) % 2147483646 + 1
    roll(b)
end


-- Gives a pet an effect for some turns. What is there already stays when it lasts longer.
local function give(b, w, k, n, log, fresh)
    local s, good = b[w], P.STATE_BY[k][4]
    if s.hp <= 0 then return end
    if not good and s.perk == "moon" then n = n - 1 end
    if n <= 0 then return end
    s[k] = max(s[k], n)
    if fresh and not TICKS[k] then fresh[s] = fresh[s] or {}; fresh[s][k] = true end
    log[#log + 1] = { who = w, move = "gets", what = k }
end
local function use(b, w, it, log, later)
    local s, o, d = b[w], w == "a" and "b" or "a", P.ITEM_BY[it]
    local n = d.heal and min(s.max - s.hp, floor(s.max * d.heal + 0.5)) or 0
    s.hp = s.hp + n
    if d.cure then for _, k in ipairs(P.STATES) do if not k[4] then s[k[1]] = 0 end end; s.tox = 0 end
    if d.charge then s.charge = min(100, s.charge + d.charge) end
    if it == "horn" then s.wound = true elseif it == "smoke" then s.dodge, s.smoke = true, true; b[o].dizzy = max(b[o].dizzy, 1) end
    log[#log + 1] = { who = w, move = "item", what = it, dmg = n }
    for _, k in ipairs(P.STATES) do
        if d.me and d.me[k[1]] then later[#later + 1] = { w, k[1], d.me[k[1]] } end
        if d.to and d.to[k[1]] then later[#later + 1] = { o, k[1], d.to[k[1]] } end
    end
end

function P.Turn(b, moveA, moveB)
    if b.over then return {} end
    local log, mv, later, fresh = {}, { a = moveA, b = moveB }, {}, {}
    for _, w in ipairs({ "a", "b" }) do if not P.CanUse(b, w, mv[w]) then mv[w] = "strike" end end
    for _, w in ipairs({ "a", "b" }) do
        local s = b[w]
        local to = b.team and mv[w]:match("^to([123])$")
        if to then enter(b, w, tonumber(to), log); s = b[w]; mv[w] = "rest"
        elseif P.ITEM_BY[mv[w]] then
            b.used = b.used or {}; b.used[w] = true
            use(b, w, mv[w], log, later)
            mv[w] = "rest"
        end
        s.guarding, s.thorns = mv[w] == "guard", nil
        if mv[w] == "guard" then log[#log + 1] = { who = w, move = "guard" }; charge(b, s, P.CHARGE.guard); if s.q == "lazy" and s.hp > 0 then 
            local d = min(s.max - s.hp, floor(s.max * 0.03 + 0.5))
            s.hp = s.hp + d
            if d > 0 then log[#log + 1] = { who = w, move = "mend", dmg = d } end
        end end
        if mv[w] == "special" then
            s.ready = b.turn + 3
            if s.type == "shell" and not s.alt then s.thorns, s.guarding = true, true end
        end
    end
    for _, q in ipairs(later) do if not (q[2] == "burn" and P.WxNow(b) and b.wx.k == "rain") then give(b, q[1], q[2], q[3], log) end end      -- both items first, then what they do
    local function pace(w)
        local p = b[w].spd * (b[w].chill > 0 and 0.6 or 1) * (0.8 + 0.4 * roll(b))
        if mv[w] == "heavy" then p = p - 100 elseif mv[w] == "special" then p = p + 100 elseif mv[w] == "ultimate" then p = p + 200 end
        return p
    end
    local pa, pb = pace("a"), pace("b")
    local _, wk = P.WxNow(b)
    if P.WxNow(b) and wk == "snow" and mv.a ~= "ultimate" and mv.b ~= "ultimate" then pa, pb = pb, pa end
    local wet = P.WxNow(b) and wk == "rain"
    local order = pa >= pb and { "a", "b" } or { "b", "a" }
    for _, w in ipairs(order) do
        local s, t = b[w], b[w == "a" and "b" or "a"]
        if s.hp > 0 and t.hp > 0 and mv[w] ~= "guard" and mv[w] ~= "rest" then
            if mv[w] == "ultimate" then s.charge = 0 end
            local landed = hit(b, s, t, mv[w], log, w)
            if mv[w] == "special" then
                if s.alt and landed and t.hp > 0 then
                    local k = P.SECOND[s.id][2]
                    give(b, w == "a" and "b" or "a", k, LASTS[k] + (k == "burn" and b.at.burn or 0), log, fresh)
                elseif not s.alt and s.type == "feather" then s.dodge = true end
            end
            local sg = mv[w] == "ultimate" and landed and t.hp > 0 and P.SIGN[s.id]
            if sg and sg[2] and not (sg[2] == "burn" and wet) then
                give(b, w == "a" and "b" or "a", sg[2], 2, log, fresh)
            end
        end
    end
    for _, w in ipairs(order) do
        local s, t = b[w], b[w == "a" and "b" or "a"]
        if wet then s.burn = 0 end
        -- a share of its health, but never of more than three times what the other pet has: the guild boss is far bigger
        local swung = mv[w] ~= "guard" and mv[w] ~= "rest"
        for _, k in ipairs({ "burn", "bleed", "poison" }) do
            if s[k] > 0 then
                s[k] = s[k] - 1
                if k == "poison" then s.tox = s.tox + 1 end
                if s.hp > 0 and t.hp > 0 and (k ~= "bleed" or swung) then
                    local d = max(1, floor(min(s.max, t.max * 3) * (k == "burn" and P.BURN or k == "bleed" and P.BLEED or P.POISON * s.tox) + 0.5))
                    s.hp = max(0, s.hp - d)
                    log[#log + 1] = { who = w, move = "burn", what = k, dmg = d }
                end
                if k == "poison" and s[k] == 0 then s.tox = 0 end
            end
        end
        if s.regen > 0 and s.hp > 0 and t.hp > 0 then
            local d = min(s.max - s.hp, floor(s.max * P.REGEN + 0.5))
            s.hp = s.hp + d
            if d > 0 then log[#log + 1] = { who = w, move = "mend", dmg = d } end
        end
        for _, k in ipairs(P.STATES) do k = k[1]; if not TICKS[k] and s[k] > 0 and not (fresh[s] and fresh[s][k]) then s[k] = s[k] - 1; if k == "ember" and s[k] == 0 and s.hp <= 0 then s[k] = 1 end end end
        if mv[w] == "guard" then s.wound = true end
        s.guarding, s.thorns, s.dodge, s.smoke = nil, nil, nil, nil
        s.m2, s.m1 = s.m1, mv[w]
    end
    for _, w in ipairs(order) do      -- the ember
        local s = b[w]
        if s.hp <= 0 and s.ember > 0 then s.ember, s.hp = 0, max(1, floor(s.max * P.EMBER + 0.5)); for _, k in ipairs(P.STATES) do if not k[4] then s[k[1]] = 0 end end; s.tox = 0; log[#log + 1] = { who = w, move = "rise", dmg = s.hp } end
    end
    b.turn = b.turn + 1
    if b.team then
        for _, w in ipairs({ "a", "b" }) do
            if b[w].hp <= 0 then for i, s in ipairs(b.team[w]) do if s.hp > 0 then enter(b, w, i, log, true); break end end end
        end
    end
    local A, B = b.a, b.b
    if A.hp <= 0 or B.hp <= 0 or b.turn > (b.limit or P.MAX_TURNS * (b.long or 1)) then
        b.over = true
        if b.limit and B.hp > 0 then b.winner = b.race and A.hp > 0 and "draw" or "b"; return log end      -- a puzzle has to be finished in time
        local x, y = A.hp / A.max, B.hp / B.max
        if b.team then x, y = 0, 0; for _, s in ipairs(b.team.a) do x = x + s.hp / s.max end for _, s in ipairs(b.team.b) do y = y + s.hp / s.max end end
        b.winner = x > y and "a" or y > x and "b" or "draw"
    end
    return log
end



function P.Think(b, who, r, skill)
    local me, foe = b[who], b[who == "a" and "b" or "a"]
    local ult = P.CanUse(b, who, "ultimate")
    -- a bot heals when it gets close, and gives a tired pet a rest
    if skill ~= "easy" and me.hp < me.max * 0.45 and me.hp > 0 and not ult then
        if P.CanUse(b, who, "snack") and r > 0.35 then return "snack" end
        if b.team and me.hp < me.max * 0.3 and r > 0.6 then for i = 1, #b.team[who] do if P.CanUse(b, who, "to" .. i) and b.team[who][i].hp > b.team[who][i].max * 0.6 then return "to" .. i end end end
    end
    if skill == "easy" then return ult and r < 0.25 and "ultimate" or P.CanUse(b, who, "special") and r < 0.15 and "special" or r > 0.75 and "guard" or r < 0.5 and "strike" or "heavy" end
    if skill == "hard" then
        if ult and r < 0.92 then return "ultimate" end
        if foe.hp < me.pow * 0.55 then return "strike" end
        if P.CanUse(b, who, "special") and r < 0.88 then return "special" end
        if foe.charge >= 100 and r > 0.35 then return "guard" end
        if P.Combo(me, "heavy") or P.Combo(me, "strike") then return P.Combo(me, "heavy") and "heavy" or "strike" end
        if b.turn >= foe.ready and r > 0.55 then return "guard" end
        return (me.wound or r < 0.4) and "heavy" or "strike"
    end
    if ult and r < 0.7 then return "ultimate" end
    if P.CanUse(b, who, "special") and r < 0.6 then return "special" end
    if r > 0.88 then return "guard" end
    return r < 0.62 and "strike" or "heavy"
end




P.XP = { win = 30, loss = 15, pwin = 10, ploss = 5, practiceDay = 100 }
P.FOUNDER_UNTIL = 1798696800      -- mascots bought before the end of Dec 30, 2026 (server time) came along as Founder's pets
P.STARTERS = { "cat", "crow", "turtle" }
function P:DB()
    local db = GuildOS.db
    if not db then return nil end
    db.pets = db.pets or {}
    db.pets.own = db.pets.own or {}
    return db.pets
end

function P:Sync()
    local d, M = self:DB(), GuildOS.Marks
    if not (d and M and M.MyFam and M:MyFam()) then return end
    local a = M:Calc().fam[M:MyFam()]
    if not (a and a.opts) then return end
    for id, at in pairs(a.petc and a.petc.got or {}) do
        if P.SPECIES[id] and not d.own[id] then d.own[id] = { x = 0, w = 0, l = 0, at = at } end
    end
    for _, id in ipairs(P.STARTERS) do
        local at = a.opts["mc:" .. id]
        -- (one that was traded away stays away: Modules/PetTrade.lua)
        if at and not d.own[id] and not (type(d.gone) == "table" and d.gone[id]) then
            d.own[id] = { x = 0, w = 0, l = 0, at = now() }
            -- 3.00.19: it used to appear without a word, also when the mascot came out of a crate or as a gift
            if GuildOS.Print then GuildOS:Print("Your " .. P.NameOf(id, 1) .. " mascot from the Shop is a pet too now. Say hello on My Pets!") end
        end
        if at and d.own[id] and (tonumber(at) or P.FOUNDER_UNTIL) < P.FOUNDER_UNTIL then d.own[id].f = true end      -- also when the pet was picked before the purchase was known here
    end
end
-- The pets guildmates see on my card and in my home. Until somebody picks their own on My Pets: the companion, then the
-- highest level ones (3.00.15). Before, nobody could be visited who had not found that button.
function P:Shown()
    local d = self:DB()
    if not d then return {} end
    if type(d.show) == "table" then return d.show end
    local l = {}
    for id in pairs(d.own) do if P.SPECIES[id] then l[#l + 1] = id end end
    table.sort(l, function(a, b)
        if (a == d.pal) ~= (b == d.pal) then return a == d.pal end
        local x, y = P:Level(a), P:Level(b)
        if x ~= y then return x > y end
        return a < b
    end)
    while #l > P.SHOW_MAX do l[#l] = nil end
    return l
end
-- Settings > Pets off (3.00.25): no offer of a first pet, no invites, trades, pet news or companion. My Pets stays, and nothing is lost.
-- `also`: a setting that switches just this one thing off.
function P.Off(also)
    local st = GuildOS.db and GuildOS.db.settings or {}
    return (st.petsOff or (also and st[also])) and true or false
end
function P:Own(id) local d = self:DB(); return d and d.own[id] or nil end
function P:Founder(id) local o = self:Own(id); return o and o.f and true or nil end
function P:Give(id)
    local d = self:DB()
    if not (d and P.SPECIES[id]) or d.own[id] then return false end
    d.own[id] = { x = 0, w = 0, l = 0, at = now() }
    return true
end
-- Every pet I have, in the order of the guide.
function P:All()
    local d, out = self:DB(), {}
    if not d then return out end
    local at = {}; for i, id in ipairs(P.ORDER) do at[id] = i end
    for id in pairs(d.own) do if P.SPECIES[id] then out[#out + 1] = id end end
    table.sort(out, function(a, b)
        local x, y = at[P.Base(a)] or 99, at[P.Base(b)] or 99
        if x ~= y then return x < y end
        return (tonumber(a:match("%d+$")) or 1) < (tonumber(b:match("%d+$")) or 1)
    end)
    return out
end
-- One more of a species, whether there is one or not. Returns its key, or nil when the house is full.
function P:GiveMore(id, o)
    local d = self:DB()
    if not (d and P.SPECIES[id]) or #self:All() >= P.MOST then return nil end
    id = P.Base(id)
    local n = 2      -- the first place stays free for the one from a crate, the Shop or a feat: that one would be lost otherwise
    while d.own[id .. "_" .. n] do n = n + 1 end
    local key = id .. "_" .. n
    o = o or {}
    d.own[key] = { x = o.x or 0, sx = o.sx, b = o.b, n = o.n, w = 0, l = 0, at = now(), q = o.q or P.TRAITS[math.random(1, #P.TRAITS)][1], g = o.g or P.RollGenes(), tr = o.tr }
    return key
end
-- Everybody gets a trait; the numbers of pets from before stay as they were.
function P:Traits()
    local d = self:DB()
    for id, o in pairs(d and d.own or {}) do if type(o) == "table" and not P.TRAIT_BY[o.q or ""] then o.q = P.TRAITS[math.random(1, #P.TRAITS)][1] end end
end
-- Which of mine they mean: of several of a kind, the one they saw.
function P:MineOf(id, lv, nm)
    local best
    for _, k in ipairs(P:Shown()) do if P.Base(k) == id and P:Own(k) then if P:Level(k) == lv and P:Called(k) == nm then return k end best = best or k end end
    if best then return best end
    for _, k in ipairs(P:All()) do if P.Base(k) == id then return k end end
end
function P:Has(id) for k in pairs(self:DB().own) do if P.Base(k) == id then return true end end return false end
function P:Kinds() local n, had = 0, {}; for id in pairs(self:DB().own) do local b = P.Base(id); if P.SPECIES[id] and not had[b] then had[b] = true; n = n + 1 end end return n end
function P:Level(id) local o = self:Own(id); return o and (P.LevelOf(o.x)) or 1 end

function P.CleanName(n)
    if type(n) ~= "string" then return nil end
    n = n:gsub("[%c|~]", ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
    if n == "" or #n > 24 or n:find("[%d:;<>%[%]{}\\/@#%%%^%*_=%+]") then return nil end
    return n
end
function P:Called(id) local o = self:Own(id); return o and o.n or P.NameOf(id, self:Level(id)) end

function P.Grand(id) local k = P.SPECIES[id][7]; return k == "legendary" or k == "matriarch" end      -- the ones with an orange frame
-- The Guild Master, or one of her alts. No name: whoever plays here. Nil when the roster is not in yet.
function P.IsMatriarch(name)
    if not name then local E = GuildOS.EKO; return GuildOS:InEKO() and E and E.IsGMAccount and E.IsGMAccount() or false end
    local want, n = tostring(name):match("^([^-]+)"), GetNumGuildMembers and GetNumGuildMembers() or 0
    if not want or n == 0 then return nil end
    want = want:lower()
    for i = 1, n do
        local who, rank, ri = GetGuildRosterInfo(i)
        if who and (who:match("^([^-]+)") or who):lower() == want then return ri == 0 or rank == "GM Alt" end
    end
    return false
end

function P:Playable()
    self:Sync()
    local d, out = self:DB(), {}
    if d then out = self:All() end
    if #out > 0 then return out, false end
    for i, id in ipairs(P.STARTERS) do out[i] = id end
    return out, true
end

-- What a pet takes into battle: its special and its perk, as far as its level allows.
function P:Fit(id)
    local o = self:Own(id)
    if not o then return {} end
    return P.CleanOpt(P.LevelOf(o.x), o.sp == 2, o.pk, o.q, o.g)
end
-- How many of an item are in the bag: what was bought (Modules/Marks.lua keeps that) less what was used here.
function P:Stock(key)
    local it, d, M = P.ITEM_BY[key or ""], self:DB(), GuildOS.Marks
    if not it then return 0 elseif not it.price then return 1 end
    local f = M and M.MyFam and M:MyFam()
    local a = f and M:Calc().fam[f]
    return max(0, (a and a.petBag and a.petBag[key] or 0) - (d and type(d.bagUsed) == "table" and tonumber(d.bagUsed[key]) or 0))
end
function P:UseUp(key)
    local it, d = P.ITEM_BY[key or ""], self:DB()
    if not (it and it.price and d) then return end
    d.bagUsed = type(d.bagUsed) == "table" and d.bagUsed or {}
    d.bagUsed[key] = (tonumber(d.bagUsed[key]) or 0) + 1
end
function P.SpecialOf(id, alt) return alt and P.SECOND[id][1] or P.SPECIAL[id] end
function P.SpecialTip(id, alt) return alt and "Hits, and " .. P.EFFECT_TIP[P.SECOND[id][2]] or P.SPECIAL_TIP[P.SPECIES[id][1]] end
P.ULT = { fang = "Outlaw's Fury", feather = "Skyfall", shell = "Earthshaker" }
function P.RandomFit(level) return P.CleanOpt(level, math.random() < 0.5, P.PERKS[math.random(1, #P.PERKS)][1], P.TRAITS[math.random(1, #P.TRAITS)][1]) end

-- Experience, for whatever reason. After level 30 it turns into stars, up to five. A pet that is behind all the others
-- learns a quarter faster. Returns what it got, and the level before and after.
P.STAR_XP, P.STARS, P.CATCHUP = 300, 5, 1.25
-- Mastery: battles won against guildmates with one pet.
P.MASTERY = { { 25, "Bronze", "trophies_bronze" }, { 50, "Silver", "trophies_silver" }, { 100, "Gold", "trophies_gold" } }
function P:Mastery(id) local o, n = self:Own(id), 0; for i, m in ipairs(P.MASTERY) do if o and (o.w or 0) >= m[1] then n = i end end return n end
function P:Stars(id) local o = self:Own(id); return o and min(P.STARS, floor((o.sx or 0) / P.STAR_XP)) or 0 end
function P:Behind(id)
    local d, lv, more = self:DB(), self:Level(id), false
    for k in pairs(d.own) do if k ~= id and P.SPECIES[k] then local l = self:Level(k); if l < lv then return false elseif l > lv then more = true end end end
    return more
end
function P:AddXP(id, n)
    local o = self:Own(id)
    if not o or n <= 0 then return 0, 1, 1 end
    local before = P.LevelOf(o.x)
    if self:Behind(id) then n = floor(n * P.CATCHUP + 0.5) end
    if before >= P.MAX_LEVEL then
        local st = self:Stars(id)
        if st >= P.STARS then return 0, before, before end
        o.sx = (o.sx or 0) + n
        if self:Stars(id) > st and GuildOS.Print then GuildOS:Print(self:Called(id) .. " earned star " .. self:Stars(id) .. " of " .. P.STARS .. "!") end
        return n, before, before
    end
    o.x = (o.x or 0) + n
    return n, before, (P.LevelOf(o.x))
end

-- half: gave up. Some experience, never more than a loss.
function P:Learn(id, won, practice, k, half, behind)
    local d, o = self:DB(), self:Own(id)
    if not o then return 0, 1, 1 end
    local before = P.LevelOf(o.x)
    local n = practice and (won and P.XP.pwin or P.XP.ploss) or (won and P.XP.win or P.XP.loss)
    self.firstWin = nil
    if won and self.FestWin then self:FestWin() end
    if won and not practice and d.fw ~= floor(now() / 86400) then      -- the first win of the day against a guildmate
        d.fw = floor(now() / 86400)
        n = n + P.CARE.first
        self.firstWin = self:AddTreat(P.TREATS[math.random(1, #P.TREATS)])
    end
    if won and not practice and (behind or 0) >= 5 then n = n + min(30, 2 * behind) end      -- beat a pet that is well ahead
    if self:Happy(id) then n = floor(n * P.CARE.xp + 0.5) end
    if half then n = floor(n / 2) end
    if practice then
        n = floor(n * (k or 1) + 0.5)
        local day = floor(now() / 86400)
        if type(d.day) ~= "table" or d.day.d ~= day then d.day = { d = day, n = 0 } end
        n = max(0, min(n, P.XP.practiceDay - d.day.n))
        d.day.n = d.day.n + n
    elseif won then o.w = (o.w or 0) + 1 else o.l = (o.l or 0) + 1 end
    if n <= 0 then return 0, before, before end
    return self:AddXP(id, n)
end




local S = GuildOS.SelfTest
if S and S.Register then
    S:Register("pets.rules", function()
        if P.LevelOf(0) ~= 1 or P.LevelOf(26) ~= 2 or P.LevelOf(25) ~= 1 or P.LevelOf(1e9) ~= P.MAX_LEVEL then return false, "levels" end
        if P.NameOf("cat", 9) ~= "Rogue Cat" or P.NameOf("cat", 10) ~= "Shadow Lynx" or P.NameOf("cat", 25) ~= "Masked Lion" or P.NameOf("wolf", 24) ~= "Ghost Wolf" or P.NameOf("wolf", 25) ~= "Moonlit Direwolf" then return false, "evolution" end
        local function play()
            local b, out = P.NewBattle(4711, "cat", 12, "turtle", 14, { alt = true, perk = "claw" }, { alt = true, perk = "moon" }, "forge"), {}
            while not b.over do for _, e in ipairs(P.Turn(b, P.CanUse(b, "a", "ultimate") and "ultimate" or P.MOVES[b.turn % 4 + 1], P.MOVES[(b.turn + 1) % 4 + 1])) do out[#out + 1] = e.who .. e.move .. (e.dmg or "") end end
            return table.concat(out, ",") .. b.winner
        end
        if play() ~= play() then return false, "two clients disagree" end
        local t = P.NewBattle(9, "cat", 10, "turtle", 10)
        local lo, hi, no = P.Range(t, "a", "strike")
        if not (lo and lo < hi and no == 0) or P.CanUse(t, "a", "ultimate") or P.CleanOpt(4, true, "claw").alt or P.CleanOpt(2, true, "claw").perk then return false, "choices" end
        local got, miss, n = {}, 0, 0
        for i = 1, 40 do
            local pet, tr = P.CrateRoll(i, 1798700000 + i * 977, got, miss)
            if not tr or n == #BEFORE then break end
            if pet then if got[pet] then return false, "a pet came twice" end; got[pet] = i; n = n + 1; miss = 0 else miss = miss + 1 end
            if miss >= P.CRATE.sure or #tr ~= P.CRATE.treats then return false, "crate" end
        end
        if n ~= #BEFORE then return false, "crates" end
        -- the harder rule: still never twice, never endless
        got, miss, n = {}, 0, 0
        local dry, wear = 0, {}
        for i = 1, P.CRATE.sure * (3 + (#P.CRATE_PETS - 3) * P.CRATE.dry) do
            local pet, tr, _, look, more = P.CrateRoll(i, 1798800000 + i * 977, got, miss, wear, P.CRATE_RULE, dry)
            if look then if wear[look] or not (P.WEAR_BY[look] and P.WEAR_BY[look].price) then return false, "look " .. look end; wear[look] = i end
            if not tr then break end
            if pet then if got[pet] then return false, "a pet came twice" end; got[pet] = i; n = n + 1; dry = 0 elseif more then dry = dry + 1 end
            miss = (pet or more) and 0 or miss + 1
            if miss >= P.CRATE.sure or dry >= P.CRATE.dry then return false, "harder crate" end
            if n == #P.CRATE_PETS then break end
        end
        if n ~= #P.CRATE_PETS then return false, "harder crates" end
        return true
    end)
end
