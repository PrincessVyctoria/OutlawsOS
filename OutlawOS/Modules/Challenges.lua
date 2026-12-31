-- Challenges (2.11.00): 10 daily, 5 weekly and 3 monthly challenges, and one for the whole guild each week.
-- The set for a period is drawn from a fixed pool by a seed made from the period itself, so every member sees the same ones and
-- every client can check a claim. Progress is counted from the shared Marks ledger (and from my own dungeon journal), nothing
-- new is sent while you play. A finished challenge pays by itself: one ledger claim per period, with the finished ids in it.
local GuildOS = _G.GuildOS
local C = {}
GuildOS.Challenges = C

local DAY, WEEK = 86400, 7 * 86400
local floor = math.floor

C.FROM = 1797552000            -- Fri 18 Dec 2026 00:00 UTC: the first challenges. Earlier time never counts.
C.BOARD_FROM = 1797811200      -- Mon 21 Dec 2026: Bounty Board crates (and so board challenges) start

-- What each period pays: Marks for every challenge, and a crate tier (2 Fine, 3 Gilded) for the weekly and monthly ones.
C.PAY = {
    d = { marks = 10, label = "day" },
    w = { marks = 50, tier = 2, label = "week" },
    m = { marks = 150, tier = 3, label = "month" },
}
C.COUNT = { d = 10, w = 5, m = 3 }
-- Harder challenges pay more: each pool challenge has a difficulty from 1 (easy) to 5 (hard), and the Marks run from the first
-- number to the second across those five steps: dailies 10 to 50, weeklies 50 to 100, monthlies 150 to 300.
C.RANGE = { d = { 10, 50 }, w = { 50, 100 }, m = { 150, 300 } }
C.DIFF = { [1] = 2, [2] = 1, [3] = 2, [4] = 2, [5] = 1, [6] = 1, [7] = 2, [8] = 3, [9] = 4, [10] = 4, [11] = 3, [12] = 5, [13] = 2, [14] = 3, [15] = 3 }
C.PAY2_FROM = 1797563400          -- 17 Dec 22:10 ET: from here the Marks follow difficulty; earlier claims keep the flat pay (10 / 50 / 150)
function C:PayFor(per, id)
    local r = self.RANGE[per]
    if not r then return 0 end
    local d = self.DIFF[tonumber(id) or 0] or 3
    return math.floor((r[1] + (r[2] - r[1]) * (d - 1) / 4) / 5 + 0.5) * 5
end
-- Re-rolling: swap one unfinished challenge for a fresh one. Up to 3 a period; the first is free.
C.REROLL = { d = { 0, 10, 25 }, w = { 0, 25, 60 }, m = { 0, 50, 120 } }
C.NAMES = { d = "Daily", w = "Weekly", m = "Monthly", g = "Guild" }
-- The guild challenge: everyone who helped gets a Kingpin crate when it is done, and the top three helpers a Gilded crate on top.
C.GUILD_PAY = { c = { tier = 5, text = "a Kingpin crate" }, t = { tier = 3, text = "a Gilded crate" } }

