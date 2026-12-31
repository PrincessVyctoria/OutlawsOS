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

P.SPECIAL = { cat = "Ambush", crow = "Gale", turtle = "Bulwark", fox = "Fire Burst", owl = "Lantern Light", hog = "Thorn Burst", wolf = "Ghost Bite", gryphon = "Lightning", drake = "Crystal Burst", hare = "Firework Kick", dove = "Petal Storm", beetle = "Sunburst", bat = "Harvest Glow", golem = "Stone Slam", badger = "Banner Charge", stoat = "Falling Star", toad = "Royal Belly Flop", whelp = "Dragonfire", phoenix = "Royal Gale" }
P.SPECIAL_FX = { cat = "ambush", crow = "gale", turtle = "bulwark", fox = "fire", owl = "lantern", hog = "thorn", wolf = "bite", gryphon = "lightning", drake = "crystal", hare = "fire", dove = "gale", beetle = "lantern", bat = "fire", golem = "bulwark", badger = "ambush", stoat = "crystal", toad = "bulwark", whelp = "fire", phoenix = "royal" }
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
    toad    = { "shell",   { "Toad King" },                                                         112, 19.8, 12, 6,  "legendary" },
}
P.ORDER = { "cat", "crow", "turtle", "fox", "owl", "hog", "wolf", "gryphon", "drake", "hare", "dove", "beetle", "bat", "golem", "badger", "toad", "stoat", "phoenix", "whelp" }      -- new ones at the end: puzzles count from the front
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
    hare = "berries", dove = "cookie", beetle = "cupcake", bat = "berries", golem = "cheese", badger = "meat", stoat = "cheese", toad = "cupcake", phoenix = "berries", whelp = "meat" }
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

