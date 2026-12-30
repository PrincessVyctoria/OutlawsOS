----------------------------------------------------------------------
-- OutlawOS - Outlaw Pets: the rules (species, levels, stats, moves, battles)
--
-- Everything here is pure: no frames, no saved data, no messages. Both players' clients work a battle out from the same
-- seed and the same moves, so they always agree, and neither can choose a roll.
--
--   Types       Fang beats Feather, Feather beats Shell, Shell beats Fang (+8%, and -3% the other way).
--   Levels      1 to 30. A level is worth half a percent of each stat, so a level 10 can still beat a level 20.
--   Evolution   at 10 and 25; the legendaries only at 25. It changes the look and the name, never the stats.
--   Moves       Strike; Heavy (hits harder, can miss, goes last); Guard (halves what comes in, the next hit is harder);
--               and the type's own Special, ready from turn 2 and then every third turn.
----------------------------------------------------------------------
local GuildOS = _G.GuildOS
if not GuildOS then return end
local P = {}
GuildOS.Pets = P

local floor, min, max = math.floor, math.min, math.max

P.MAX_LEVEL, P.EVOLVE = 30, { 10, 25 }
P.PER_LEVEL, P.STRONG, P.WEAK = 0.005, 1.08, 0.97
P.CRIT, P.CRIT_MULT = 0.12, 1.6
P.MAX_TURNS = 20
P.SUDDEN = 15
P.BEATS = { fang = "feather", feather = "shell", shell = "fang" }
P.TYPE_NAME = { fang = "Fang", feather = "Feather", shell = "Shell" }

P.SPECIAL = { cat = "Ambush", crow = "Gale", turtle = "Bulwark", fox = "Fire Burst", owl = "Lantern Light", hog = "Thorn Burst", wolf = "Ghost Bite", gryphon = "Lightning", drake = "Crystal Burst", hare = "Firework Kick", dove = "Petal Storm", beetle = "Sunburst", bat = "Harvest Glow", golem = "Stone Slam", badger = "Banner Charge", stoat = "Falling Star" }
P.SPECIAL_FX = { cat = "ambush", crow = "gale", turtle = "bulwark", fox = "fire", owl = "lantern", hog = "thorn", wolf = "bite", gryphon = "lightning", drake = "crystal", hare = "fire", dove = "gale", beetle = "lantern", bat = "fire", golem = "bulwark", badger = "ambush", stoat = "crystal" }
P.SPECIAL_TIP = { fang = "Hits much harder than a Strike.", feather = "Hits, then dodges the next attack this turn.", shell = "Hits, blocks half, and throws some of it back." }


P.SPECIES = {
    cat     = { "fang",    { "Rogue Cat", "Shadow Lynx", "Masked Lion" },          102, 22.5, 10, 14, "starter" },
    crow    = { "feather", { "Crow", "Midnight Raven", "Stormwing" },              95, 20.5, 10, 17, "starter" },
    turtle  = { "shell",   { "Turtle", "Ironback", "Mountain Tortoise" },          112, 19.5, 12.5, 8,  "starter" },
    fox     = { "fang",    { "Ember Fox", "Blaze Fox", "Wildfire Fox" },                                        98, 23.5, 9, 16, "rare" },
    owl     = { "feather", { "Lantern Owl", "Watchman Owl", "Beacon Owl" },                                      100, 20, 10.5, 14, "rare" },
    hog     = { "shell",   { "Bramble Hedgehog", "Thornback", "Elder Briar" },                                 108, 20, 12, 10, "rare" },
    wolf    = { "fang",    { "Ghost Wolf", "Moonlit Direwolf" },                                       104, 22.5, 10, 13, "legendary" },
    gryphon = { "feather", { "Stormfeather Gryphon", "Tempest Gryphon" },                             97, 20.5, 10.5, 14, "legendary" },
    drake   = { "shell",   { "Crystal Drake", "Prism Dragon" },                                    110, 20, 12, 9,  "legendary" },
    hare    = { "fang",    { "Festival Hare", "Firework Hare" },                                   99, 23, 9.5, 16, "festival" },
    dove    = { "feather", { "Rosewing Dove", "Everrose Dove" },                                   98, 20.3, 10.5, 15, "festival" },
    beetle  = { "shell",   { "Sunshell Beetle", "Bonfire Scarab" },                                111, 19.7, 12.3, 8, "festival" },
    bat     = { "feather", { "Gourd Bat", "Midnight Gourdwing" },                                  96, 20.4, 10.4, 16, "festival" },
    golem   = { "shell",   { "Relic Golem", "Vault Colossus" },                                    113, 19.8, 12.2, 7, "raid" },
    badger  = { "fang",    { "Banner Badger", "Warbanner Badger" },                                103, 22.4, 10.2, 13, "recruit" },
    stoat   = { "fang",    { "Starlit Stoat", "Constellation Stoat" },                             97, 23.2, 9.4, 17, "secret" },
}
P.ORDER = { "cat", "crow", "turtle", "fox", "owl", "hog", "wolf", "gryphon", "drake", "hare", "dove", "beetle", "bat", "golem", "badger", "stoat" }


