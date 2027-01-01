-- Modules/PetRank.lua: pets as a guild sport. Ranked seasons (a month each) with ranks and a reward track, the Weekly Cup, the
-- champion's belt, trophies, win streaks, the weekly guild boss everybody chips away at, who is battling right now, and how
-- each pet does in battles, for officers. The window is UI/PetArena.lua.
-- Everybody keeps their own numbers and shares them with their keepsake pins (Modules/Keepsakes.lua, `rk`), so somebody who
-- was away catches up by itself. What comes in is checked and kept inside its bounds.
local GuildOS = _G.GuildOS
local P, S = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetSolo
if not (P and S and P.RULES) then return end
local R = {}
GuildOS.PetRank = R

local floor, max, min = math.floor, math.max, math.min
local function now() return (GetServerTime and GetServerTime()) or time() end
local function say(t) if GuildOS.Print then GuildOS:Print(t) end end
local function low(n) n = type(n) == "string" and n:match("^([^-]+)") or nil; return n and n:lower() or nil end
local function me() return low(GuildOS.Compat.PlayerName()) or "" end
local function int(v, lo, hi) v = tonumber(v); if not v or v ~= v then return nil end return max(lo, min(hi, floor(v))) end
local function member(n) local M = GuildOS.Marks; return not M or not M.Member or M:Member(n) ~= nil end
local function name(n) return GuildOS.PetLife and GuildOS.PetLife.Proper(n) or n end
R.Name = name
local MONTH = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
function R.Season(t) local d = date("!*t", t or now()); return d.year * 12 + d.month - 1 end
function R.SeasonName(s) return MONTH[s % 12 + 1] .. " " .. floor(s / 12) end
function R.SeasonEnds() local d = date("!*t", now()); local y, m = d.year, d.month + 1; if m > 12 then y, m = y + 1, 1 end return time({ year = y, month = m, day = 1, hour = 0 }) - time({ year = d.year, month = d.month, day = d.day, hour = d.hour, min = d.min }) end

R.START, R.K, R.PERDAY = 1000, 28, 3
R.RANKS = { { 0, "Stray", "perks_boot" }, { 960, "Scrapper", "perks_claw" }, { 1040, "Brawler", "perks_fist" }, { 1120, "Enforcer", "perks_shield" }, { 1200, "Outlaw", "perks_bolt" }, { 1300, "Kingpin", "perks_crown" } }
function R.RankOf(p) local n = 1; for i, r in ipairs(R.RANKS) do if p >= r[1] then n = i end end return R.RANKS[n], n, R.RANKS[n + 1] end
-- Season points: a win 20, a loss 8. What each step gives.
R.TRACK = { { 40, "2 treats", 2 }, { 90, "3 treats", 3 }, { 150, "Pile of Books", "d:books" }, { 220, "4 treats", 4 }, { 300, "Candelabra", "d:candles" }, { 400, "6 treats", 6 }, { 520, "A dye", "dye" }, { 650, "Season trophy", "trophy" } }

function R:DB()
    local d = P:DB()
    if not d then return nil end
    if type(d.rank) ~= "table" then d.rank = { s = R.Season(), p = R.START, w = 0, l = 0, k = 0, pt = 0 } end
    local r = d.rank
    r.got = type(r.got) == "table" and r.got or {}
    r.board = type(r.board) == "table" and r.board or {}
    r.troph = type(r.troph) == "table" and r.troph or {}
    r.belt = type(r.belt) == "table" and r.belt or { n = 0 }
    if r.belt.h and r.belt.h ~= me() and r.belt.h == low(UnitName and UnitName("player") or nil) then r.belt.h = me() end      -- it was kept under the first name only
    r.bal = type(r.bal) == "table" and r.bal or {}
    local s, wk, dy = R.Season(), S.Week(), S.Day()
    if type(r.wk) ~= "table" then r.wk = { w = wk, p = 0 } end
    if r.wk.w ~= wk then r.old = { w = r.wk.w, p = r.wk.p }; r.wk = { w = wk, p = 0 } end
    if type(r.day) ~= "table" or r.day.d ~= dy then r.day = { d = dy, vs = {} } end
    if type(r.boss) ~= "table" or r.boss.w ~= wk then r.boss = { w = wk, d = 0, got = {} } end
    if r.boss.day ~= dy then r.boss.day, r.boss.try = dy, 0 end
    if r.s ~= s then
        if r.w + r.l > 0 then
            local rank = R.RankOf(r.p)
            self:Trophy(r, rank[2] .. ", " .. R.SeasonName(r.s))
            local top, who = r.p, me()
            for n, e in pairs(r.board) do if e.s == r.s and e.p > top then top, who = e.p, n end end
            if who == me() then self:Trophy(r, "Champion of " .. R.SeasonName(r.s)) end
            say("The pet season of " .. R.SeasonName(r.s) .. " is over. You finished as a " .. rank[2] .. "!")
        end
        r.s, r.p, r.w, r.l, r.pt, r.got = s, R.START + floor((r.p - R.START) / 2), 0, 0, 0, {}
    end
    return r