function P:Listed()
    local d, out = self:DB(), {}
    for _, id in ipairs(P.ORDER) do
        local k = P.SPECIES[id][7]
        if ((k ~= "secret" and k ~= "matriarch") or (d and d.own[id])) and id ~= "whelp" then out[#out + 1] = id end
        if id == "drake" then out[#out + 1] = "whelp" end      -- the two dragons side by side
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
P.RULES = 5
P.ALT_AT, P.PERK_AT = 5, 3
P.ALT = { fang = "Searing Claws", feather = "Dizzying Dive", shell = "Frozen Slam" }
P.ALT_FX = { fang = "fire", feather = "gale", shell = "crystal" }
P.ALT_TIP = { fang = "Hits, and the burn hurts for two more turns.", feather = "Hits, and leaves the other pet dizzy: a third of its next two attacks miss.", shell = "Hits, and chills the other pet: a fifth weaker and slower for two turns." }
P.PERKS = {
    { "claw", "Sharp Claws", "Strikes hit 8% harder.", "Strikes hit 8% harder" }, { "fist", "Steady Paws", "Heavy misses less often: 15% instead of 25%.", "Heavy misses 15%, not 25%" },
    { "shield", "Thick Hide", "Guard blocks 60% instead of half.", "Guard blocks 60%" }, { "heart", "Big Heart", "4% more health.", "4% more health" },
    { "clover", "Lucky Charm", "Critical hits come more often: 17% instead of 12%.", "17% critical hits, not 12%" }, { "bolt", "Fast Learner", "The Ultimate charges 20% faster.", "Ultimate charges 20% faster" },
    { "boot", "Light Feet", "8% more speed.", "8% more speed" }, { "moon", "Cool Head", "Burn, dizzy and chill wear off a turn sooner.", "Burn, dizzy, chill: one turn less" },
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
function P.CleanOpt(level, alt, perk)
    return { alt = (alt and level >= P.ALT_AT) or nil, perk = level >= P.PERK_AT and P.PERK_BY[perk or ""] and perk or nil }
end
local function side(id, level, opt)
    local s = P.Stats(id, level)
    local tough, from = opt and opt.hpk, opt and opt.from           -- only in Pet Adventures
    opt = P.CleanOpt(level, opt and opt.alt, opt and opt.perk)
    if tough then s.hp = floor(s.hp * tough + 0.5) end
    s.id, s.level, s.alt, s.perk = id, level, opt.alt, opt.perk
    if s.perk == "heart" then s.hp = floor(s.hp * 1.04 + 0.5) elseif s.perk == "boot" then s.spd = s.spd * 1.08 end
    s.max, s.ready, s.charge, s.burn, s.dizzy, s.chill = s.hp, 2, 0, 0, 0, 0
    if from then s.hp = max(1, floor(s.max * from + 0.5)) end
    return s
end
P.ITEMS = { { "snack", "Snack", "Heals 22% of its health. Takes your turn." }, { "smoke", "Smoke Bomb", "Their attack this turn misses, even an Ultimate. Takes your turn." }, { "horn", "War Horn", "Fills the Ultimate, and your next hit is a quarter stronger. Takes your turn." } }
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
    local b = { turn = 1, a = side(idA, lvA, optA), b = side(idB, lvB, optB), at = P.ARENA[arena or ""] or {} }
    b.rng = floor(tonumber(seed) or 1) % 2147483646 + 1
    for _ = 1, 3 do roll(b) end
    return b
end
P.Side = side
P.MOVES = { "strike", "heavy", "guard", "special", "ultimate" }
function P.CanUse(b, who, move)
    local to = b.team and move:match("^to([123])$")
    if to then to = tonumber(to); local s = b.team[who][to]; return s ~= nil and to ~= b.at_[who] and s.hp > 0 end
    if P.ITEM_BY[move] then return not b.noItems and not (b.used and b.used[who]) end
    if move == "special" then return b.turn >= b[who].ready end
    if move == "ultimate" then return b[who].charge >= 100 end
    return move == "strike" or move == "heavy" or move == "guard"
end
-- The combo this move would finish, or nil.
function P.Combo(s, move)
    for _, c in ipairs(P.COMBOS) do if c[4] == move and c[3] == s.m1 and c[2] == s.m2 then return c end end
end
local function charge(b, s, n) s.charge = min(100, s.charge + n * (b.at.charge or 1) * (s.perk == "bolt" and 1.2 or 1)) end
local function base(b, from, to, mult)
    local k = 1
    if P.BEATS[from.type] == to.type then k = P.STRONG elseif P.BEATS[to.type] == from.type then k = P.WEAK end
    local late = b.turn - P.SUDDEN * (b.long or 1)
    if late > 0 then mult = mult * (1 + 0.25 * late) end
    if from.chill > 0 then mult = mult * P.CHILL end
    return from.pow * mult * k * (b.at.all or 1) * (30 / (30 + to.grd)), k
end
local function blocks(b, s) return 0.5 - (s.perk == "shield" and 0.1 or 0) - (b.at.guard or 0) end
-- What each move is worth against a full Strike.
local MULT = { strike = 1, heavy = 1.5, ultimate = 2 }
local function worth(s, move)
    local m = MULT[move]
    if move == "special" then
        if s.alt then m = s.type == "fang" and 1.12 or s.type == "feather" and 0.92 or 0.8
        else m = s.type == "fang" and 1.4 or s.type == "feather" and 0.8 or 0.75 end
    elseif move == "strike" and s.perk == "claw" then m = 1.08 end
    local c = P.Combo(s, move)
    if c then m = m * (move == "heavy" and 1.15 or 1.2) end
    return m, c
end
local function missChance(b, s, move, combo)
    if move == "ultimate" then return 0 end
    local n = b.at.sand or 0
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
    local key = id .. level .. (fit and fit.alt and "a" or "") .. (fit and fit.perk or "")
    if FACTS.key == key then return FACTS.v end
    local s, n, pow, grd, spd = side(id, level, fit), 0, 0, 0, 0
    for k in pairs(P.SPECIES) do local q = P.Stats(k, level); n, pow, grd, spd = n + 1, pow + q.pow, grd + q.grd, spd + q.spd end
    pow, grd, spd = pow / n, grd / n, spd / n
    local b, foe = { turn = 1, at = {} }, { type = "", grd = grd }
    local v = { hp = s.hp, pow = s.pow, grd = s.grd, spd = s.spd, moves = {}, crit = P.CRIT + (s.perk == "clover" and 0.05 or 0), block = 1 - blocks(b, s), perk = s.perk }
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
    if to.dodge and (move ~= "ultimate" or to.smoke) then to.dodge = nil; lost = true end
    local crit = roll(b) < P.CRIT + (from.perk == "clover" and 0.05 or 0) + (b.at.crit or 0)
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


function P.Turn(b, moveA, moveB)
    if b.over then return {} end
    local log, mv = {}, { a = moveA, b = moveB }
    for _, w in ipairs({ "a", "b" }) do if not P.CanUse(b, w, mv[w]) then mv[w] = "strike" end end
    for _, w in ipairs({ "a", "b" }) do
        local s = b[w]
        local to = b.team and mv[w]:match("^to([123])$")
        if to then enter(b, w, tonumber(to), log); s = b[w]; mv[w] = "rest"
        elseif P.ITEM_BY[mv[w]] then
            b.used = b.used or {}; b.used[w] = true
            local it, n = mv[w], 0
            if it == "snack" then n = min(s.max - s.hp, floor(s.max * 0.22 + 0.5)); s.hp = s.hp + n elseif it == "smoke" then s.dodge, s.smoke = true, true; local t = b[w == "a" and "b" or "a"]; t.dizzy = max(t.dizzy, 1) else s.charge = min(100, s.charge + 100); s.wound = true end
            log[#log + 1] = { who = w, move = "item", what = it, dmg = n }
            mv[w] = "rest"
        end
        s.guarding, s.thorns = mv[w] == "guard", nil
        if mv[w] == "guard" then log[#log + 1] = { who = w, move = "guard" }; charge(b, s, P.CHARGE.guard) end
        if mv[w] == "special" then
            s.ready = b.turn + 3
            if s.type == "shell" and not s.alt then s.thorns, s.guarding = true, true end
        end
    end
    local function pace(w)
        local p = b[w].spd * (b[w].chill > 0 and 0.6 or 1) * (0.8 + 0.4 * roll(b))
        if mv[w] == "heavy" then p = p - 100 elseif mv[w] == "special" then p = p + 100 elseif mv[w] == "ultimate" then p = p + 200 end
        return p
    end
    local pa, pb = pace("a"), pace("b")
    local order = pa >= pb and { "a", "b" } or { "b", "a" }
    local fresh = {}
    for _, w in ipairs(order) do
        local s, t = b[w], b[w == "a" and "b" or "a"]
        if s.hp > 0 and t.hp > 0 and mv[w] ~= "guard" and mv[w] ~= "rest" then
            if mv[w] == "ultimate" then s.charge = 0 end
            local landed = hit(b, s, t, mv[w], log, w)
            if mv[w] == "special" then
                if s.alt and landed and t.hp > 0 then
                    local k = s.type == "fang" and "burn" or s.type == "feather" and "dizzy" or "chill"
                    local n = 2 + (k == "burn" and b.at.burn or 0) - (t.perk == "moon" and 1 or 0)
                    t[k] = max(t[k], n)
                    if k ~= "burn" then fresh[t] = k end      -- counted from the next turn on
                    log[#log + 1] = { who = w == "a" and "b" or "a", move = "gets", what = k }
                elseif not s.alt and s.type == "feather" then s.dodge = true end
            end
        end
    end
    for _, w in ipairs(order) do
        local s, t = b[w], b[w == "a" and "b" or "a"]
        if s.burn > 0 then
            s.burn = s.burn - 1
            if s.hp > 0 and t.hp > 0 then
                local d = max(1, floor(s.max * P.BURN + 0.5))
                s.hp = max(0, s.hp - d)
                log[#log + 1] = { who = w, move = "burn", dmg = d }
            end
        end
        for _, k in ipairs({ "dizzy", "chill" }) do if s[k] > 0 and fresh[s] ~= k then s[k] = s[k] - 1 end end
        if mv[w] == "guard" then s.wound = true end
        s.guarding, s.thorns, s.dodge, s.smoke = nil, nil, nil, nil
        s.m2, s.m1 = s.m1, mv[w]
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
    if d then for _, id in ipairs(P.ORDER) do if d.own[id] then out[#out + 1] = id end end end
    if #out > 0 then return out, false end
    for i, id in ipairs(P.STARTERS) do out[i] = id end
    return out, true
end

-- What a pet takes into battle: its special and its perk, as far as its level allows.
function P:Fit(id)
    local o = self:Own(id)
    if not o then return {} end
    return P.CleanOpt(P.LevelOf(o.x), o.sp == 2, o.pk)
end
function P.SpecialOf(id, alt) return alt and P.ALT[P.SPECIES[id][1]] or P.SPECIAL[id] end
function P.SpecialTip(id, alt) return (alt and P.ALT_TIP or P.SPECIAL_TIP)[P.SPECIES[id][1]] end
P.ULT = { fang = "Outlaw's Fury", feather = "Skyfall", shell = "Earthshaker" }
function P.RandomFit(level) return P.CleanOpt(level, math.random() < 0.5, P.PERKS[math.random(1, #P.PERKS)][1]) end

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
function P:Learn(id, won, practice, k, half)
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
