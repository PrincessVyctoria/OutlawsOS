-- Modules/PetTrade.lua: swapping pets between guildmates, one for one. I offer one of mine for one from your showcase; you say yes
-- or no. A pet moves with its level, stars, friendship, name and diary; its clothes stay with whoever bought them.
--   ask (me) > yes, with your pet (you) > mine changes hands, done (me) > yours changes hands (you).
-- If "done" gets lost, your game keeps asking for it, also after a relog, so nobody ends up with an empty basket.
-- A pet that was traded away does not come back from the crate, shop or raid that first gave it (d.gone).
local GuildOS = _G.GuildOS
local P, L = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetLife
if not (P and L) then return end
local X = {}
GuildOS.PetTrade = X

local floor, max, min = math.floor, math.max, math.min
local function now() return (GetServerTime and GetServerTime()) or time() end
local function say(t) if GuildOS.Print then GuildOS:Print(t) end end
local function low(n) n = type(n) == "string" and n:match("^([^-]+)") or nil; return n and n:lower() or nil end
local function me() return low(GuildOS.Compat.PlayerName()) or "" end
local function send(op, to, x) x.op, x.to = op, to; local S = GuildOS.SyncService; if S then pcall(S.Publish, S, "keepsake", "ptrade", x, { priority = "ALERT" }) end end
X.REST, X.ASK = 3 * 86400, 60
local TOP = 0; for i = 1, P.MAX_LEVEL - 1 do TOP = TOP + P.Need(i) end

function X:DB()
    local d = P:DB()
    if not d then return nil end
    d.gone = type(d.gone) == "table" and d.gone or {}
    d.trade = type(d.trade) == "table" and d.trade or {}
    d.trade.wait = type(d.trade.wait) == "table" and d.trade.wait or {}      -- [trade] = what I still have to hand over
    d.trade.done = type(d.trade.done) == "table" and d.trade.done or {}      -- [trade] = when: so I can say "done" again
    for k, t in pairs(d.trade.done) do if now() - t > 14 * 86400 then d.trade.done[k] = nil end end
    return d
end
-- The gifts and finds of the rest of the code skip a pet that was traded away.
local give, sync = P.Give, P.Sync
function P:Give(id) local d = self:DB(); if d and type(d.gone) == "table" and d.gone[id] then return false end return give(self, id) end
function P:Sync()
    sync(self)
    local d = self:DB()
    for id in pairs(d and type(d.gone) == "table" and d.gone or {}) do if d.own[id] and not d.own[id].tr then d.own[id] = nil end end
    self:Traits()
end

local function pack(id) local o = P:Own(id); return table.concat({ P.Base(id), floor(o.x or 0), floor(o.sx or 0), floor(o.b or 0), o.n or "", o.q or "", o.g or "" }, ":") end
local function unpack_(s)
    if type(s) ~= "string" or #s > 120 then return nil end
    local id, x, sx, b, n, q, g = s:match("^(%l+):(%d+):(%d+):(%d+):([^:]*):?(%l*):?([%-%d,]*)$")
    if not (id and P.SPECIES[id]) or P.SPECIES[id][7] == "matriarch" then return nil end
    return { q = P.TRAIT_BY[q] and q or nil, g = P.ReadGenes(g) and g or nil, id = id, x = min(TOP, tonumber(x)), sx = min(P.STAR_XP * P.STARS, tonumber(sx)), b = min(5000, tonumber(b)), n = P.CleanName(n), lv = (P.LevelOf(min(TOP, tonumber(x)))) }
end
X.Read = unpack_
local function count() local n = 0; for id in pairs(P:DB().own) do if P.SPECIES[id] then n = n + 1 end end return n end
-- May this pet of mine go? Or why not.
function X:Can(id)
    local o = P:Own(id)
    if not o then return false, "You do not have that pet." end
    if P.SPECIES[id][7] == "matriarch" then return false, P:Called(id) .. " stays with the Matriarch." end
    if count() < 2 then return false, "You can't trade your only pet." end
    if o.tr and now() - o.tr < X.REST then return false, P:Called(id) .. " only just moved in. Give it three days." end
    for _, w in pairs(self:DB().trade.wait) do if w.give == id then return false, P:Called(id) .. " is already in a trade." end end
    return true
end
local function full() return #P:All() > P.MOST end
local function swap(mine, theirs, who)
    local d = X:DB()
    local old = P:Called(mine)
    d.own[mine] = nil; if P.Base(mine) == mine then d.gone[mine] = true end
    for i = #(type(d.show) == "table" and d.show or {}), 1, -1 do if d.show[i] == mine then table.remove(d.show, i) end end
    if d.pal == mine then d.pal = nil end
    local key = P:GiveMore(theirs.id, { x = theirs.x, sx = theirs.sx, b = theirs.b, n = theirs.n, q = theirs.q, g = theirs.g, tr = now() })
    if not key then return end
    L:Write(key, "I moved from " .. L.Proper(who) .. " to you. New home, new smells!")
    say("The trade is done! " .. old .. " went to " .. L.Proper(who) .. ", and " .. P:Called(key) .. " moved in with you.")
    for _, w in ipairs({ GuildOS.PetsPage, }) do if w:IsOpen() then w.sel = key; w:Paint() end end
    if GuildOS.PetPal then GuildOS.PetPal:Refresh() end
    if GuildOS.PetNews then GuildOS.PetNews:Changed() end
    if GuildOS.PetSolo then GuildOS:SafeCall(GuildOS.PetSolo.Check, GuildOS.PetSolo) end
