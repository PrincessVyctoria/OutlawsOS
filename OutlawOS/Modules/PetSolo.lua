-- Modules/PetSolo.lua: Pet Adventures, what there is to do alone. The story against the outlaw bosses, the weekly ladder,
-- survival, the daily challenge (the same fight for everybody), three puzzles a week, daily quests, weekly goals with a free
-- Pet Crate, achievements with titles, and gifts for a growing collection. The window is UI/PetAdventures.lua.
-- Progress is my own (db.pets.solo). It pays treats, experience and looks, never Marks.
local GuildOS = _G.GuildOS
local P = GuildOS and GuildOS.Pets
if not (P and P.RULES) then return end
local S = {}
GuildOS.PetSolo = S

local floor, max, min = math.floor, math.max, math.min
local function now() return (GetServerTime and GetServerTime()) or time() end
local function say(t) if GuildOS.Print then GuildOS:Print(t) end end
function S.Day() return floor(now() / 86400) end
function S.Week() return floor((now() + 3 * 86400) / 604800) end      -- the Marks week
-- The same numbers for everybody from the same seed.
local function dice(seed)
    local h = (seed * 48271 + 7919) % 2147483647
    local function nxt(n) h = (h * 16807 + 13) % 2147483647; return floor(h / 11) % n + 1 end
    for _ = 1, 4 do nxt(9) end
    return nxt
end
S.Dice = dice

function S:DB()
    local d = P:DB()
    if not d then return nil end
    if type(d.solo) ~= "table" then d.solo = {} end
    local s = d.solo
    s.n = type(s.n) == "table" and s.n or {}                 -- counted for ever
    s.ach = type(s.ach) == "table" and s.ach or {}
    s.gift = type(s.gift) == "table" and s.gift or {}        -- collection gifts already given
    s.story = tonumber(s.story) or 0
    local dy, wk = self.Day(), self.Week()
    if type(s.day) ~= "table" or s.day.d ~= dy then s.day = { d = dy, n = {}, done = {}, try = 0, best = 0 } end
    if type(s.week) ~= "table" or s.week.w ~= wk then s.week = { w = wk, n = {}, rung = 0, puz = {} } end
    return s
end