function P:Listed()
    local d, out = self:DB(), {}
    for _, id in ipairs(P.ORDER) do if P.SPECIES[id][7] ~= "secret" or (d and d.own[id]) then out[#out + 1] = id end end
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
    b.rng = (b.rng * 16807) % 2147483647
    return b.rng / 2147483647
end


local function side(id, level)
    local s = P.Stats(id, level)
    s.id, s.level, s.max, s.ready = id, level, s.hp, 2
    return s
end
function P.NewBattle(seed, idA, lvA, idB, lvB)
    if not (P.SPECIES[idA] and P.SPECIES[idB]) then return nil end
    local b = { turn = 1, a = side(idA, lvA), b = side(idB, lvB) }
    b.rng = floor(tonumber(seed) or 1) % 2147483646 + 1
    for _ = 1, 3 do roll(b) end
    return b
end
P.MOVES = { "strike", "heavy", "guard", "special" }
function P.CanUse(b, who, move)
    if move == "special" then return b.turn >= b[who].ready end
    return move == "strike" or move == "heavy" or move == "guard"
end

local function hit(b, from, to, mult, log, who, name)
    local k = 1
    if P.BEATS[from.type] == to.type then k = P.STRONG elseif P.BEATS[to.type] == from.type then k = P.WEAK end
    if from.wound then mult = mult * 1.25; from.wound = nil end
    if b.turn > P.SUDDEN then mult = mult * (1 + 0.25 * (b.turn - P.SUDDEN)) end
    local d = from.pow * mult * k * (0.8 + 0.4 * roll(b)) * (30 / (30 + to.grd))
    local guarded = to.guarding or nil
    if guarded then d = d * 0.5 end
    if to.dodge then to.dodge = nil; d = 0 end
    local crit = roll(b) < P.CRIT
    if crit then d = d * P.CRIT_MULT end
    d = floor(d + 0.5)
    to.hp = max(0, to.hp - d)
    log[#log + 1] = { who = who, move = name, dmg = d, strong = k > 1 or nil, weak = k < 1 or nil, miss = d == 0 or nil, guarded = guarded, crit = crit and d > 0 or nil }
    if to.thorns and d > 0 then
        local r = max(1, floor(d * 0.25 + 0.5))
        from.hp = max(0, from.hp - r)
        log[#log + 1] = { who = who == "a" and "b" or "a", move = "thorns", dmg = r }
    end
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
        s.guarding, s.thorns = mv[w] == "guard", nil
        if mv[w] == "guard" then log[#log + 1] = { who = w, move = "guard" } end
        if mv[w] == "special" then
            s.ready = b.turn + 3
            if s.type == "shell" then s.thorns, s.guarding = true, true end
        end
    end
    local function pace(w)
        local p = b[w].spd * (0.8 + 0.4 * roll(b))
        if mv[w] == "heavy" then p = p - 100 elseif mv[w] == "special" then p = p + 100 end
        return p
    end
    local pa, pb = pace("a"), pace("b")
    local order = pa >= pb and { "a", "b" } or { "b", "a" }
    for _, w in ipairs(order) do
        local s, t = b[w], b[w == "a" and "b" or "a"]
        if s.hp > 0 and t.hp > 0 then
            local m = mv[w]
            if m == "strike" then hit(b, s, t, 1, log, w, m)
            elseif m == "heavy" then
                if roll(b) < 0.25 then log[#log + 1] = { who = w, move = m, dmg = 0, miss = true } else hit(b, s, t, 1.5, log, w, m) end
            elseif m == "special" then
                if s.type == "fang" then hit(b, s, t, 1.4, log, w, m)
                elseif s.type == "feather" then hit(b, s, t, 0.8, log, w, m); s.dodge = true
                else hit(b, s, t, 0.75, log, w, m) end
            end
        end
    end
    for _, w in ipairs(order) do
        local s = b[w]
        if mv[w] == "guard" then s.wound = true end
        s.guarding, s.thorns, s.dodge = nil, nil, nil
    end
    b.turn = b.turn + 1
    local A, B = b.a, b.b
    if A.hp <= 0 or B.hp <= 0 or b.turn > P.MAX_TURNS then
        b.over = true
        local x, y = A.hp / A.max, B.hp / B.max
        b.winner = x > y and "a" or y > x and "b" or "draw"
    end
    return log
end



function P.Think(b, who, r, skill)
    if skill == "easy" then return P.CanUse(b, who, "special") and r < 0.15 and "special" or r > 0.75 and "guard" or r < 0.5 and "strike" or "heavy" end
    if skill == "hard" then
        local me, foe = b[who], b[who == "a" and "b" or "a"]
        if foe.hp < me.pow * 0.55 then return "strike" end
        if P.CanUse(b, who, "special") and r < 0.88 then return "special" end
        if b.turn >= foe.ready and r > 0.55 then return "guard" end
        return (me.wound or r < 0.4) and "heavy" or "strike"
    end
    if P.CanUse(b, who, "special") and r < 0.6 then return "special" end
    if r > 0.88 then return "guard" end
    return r < 0.62 and "strike" or "heavy"
end




P.XP = { win = 30, loss = 15, pwin = 10, ploss = 5, practiceDay = 100 }
P.FOUNDER_UNTIL = 2000000000
P.STARTERS = { "cat", "crow", "turtle" }
local function now() return (GetServerTime and GetServerTime()) or time() end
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
    for _, id in ipairs(P.STARTERS) do
        local at = a.opts["mc:" .. id]
        if at and not d.own[id] then d.own[id] = { x = 0, w = 0, l = 0, at = now(), f = (tonumber(at) or 0) < P.FOUNDER_UNTIL or nil } end
    end
end
function P:Own(id) local d = self:DB(); return d and d.own[id] or nil end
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

function P:Playable()
    self:Sync()
    local d, out = self:DB(), {}
    if d then for _, id in ipairs(P.ORDER) do if d.own[id] then out[#out + 1] = id end end end
    if #out > 0 then return out, false end
    for i, id in ipairs(P.STARTERS) do out[i] = id end
    return out, true
end

function P:Learn(id, won, practice, k)
    local d, o = self:DB(), self:Own(id)
    if not o then return 0, 1, 1 end
    local before = P.LevelOf(o.x)
    local n = practice and (won and P.XP.pwin or P.XP.ploss) or (won and P.XP.win or P.XP.loss)
    if practice then
        n = floor(n * (k or 1) + 0.5)
        local day = floor(now() / 86400)
        if type(d.day) ~= "table" or d.day.d ~= day then d.day = { d = day, n = 0 } end
        n = max(0, min(n, P.XP.practiceDay - d.day.n))
        d.day.n = d.day.n + n
    elseif won then o.w = (o.w or 0) + 1 else o.l = (o.l or 0) + 1 end
    if before >= P.MAX_LEVEL then return 0, before, before end
    o.x = (o.x or 0) + n
    return n, before, (P.LevelOf(o.x))
end




local S = GuildOS.SelfTest
if S and S.Register then
    S:Register("pets.rules", function()
        if P.LevelOf(0) ~= 1 or P.LevelOf(26) ~= 2 or P.LevelOf(25) ~= 1 or P.LevelOf(1e9) ~= P.MAX_LEVEL then return false, "levels" end
        if P.NameOf("cat", 9) ~= "Rogue Cat" or P.NameOf("cat", 10) ~= "Shadow Lynx" or P.NameOf("cat", 25) ~= "Masked Lion" or P.NameOf("wolf", 24) ~= "Ghost Wolf" or P.NameOf("wolf", 25) ~= "Moonlit Direwolf" then return false, "evolution" end
        local function play()
            local b, out = P.NewBattle(4711, "cat", 5, "turtle", 7), {}
            while not b.over do for _, e in ipairs(P.Turn(b, P.MOVES[b.turn % 4 + 1], P.MOVES[(b.turn + 1) % 4 + 1])) do out[#out + 1] = e.who .. e.move .. (e.dmg or "") end end
            return table.concat(out, ",") .. b.winner
        end
        if play() ~= play() then return false, "two clients disagree" end
        return true
    end)
end