end

local out                                       -- my open offer
function X:Offer(who, mine, theirs, seen)
    local to = low(who)
    local ok, why = self:Can(mine)
    if not ok then return false, why end
    if not P.SPECIES[theirs] or to == me() then return false, "Pick one of their pets." end
    if P.SPECIES[theirs][7] == "matriarch" then return false, "That one stays with the Matriarch." end
    if out then return false, "You have an offer waiting already." end
    out = { t = string.format("%x%x", now() % 0xffffff, math.random(0, 0xffff)), to = to, give = mine, want = theirs }
    local o = out
    send("ask", to, { t = o.t, g = pack(mine), w = theirs, wl = seen and seen.lv or nil, wn = seen and seen.name or nil })
    GuildOS.Compat.After(X.ASK, function() if out == o then out = nil; say(L.Proper(to) .. " did not answer your trade.") end end)
    return true, "Offer sent. They have a minute to answer."
end
function X:Answer(q, yes)
    if not yes then send("no", q.who, { t = q.t }); return end
    local ok, why = self:Can(q.want)
    if not ok or full() then send("no", q.who, { t = q.t }); say(why or "You have no room for another pet."); return end
    self:DB().trade.wait[q.t] = { who = q.who, give = q.want, get = q.raw, at = now() }
    send("yes", q.who, { t = q.t, g = pack(q.want) })
    say("Trading with " .. L.Proper(q.who) .. "...")
    self:Chase(q.t, 1)
end
-- Until I hear "done" or "no", I ask again: soon at first, later at each login.
function X:Chase(t, n)
    GuildOS.Compat.After(n * 10, function()
        local w = X:DB().trade.wait[t]
        if not w then return end
        send("done?", w.who, { t = t })
        if n < 6 then X:Chase(t, n + 1) end
    end)
end
function X:Heard(sender, x)
    local d, who = self:DB(), low(sender)
    if not (d and who and type(x) == "table" and x.to == me() and type(x.t) == "string" and x.t:match("^%x+$") and #x.t <= 14) then return end
    local w = d.trade.wait[x.t]
    if x.op == "ask" then
        local pet, st = unpack_(x.g), GuildOS.db.settings or {}
        local busy = P.Off("petNoInvites") or (InCombatLockdown and InCombatLockdown()) or (GuildOS.PetBattle and GuildOS.PetBattle.s) or X.open
        local want = type(x.w) == "string" and P:MineOf(x.w, tonumber(x.wl), x.wn)
        if not pet or not want or full() or busy or not self:Can(want) then send("no", who, { t = x.t, busy = busy and 1 or nil, own = nil }); return end
        if X.onAsk then X.onAsk({ t = x.t, who = who, pet = pet, raw = x.g, want = want }) end
    elseif x.op == "no" then
        if out and out.t == x.t and out.to == who then out = nil; say(L.Proper(who) .. (x.busy and " is busy right now." or x.own and " already has that pet." or " said no to the trade."))
        elseif w and w.who == who then d.trade.wait[x.t] = nil; say("The trade with " .. L.Proper(who) .. " did not go through. Nothing changed.") end
    elseif x.op == "yes" then
        if not (out and out.t == x.t and out.to == who) then if not d.trade.done[x.t] then send("no", who, { t = x.t }) end return end
        local o, pet = out, unpack_(x.g)
        out = nil
        if not pet or pet.id ~= o.want or not self:Can(o.give) then send("no", who, { t = x.t }); say("The trade did not go through. Nothing changed."); return end
        d.trade.done[x.t] = now()
        swap(o.give, pet, who)
        send("done", who, { t = x.t })
    elseif x.op == "done?" then
        if d.trade.done[x.t] then send("done", who, { t = x.t }) elseif not (out and out.t == x.t) then send("no", who, { t = x.t }) end
    elseif x.op == "done" and w and w.who == who then
        d.trade.wait[x.t] = nil
        local pet = unpack_(w.get)
        if pet and P:Own(w.give) then swap(w.give, pet, who) end
    end
end
if GuildOS.Compat and GuildOS.Compat.After then
    GuildOS.Compat.After(45, function() GuildOS:SafeCall(function() local d = X:DB(); for t, w in pairs(d and d.trade.wait or {}) do if now() - (w.at or 0) > 14 * 86400 then d.trade.wait[t] = nil else send("done?", w.who, { t = t }) end end end) end)
end