end
function R:Trophy(r, text) table.insert(r.troph, 1, { now(), text }); while #r.troph > 40 do table.remove(r.troph) end end

----------------------------------------------------------------------
-- After a battle against a guildmate. Both sides work out their own points; only the winner tells the guild.
----------------------------------------------------------------------
local STREAK = { [3] = true, [5] = true, [10] = true, [15] = true, [20] = true, [30] = true }
function R:Result(b, win, draw)
    local r, foe = self:DB(), low(b.foe)
    if not r or b.watch or b.practice or not foe or draw or b.loan then return end
    if win and b.b.turn <= 3 and b.left then return end                -- they left at once: that is no battle
    local n = r.day.vs[foe] or 0
    if n >= R.PERDAY then b.rank = "Not ranked: you two played " .. R.PERDAY .. " times today"; return end
    r.day.vs[foe] = n + 1
    local theirs = r.board[foe] and r.board[foe].s == r.s and r.board[foe].p or R.START
    local was = R.RankOf(r.p)
    local d = floor(R.K * ((win and 1 or 0) - 1 / (1 + 10 ^ ((theirs - r.p) / 400))) + 0.5)
    if win and d < 1 then d = 1 end
    r.p = max(100, min(3000, r.p + d))
    if win then r.w, r.k = r.w + 1, r.k + 1; r.best = max(r.best or 0, r.k) else r.l, r.k = r.l + 1, 0 end
    if n == 0 then r.wk.p = r.wk.p + (win and 3 or 1) end
    local is = R.RankOf(r.p)
    b.rank = (d >= 0 and "+" or "") .. d .. " rank points" .. (is ~= was and (". You are " .. (is[1] > was[1] and "now a " or "back to ") .. is[2] .. "!") or "")
    self:Points(r, win and 20 or 8)
    local take = win and (r.belt.h == foe or not r.belt.h or now() - (r.belt.t or 0) > 14 * 86400 or not member(r.belt.h))
    if take and r.belt.h ~= me() then
        r.belt = { h = me(), n = (r.belt.n or 0) + 1, t = now() }
        self:Trophy(r, "Took the champion's belt from " .. name(foe))
        b.belt = true
    elseif win and r.belt.h == me() then r.belt.t = now() end
    if win then
        local x = { w = P.Base(b.mine.id), l = b.his.id, lo = foe, st = STREAK[r.k] and r.k or nil, bn = b.belt and r.belt.n or nil }
        self:Tally(r, x)
        if GuildOS.SyncService then pcall(GuildOS.SyncService.Publish, GuildOS.SyncService, "keepsake", "pres", x, { priority = "NORMAL" }) end
    elseif r.belt.h == me() then r.belt = { h = foe, n = (r.belt.n or 0) + 1, t = now() } end
    if GuildOS.PetNews then GuildOS.PetNews:Changed() end
end
-- Beating the Matriarch's phoenix, one on one: a trophy the first time, and the title that goes with it (Modules/PetSolo.lua, S.ACH).
function R:Trial(b, win)
    if not win or b.practice or b.watch or b.loan or b.left or (b.n or 1) > 1 or b.his.id ~= "phoenix" or not P.IsMatriarch(b.foe) then return end
    local r, s = self:DB(), S:DB()
    if r and s and (s.n.trial or 0) == 0 then self:Trophy(r, "Passed the Matriarch's Trial") end
    S:Note("trial"); b.trial = true
