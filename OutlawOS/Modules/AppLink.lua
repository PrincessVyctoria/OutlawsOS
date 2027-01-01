----------------------------------------------------------------------
-- OutlawOS - the link with the Outlaws app, the website and Discord (3.14.00). The whole agreement is written down in
-- docs/SYNC.md of the app's repository; change it there and here together.
--
--   Out   OutlawOSExport.app (Modules/OutlawExport.lua writes it at /reload and logout): the Shop, the crates, everybody's Marks and
--         pets, and the festival. OutlawBot or the Companion App takes it to the app's server.
--   In    OutlawOSAppInbox (AppInbox.lua, written by one of those): what members did in the app. Only an officer's game takes it.
--         Each action has an id and is done once, however often or through however many officers it comes in.
--   Back  OutlawOSExport.app.receipts: what became of each.
--
-- Everybody's pets: the game only shares the few a member shows. So each client tells the guild its whole box of pets when it
-- changed, and officers' games keep them (domain "petbox"). Nobody else stores any of it.
----------------------------------------------------------------------
local AL = {}
GuildOS.AppLink = AL
AL.V = 1
local floor, max, min = math.floor, math.max, math.min
local DAY = 86400
local function now() return GetServerTime and GetServerTime() or time() end
local function after(t, f) return GuildOS.Compat.After(t, f) end
local function famOf(name) local M = GuildOS.Marks; return M and M.Fam and M:Fam(name) or nil end
local function officer(name) if name then return GuildOS:IsOfficerByName(name) == true end return GuildOS:IsOfficer() == true end
local function store()
    local db = GuildOS.db
    if type(db) ~= "table" then return nil end
    if type(db.appLink) ~= "table" then db.appLink = {} end
    local s = db.appLink
    s.done, s.receipts = s.done or {}, s.receipts or {}
    return s
end
local function text(v, n) if type(v) ~= "string" then return nil end v = v:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[|%c]", " "); return v ~= "" and v:sub(1, n) or nil end

