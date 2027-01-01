-- Modules/PetLife.lua: the life of a pet outside its battles. Its diary, naps while you are away, treats between guildmates, who
-- comes to visit today, and its home: a room, furniture bought once with Marks, and where everything stands. The windows are
-- UI/PetBook.lua, UI/PetHome.lua and UI/PetCompany.lua. Nothing here changes a battle.
local GuildOS = _G.GuildOS
local P = GuildOS and GuildOS.Pets
if not (P and P.WEAR_BY) then return end
local L = {}
GuildOS.PetLife = L

local floor, max, min = math.floor, math.max, math.min
local function now() return (GetServerTime and GetServerTime()) or time() end
local function today() return floor(now() / 86400) end
local function say(t) if GuildOS.Print then GuildOS:Print(t) end end
local function low(n) n = type(n) == "string" and n:match("^([^-]+)") or nil; return n and n:lower() or nil end
local function me() return low(GuildOS.Compat.PlayerName()) or "" end
local function proper(n) local M = GuildOS.Marks; local m = M and M.Member and M:Member(n); return m and m.name or (n and n:gsub("^%l", string.upper)) or "?" end
L.Proper = proper

----------------------------------------------------------------------
-- The diary: own[id].dy = { { when, text }, ... }, oldest first. The first line stays for ever.
----------------------------------------------------------------------
L.PAGES = 40
function L:Write(id, text)
    local o = P:Own(id)
    if not (o and type(text) == "string") then return end
    o.dy = type(o.dy) == "table" and o.dy or {}
    o.dy[#o.dy + 1] = { now(), text:sub(1, 120) }
    while #o.dy > L.PAGES do table.remove(o.dy, 1) end
end
-- Newest first. How it all began comes from the day it joined, also for pets from before there were diaries.
function L:Diary(id)
    local o, out = P:Own(id), {}
    if not o then return out end
    for i = #(o.dy or {}), 1, -1 do local e = o.dy[i]; if type(e) == "table" and type(e[2]) == "string" then out[#out + 1] = { tonumber(e[1]) or 0, e[2] } end end
    if (tonumber(o.at) or 0) > 1e9 then out[#out + 1] = { o.at, "The day we met. I liked you right away." } end
    return out
end
local HEARTS = { "We are friends now!", "Good friends. You smell like snacks.", "Close friends. I guard your boots at night.", "Best friends! I told everybody.", "Inseparable. Where you go, I go." }
-- What the rest of the pet code tells the diary.
local xp = P.AddXP
function P:AddXP(id, n)
    local s0 = self:Stars(id)
    local got, a, b = xp(self, id, n)
    if b > a then
        if P.Stage(id, b) > P.Stage(id, a) then L:Write(id, "I changed! Look at me: " .. P.NameOf(id, b) .. "!")
        elseif floor(b / 5) > floor(a / 5) then L:Write(id, "Level " .. b .. "! I can feel it in my " .. (P.SPECIES[id][1] == "feather" and "feathers" or P.SPECIES[id][1] == "shell" and "bones" or "claws") .. ".") end
    end
    if self:Stars(id) > s0 then L:Write(id, "I earned star " .. self:Stars(id) .. ". It is very shiny.") end
    return got, a, b
end
local learn = P.Learn
function P:Learn(id, won, practice, ...)
    local o = self:Own(id)
    local first = won and not practice and o and (o.w or 0) == 0
    local a, b, c = learn(self, id, won, practice, ...)
    if first then L:Write(id, "My first win against another pet! We make a good team.") end
    if o and won and not practice and ((o.w or 0) == 25 or (o.w or 0) == 100) then L:Write(id, o.w .. " wins. They whisper my name now.") end
    return a, b, c
end
local function hearts(id, before) local n = P.BondOf(P:Own(id).b); if n > before then L:Write(id, HEARTS[n]) end end
local feed = P.Feed
function P:Feed(id, t)
    local o = self:Own(id)
    local b = o and P.BondOf(o.b) or 0
    local firstEver = o and not o.b
    local n, fav = feed(self, id, t)
    if n then
        hearts(id, b)
        if firstEver then L:Write(id, "My first treat: a " .. P.TREAT_NAME[t]:lower() .. ". I will remember it.") end
    end
    return n, fav
end
local stroke = P.Stroke
function P:Stroke(id, ...)
    local o = self:Own(id)
    local b = o and P.BondOf(o.b) or 0
    local n, t = stroke(self, id, ...)
    if n > 0 then hearts(id, b) end
    return n, t
end

----------------------------------------------------------------------
-- A nap while you are away: a little friendship, up to three a day
----------------------------------------------------------------------
L.NAP, L.NAPS = 300, 3
function L:Nap(sec)
    local d = P:DB()
    local id = d and d.pal
    local o = id and d.own[id]
    if not o or (sec or 0) < L.NAP then return 0 end
    if type(d.nap) ~= "table" or d.nap.d ~= today() then d.nap = { d = today(), n = 0 } end
    local n = min(L.NAPS - d.nap.n, 1 + floor(sec / 900))
    if n <= 0 then return 0 end
    d.nap.n = d.nap.n + n
    local b = P.BondOf(o.b)
    o.b = (o.b or 0) + n
    hearts(id, b)
    say(P:Called(id) .. " had a lovely nap while you were away. +" .. n .. " friendship.")
    return n
end

----------------------------------------------------------------------
-- A treat for a guildmate's pet. It is only taken from my tin when their game says it arrived.
----------------------------------------------------------------------
L.SEND, L.GET = 3, 5
local waiting
local function publish(act, data) local S = GuildOS.SyncService; if S then pcall(S.Publish, S, "keepsake", act, data, { priority = "ALERT" }) end end
-- Tells it where it was clicked (the visitor on the window, a guildmate's home), not only in chat. good: true, false or nil (on its way).
L.tell = {}
local function tell(t, good) say(t); for _, f in ipairs(L.tell) do pcall(f, t, good) end end
-- Whether a guildmate is online: true, false, or nil when the roster is not known.
local function on(who)
    local n = GetNumGuildMembers and GetNumGuildMembers() or 0
    for i = 1, n do
        local full, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
        if low(full) == who then return online and true or false end
    end
end
-- Treats for somebody who is offline wait here: d.later[who] = { id, lv, n, at }. They go over once we are both on (3.11.00).
L.WAITS, L.KEEPFOR = 3, 7 * 86400
local function later(d)
    if type(d.later) ~= "table" then d.later = {} end
    local n = 0
    for k, x in pairs(d.later) do if type(x) ~= "table" or now() - (tonumber(x.at) or 0) > L.KEEPFOR then d.later[k] = nil else n = n + 1 end end
    return d.later, n
end
local function keep(d, to, id, seen, treat)
    local l, n = later(d)
    if not l[to] and n >= L.WAITS then return false, proper(to) .. " is offline, and " .. L.WAITS .. " treats are waiting already." end
    l[to] = { id = id, lv = seen and seen.lv or nil, n = seen and seen.name or nil, at = now() }
    return true, proper(to) .. " is offline. I'll bring the " .. P.TREAT_NAME[treat]:lower() .. " when you're both on."
end
function L:Left() local d = P:DB(); return L.SEND - (d and type(d.gave) == "table" and d.gave.d == today() and d.gave.n or 0) end
function L:Send(who, id, seen, quiet)
    local d, to = P:DB(), low(who)
    if not (d and to and P.SPECIES[id]) or to == me() then return false, "Pick a guildmate's pet." end
    if waiting then return false, "One moment." end
    if self:Left() < 1 then return false, "You sent " .. L.SEND .. " treats today. More tomorrow!" end
    if type(d.gave) == "table" and d.gave.d == today() and d.gave.to[to] then return false, "You already sent " .. proper(to) .. " a treat today." end
    local have, best = P:Treats(), nil
    if have[P.FAV[id]] > 0 then best = P.FAV[id] else for _, t in ipairs(P.TREATS) do if have[t] > 0 and (not best or have[t] > have[best]) then best = t end end end
    if not best then return false, "You have no treats to give." end
    if on(to) == false then return keep(d, to, id, seen, best) end
    waiting = { to = to, k = best, id = id }
    local w = waiting
    publish("ptreat", { to = to, k = best, id = id, lv = seen and seen.lv or nil, n = seen and seen.name or nil })
    GuildOS.Compat.After(8, function() if waiting == w then
        waiting = nil
        if quiet then return end
        local _, t = keep(d, to, id, seen, best)
        tell(on(to) and proper(to) .. " doesn't answer. I'll try again later." or t, false)
    end end)
    return true, "Bringing the " .. P.TREAT_NAME[best]:lower() .. " over...", true
end
function L:Heard(act, sender, x)
    local d, who = P:DB(), low(sender)
    if not (d and who and type(x) == "table" and x.to == me()) then return end
    if act == "ptreatok" then
        if not (waiting and waiting.to == who) then return end
        local w = waiting; waiting = nil
        later(d)[who] = nil
        if x.no then tell(proper(who) .. "'s pet has had enough treats for today. You kept yours.", false) return end
        if type(d.gave) ~= "table" or d.gave.d ~= today() then d.gave = { d = today(), n = 0, to = {} } end
        d.gave.n = d.gave.n + 1; d.gave.to[who] = true
        d.tout = d.tout or {}; d.tout[w.k] = (d.tout[w.k] or 0) + 1
        tell(proper(who) .. "'s pet loved the " .. P.TREAT_NAME[w.k]:lower() .. "!", true)
        if P.Note then P:Note("gift") end
    elseif act == "ptreat" then
        if not (P.TREAT_NAME[x.k] and type(x.id) == "string") then return end
        if type(d.got) ~= "table" or d.got.d ~= today() then d.got = { d = today(), n = 0, from = {} } end
        x.id = P:MineOf(x.id, tonumber(x.lv), x.n) or x.id
        local o = d.own[x.id]
        if not o or d.got.n >= L.GET or d.got.from[who] then publish("ptreatok", { to = who, no = 1 }); return end
        d.got.n = d.got.n + 1; d.got.from[who] = true
        local b, fav = P.BondOf(o.b), P.FAV[x.id] == x.k
        o.b, o.hap = (o.b or 0) + (fav and P.CARE.fav or P.CARE.treat), now() + P.CARE.happy
        self:Write(x.id, proper(who) .. " gave me a " .. P.TREAT_NAME[x.k]:lower() .. (fav and ". My favorite!" or "."))
        hearts(x.id, b)
        publish("ptreatok", { to = who })
        say(proper(who) .. " gave " .. P:Called(x.id) .. " a " .. P.TREAT_NAME[x.k]:lower() .. "!" .. (fav and " Its favorite!" or ""))
        if GuildOS.PetCompany and GuildOS.PetCompany.Cheer then GuildOS.PetCompany:Cheer("A treat from " .. proper(who) .. "!", x.id) end
        if GuildOS.PetsPage and GuildOS.PetsPage:IsOpen() then GuildOS.PetsPage:Paint() end
    end
end

-- The ones that wait: every minute, one to somebody who is on. Who does not answer is asked again ten minutes later.
function L:Bring()
    local d = P:DB()
    if not d or waiting or self:Left() < 1 or (InCombatLockdown and InCombatLockdown()) then return end
    for to, x in pairs((later(d))) do
        if type(d.gave) == "table" and d.gave.d == today() and d.gave.to[to] then d.later[to] = nil; return end
        if now() - (x.try or 0) >= 600 and on(to) then x.try = now(); return self:Send(to, x.id, { lv = x.lv, name = x.n }, true) end
    end
end
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(60, function() GuildOS:SafeCall(L.Bring, L) end) end

----------------------------------------------------------------------
-- Who comes by today: one pet from the guild's showcases, the same all day
----------------------------------------------------------------------
function L:Visitor()
    local d, K, N = P:DB(), GuildOS.Keepsakes, GuildOS.PetNews
    if not (d and K and K.SeenPins and N) or d.noVisit == today() then return nil end
    local list = {}
    for who, r in pairs(K:SeenPins()) do if type(r) == "table" and r.pets and who ~= me() and (not GuildOS.Marks or GuildOS.Marks:Member(who)) then list[#list + 1] = who end end
    if #list == 0 then return nil end
    table.sort(list)
    local h = today() * 7919
    for i = 1, #me() do h = (h * 31 + me():byte(i)) % 2147483647 end
    local who = list[h % #list + 1]
    local e = N:Of(who)[1]
    return e and { who = who, name = proper(who), e = e } or nil
end
function L:SendHome() local d = P:DB(); if d then d.noVisit = today() end end

----------------------------------------------------------------------
-- Home. A room and up to ten pieces of furniture. d.home = { bg = "stage", it = { { key, x, y, flipped }, ... } }, x and y in 100ths.
----------------------------------------------------------------------
L.ROOMS = { { "stage", "Tavern Stage", 0, "pg_stage" }, { "hideout", "The Hideout", 100, "ar_hideout" }, { "clearing", "Moonlit Clearing", 100, "ar_clearing" }, { "deck", "Smuggler's Deck", 100, "ar_deck" }, { "canyon", "Bandit Canyon", 100, "ar_canyon" },
    { "snow", "Frostbite Pass", 100, "ar_snow" }, { "forge", "The Emberforge", 120, "ar_forge" }, { "grave", "Whispering Graveyard", 120, "ar_grave" }, { "vault", "The Gold Vault", 250, "ar_vault" }, { "frozen", "The Frozen Vault", 0, "ar_frozen", "3" } }      -- the fifth: behind which door of the Great Heist
-- key, name, price, picture, height in the room
L.DECOR = { { "crate", "Wooden Crate", 0, "props_crate", 78 }, { "barrel", "Barrel", 0, "props_barrel", 92 }, { "cushion", "Velvet Cushion", 40, "props_cushion", 48 }, { "books", "Pile of Books", 40, "props_books", 66 }, { "tomb", "Mossy Stone", 60, "props_tomb", 96 }, { "banner", "Guild Banner", 80, "decor_banner", 150 },
    { "candles", "Candelabra", 80, "decor_candles", 150 }, { "chest", "Treasure Chest", 100, "props_chest", 80 }, { "fire", "Campfire", 120, "decor_fire", 118 }, { "rack", "Weapon Rack", 120, "decor_rack", 130 }, { "owl", "Stone Owl", 150, "decor_owl", 160 }, { "gold", "Heap of Gold", 250, "decor_gold", 82 } }
L.ROOM_BY, L.DECOR_BY = {}, {}
for _, r in ipairs(L.ROOMS) do L.ROOM_BY[r[1]] = r; if r[3] > 0 then P.WEAR_BY["g:" .. r[1]] = { slot = "g", id = r[1], name = r[2], price = r[3], art = r[4] } end end
for _, r in ipairs(L.DECOR) do L.DECOR_BY[r[1]] = r; if r[3] > 0 then P.WEAR_BY["d:" .. r[1]] = { slot = "d", id = r[1], name = r[2], price = r[3], art = r[4] } end end
L.MAX = 10
function L:HasRoom(k) local r = L.ROOM_BY[k]; if r and r[5] then return GuildOS.Heist ~= nil and GuildOS.Heist:Owns(r[5]) end return r and (r[3] == 0 or P:HasWear("g:" .. k)) or false end
function L:HasDecor(k) local r = L.DECOR_BY[k]; return r and (r[3] == 0 or P:HasWear("d:" .. k)) or false end
function L:Home()
    local d = P:DB()
    if type(d.home) ~= "table" then d.home = { bg = "stage", it = {} } end
    d.home.it = type(d.home.it) == "table" and d.home.it or {}
    if not self:HasRoom(d.home.bg) then d.home.bg = "stage" end
    return d.home
end
-- For guildmates: "snow;fire.50.88.0;books.20.90.1"
function L:HomeCode()
    local d = P:DB()
    if not (d and type(d.home) == "table") then return nil end
    local h = self:Home()
    if h.bg == "stage" and #h.it == 0 then return nil end
    local t = { h.bg }
    for i, e in ipairs(h.it) do if i <= L.MAX and self:HasDecor(e[1]) then t[#t + 1] = e[1] .. "." .. e[2] .. "." .. e[3] .. "." .. (e[4] and 1 or 0) end end
    return table.concat(t, ";")
end
function L.ReadHome(code)
    if type(code) ~= "string" or #code > 260 then return nil end
    local h = { it = {} }
    for part in code:gmatch("[^;]+") do
        if not h.bg then
            if not L.ROOM_BY[part] then return nil end
            h.bg = part
        elseif #h.it < L.MAX then
            local k, x, y, f = part:match("^(%l+)%.(%d%d?%d?)%.(%d%d?%d?)%.([01])$")
            if k and L.DECOR_BY[k] then h.it[#h.it + 1] = { k, min(100, tonumber(x)), min(100, tonumber(y)), f == "1" or nil } end
        end
    end
    return h.bg and h or nil
end
function L.CleanHome(code) return L.ReadHome(code) and code or nil end
function L:HomeOf(who)
    local K = GuildOS.Keepsakes
    local n = low(who)
    if n == me() then return self:Home() end
    local seen = K and K:SeenPins() or {}
    local r = seen[n or ""]
    if not (r and (r.pets or r.home)) and K and K.Family and n then for a in pairs(K:Family(n).shorts) do if seen[a] and (seen[a].pets or seen[a].home) then r = seen[a] break end end end
    return r and L.ReadHome(r.home) or { bg = "stage", it = {} }
end

----------------------------------------------------------------------
-- In chat: [Pet: Mr Socks, Masked Lion 30]. With OutlawOS it is a link that shows the pet.
----------------------------------------------------------------------
local FORM = {}
for id, sp in pairs(P.SPECIES) do for i, n in ipairs(sp[2]) do FORM[n:lower()] = { id, i } end end
function L:LinkText(id) local lv = P:Level(id); return "[Pet: " .. P:Called(id) .. ", " .. P.NameOf(id, lv) .. " " .. lv .. "]" end
function L:Link(id)
    if not P:Own(id) then return end
    local text, done = self:LinkText(id), false
    if ChatFrameUtil and ChatFrameUtil.InsertLink then done = ChatFrameUtil.InsertLink(text) and true or false
    elseif ChatEdit_InsertLink then done = ChatEdit_InsertLink(text) and true or false end
    if not done and ChatFrame_OpenChat then ChatFrame_OpenChat(text) end
end
function L.Linkify(msg, author)
    if type(msg) ~= "string" or not msg:find("[Pet: ", 1, true) or msg:find("|Haddon:outlawos:pet", 1, true) then return nil end
    local hit = false
    local out = msg:gsub("%[Pet: ([^%]|:,]+), ([%a' ]+) (%d%d?)%]", function(n, form, lv)
        local f = FORM[form:lower()]
        lv = tonumber(lv)
        if not f or lv < 1 or lv > P.MAX_LEVEL or P.Stage(f[1], lv) ~= f[2] or not P.CleanName(n) then return nil end
        hit = true
        return "|cffffd070|Haddon:outlawos:pet:" .. f[1] .. ":" .. lv .. ":" .. n .. ":" .. (low(author) or "") .. "|h[" .. n .. ", " .. form .. " " .. lv .. "]|h|r"
    end)
    return hit and out or nil
end

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("pets.life", function()
        local h = L.ReadHome("snow;fire.50.88.0;books.20.100.1;zzz.1.1.0;fire.900.2.1")
        if not h or h.bg ~= "snow" or #h.it ~= 3 or h.it[3][2] ~= 100 or not h.it[2][4] then return false, "home" end
        if L.ReadHome("nowhere") or L.ReadHome(5) then return false, "bad home" end
        local x = L.Linkify("look [Pet: Mr Socks, Masked Lion 30] ok", "Ann-X")
        if not (x and x:find("addon:outlawos:pet:cat:30:Mr Socks:ann", 1, true)) or L.Linkify("[Pet: Mr Socks, Masked Lion 3]") or L.Linkify("[Pet: x, Nobody 3]") then return false, "link" end
        return true
    end)
end