end
function R:Points(r, n)
    r.pt = r.pt + n
    for i, t in ipairs(R.TRACK) do
        if r.pt >= t[1] and not r.got[i] then
            r.got[i] = true
            local g, d = t[3], P:DB()
            if type(g) == "number" then S:Treats(g)
            elseif g == "trophy" then self:Trophy(r, "Season veteran, " .. R.SeasonName(r.s)); S:Treats(5)
            else
                d.gifts = type(d.gifts) == "table" and d.gifts or {}
                if g == "dye" then g = nil; for _, k in ipairs(P.DYES) do if not g and not P:HasWear("c:" .. k) then g = "c:" .. k end end end
                if g and not P:HasWear(g) then d.gifts[g] = true else S:Treats(4) end
            end
            say("Pet season reward " .. i .. " of " .. #R.TRACK .. ": |cffffd070" .. t[2] .. "|r!")
        end
    end
end
local gifted = P.Gifted
function P:Gifted(key) local d = self:DB(); return gifted(self, key) or d and type(d.gifts) == "table" and d.gifts[key] or false end

-- How often each pet wins, this month, for the officers' report.
function R:Tally(r, x)
    local s = R.Season()
    if r.bal.s ~= s then r.bal = { s = s, last = r.bal.s and { s = r.bal.s, m = r.bal.m } or nil, m = {} } end
    if x.w == x.l then return end
    for id, k in pairs({ [x.w] = "w", [x.l] = "l" }) do local e = r.bal.m[id] or { w = 0, l = 0 }; e[k] = e[k] + 1; r.bal.m[id] = e end
end

----------------------------------------------------------------------
-- What travels, and what comes in
----------------------------------------------------------------------
function R:Mine()
    local r = self:DB()
    if not r or (r.w + r.l == 0 and r.boss.d == 0 and not r.belt.h and not r.old) then return nil end
    return { s = r.s, p = r.p, w = r.w, l = r.l, k = r.k, wk = r.wk.w, wp = r.wk.p, ow = r.old and r.old.w, op = r.old and r.old.p, bw = r.boss.w, bd = r.boss.d, bh = r.belt.h, bn = r.belt.n, bt = r.belt.t }
end
local function belt(r, h, n, t)
    h, n, t = type(h) == "string" and #h <= 40 and h:lower() or nil, int(n, 1, 100000), int(t, 0, now() + 300)
    if h and n and n > (r.belt.n or 0) and n <= (r.belt.n or 0) + 500 and member(h) then r.belt = { h = h, n = n, t = t or now() }; return true end
end
function R:Heard(act, sender, x)
    local r, who = self:DB(), low(sender)
    if not (r and who and who ~= me() and type(x) == "table") then return end
    if act == "pins" then
        r.board[who] = { s = int(x.s, 0, 99999) or 0, p = int(x.p, 100, 3000) or R.START, w = int(x.w, 0, 9999) or 0, l = int(x.l, 0, 9999) or 0, k = int(x.k, 0, 999) or 0, wk = int(x.wk, 0, 99999) or 0, wp = int(x.wp, 0, 999) or 0,
            ow = int(x.ow, 0, 99999), op = int(x.op, 0, 999), bw = int(x.bw, 0, 99999), bd = int(x.bd, 0, R.BOSS_CAP), at = now() }
        belt(r, x.bh, x.bn, x.bt)
        local e = r.board[who]
        if e.bw == r.boss.w and (e.bd or 0) > 0 then self:BossKnow(r, who, e.bd) end
    elseif act == "pres" then
        if not (P.SPECIES[x.w] and P.SPECIES[x.l]) then return end
        self:Tally(r, x)
        if r.live then r.live[who] = nil; if low(x.lo) then r.live[low(x.lo)] = nil end end
        local quiet = P.Off("petNoEvoNews")
        if x.bn and belt(r, who, x.bn, now()) and not quiet then say(name(who) .. " took the pet champion's belt from " .. name(low(x.lo) or "?") .. "!") end
        if x.l == "phoenix" and low(x.lo) and P.IsMatriarch(x.lo) and not quiet then say("|cffffd070" .. name(who) .. " beat the Matriarch's phoenix!|r") end
        if STREAK[x.st] and not quiet then say(name(who) .. " is on a " .. x.st .. " win streak in pet battles! Who can stop them?") end
    elseif act == "plive" then
        if type(x.id) ~= "string" or not x.id:match("^%x+$") or #x.id > 12 then return end
        r.live = type(r.live) == "table" and r.live or {}
        r.live[who] = { id = x.id, foe = low(x.f) or "?", at = now(), r = tonumber(x.r) or 5 }
        if low(x.f) and GuildOS.PetNews and GuildOS.PetNews.HeardFight and tonumber(x.r) == P.RULES then GuildOS.PetNews:HeardFight(name(who), name(low(x.f)), x.id, P.SPECIES[x.p] and x.p or nil) end
    end
    if R.onNews then pcall(R.onNews) end
end
function R:Live(id, foe, pet) if GuildOS.SyncService then pcall(GuildOS.SyncService.Publish, GuildOS.SyncService, "keepsake", "plive", { id = id, f = low(foe), p = P.Base(pet), r = P.RULES }, { priority = "NORMAL" }) end end
-- It is over: off everybody's list at once (3.00.32). Said once, by the one who announced it.
function R:Off(s) if not s.offAir then s.offAir = true; if GuildOS.SyncService then pcall(GuildOS.SyncService.Publish, GuildOS.SyncService, "keepsake", "pover", { id = s.id }, { priority = "NORMAL" }) end end end
function R:Ended(who, id)
    local r, w = self:DB(), low(who)
    if r and w and r.live and r.live[w] and r.live[w].id == id then r.live[w] = nil; if R.onNews then pcall(R.onNews) end end
end
function R:LiveNow()
    local r, out = self:DB(), {}
    for who, e in pairs(r.live or {}) do if now() - e.at < 600 then out[#out + 1] = { who = who, foe = e.foe, id = e.id, at = e.at, r = e.r } else r.live[who] = nil end end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

-- This season, best first: { { who, points, wins, losses, streak, mine }, ... }
function R:Board()
    local r, out = self:DB(), {}
    if r.w + r.l > 0 then out[1] = { me(), r.p, r.w, r.l, r.k, true } end
    for n, e in pairs(r.board) do if e.s == r.s and e.w + e.l > 0 and n ~= me() and member(n) then out[#out + 1] = { n, e.p, e.w, e.l, e.k } end end
    table.sort(out, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    return out
end
-- A week of the cup: 3 points for a win, 1 for a loss, once a day against each guildmate.
function R:Cup(week)
    local r, out = self:DB(), {}
    local function add(n, wk, p, ow, op, mine) local v = wk == week and p or ow == week and op or 0; if v and v > 0 then out[#out + 1] = { n, v, mine } end end
    add(me(), r.wk.w, r.wk.p, r.old and r.old.w, r.old and r.old.p, true)
    for n, e in pairs(r.board) do if n ~= me() and member(n) then add(n, e.wk, e.wp, e.ow, e.op) end end
    table.sort(out, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    return out
end
-- Last week's winner; my own trophy for it, once, a day into the new week, when everybody had time to be heard.
function R:CupWinner()
    local r = self:DB()
    local w = S.Week() - 1
    local t = self:Cup(w)[1]
    if t and t[3] and r.cupGot ~= w and (now() + 3 * 86400) % 604800 > 86400 then r.cupGot = w; self:Trophy(r, "Winner of the Weekly Cup"); S:Treats(5); say("You won last week's Pet Cup! A trophy and five treats are yours.") end
    return t
end

----------------------------------------------------------------------
-- The guild boss: one a week, with the health of a whole guild's effort
----------------------------------------------------------------------
R.BOSS_HP, R.BOSS_CAP, R.BOSS_TRIES, R.BOSS_TURNS = 15000, 12000, 3, 10
R.BOSSES = { { "Old Mossback", "turtle", "This hill was here before your guild was.", "clearing", {} }, { "The Hollow Bat", "bat", "I smell candy. And fear.", "grave", { h = "pumpkin" } }, { "Goldmaw", "drake", "All of it is mine. ALL of it.", "vault", { h = "crown" } }, { "Emberking", "beetle", "You are standing in my oven.", "forge", { h = "knight" } },
    { "Grandfather Frost-Tooth", "wolf", "The cold remembers every one of you.", "snow", { h = "winter" } }, { "Stormmother", "gryphon", "Come closer. The sky is hungry.", "canyon", {} }, { "Admiral Croak", "toad", "Ribbit, you landlubbers.", "deck", { f = "patch" } }, { "The Bramble Lord", "hog", "Mind the thorns. Or do not.", "clearing", { h = "flowers" } } }
R.STEPS = { { 0.25, 2 }, { 0.50, 2 }, { 0.75, 3 }, { 1, 5 } }
-- From the week after 3.00.33 the Dreadfire Dragon is one of them, and it is the first to come.
R.NEW_FROM = 2975
R.DREAD = { "Dreadfire", "whelp", "You brought snacks. How kind. YOU are the snacks.", "forge", {} }
function R:Boss(week)
    local w, n = week or S.Week(), #R.BOSSES
    if w < R.NEW_FROM then return R.BOSSES[w % n + 1] end
    local i = (w - R.NEW_FROM) % (n + 1)
    return i == 0 and R.DREAD or R.BOSSES[i]
end
-- Everybody's damage this week, by character: what each told us, and what others know of them (r.boss.all). It only ever goes up.
-- The most there can be by now: three tries a day at the boss's whole health.
local function most() return min(R.BOSS_CAP, (floor((now() + 3 * 86400) % 604800 / 86400) + 2) * R.BOSS_TRIES * 1400) end
function R:BossKnow(r, who, d)
    r.boss.all = type(r.boss.all) == "table" and r.boss.all or {}
    d = int(d, 0, R.BOSS_CAP)
    if not (who and d) or d <= 0 or d > most() or who == me() or d <= (r.boss.all[who] or 0) or not member(who) then return false end
    r.boss.all[who] = d
    return true
end
local function known(r)
    local out = {}
    for n, e in pairs(r.board) do if e.bw == r.boss.w and (e.bd or 0) > 0 and n ~= me() then out[n] = e.bd end end
    for n, d in pairs(type(r.boss.all) == "table" and r.boss.all or {}) do if n ~= me() then out[n] = max(out[n] or 0, d) end end
    if r.boss.d > 0 then out[me()] = r.boss.d end
    return out
end
-- One player's characters share one game's record and each of them tells it: they count once.
local fams, famAt
local function family(n)
    local M = GuildOS.Marks
    if not (M and M.Fam) then return n end
    if not fams or now() - famAt > 30 then
        fams, famAt = {}, now()
        for alt in pairs(GuildOS.db and GuildOS.db.altLinks or {}) do local s = type(alt) == "string" and alt:match("^([^-]+)"); if s then fams[s:lower()] = M:Fam(s) end end
    end
    return fams[n] or n
end
function R:BossDone()
    local r = self:DB()
    local by, sum, who = {}, 0, 0
    for n, d in pairs(known(r)) do if n == me() or member(n) then local f = family(n); by[f] = max(by[f] or 0, d) end end
    for _, d in pairs(by) do sum, who = sum + d, who + 1 end
    return min(R.BOSS_HP, sum), who
end
-- So that everybody sees the same health, also of hits made while they were away (3.00.42): whoever logs in or hits the boss
-- tells all they know of this week. Somebody who knows more answers once, a few seconds later, unless another did by then.
local heard, answering = {}, false
function R:BossTell()
    local r, l = self:DB(), {}
    if not r or not GuildOS.SyncService or (IsInGuild and not IsInGuild()) then return end
    for n, d in pairs(known(r)) do if #l < 150 and (n == me() or member(n)) then l[#l + 1] = n .. "=" .. d; heard[n] = max(heard[n] or 0, d) end end
    if #l > 0 or not self.bossAsked then self.bossAsked = true; pcall(GuildOS.SyncService.Publish, GuildOS.SyncService, "keepsake", "pboss", { w = r.boss.w, l = table.concat(l, ";") }, { priority = "NORMAL" }) end
end
local function more(r, than) for n, d in pairs(known(r)) do if d > (than[n] or 0) and (n == me() or member(n)) then return true end end end
function R:BossHeard(x)
    local r = self:DB()
    if not (r and type(x) == "table" and x.w == r.boss.w and type(x.l) == "string" and #x.l < 9000) then return end
    if heard.w ~= x.w then heard = { w = x.w } end
    local theirs, new = {}, false
    for n, d in x.l:gmatch("([^=;]+)=(%d+)") do
        d = tonumber(d)
        if #n <= 48 and d <= most() then theirs[n] = d; if self:BossKnow(r, n, d) then new = true end end
    end
    if answering then for n, d in pairs(theirs) do heard[n] = max(heard[n] or 0, d) end
    elseif more(r, theirs) then
        answering, heard = true, theirs; heard.w = x.w
        GuildOS.Compat.After(3 + math.random() * 9, function()
            answering = false
            local q = self:DB()
            if q and q.boss.w == heard.w and more(q, heard) then self:BossTell() end
        end)
    end
    if new then self:BossGifts(); self:BossPool(); if R.onNews then pcall(R.onNews) end end
end
-- The health the guild has left to take, for the bar over the boss in a fight.
function R:BossPool()
    local s = GuildOS.PetBattle and GuildOS.PetBattle.s
    if s and s.mode and s.mode.kind == "boss" and s.phase ~= "over" then s.mode.pool = R.BOSS_HP - (self:BossDone()) end
end
function R:BossGifts()
    local r = self:DB()
    if r.boss.d <= 0 then return end
    local done = self:BossDone() / R.BOSS_HP
    for i, s in ipairs(R.STEPS) do
        if done >= s[1] and not r.boss.got[i] then
            r.boss.got[i] = true
            say("The guild boss is " .. (s[1] == 1 and "beaten!" or "down to " .. floor(100 - s[1] * 100) .. "%!") .. " You get " .. S:Treats(s[2]) .. ".")
            if s[1] == 1 then self:Trophy(r, "Helped to beat " .. self:Boss()[1]) end
        end
    end
end
function R:BossFight()
    local r, b = self:DB(), self:Boss()
    if r.boss.try >= R.BOSS_TRIES then return end
    GuildOS.PetBattle:Solo({ kind = "boss", pool = R.BOSS_HP - (self:BossDone()), foe = b[1], line = b[3], skill = "normal", arena = b[4], turns = R.BOSS_TURNS, bot = { id = b[2], lv = 30, name = b[1], hpk = 9, w = b[5], fit = P.CleanOpt(30, true, "claw") },
        setup = function(x) x.limit, x.race = R.BOSS_TURNS, true end })
end
-- Called when the fight is over; the try counts from here, so a crash costs nothing.
function R:BossHit(b)
    local r = self:DB()
    local d = max(0, b.b.b.max - b.b.b.hp)
    r.boss.try = r.boss.try + 1
    r.boss.d = min(R.BOSS_CAP, r.boss.d + d)
    self:BossGifts()
    if GuildOS.PetNews then GuildOS.PetNews:Changed() end
    GuildOS.Compat.After(1, function() GuildOS:SafeCall(R.BossTell, R) end)
    return { d .. " damage for the guild", (R.BOSS_TRIES - r.boss.try) .. " tries left today" }
end
if GuildOS.Compat and GuildOS.Compat.After then GuildOS.Compat.After(40 + math.random() * 30, function() GuildOS:SafeCall(R.BossTell, R) end) end
if GuildOS.Compat and GuildOS.Compat.After then GuildOS.Compat.After(140, function() GuildOS:SafeCall(function() R:CupWinner(); R:BossGifts() end) end) end

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("pets.rank", function()
        if R.RankOf(1000)[2] ~= "Scrapper" or R.RankOf(1300)[2] ~= "Kingpin" or R.RankOf(100)[2] ~= "Stray" then return false, "ranks" end
        if R.SeasonName(R.Season(1798675200)) ~= "December 2026" then return false, "season" end
        for i = 0, 8 do local b = R:Boss(R.NEW_FROM + i) if not (P.SPECIES[b[2]] and GuildOS.PetBattle and GuildOS.PetBattle.ARENAS[b[4]]) then return false, b[1] end end
        return true
    end)
end