----------------------------------------------------------------------
-- Rewards
----------------------------------------------------------------------
function S:Treats(n)
    local got = {}
    for i = 1, n do got[i] = P.TREAT_NAME[P:AddTreat(P.TREATS[math.random(1, #P.TREATS)])]:lower() end
    return n == 1 and ("a " .. got[1]) or (n .. " treats")
end
local function best()
    local d, id, x = P:DB(), nil, -1
    if d.pal and d.own[d.pal] then return d.pal end
    for k, o in pairs(d.own) do if (o.x or 0) > x or ((o.x or 0) == x and k < id) then id, x = k, o.x or 0 end end
    return id
end
S.Best = best

----------------------------------------------------------------------
-- Counting: every small thing that happens is told here once.
--   win battle special ultimate combo crit guard status treat stroke daily puzzle rung wave story fang feather shell
----------------------------------------------------------------------
S.POOL = {
    { "win", 2, "Win 2 battles" }, { "battle", 3, "Fight 3 battles" }, { "special", 4, "Use a special move 4 times" }, { "ultimate", 2, "Use an Ultimate twice" },
    { "combo", 2, "Finish 2 combos" }, { "crit", 3, "Land 3 critical hits" }, { "guard", 4, "Guard 4 times" }, { "treat", 1, "Feed a pet a treat" },
    { "stroke", 1, "Pet one of your pets" }, { "daily", 1, "Try the daily challenge" }, { "wave", 3, "Beat 3 opponents in Survival" }, { "status", 2, "Put a bad effect on them twice" },
    { "fang", 1, "Win with a Fang pet" }, { "feather", 1, "Win with a Feather pet" }, { "shell", 1, "Win with a Shell pet" }, { "rung", 1, "Climb a rung of the ladder" },
}
S.WEEKPOOL = {
    { "win", 12, "Win 12 battles" }, { "quest", 9, "Finish 9 daily quests" }, { "rung", 6, "Climb 6 rungs of the ladder" }, { "wave", 12, "Beat 12 opponents in Survival" },
    { "puzzle", 2, "Solve 2 puzzles" }, { "ultimate", 10, "Use 10 Ultimates" }, { "combo", 10, "Finish 10 combos" }, { "daily", 4, "Try the daily challenge on 4 days" },
}
S.QUEST_XP = 25
local function draw(pool, seed, skip)
    local r, out, used = dice(seed), {}, {}
    while #out < 3 do
        local q = pool[r(#pool)]
        if not used[q[1]] and not (skip and skip(q)) then used[q[1]] = true; out[#out + 1] = q end
    end
    return out
end
-- Never a quest for a type of pet you do not have, or a second special nobody of yours can use.
function S:Quests()
    local t, lv = {}, 0
    for id in pairs(P:DB().own) do t[P.SPECIES[id] and P.SPECIES[id][1] or ""] = true; lv = max(lv, P:Level(id)) end
    return draw(S.POOL, S.Day() * 7 + 3, function(q) return (P.TYPE_NAME[q[1]] and not t[q[1]]) or (q[1] == "status" and lv < P.ALT_AT) end)
end
function S:Goals() return draw(S.WEEKPOOL, S.Week() * 31 + 5) end
function S:GoalsDone() local s, n = self:DB(), 0; for _, g in ipairs(self:Goals()) do if (s.week.n[g[1]] or 0) >= g[2] then n = n + 1 end end return n end
function S:PuzzlesDone() local s, n = self:DB(), 0; for i = 1, 3 do if s and s.week.puz[i] then n = n + 1 end end return n end
-- The free Pet Crate that is earned and not opened yet: "w" (all three weekly goals), "p" (all three puzzles) or false.
-- `only`: ask for one of the two.
function S:FreeCrate(only)
    local M = GuildOS.Marks
    if not (M and M.PetCrateFree) then return false end
    if only ~= "p" and self:GoalsDone() >= 3 and M:PetCrateFree("w") then return "w" end
    if only ~= "w" and self:PuzzlesDone() == 3 and M:PetCrateFree("p") then return "p" end
    local Hs = GuildOS.Heist
    if not only and Hs then for _, d in ipairs({ "4", "6" }) do if Hs:Owns(d) and M:PetCrateFree("h" .. d) then return "h" .. d end end end
    if not only and M:PetCrateFree("u") then return "u" end
    return false
end
function S:Note(ev, n)
    local s = self:DB()
    if not s then return end
    n = n or 1
    local goals, before = self:Goals(), self:GoalsDone()
    s.n[ev] = (s.n[ev] or 0) + n
    s.day.n[ev] = (s.day.n[ev] or 0) + n
    s.week.n[ev] = (s.week.n[ev] or 0) + n
    if ev ~= "quest" and next(P:DB().own) then
        for _, q in ipairs(self:Quests()) do
            if q[1] == ev and not s.day.done[ev] and s.day.n[ev] >= q[2] then
                s.day.done[ev] = true
                local id = best()
                local got = P:AddXP(id, S.QUEST_XP)
                say("Pet quest done: " .. q[3] .. ". You get " .. self:Treats(1) .. (got > 0 and (", and " .. P:Called(id) .. " gets " .. got .. " experience.") or "."))
                self:Note("quest")
            end
        end
    end
    local after = goals and self:GoalsDone() or 0
    if goals and after > before and after < 3 then say("Weekly pet goal done! That is " .. after .. " of 3. All 3 give you a free Pet Crate. See My Pets, under Quests.") end
    if goals and before < 3 and after == 3 then say("All three weekly pet goals are done! A free Pet Crate waits on My Pets, under Quests.") end
    self:Check()
end
P.Note = function(_, ev, n) GuildOS:SafeCall(S.Note, S, ev, n) end

----------------------------------------------------------------------
-- Achievements. Some come with a title for your pets.
----------------------------------------------------------------------
local function pets() local n, top, stars, bond = 0, 0, 0, 0; n = P:Kinds(); for id, o in pairs(P:DB().own) do if P.SPECIES[id] then top = max(top, P:Level(id)); stars = max(stars, P:Stars(id)); bond = max(bond, (P.BondOf(o.b))) end end return n, top, stars, bond end
local function of(ev) return function(s) return s.n[ev] or 0 end end
S.ACH = {
    { "first",    "First Blood",        "Win a pet battle.", 1, of("win") },
    { "brawler",  "Brawler",            "Win 50 battles.", 50, of("win"), "the Brawler" },
    { "hero",     "Hall of Fame",       "Win 250 battles.", 250, of("win"), "the Undefeated" },
    { "critter",  "Right on Target",    "Land 100 critical hits.", 100, of("crit"), "the Sharp" },
    { "combo",    "Well Rehearsed",     "Finish 50 combos.", 50, of("combo"), "the Clever" },
    { "ultimate", "Big Finish",         "Use 50 Ultimates.", 50, of("ultimate"), "the Mighty" },
    { "guard",    "Not Today",          "Guard 100 times.", 100, of("guard"), "the Steady" },
    { "chapter",  "Trouble in Town",    "Beat the first four outlaw bosses.", 4, function(s) return s.story end, "the Bold" },
    { "king",     "Outlaw Royalty",     "Beat every outlaw boss.", 12, function(s) return s.story end, "the Outlaw" },
    { "climb",    "Top of the Ladder",  "Reach the top rung in one week.", 10, function(s) return s.top or 0 end, "the Climber" },
    { "last",     "Last One Standing",  "Beat 10 opponents in a row in Survival.", 10, function(s) return s.wave or 0 end, "the Tireless" },
    { "daily",    "Every Day Counts",   "Win the daily challenge 7 times.", 7, of("dailywin"), "the Faithful" },
    { "puzzle",   "Big Brain",          "Solve 10 puzzles.", 10, of("puzzle"), "the Wise" },
    { "quest",    "Odd Jobs",           "Finish 50 pet quests.", 50, of("quest"), "the Helpful" },
    { "chef",     "Good Eats",          "Feed your pets 50 treats.", 50, of("treat"), "the Well Fed" },
    { "friend",   "Inseparable",        "Fill all five hearts with a pet.", 5, function() local _, _, _, b = pets(); return b end, "the Beloved" },
    { "evolved",  "All Grown Up",       "Raise a pet to level 25.", 25, function() local _, t = pets(); return t end, "the Grown" },
    { "max",      "As Far as It Goes",  "Raise a pet to level 30.", 30, function() local _, t = pets(); return t end, "the Great" },
    { "star",     "Star Quality",       "Earn five stars with one pet.", 5, function() local _, _, st = pets(); return st end, "the Shining" },
    { "trial",    "The Matriarch's Trial", "Beat the Matriarch's own phoenix.", 1, of("trial"), "the Worthy" },
    { "zoo",      "Full House",         "Find 16 pets.", 16, function() return (pets()) end, "the Collected" },
}
S.ACH_BY = {}
for _, a in ipairs(S.ACH) do S.ACH_BY[a[1]] = a end
function S:Check()
    local s = self:DB()
    if self.checking or not s then return end
    self.checking = true
    for _, a in ipairs(S.ACH) do
        if not s.ach[a[1]] and a[5](s) >= a[4] then
            s.ach[a[1]] = now()
            say("Pet achievement: |cffffd070" .. a[2] .. "|r! You get " .. self:Treats(2) .. (a[6] and (", and your pets can be called |cffffd070" .. a[6] .. "|r.") or "."))
        end
    end
    self:Collection()
    self.checking = nil
end
-- One title for every pet of mine: shown after its name in battles.
function P.TitleOf(id) local a = S.ACH_BY[id or ""]; return a and a[6] or nil end
function S:Title() local s = self:DB(); return s and s.title and s.ach[s.title] and s.title or nil end
function S:SetTitle(id)
    local s = self:DB()
    if not (S.ACH_BY[id] and S.ACH_BY[id][6] and s.ach[id]) then return end
    s.title = s.title ~= id and id or nil
end

----------------------------------------------------------------------
-- A growing collection
----------------------------------------------------------------------
S.GIFTS = { { 4, "Six treats" }, { 8, "The Royal Frame" }, { 12, "The Halo" }, { 16, "The Golden Dye" } }
local WEAR = { [8] = "r:royal", [12] = "h:halo", [16] = "c:golden" }
function S:Collection()
    local s, n = self:DB(), (pets())
    for _, g in ipairs(S.GIFTS) do
        if n >= g[1] and not s.gift[g[1]] then
            s.gift[g[1]] = now()
            if g[1] == 4 then self:Treats(6) end
            say("You have " .. g[1] .. " pets! Your gift: |cffffd070" .. g[2] .. "|r." .. (WEAR[g[1]] and " Put it on under Dress Up." or ""))
        end
    end
end
-- Pieces that were a gift, not bought (Modules/PetWear.lua asks).
function P:Gifted(key)
    local s = S:DB()
    if s then for n, k in pairs(WEAR) do if k == key and s.gift[n] then return true end end end
    return false
end

----------------------------------------------------------------------
-- The story: twelve outlaws, one after the other
----------------------------------------------------------------------
S.STORY = {
    { "Pockets", "Nibbles", "cat", 2, "easy", "hideout", { h = "outlaw" }, nil, 1.0, "Hand over the cheese and nobody gets scratched." },
    { "Dusty Marlow", "Grit", "hog", 4, "easy", "canyon", { f = "bandana" }, "shield", 1.0, "This canyon has a toll. Your lunch." },
    { "Old Wick", "Flicker", "owl", 6, "normal", "grave", { f = "monocle" }, "moon", 1.0, "I can see right through you. Mostly because of the monocle." },
    { "Red Ruby", "Cinder", "fox", 8, "normal", "forge", { f = "masque" }, "claw", 1.0, "Try to keep up, darling." },
    { "Captain Brine", "Barnacle", "turtle", 11, "normal", "deck", { h = "pirate", f = "patch" }, "heart", 1.05, "You are standing on my ship. Rude." },
    { "The Frost Twins", "Shiver", "wolf", 13, "normal", "snow", { h = "winter" }, "boot", 1.05, "One of us is cold. The other one is colder." },
    { "Madame Petal", "Thornheart", "dove", 16, "hard", "clearing", { h = "flowers", f = "specs" }, "clover", 1.05, "Such a sweet little pet. What a shame." },
    { "Iron Gus", "Anvil", "beetle", 18, "hard", "forge", { h = "knight" }, "shield", 1.08, "I made this helmet myself. It only fell on me twice." },
    { "Chef Cleaver", "Second Helping", "badger", 21, "hard", "hideout", { h = "chef" }, "fist", 1.08, "Tonight's special is losing." },
    { "The Magpie", "Quickwing", "gryphon", 24, "hard", "canyon", { h = "wizard", f = "shades" }, "bolt", 1.10, "I already stole your wallet. This is just for fun." },
    { "Lady Prism", "Facet", "drake", 27, "hard", "clearing", { h = "crown", f = "masque" }, "bolt", 1.12, "Bow. Lower. There we go." },
    { "The Outlaw King", "His Majesty", "toad", 30, "hard", "vault", { f = "shades" }, "heart", 1.18, "Every coin in this vault is mine. So is your pet." },
}
function S:StoryFight(i)
    local c, s = S.STORY[i], self:DB()
    if not c or i > s.story + 1 then return end
    local alt = c[4] >= P.ALT_AT and i % 2 == 0
    GuildOS.PetBattle:Solo({ kind = "story", at = i, foe = c[1], line = c[10], skill = c[5], arena = c[6], bot = { id = c[3], lv = c[4], name = c[2], hpk = c[9], w = c[7], fit = P.CleanOpt(c[4], alt, c[8]) } })
end

----------------------------------------------------------------------
-- The ladder: ten rungs, new opponents every week, the same for everybody
----------------------------------------------------------------------
S.RUNGS = 10
function S:Rung(i)      -- the first six faces only: the same list as ever, whatever joins it
    local r = dice(S.Week() * 101 + i * 17)
    local id, lv = P.ORDER[r(P.WILD)], 1 + i * 3 - (i == 10 and 1 or 0)
    local hats, faces = P.WEAR.h, P.WEAR.f
    return { id = id, lv = lv, hpk = 0.94 + 0.02 * i, w = { h = hats[r(#hats)][1], f = r(2) == 1 and faces[r(6)][1] or nil }, fit = P.CleanOpt(lv, r(2) == 1, P.PERKS[r(#P.PERKS)][1]) },
        i <= 3 and "easy" or i <= 7 and "normal" or "hard", (GuildOS.PetBattle.ARENA_ORDER)[r(7)]
end
function S:LadderFight()
    local s = self:DB()
    local i = s.week.rung + 1
    if i > S.RUNGS then return end
    local bot, skill, arena = self:Rung(i)
    GuildOS.PetBattle:Solo({ kind = "ladder", at = i, foe = "Rung " .. i, skill = skill, arena = arena, bot = bot })
end

----------------------------------------------------------------------
-- Survival: one pet, one opponent after the other. It gets a third of its health back in between.
----------------------------------------------------------------------
S.REST = 0.35
function S:SurvivalFight(wave, from, id)
    local B = GuildOS.PetBattle
    local lv = min(P.MAX_LEVEL, max(1, (id and P:Level(id) or P:Level(best() or "")) - 4 + wave))
    local pet = P.ORDER[math.random(1, P.WILD)]
    B:Solo({ kind = "wave", at = wave, foe = "Opponent " .. wave, skill = wave <= 3 and "easy" or wave <= 7 and "normal" or "hard", arena = B.ARENA_ORDER[math.random(1, #B.ARENA_ORDER)],
        from = from, pet = id, bot = { id = pet, lv = lv, hpk = 0.30 + 0.04 * wave, w = P.RandomOutfit(), fit = P.RandomFit(lv) } })
end

----------------------------------------------------------------------
-- The daily challenge: the same two borrowed pets, the same luck. Only the choices differ.
----------------------------------------------------------------------
S.TRIES = 3
function S:Daily()
    local seed = S.Day() * 13 + 1
    local r = dice(seed)
    local a, b = P.ORDER[r(P.WILD)], P.ORDER[r(P.WILD)]
    local perk = function() return P.PERKS[r(#P.PERKS)][1] end
    local fa, fb = P.CleanOpt(20, r(2) == 1, perk()), P.CleanOpt(20, r(2) == 1, perk())
    return { seed = seed * 7919 % 2147483647, mine = { id = a, lv = 20, alt = fa.alt, perk = fa.perk }, bot = { id = b, lv = 20, fit = fb }, arena = GuildOS.PetBattle.ARENA_ORDER[r(7)] }
end
function S:DailyFight()
    local s = self:DB()
    if s.day.try >= S.TRIES then return end
    local c = self:Daily()
    s.day.try = s.day.try + 1
    if s.day.try == 1 then self:Note("daily") end
    GuildOS.PetBattle:Solo({ kind = "daily", foe = "Daily challenge", skill = "normal", arena = c.arena, bot = c.bot, mine = c.mine, det = c.seed })
end
-- A win is worth more than any loss; then what is left of your health, and how fast it was.
function S.Score(b, me, won)
    local a, f = b[me], b[me == "a" and "b" or "a"]
    if won then return 300 + floor(100 * a.hp / a.max) + 5 * max(0, P.MAX_TURNS - (b.turn - 1)) end
    return floor(200 * (1 - max(0, f.hp) / f.max))
end
S.TOP = 500
-- What guildmates who were on at the same time got today: { { who, score }, ... }, best first.
function S:Heard(sender, d)
    local s = self:DB()
    local who = tostring(sender):match("^([^-]+)")
    if not (s and who and type(d) == "table" and d.d == S.Day() and type(d.s) == "number" and d.s >= 0 and d.s <= S.TOP and d.s == floor(d.s)) then return end
    s.day.board = s.day.board or {}
    if (s.day.board[who] or -1) < d.s then s.day.board[who] = d.s end
    if S.onBoard then pcall(S.onBoard) end
end
-- Today's scores reach everybody, also who was away when they were made (3.00.44). Who logs in or sets a score tells all
-- they know of today; somebody who knows more answers once, a few seconds later, unless another did by then. A player's
-- score goes out under the character that set it, whoever they are on.
local function myName() return (tostring(GuildOS.Compat.PlayerName() or ""):match("^([^-]+)")) or "You" end
local function member(n) local M = GuildOS.Marks; return not M or not M.Member or M:Member(n) ~= nil end
local function today(s)
    local out = {}
    for n, v in pairs(type(s.day.board) == "table" and s.day.board or {}) do if member(n) then out[n] = v end end
    if s.day.try > 0 and (s.day.best or 0) > 0 then out[s.day.by or myName()] = s.day.best end
    return out
end
local told, answering = {}, false
local function more(s, than) for n, v in pairs(today(s)) do if v > (than[n] or -1) then return true end end end
function S:DayTell(ask)
    local s, l = self:DB(), {}
    if not (s and GuildOS.SyncService) or (IsInGuild and not IsInGuild()) then return end
    for n, v in pairs(today(s)) do if #l < 150 then l[#l + 1] = n .. "=" .. v; told[n] = max(told[n] or -1, v) end end
    if #l > 0 or ask then pcall(GuildOS.SyncService.Publish, GuildOS.SyncService, "keepsake", "pdaily", { d = S.Day(), l = table.concat(l, ";") }, { priority = "NORMAL" }) end
end
function S:DayHeard(x)
    local s = self:DB()
    if not (s and type(x) == "table" and x.d == S.Day() and type(x.l) == "string" and #x.l < 9000) then return end
    if told.d ~= x.d then told = { d = x.d } end
    s.day.board = s.day.board or {}
    local theirs, new, mine = {}, false, s.day.by or myName()
    for n, v in x.l:gmatch("([^=;]+)=(%d+)") do
        v = tonumber(v)
        if #n <= 48 and v <= S.TOP then
            theirs[n] = v
            if n ~= mine and member(n) and v > (s.day.board[n] or -1) then s.day.board[n] = v; new = true end
        end
    end
    if answering then for n, v in pairs(theirs) do told[n] = max(told[n] or -1, v) end
    elseif more(s, theirs) then
        answering, told = true, theirs; told.d = x.d
        GuildOS.Compat.After(3 + math.random() * 9, function()
            answering = false
            local q = S:DB()
            if q and told.d == S.Day() and more(q, told) then GuildOS:SafeCall(S.DayTell, S) end
        end)
    end
    if new and S.onBoard then pcall(S.onBoard) end
end
if GuildOS.Compat and GuildOS.Compat.After then GuildOS.Compat.After(50 + math.random() * 40, function() GuildOS:SafeCall(S.DayTell, S, true) end) end
function S:Board()
    local s, out = self:DB(), {}
    local me = s.day.by or myName()
    for who, v in pairs(s.day.board or {}) do if who ~= me then out[#out + 1] = { who, v } end end
    if s.day.try > 0 then out[#out + 1] = { me, s.day.best, true } end
    table.sort(out, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[1] < y[1] end)
    return out
end

----------------------------------------------------------------------
-- Puzzles: three a week. No luck at all, and you see what they will do. Win before the turns run out.
-- Made from the week's number: every way to play it is tried out, and their health is set so that only the best one works.
----------------------------------------------------------------------
S.PUZ_TURNS = { 3, 3, 4 }
local made = {}
function S.PuzzleBattle(z)
    local m, h = z.mine, z.bot
    local b = P.NewBattle(1, m.id, m.lv, h.id, h.lv, m, h.fit, z.arena)
    z.setup(b)
    return b
end
function S:Puzzle(i)
    local key = S.Week() * 10 + i
    if made[key] then return made[key] end
    local r = dice(key * 37 + 11)
    local T = S.PUZ_TURNS[i]
    local z
    for _ = 1, 12 do
        local function one() local f = P.CleanOpt(15, r(2) == 1, P.PERKS[r(#P.PERKS)][1]); return P.ORDER[r(P.WILD)], f end
        local a, fa = one()
        local c, fc = one()
        local start, plan, ready = (r(4) - 1) * 25, {}, r(2)
        for t = 1, T do local v = r(10); plan[t] = v <= 4 and "strike" or v <= 6 and "guard" or v <= 8 and "heavy" or "strike" end
        z = { turns = T, plan = plan, arena = GuildOS.PetBattle.ARENA_ORDER[r(7)], mine = { id = a, lv = 15, alt = fa.alt, perk = fa.perk }, bot = { id = c, lv = 15, fit = fc } }
        z.hp = 99999
        z.setup = function(b) b.fixed, b.limit = true, T; b.a.charge, b.a.ready, b.b.hp = start, ready, z.hp end
        -- every way to play it
        local seq, res = {}, {}
        local function play()
            local b = S.PuzzleBattle(z)
            for t = 1, T do
                if b.over or not P.CanUse(b, "a", seq[t]) then return nil end
                P.Turn(b, seq[t], plan[t])
            end
            return z.hp - b.b.hp
        end
        local function go(t)
            if t > T then local d = play(); if d then res[#res + 1] = { d, table.concat(seq, ",") } end return end
            for _, mv in ipairs(P.MOVES) do seq[t] = mv; go(t + 1) end
        end
        go(1)
        table.sort(res, function(x, y) if x[1] ~= y[1] then return x[1] > y[1] end return x[2] < y[2] end)
        local top, ways, nxt = res[1][1], 0, nil
        for _, e in ipairs(res) do if e[1] == top then ways = ways + 1 elseif not nxt then nxt = e[1] end end
        z.hp, z.ways, z.answer = top - floor((top - (nxt or 0)) / 2), ways, res[1][2]
        -- a real puzzle: few answers, and not just the same move again and again
        local kinds, seen = 0, {}
        for mv in z.answer:gmatch("%l+") do if not seen[mv] then seen[mv] = true; kinds = kinds + 1 end end
        if ways <= 2 and kinds >= 2 and top - (nxt or 0) >= 1 then break end
    end
    made[key] = z
    return z
end
function S:PuzzleFight(i)
    local z = self:Puzzle(i)
    GuildOS.PetBattle:Solo({ kind = "puzzle", at = i, foe = "Puzzle " .. i, skill = "normal", arena = z.arena, bot = z.bot, mine = z.mine, plan = z.plan, limit = z.turns, det = 1, setup = z.setup })
end

----------------------------------------------------------------------
-- How a fight ended: gives what it is worth and says it in a few words. The battle window shows the lines.
----------------------------------------------------------------------
function S:Done(b, win)
    local m, s, out = b.mode, self:DB(), {}
    if m.kind == "story" then
        if win and m.at == s.story + 1 then
            s.story = m.at
            local xp = 20 + m.at * 10
            b.bonus = xp
            out[1] = "First time! +" .. xp .. " experience and " .. self:Treats(m.at == #S.STORY and 5 or 1)
            self:Note("story")
            if GuildOS.PetLife then GuildOS.PetLife:Write(b.mine.id, "I beat " .. m.foe .. "! " .. (m.at == #S.STORY and "The town is safe now." or "Who is next?")) end
        end
    elseif m.kind == "ladder" then
        if win and m.at == s.week.rung + 1 then
            s.week.rung = m.at; s.top = max(s.top or 0, m.at)
            self:Note("rung")
            out[1] = "Rung " .. m.at .. " of " .. S.RUNGS
            if m.at == S.RUNGS then b.bonus = 100; out[2] = "The top! +100 experience and " .. self:Treats(4) elseif m.at % 2 == 0 then out[2] = "You found " .. self:Treats(1) end
        end
    elseif m.kind == "wave" then
        if win then
            self:Note("wave")
            if m.at > (s.wave or 0) then s.wave = m.at; out[1] = "New record: " .. m.at end
            if m.at % 3 == 0 and (s.day.wave or 0) < min(9, m.at) then s.day.wave = m.at; out[#out + 1] = "You found " .. self:Treats(1) end
            self:Check()
        else out[1] = "You beat " .. (m.at - 1) .. (m.at == 2 and " opponent" or " opponents") end
    elseif m.kind == "boss" then return GuildOS.PetRank:BossHit(b)
    elseif m.kind == "daily" then
        local v = S.Score(b.b, b.me, win)
        out[1] = "Score " .. v
        if win and not s.day.won then s.day.won = true; self:Note("dailywin"); out[2] = "You found " .. self:Treats(2) end
        if v > (s.day.best or 0) then
            s.day.best, s.day.by = v, myName()
            local Y = GuildOS.SyncService
            if Y then pcall(Y.Publish, Y, "keepsake", "daily", { d = S.Day(), s = v }, { priority = "NORMAL" }) end      -- for who has an older version
            self:DayTell()
        end
    elseif m.kind == "puzzle" then
        if win and not s.week.puz[m.at] then
            s.week.puz[m.at] = true
            self:Note("puzzle")
            out[1] = "Solved! You found " .. self:Treats(m.at)
            if self:PuzzlesDone() == 3 and self:FreeCrate("p") then
                out[2] = "All three puzzles! A free Pet Crate is yours"
                say("All three puzzles of the week are solved! A free Pet Crate waits on the Puzzles page.")
            end
        elseif not win then out[1] = "Not quite. Try again as often as you like" end
    end
    return out
end

----------------------------------------------------------------------
-- Dungeon and raid bosses teach the companion a little
----------------------------------------------------------------------
S.BOSS = { party = 15, raid = 25, day = 150 }
function S:Boss(ok)
    local d, s = P:DB(), self:DB()
    if ok ~= 1 and ok ~= true or not (s and d.pal and d.own[d.pal]) then return end
    local kind
    if IsInInstance then local _, k = IsInInstance(); kind = k end
    local n = min(S.BOSS[kind == "raid" and "raid" or kind == "party" and "party" or ""] or 0, S.BOSS.day - (s.day.boss or 0))
    if n <= 0 then return end
    s.day.boss = (s.day.boss or 0) + n
    local got, before, after = P:AddXP(d.pal, n)
    if after > before then say(P:Called(d.pal) .. " watched you win and is level " .. after .. " now!") end
    return got
end
do
    local C = GuildOS.Compat
    if C and C.RegisterEvent and CreateFrame then
        local f = CreateFrame("Frame")
        C.RegisterEvent(f, "ENCOUNTER_END")
        f:SetScript("OnEvent", function(_, _, _, _, _, _, success)
            if C.IsSecret and C.IsSecret(success) then return end
            GuildOS:SafeCall(function() S:Boss(success) end)
        end)
    end
end

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("pets.solo", function()
        for i = 1, 3 do
            local z = S:Puzzle(i)
            local b, t = S.PuzzleBattle(z), 0
            for mv in z.answer:gmatch("%l+") do t = t + 1; if not b.over then P.Turn(b, mv, z.plan[t]) end end
            if b.winner ~= "a" then return false, "puzzle " .. i end
        end
        for i = 1, S.RUNGS do if not P.SPECIES[(S:Rung(i)).id] then return false, "ladder" end end
        for _, c in ipairs(S.STORY) do if not (P.SPECIES[c[3]] and (not c[8] or P.PERK_BY[c[8]])) then return false, "story " .. c[1] end end
        return true
    end)
end