----------------------------------------------------------------------
-- The box of pets. One line for each: kind:level:founder:outfit:wins:losses:companion:name
----------------------------------------------------------------------
AL.BOX_MAX = 60
function AL:MyBox()
    local P = GuildOS.Pets
    local d = P and P.DB and P:DB()
    if not d then return nil end
    local l = {}
    for id, o in pairs(d.own) do
        local k = P.Base(id)
        if P.SPECIES[k] and type(o) == "table" then
            l[#l + 1] = table.concat({ k, P.LevelOf(o.x), o.f and 1 or 0, P.OutfitCode(P:Outfit(id)), min(99999, floor(o.w or 0)), min(99999, floor(o.l or 0)), id == d.pal and 1 or 0, P.CleanName(o.n) or "" }, ":")
        end
    end
    table.sort(l)
    while #l > self.BOX_MAX do l[#l] = nil end
    return l
end
function AL.ReadPet(line)
    local P = GuildOS.Pets
    local k, lv, f, w, won, lost, pal, n = tostring(line):match("^(%l+):(%d+):([01]):([%l%.]*):(%d+):(%d+):([01]):(.*)$")
    lv = tonumber(lv)
    if not (P and k and P.SPECIES[k] and lv and lv >= 1 and lv <= P.MAX_LEVEL) then return nil end
    return { k = k, lv = lv, f = f == "1" or nil, w = w ~= "" and w or nil, won = tonumber(won), lost = tonumber(lost), pal = pal == "1" or nil, n = P.CleanName(n) }
end
local function cleanBox(l)
    local out = {}
    for i = 1, type(l) == "table" and min(#l, AL.BOX_MAX) or 0 do if type(l[i]) == "string" and #l[i] < 140 and AL.ReadPet(l[i]) then out[#out + 1] = l[i] end end
    return out
end
-- Tells the guild, when it is not what it last said (or that was three days ago).
function AL:SendBox()
    local s, M = store(), GuildOS.Marks
    local k = M and M.MyFam and M:MyFam()
    local l = self:MyBox()
    if not (s and k and l and #l > 0) then return false end
    local sum = table.concat(l, "|")
    if s.sent and s.sent.sum == sum and now() - (s.sent.at or 0) < 3 * DAY then return false end
    s.sent = { sum = sum, at = now() }
    if officer() then s.boxes = s.boxes or {}; s.boxes[k] = { l = l, at = now(), h = now() } end
    if IsInGuild and IsInGuild() and GuildOS.SyncService then GuildOS.SyncService:Publish("petbox", "box", { l = l, at = now() }) end
    return true
end
function AL:Hear(env, sender)
    local s, d = store(), env.data
    if type(d) ~= "table" or not s or not officer() then return end      -- only officers' games keep these
    s.boxes = s.boxes or {}
    if env.act == "box" then
        local k, at, l = famOf(sender), tonumber(d.at), cleanBox(d.l)
        if k and at and at <= now() + 600 and #l > 0 and (not s.boxes[k] or at >= (s.boxes[k].at or 0)) then s.boxes[k] = { l = l, at = at, h = now() } end
    elseif env.act == "since" then
        -- an officer was away: what was heard since goes to them, from the one they asked or else from whoever is first
        local since = tonumber(d.t)
        if not since or not officer(sender) then return end
        local t0 = GetTime()
        after(GuildOS.SyncService:WaitFor(d.to, 2, 8), function()
            if self.partAt and self.partAt >= t0 then return end
            local out, n = {}, 0
            for k, b in pairs(s.boxes) do if (b.h or 0) >= since and n < 250 then out[k] = { l = b.l, at = b.at }; n = n + 1 end end
            if n > 0 then GuildOS.SyncService:Publish("petbox", "part", { b = out }) end
        end)
    elseif env.act == "part" and officer(sender) and type(d.b) == "table" then
        self.partAt = GetTime()
        for k, b in pairs(d.b) do
            local at = type(b) == "table" and tonumber(b.at)
            if type(k) == "string" and #k <= 48 and at and at <= now() + 600 and (not s.boxes[k] or at > (s.boxes[k].at or 0)) then
                local l = cleanBox(b.l)
                if #l > 0 then s.boxes[k] = { l = l, at = at, h = now() } end
            end
        end
    end
end

----------------------------------------------------------------------
-- What goes out
----------------------------------------------------------------------
local function hidden(name) local E = GuildOS.OutlawExport; return E and E.Hidden and E:Hidden(name) or false end      -- left out of the web companion on purpose
local function keepsake(id) local K = GuildOS.Keepsakes; local c = K and K.BY_ID and K.BY_ID[id]; return c and c.name, c and c.rarity end
function AL:Shop()
    local M, P = GuildOS.Marks, GuildOS.Pets
    local out = { ends = M:RotationEnds(), items = {} }
    for _, r in ipairs(M:Shelf(math.floor((now() + 3 * DAY) / (7 * DAY)))) do
        local it = { id = r.id, price = r.price, was = r.was ~= r.price and r.was or nil, pct = r.pct and r.pct > 0 and r.pct or nil }
        if r.pet then
            local bid = r.id:match("^item:(.+)$")
            local w = bid and P and P.ITEM_BY[bid] or P and P.WEAR_BY and P.WEAR_BY[r.id]
            it.kind, it.name = bid and "petitem" or "petwear", bid and w and w[2] or w and w.name
        elseif r.opt then
            local o = M.OPT_BY[r.id]
            it.kind, it.name, it.slot, it.r = "style", o and o.name, o and M.OPT_SLOT[o.slot] and M.OPT_SLOT[o.slot].label, M:PrizeRarity("opt:" .. r.id)
        else it.kind = "keepsake"; it.name, it.r = keepsake(r.id) end
        if it.name then out.items[#out.items + 1] = it end
    end
    local L = M:Limited()
    if L then local n, r = keepsake(L.id); if n then out.limited = { id = L.id, kind = "keepsake", name = n, r = r, price = L.price, ends = M:LimitedEnds() } end end
    return out
end
function AL:Crates()
    local M, P, out = GuildOS.Marks, GuildOS.Pets, {}
    for t = 1, 6 do
        local c = M.CRATES[t]
        if c and (t < 6 or M:FestNow()) then out[#out + 1] = { tier = t, name = c.name, price = c.price, what = c.what, odds = M.OddsFor(t) } end
    end
    if P and P.CRATE then out[#out + 1] = { tier = 7, name = "Pet Crate", price = P.CRATE.price, what = "Treats, colors and looks for your pets, and sometimes a new pet.", pet = P.CRATE.chance, sure = P.CRATE.sure } end
    return out
end
-- The crates somebody has waiting: Marks.lua works it out for whoever is playing.
local function waiting(M, f)
    local real = M.MyFam
    M.MyFam = function() return f end
    local ok, a = pcall(M.CrateInbox, M)
    local ok2, b = pcall(M.PetInbox, M)
    M.MyFam = real
    return ok and #a or 0, ok2 and #b or 0
end
function AL:People()
    local M, s, N = GuildOS.Marks, store(), GuildOS.PetNews
    local A, out = M:Calc(), {}
    for f, a in pairs(A.fam) do
        local m = type(f) == "string" and f ~= "" and M:Member(f)
        if m and m.name and not hidden(m.name) then
            local c, pc = waiting(M, f)
            local p = { key = f, name = m.name, bal = M:Balance(f) or 0, shards = max(0, (a.shards or 0) - (a.shardSpent or 0)), crates = c > 0 and c or nil, petCrates = pc > 0 and pc or nil, opened = a.crates and #a.crates > 0 and #a.crates or nil }
            local box = s and s.boxes and s.boxes[f]
            if box then p.pets, p.petsAt = box.l, box.at
            elseif N then      -- not heard yet: the ones they show
                local l = {}
                for _, e in ipairs(N:Of(m.name)) do l[#l + 1] = table.concat({ e.id, e.lv, e.f and 1 or 0, GuildOS.Pets.OutfitCode(e.w), 0, 0, 0, e.name ~= GuildOS.Pets.NameOf(e.id, e.lv) and e.name or "" }, ":") end
                if #l > 0 then p.pets, p.some = l, true end
            end
            out[#out + 1] = p
        end
    end
    table.sort(out, function(x, y) return x.key < y.key end)
    while #out > 600 do out[#out] = nil end
    return out
end
-- The kinds of pets there are, so the app never needs a new version for a new one: { names by stage, type, rarity }
function AL:Kinds()
    local P, out = GuildOS.Pets, {}
    for id, sp in pairs(P.SPECIES) do out[id] = { n = sp[2], t = sp[1], r = sp[7], hp = sp[3], pow = sp[4], grd = sp[5], spd = sp[6], s = P.SPECIAL and P.SPECIAL[id] } end
    return out
end
function AL:Festival()
    local H, out = GuildOS.Heist, {}
    if H and H.Public and H:Visible() and not H.demo then
        local h = H:Public()
        h.doors = {}
        for i, D in ipairs(H.DOORS) do h.doors[i] = { name = D.name, gift = D.gift, open = H:DoorOpen(i) or nil } end
        h.label, h.from_, h.big, h.ends, h.last = H.label, H.SHOW_FROM, H.FINALE_AT, H.CLOSE_AT, H.SHOW_UNTIL
        h.best = {}
        for _, c in ipairs(H:TopCrews(5)) do local w = {}; for _, k in ipairs(c.who) do local n = H:Called(k); if not hidden(n) then w[#w + 1] = n end end h.best[#h.best + 1] = { name = c.name, pts = c.pts, who = w } end
        h.people = {}
        for k, p in pairs(H:Data().p) do
            local dd = H:DaysDone(k)
            if p.r and not hidden(H:Called(k)) then h.people[#h.people + 1] = { key = k, role = H.ROLES[p.r].name, days = dd, pts = H:CrewPoints({ id = "x" .. k, who = { k } }), crew = p.c and H:CrewName(p.c) or nil } end
        end
        table.sort(h.people, function(a, b) return a.key < b.key end)
        out.heist = h
    end
    return next(out) and out or nil
end
function AL:Doings()
    local M, out = GuildOS.Marks, {}
    for _, x in ipairs(M:Feed(25)) do
        local t = text(x.text, 160)
        if t and x.at and not hidden(M:Proper(x.fam)) then out[#out + 1] = { at = x.at, who = M:Proper(x.fam), text = t, rare = x.rare and true or nil } end
    end
    return #out > 0 and out or nil
end
function AL:Export()
    local M = GuildOS.Marks
    if not (M and M.Calc and GuildOS.OutlawExport and GuildOS.OutlawExport:Sharing()) then return nil end
    local out = { v = self.V, at = now(), officer = officer() or nil }
    for k, fn in pairs({ shop = "Shop", crates = "Crates", people = "People", kinds = "Kinds", fest = "Festival", doings = "Doings", receipts = "Receipts" }) do
        local ok, v = pcall(self[fn], self)
        if ok then out[k] = v elseif GuildOS.RecordError then GuildOS:RecordError("app export " .. k .. ": " .. tostring(v)) end
    end
    return out
end

----------------------------------------------------------------------
-- What comes in. Each kind of action has one function: it gets the action and gives back "done" or "refused" and a line for the
-- member. A kind this version does not know is left alone: a newer one will take it.
----------------------------------------------------------------------
AL.KINDS = {
    -- A test of the whole way round: the app says hello, the game hears it, the app is told.
    hello = function(a) GuildOS:Print("|cffffd070The Outlaws app says hello|r, from " .. a.who .. "."); return "done", "The game heard you." end,
}
function AL:Receipts()
    local s, out = store(), {}
    for id, r in pairs(s and s.receipts or {}) do out[#out + 1] = { id = id, st = r.st, text = r.text, at = r.at } end
    table.sort(out, function(a, b) return a.at < b.at end)
    return #out > 0 and out or nil
end
function AL:Take()
    local box, s = _G.OutlawOSAppInbox, store()
    if type(box) ~= "table" or box.v ~= self.V or type(box.actions) ~= "table" or not s then return 0 end
    if not officer() then return 0 end
    local t, n = now(), 0
    for id, at in pairs(s.done) do if t - at > 60 * DAY then s.done[id] = nil end end
    for id, r in pairs(s.receipts) do if t - r.at > 14 * DAY then s.receipts[id] = nil end end
    for i = 1, min(#box.actions, 200) do
        local a = box.actions[i]
        if type(a) == "table" and type(a.id) == "string" and a.id:match("^[%w%-]+$") and #a.id <= 40 and type(a.who) == "string" and #a.who <= 48 and type(a.kind) == "string" and not s.done[a.id] then
            local fn = self.KINDS[a.kind]
            if fn then
                local act = { id = a.id, who = text(a.who, 48) or "?", fam = famOf(a.who), kind = a.kind, args = type(a.args) == "table" and a.args or {}, at = tonumber(a.at) or t }
                s.done[a.id] = t      -- first: an error must not make it happen twice
                local ok, st, line = pcall(fn, act)
                if not ok then if GuildOS.RecordError then GuildOS:RecordError("app action " .. a.kind .. ": " .. tostring(st)) end st, line = "refused", "Something went wrong in the game. Nothing was taken." end
                s.receipts[a.id] = { st = st == "done" and "done" or "refused", text = text(line, 120), at = t }
                n = n + 1
            end
        end
    end
    return n
end

function AL:Initialize()
    local S = GuildOS.SyncService
    if S then S.GUILD_ONLY_DOMAINS.petbox = true; S:On("petbox", function(env, sender) AL:Hear(env, sender) end) end
    after(30, function() GuildOS:SafeCall(function() AL:Take() end) end)
    after(70 + math.random() * 120, function() GuildOS:SafeCall(function() AL:SendBox() end) end)
    after(45 + math.random() * 20, function() GuildOS:SafeCall(function()
        local s = store()
        if s and officer() and S then S:Publish("petbox", "since", { t = s.seen or 0, to = S:PickOne(true, "3.14.00") }) end
    end) end)
    -- a pet that learned something, a new one, a new name: told in quiet moments
    GuildOS.Compat.NewIdleTicker(900, function() GuildOS:SafeCall(function() AL:SendBox() end) end)
    local f = CreateFrame("Frame"); f:RegisterEvent("PLAYER_LOGOUT"); f:SetScript("OnEvent", function() local s = store(); if s then s.seen = now() end end)
end

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("app.link", function()
        local a = AL.ReadPet("cat:12:1:outlaw:3:4:1:Mr Socks")
        if not a or a.lv ~= 12 or not a.f or a.w ~= "outlaw" or not a.pal or a.n ~= "Mr Socks" then return false, "pet" end
        if AL.ReadPet("nope:12:1::3:4:1:x") or AL.ReadPet("cat:99:1::3:4:1:x") or AL.ReadPet("cat") then return false, "bad pet" end
        return true
    end)
end