-- The pool. The ids never change (a claim names them). goals = { day, week, month }; a missing goal means it is not drawn for that period.
C.POOL = {
    [1]  = { m = "earn",    text = "Earn %d Marks",                              g = { 40, 250, 900 } },
    [2]  = { m = "crates",  text = "Open %d crate%s",                            g = { 1, 5, 16 } },
    [3]  = { m = "buys",    text = "Buy %d thing%s in the Shop",                 g = { 1, 3, 8 } },
    [4]  = { m = "spent",   text = "Spend %d Marks in the Shop",                 g = { 60, 400, 1500 } },
    [5]  = { m = "spins",   text = "Spin the Lucky Draw %d time%s",              g = { 1, 8, 25 } },
    [6]  = { m = "gifts",   text = "Gift Marks to a guildmate %d time%s",        g = { 1, 3, 8 } },
    [7]  = { m = "days",    text = "Claim your daily Marks on %d days",          g = { nil, 5, 20 } },
    [8]  = { m = "dung",    text = "Clear %d dungeon%s",                         g = { 1, 5, 16 } },
    [9]  = { m = "dung3",   text = "Clear %d dungeon%s with 3 or more Outlaws",  g = { 1, 3, 10 } },
    [10] = { m = "full",    text = "Full-clear %d dungeon%s",                    g = { 1, 4, 12 } },
    [11] = { m = "bosses",  text = "Defeat %d dungeon bosses",                   g = { 4, 25, 80 } },
    [12] = { m = "board",   text = "Clear %d Bounty Board dungeon%s",            g = { 1, 3, 8 }, board = true },
    [13] = { m = "crates2", text = "Open %d Fine crate%s or better",             g = { 1, 3, 10 } },
    [14] = { m = "shards",  text = "Spend Shards on %d item%s",                  g = { 1, 2, 5 } },
    [15] = { m = "cgift",   text = "Gift a crate to a guildmate (%d time%s)",    g = { nil, 1, 3 } },
}
C.GPOOL = {
    [1] = { m = "crates", text = "Open %d crates together",                goal = 150 },
    [2] = { m = "board",  text = "Clear %d Bounty Board dungeons together", goal = 100, board = true },
    [3] = { m = "spent",  text = "Spend %d Marks in the Shop together",    goal = 5000 },
    [4] = { m = "days",   text = "Claim the daily Marks %d times together", goal = 150 },
    [5] = { m = "spins",  text = "Spin the Lucky Draw %d times together",  goal = 100 },
    [6] = { m = "gifts",  text = "Gift Marks to each other %d times",      goal = 50 },
}
local PIDX = { d = 1, w = 2, m = 3 }

----------------------------------------------------------------------
-- Time: the day and the week are the Marks day and week (they turn at 7 PM Eastern in winter); the month is the UTC calendar month.
----------------------------------------------------------------------
local function dfc(y, m, d)          -- days since 1970-01-01 of a calendar date (UTC)
    if m <= 2 then y = y - 1 end
    local era = floor(y / 400)
    local yoe = y - era * 400
    local doy = floor((153 * (m + (m > 2 and -3 or 9)) + 2) / 5) + d - 1
    local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end
local function now() return (GetServerTime and GetServerTime()) or time() end

function C:Key(per, t)
    t = t or now()
    if per == "d" then return floor(t / DAY)
    elseif per == "w" then return floor((t + 3 * DAY) / WEEK)
    else local y, mo = tonumber(date("!%Y", t)), tonumber(date("!%m", t)); return y * 100 + mo end
end
-- Start and end of a period.
function C:Bounds(per, key)
    if per == "d" then return key * DAY, (key + 1) * DAY
    elseif per == "w" then return key * WEEK - 3 * DAY, key * WEEK - 3 * DAY + WEEK
    else
        local y, mo = floor(key / 100), key % 100
        local ny, nm = y, mo + 1
        if nm > 12 then ny, nm = y + 1, 1 end
        return dfc(y, mo, 1) * DAY, dfc(ny, nm, 1) * DAY
    end
end
function C:Left(per) local _, e = self:Bounds(per, self:Key(per)); return math.max(0, e - now()) end

----------------------------------------------------------------------
-- The draw
----------------------------------------------------------------------
local function rng(seed)
    local x = (seed % 2147483646) + 1
    return function(n)
        x = (x * 48271) % 2147483647
        return (x % n) + 1
    end
end
local cache = {}
-- The ids drawn for a period: a list of pool ids, in the order shown.
function C:Set(per, key)
    local ck = per .. key
    if cache[ck] then return cache[ck] end
    local from, to = self:Bounds(per, key)
    local ids = {}
    if per == "g" then
        for id, g in ipairs(self.GPOOL) do if not g.board or to > self.BOARD_FROM + DAY then ids[#ids + 1] = id end end
        local r = rng(key * 7919 + 77)
        local pick = ids[r(#ids)]
        cache[ck] = { pick }
        return cache[ck]
    end
    local pi = PIDX[per]
    for id = 1, #self.POOL do
        local p = self.POOL[id]
        if p.g[pi] and (not p.board or to > self.BOARD_FROM) then ids[#ids + 1] = id end
    end
    local r = rng(key * 104729 + pi * 131 + 12345)
    for i = #ids, 2, -1 do local j = r(i); ids[i], ids[j] = ids[j], ids[i] end
    local out = {}
    for i = 1, math.min(self.COUNT[per], #ids) do out[i] = ids[i] end
    cache[ck] = out
    local sp = {}
    for i = #out + 1, #ids do sp[#sp + 1] = ids[i] end
    cache[ck .. "s"] = sp
    return out
end
-- The challenges as they stand once re-rolls are counted (a = that family's ledger state). Returns the list and the re-rolls used.
function C:Eff(per, key, a)
    local base = self:Set(per, key)
    local out = {}
    for i, id in ipairs(base) do out[i] = id end
    local rolls = a and a.chRolls and a.chRolls[per .. key] or {}
    for _, r in ipairs(rolls) do
        for i, id in ipairs(out) do if id == r.old then out[i] = r.new end end
    end
    return out, #rolls
end
function C:RerollCost(per, used) local t = self.REROLL[per]; return t and t[used + 1] end
-- How many re-rolls this period can ever have: 3, or fewer if the pool has no fresh challenge left.
function C:RerollMax(per, key)
    self:Set(per, key)
    local sp = cache[per .. key .. "s"] or {}
    return math.min(3, #sp)
end
function C:Goal(per, id)
    if per == "g" then return self.GPOOL[id] and self.GPOOL[id].goal end
    local p = self.POOL[id]
    return p and p.g[PIDX[per]]
end
function C:Text(per, id)
    local goal = self:Goal(per, id)
    local p = (per == "g") and self.GPOOL[id] or self.POOL[id]
    if not p then return "?" end
    local s = goal == 1 and "" or "s"
    local ok, out = pcall(string.format, p.text, goal, s)
    return ok and out or p.text
end
-- What a finished challenge pays, as text.
function C:RewardText(per, id)
    local p = self.PAY[per]
    if not p then return "" end
    local parts = { id and ("+" .. self:PayFor(per, id) .. " Marks") or ("+" .. self.RANGE[per][1] .. " to " .. self.RANGE[per][2] .. " Marks") }
    if p.tier then parts[#parts + 1] = "a " .. (GuildOS.Marks.CRATES[p.tier] and GuildOS.Marks.CRATES[p.tier].name or "crate") end
    return table.concat(parts, " and ")
end

----------------------------------------------------------------------
-- Counting
----------------------------------------------------------------------
local BUYKIND = { keep = true, opt = true, frame = true, pass = true }
local function famOfName(n)
    local M = GuildOS.Marks
    local nm = tostring(n or ""):match("^([^%-]+)")
    return nm and M:Fam(nm) or nil
end

-- One member's numbers over [from, to): every metric at once.
function C:Tally(fam, from, to)
    local M = GuildOS.Marks
    local t = { earn = 0, crates = 0, crates2 = 0, buys = 0, spent = 0, spins = 0, gifts = 0, days = 0, shards = 0, cgift = 0, board = 0, dung = 0, dung3 = 0, full = 0, bosses = 0 }
    local a = M:Calc().fam[fam]
    if a then
        for _, e in ipairs(a.history or {}) do
            local at = e.at or 0
            if at >= from and at < to then
                if e.k == "claim" then
                    local c = tostring(e.c or "")
                    if not c:find("^ch") then t.earn = t.earn + (e.amt or 0) end
                    if c == "spin" or c == "spinx" then t.spins = t.spins + 1
                    elseif c == "day" then t.days = t.days + 1
                    elseif c == "bbc" then t.board = t.board + 1 end
                elseif e.k == "buy" then
                    if (e.amt or 0) > 0 then t.spent = t.spent + e.amt end
                    if BUYKIND[e.it or ""] then t.buys = t.buys + 1
                    elseif e.it == "spick" then t.shards = t.shards + 1 end
                elseif e.k == "gift" then
                    if not e.al and not e.gm and (e.amt or 0) >= 1 then t.gifts = t.gifts + 1 end
                elseif e.k == "cgift" then t.cgift = t.cgift + 1
                end
            end
        end
        for _, c in ipairs(a.crates or {}) do
            if c.at >= from and c.at < to then t.crates = t.crates + 1; if (c.tier or 1) >= 2 then t.crates2 = t.crates2 + 1 end end
        end
    end
    return t
end

-- What I did in the game (my own journal): dungeon clears.
function C:Journal(fam, from, to)
    local out = { dung = 0, dung3 = 0, full = 0, bosses = 0 }
    local ents = GuildOS.db and GuildOS.db.journal and GuildOS.db.journal.entries or {}
    for _, e in ipairs(ents) do
        local at = e.at or 0
        if e.type == "dungeon.clear" and at >= from and at < to and type(e.data) == "table" and famOfName(e.subjectKey) == fam then
            out.dung = out.dung + 1
            if (e.data.outlaws or 0) >= 3 then out.dung3 = out.dung3 + 1 end
            if e.data.fullClear then out.full = out.full + 1 end
            out.bosses = out.bosses + (tonumber(e.data.bosses) or 0)
        end
    end
    return out
end

-- Progress on each drawn id for one period: { [id] = number }.
function C:Progress(per, key, fam)
    local M = GuildOS.Marks
    fam = fam or M:MyFam()
    local fa = fam and M:Calc().fam[fam]
    local out = {}
    if not fam then return out end
    local from, to = self:Bounds(per, key)
    from = math.max(from, self.FROM)
    local t = self:Tally(fam, from, to)
    local j = self:Journal(fam, from, to)
    for k, v in pairs(j) do t[k] = v end
    for _, id in ipairs((self:Eff(per, key, fa))) do
        local p = self.POOL[id]
        out[id] = p and t[p.m] or 0
    end
    return out
end

-- The guild's challenge: the total, my part, and the top helpers. Everything comes from the shared ledger.
function C:GuildState(key)
    local M = GuildOS.Marks
    key = key or self:Key("w")
    local id = self:Set("g", key)[1]
    local g = self.GPOOL[id]
    local from, to = self:Bounds("w", key)
    from = math.max(from, self.FROM)
    local rows, total = {}, 0
    local me = M:MyFam()
    for fam in pairs(M:Calc().fam) do
        if not tostring(fam):find("^vyctoria") then
            local n = self:Tally(fam, from, to)[g.m] or 0
            if n > 0 then rows[#rows + 1] = { fam = fam, n = n }; total = total + n end
        end
    end
    table.sort(rows, function(x, y) if x.n ~= y.n then return x.n > y.n end return x.fam < y.fam end)
    local mine, rank = 0, nil
    for i, r in ipairs(rows) do if r.fam == me then mine, rank = r.n, i end end
    return { id = id, key = key, goal = g.goal, total = total, mine = mine, rank = rank, rows = rows, met = total >= g.goal,
        text = self:Text("g", id), over = now() >= to }
end

----------------------------------------------------------------------
-- Claims (the Calc in Marks.lua calls this for every "chd", "chw", "chm" and "chg" entry)
----------------------------------------------------------------------
function C:ValidClaim(e, a, w, f)
    local c = tostring(e.c or "")
    local per = c:match("^ch(%a)$")
    if not per or not (per == "d" or per == "w" or per == "m" or per == "g") then return false end
    if (e.at or 0) < self.FROM then return false end
    local key, list = tostring(e.arg or ""):match("^(%d+):([%w,]+)$")
    key = tonumber(key)
    if not key then return false end
    local M = GuildOS.Marks
    a.chDone = a.chDone or {}
    local ids, seen, sum, gifts = {}, {}, 0, {}
    for id in list:gmatch("[^,]+") do
        if seen[id] then return false end
        seen[id] = true
        ids[#ids + 1] = id
    end
    if #ids == 0 or #ids > 12 then return false end
    if per == "g" then
        local cur = self:Key("w", e.at)
        if not (key == cur or key == cur - 1) then return false end
        if e.amt ~= 0 then return false end
        local gid = self:Set("g", key)[1]
        if not gid then return false end
        for _, id in ipairs(ids) do
            local pay = self.GUILD_PAY[id]
            if not pay or a.chDone["g" .. key .. id] then return false end
            if id == "t" and not (key == cur - 1) then return false end        -- the top helpers are known when the week is over
            gifts[#gifts + 1] = { id = id, tier = pay.tier }
        end
        for _, g in ipairs(gifts) do
            a.chDone["g" .. key .. g.id] = true
            a.bbc = a.bbc or {}
            local gk = "ch:g:" .. key .. ":" .. g.id
            a.bbc[gk] = { key = gk, from = "the guild challenge", tier = g.tier, at = e.at,
                note = (g.id == "t") and "One of the top three helpers on last week's guild challenge. Well done!" or "The guild finished its challenge together. Thank you for helping!" }
        end
        return true
    end
    if key ~= self:Key(per, e.at) then return false end
    local set, inSet = self:Eff(per, key, a), {}
    for _, id in ipairs(set) do inSet[tostring(id)] = true end
    local pay = self.PAY[per]
    local flat = 0
    for _, id in ipairs(ids) do
        if not inSet[id] or a.chDone[per .. key .. id] then return false end
        sum = sum + self:PayFor(per, id)
        flat = flat + pay.marks
    end
    if not (e.amt == sum or (e.at < self.PAY2_FROM and e.amt == flat)) then return false end
    for _, id in ipairs(ids) do
        a.chDone[per .. key .. id] = true
        if pay.tier then
            a.bbc = a.bbc or {}
            local gk = "ch:" .. per .. ":" .. key .. ":" .. id
            a.bbc[gk] = { key = gk, from = "a " .. pay.label .. "ly challenge", tier = pay.tier, at = e.at,
                note = "You finished " .. self:Text(per, tonumber(id)) .. "." }
        end
    end
    return true
end

-- A re-roll entry (kind "chroll", c = d/w/m, arg = "<key>:<old id>", amt = the cost). Used by the Calc in Marks.lua.
function C:ValidReroll(e, a)
    local per = tostring(e.c or "")
    if not (per == "d" or per == "w" or per == "m") then return false end
    if (e.at or 0) < self.FROM then return false end
    local key, old = tostring(e.arg or ""):match("^(%d+):(%d+)$")
    key, old = tonumber(key), tonumber(old)
    if not key or key ~= self:Key(per, e.at) then return false end
    a.chRolls = a.chRolls or {}
    a.chDone = a.chDone or {}
    local rolls = a.chRolls[per .. key] or {}
    local n = #rolls
    if n >= 3 or e.amt ~= self:RerollCost(per, n) then return false end
    local sp = (self:Set(per, key) and cache[per .. key .. "s"]) or {}
    local new = sp[n + 1]
    if not new then return false end
    local inSet = false
    for _, id in ipairs((self:Eff(per, key, a))) do if id == old then inSet = true end end
    if not inSet or a.chDone[per .. key .. old] then return false end
    rolls[#rolls + 1] = { old = old, new = new }
    a.chRolls[per .. key] = rolls
    return true
end
-- Re-roll one of my challenges now. Returns ok, message.
function C:Reroll(per, id)
    local M = GuildOS.Marks
    local f = M:MyFam()
    if not f then return false, "Not ready yet." end
    if not (per == "d" or per == "w" or per == "m") then return false, "That one cannot be re-rolled." end
    local key = self:Key(per)
    if now() < self.FROM then return false, "Challenges start on 18 Dec." end
    local a = M:Calc().fam[f]
    local eff, used = self:Eff(per, key, a)
    if used >= self:RerollMax(per, key) then return false, "No re-rolls left this " .. self.PAY[per].label .. "." end
    local prog = self:Progress(per, key, f)
    if (prog[id] or 0) >= (self:Goal(per, id) or 1e9) then return false, "That one is already finished." end
    if a and a.chDone and a.chDone[per .. key .. id] then return false, "That one is already paid." end
    local cost = self:RerollCost(per, used) or 0
    if cost > 0 then local ok, why = M:Spend(cost); if not ok then return false, why end end
    local ok, why = M:Append({ k = "chroll", c = per, amt = cost, arg = key .. ":" .. id })
    if not ok then return false, why or "That did not work." end
    if M._bal then M._bal[f] = nil end
    return true, (cost > 0 and ("Re-rolled for " .. cost .. " Marks.") or "Re-rolled for free.")
end

-- Which ids of a period are finished and not yet claimed, for me.
function C:Claimable(per, key)
    local M = GuildOS.Marks
    local f = M:MyFam()
    local a = f and M:Calc().fam[f]
    local done = (a and a.chDone) or {}
    local prog = self:Progress(per, key, f)
    local out = {}
    for _, id in ipairs((self:Eff(per, key, a))) do
        if (prog[id] or 0) >= (self:Goal(per, id) or 1e9) and not done[per .. key .. id] then out[#out + 1] = id end
    end
    return out, prog
end

function C:Tick()
    local M = GuildOS.Marks
    local f = M:MyFam()
    if not f or not GuildOSDB or not M.Append then return end
    local t = now()
    if t < self.FROM then return end
    if self._busy then return end
    self._busy = true
    local ok, err = pcall(function()
        for _, per in ipairs({ "d", "w", "m" }) do
            local key = self:Key(per, t)
            local ids = self:Claimable(per, key)
            if #ids > 0 then
                local pay = self.PAY[per]
                local strs = {}
                for i, id in ipairs(ids) do strs[i] = tostring(id) end
                local total = 0
                for _, id in ipairs(ids) do total = total + self:PayFor(per, id) end
                local okA = M:Append({ k = "claim", c = "ch" .. per, amt = total, arg = key .. ":" .. table.concat(strs, ",") })
                if okA then
                    for _, id in ipairs(ids) do
                        GuildOS:Print("|cffffd070Challenge done:|r " .. self:Text(per, id) .. "  (" .. self:RewardText(per, id) .. ")")
                    end
                    if pay.tier and M.CratePopup then
                        local tiers = M:Calc().fam[f]
                        for _ = 1, #ids do pcall(M.CratePopup, M, pay.tier, "Challenge complete!", "for finishing a " .. pay.label .. "ly challenge!") end
                    end
                end
            end
        end
        -- the guild challenge: the reward for helping once it is done, and the top three the week after
        local cur = self:Key("w", t)
        local a = M:Calc().fam[f]
        local done = (a and a.chDone) or {}
        for _, key in ipairs({ cur, cur - 1 }) do
            local gs = self:GuildState(key)
            if gs.met and gs.mine >= 1 then
                local ids = {}
                if not done["g" .. key .. "c"] then ids[#ids + 1] = "c" end
                if key == cur - 1 and gs.rank and gs.rank <= 3 and not done["g" .. key .. "t"] then ids[#ids + 1] = "t" end
                if #ids > 0 and key >= self:Key("w", self.FROM) then
                    if M:Append({ k = "claim", c = "chg", amt = 0, arg = key .. ":" .. table.concat(ids, ",") }) then
                        for _, id in ipairs(ids) do
                            GuildOS:Print("|cffffd070Guild challenge:|r " .. gs.text .. " - done! You get " .. self.GUILD_PAY[id].text .. (id == "t" and " for being a top helper" or "") .. ".")
                            if M.CratePopup then pcall(M.CratePopup, M, self.GUILD_PAY[id].tier, "Guild challenge!", id == "t" and "for being one of the top three helpers!" or "because the guild finished its challenge together!") end
                        end
                    end
                end
            end
        end
    end)
    self._busy = nil
    if not ok and GuildOS.Debug then GuildOS:Debug("Challenges: " .. tostring(err)) end
end

-- A heartbeat: every two minutes, and whenever the Marks code asks (after a dungeon clear, a crate, a spin).
local started
function C:Start()
    if started or not C_Timer or not C_Timer.NewTicker then return end
    started = true
    local function tick() GuildOS.Marks:WhenReady(function() pcall(C.Tick, C) end) end
    GuildOS.Compat.NewTicker(120, function() pcall(tick) end)
    C_Timer.After(25, function() pcall(tick) end)
end
local ev = CreateFrame and CreateFrame("Frame")
if ev then
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:SetScript("OnEvent", function() C:Start() end)
end
