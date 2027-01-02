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
-- What a member does in the app happens in that member's own game (3.16.00): nobody's Marks are ever spent by another game. So
-- the officer's game passes it on to the guild (domain "petbox", act "act") while that member is on, the member's game does it
-- with the same checks as a click in the Shop, and says what became of it ("rcpt"), which the officers' games note down.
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
        if c and (t < 6 or M:FestNow()) then out[#out + 1] = { tier = t, name = c.name, price = c.price, what = c.what, odds = M.OddsFor(t), ends = t == 6 and M:FestNow().to or nil } end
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
    local by
    for _, g in ipairs(ok and a or {}) do if not g.daily then by = by or {}; local k = "t" .. tostring(g.tier); by[k] = (by[k] or 0) + 1 end end
    return ok and #a or 0, ok2 and #b or 0, by
end
-- The newest OutlawOS somebody of each family was seen with: { [family] = "3.17.00" }
local function versions()
    local E, out = GuildOS.EKO, {}
    local function num(v) local a, b, c = tostring(v or ""):match("^(%d%d?)%.(%d%d?)%.(%d%d?)$"); return a and a * 10000 + b * 100 + c or 0 end
    local db = E and E.DB and E:DB()
    for name in pairs(db and type(db.patchUsers) == "table" and db.patchUsers or {}) do
        local f, v = famOf(name), E.OutlawVersionFor and E:OutlawVersionFor(name)
        if f and num(v) > num(out[f]) then out[f] = v end
    end
    local me = GuildOS.Marks:MyFam()
    if me and num(GuildOS.VERSION) > num(out[me]) then out[me] = GuildOS.VERSION end
    return out
end
function AL:People()
    local vers = versions()
    local M, s, N = GuildOS.Marks, store(), GuildOS.PetNews
    local A, out = M:Calc(), {}
    for f, a in pairs(A.fam) do
        local m = type(f) == "string" and f ~= "" and M:Member(f)
        if m and m.name and not hidden(m.name) then
            local c, pc, by = waiting(M, f)
            local p = { key = f, name = m.name, bal = M:Balance(f) or 0, shards = max(0, (a.shards or 0) - (a.shardSpent or 0)), crates = c > 0 and c or nil, cratesBy = by, petCrates = pc > 0 and pc or nil, opened = a.crates and #a.crates > 0 and #a.crates or nil }
            -- for the crates that are opened on the phone: what they have, how long since something good, the last free daily one
            local own, day = {}, nil
            for _, b in ipairs(M:PoolKeys()) do if a[b[2]] and a[b[2]][b[3]] then own[#own + 1] = b[1] end end
            p.own = table.concat(own, ",")
            if a.pityT and next(a.pityT) then p.pity = {}; for t = 1, 6 do p.pity[t] = a.pityT[t] or 0 end end
            for k in pairs(a.cinUsed or {}) do local d = tonumber(tostring(k):match("^daily:(%d+)$")); if d and d > (day or 0) then day = d end end
            p.day = day
            local c2, wear = a.petc, {}
            if c2 then
                local got = {}
                for k in pairs(c2.got) do got[#got + 1] = k end
                p.pc = { got = table.concat(got, ","), miss = c2.miss, dry = c2.dry }
            end
            for k in pairs(a.wear or {}) do wear[#wear + 1] = k end
            if #wear > 0 then p.wear = table.concat(wear, ",") end
            p.ver = vers[f]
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
-- Everything a crate can hold, and how it is drawn: the app's server opens crates with this (supabase/migrations, open_crate).
function AL:Prizes()
    local M, P = GuildOS.Marks, GuildOS.Pets
    local out = { week = floor((now() + 3 * DAY) / (7 * DAY)), feat = M:FeaturedPrize(), mult = M.FEATURED_MULT, shards = M.DUPE_SHARDS, pity = M.PITY_BY, items = {} }
    for _, b in ipairs(M:PoolKeys()) do local kp = b[2] == "keep" and M.SHOP_KEEP_BY[b[3]]; out.items[#out.items + 1] = { k = b[1], n = text(kp and kp[2] or M:PrizeNameRaw(b[1]), 60), r = kp and kp[3] or M:PrizeRarity(b[1]) } end
    if P and P.CRATE then
        local c, names = P.CRATE, {}
        local q = { chance = c.chance, sure = c.sure, legend = c.legend, n = c.treats, dye = c.dye, hard = c.hard, dry = c.dry, look = c.look, rare = {}, leg = {}, dyes = P.DYES, looks = P.CRATE_LOOKS, treats = {}, names = names }
        for _, k in ipairs(P.CRATE_PETS) do local l = P.SPECIES[k][7] == "legendary" and q.leg or q.rare; l[#l + 1] = k end
        for _, k in ipairs(P.TREATS) do q.treats[#q.treats + 1] = P.TREAT_NAME[k] end
        for _, k in ipairs(P.DYES) do names["c:" .. k] = P.WEAR_BY["c:" .. k].name end
        for _, l in ipairs(P.CRATE_LOOKS) do for _, k in ipairs(l) do if P.WEAR_BY[k] then names[k] = P.WEAR_BY[k].name end end end
        out.pet = q
    end
    return out
end
-- The kinds of pets there are, so the app never needs a new version for a new one: { names by stage, type, rarity }
function AL:Kinds()
    local P, out = GuildOS.Pets, {}
    for id, sp in pairs(P.SPECIES) do out[id] = { n = sp[2], t = sp[1], r = sp[7], hp = sp[3], pow = sp[4], grd = sp[5], spd = sp[6], s = P.SPECIAL and P.SPECIAL[id] } end
    return out
end
-- What is on, and what comes in the next weeks: { key, name, from, to, what, cmd }
function AL:Festivals()
    local G, M, t, out = GuildOS, GuildOS.Marks, now(), {}
    local function add(key, name, from, to, what, cmd) if from and to and t < to and from < t + 45 * DAY then out[#out + 1] = { key = key, name = name, from = from, to = to, what = what, cmd = cmd } end end
    local N, W, V, L, H = G.NewYear, G.WinterVeil, G.LoveIsInTheAir, G.LunarNewYear, G.Heist
    if N and N.SHOW_FROM then add("newyear", "New Year at the Hideout", N.SHOW_FROM, N.CLOSE_AT, "Resolutions, daily games and the midnight countdown.", "/newyear") end
    for _, w in ipairs(M and M.FEST_CRATES or {}) do
        if w.key == "wv26" then add("veil", "Winter Veil", W and W.SHOW_FROM or w.from, w.to, "The Winter Veil crate is on sale, and everybody gets three free.", "/veil")
        elseif not w.key:match("^lv") and not w.key:match("^ln") then add(w.key, w.name, w.from, w.to, "A festival crate of its own, and three free ones for everybody.") end
    end
    if H and H.SHOW_FROM then add("heist", H.label or "The Great Heist", H.SHOW_FROM, H.CLOSE_AT, "Pick a role and rob the Frozen Vault together.", "/heist") end
    if V and V.SHOW_FROM then add("love", "Love is in the Air", V.SHOW_FROM, V.SHOW_UNTIL, "Send valentines to your guildmates.", "/valentine") end
    if L and L.SHOW_FROM then add("lunar", "Lunar New Year", L.SHOW_FROM, L.SHOW_UNTIL, "Red envelopes, lantern wishes and a fortune a day.", "/lunar") end
    table.sort(out, function(a, b) if a.from ~= b.from then return a.from < b.from end return a.key < b.key end)
    return out
end
function AL:Festival()
    local H, out = GuildOS.Heist, {}
    local l = self:Festivals()
    if #l > 0 then out.list = l end
    local soon = H and H.SHOW_FROM and now() < H.SHOW_FROM and now() > H.SHOW_FROM - 14 * DAY      -- the app shows it, and its games to try
    if H and H.Public and (H:Visible() or soon) and not H.demo then
        local h = soon and { door = 1, pts = 0, from = 0, goal = H.DOORS[1].goal, n = 0, crews = 0 } or H:Public()
        h.doors = {}
        for i, D in ipairs(H.DOORS) do h.doors[i] = { name = D.name, gift = D.gift, open = H:DoorOpen(i) or nil } end
        h.roles = {}
        for i, R in ipairs(H.ROLES) do h.roles[i] = { name = R.name, what = text(R.text, 120), game = text(R.game, 60) } end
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
    for k, fn in pairs({ shop = "Shop", crates = "Crates", prizes = "Prizes", people = "People", kinds = "Kinds", fest = "Festival", doings = "Doings", receipts = "Receipts" }) do
        local ok, v = pcall(self[fn], self)
        if ok then out[k] = v elseif GuildOS.RecordError then GuildOS:RecordError("app export " .. k .. ": " .. tostring(v)) end
    end
    return out
end

----------------------------------------------------------------------
-- What comes in. Each kind of action has one function: it gets the action and gives back "done" or "refused" and a line for the
-- member. A kind this version does not know is left alone: a newer one will take it.
----------------------------------------------------------------------
-- own: only the member's own game may do it. It gives nil while that game is still loading.
local function best(box, kind, name)      -- the pet somebody means: kind and name, or else the strongest of that kind
    local P, hit, top = GuildOS.Pets, nil, -1
    for id, o in pairs(box) do
        if type(o) == "table" and P.Base(id) == kind then
            if name and P.CleanName(o.n) == name then return id end
            if not name or not o.n then local x = tonumber(o.x) or 0; if x > top or (x == top and id < hit) then hit, top = id, x end end
        end
    end
    return hit
end
local function petLine(got)
    local P, l, n = GuildOS.Pets, {}, {}
    if got.pet then l[1] = "a new pet, " .. P.NameOf(got.pet, 1) end
    for _, t in ipairs(type(got.treats) == "table" and got.treats or {}) do if P.TREAT_NAME[t] then n[t] = (n[t] or 0) + 1 end end
    for _, t in ipairs(P.TREATS) do if n[t] then l[#l + 1] = n[t] .. " " .. P.TREAT_NAME[t] end end
    for _, k in ipairs({ got.dye and "c:" .. got.dye or "", got.look or "" }) do local w = P.WEAR_BY[k]; if w and w.name then l[#l + 1] = w.name end end
    return "In your Pet Crate: " .. (#l > 0 and table.concat(l, ", ") or "a surprise. Look on My Pets") .. "."
end
AL.KINDS = {
    -- A test of the whole way round: the app says hello, the game hears it, the app is told.
    hello = { fn = function(a) GuildOS:Print("|cffffd070The Outlaws app says hello|r, from " .. a.who .. "."); return "done", "The game heard you." end },
    -- { id, kind = petitem|petwear|style|keepsake, price }: never for more than the member saw
    shop_buy = { own = true, fn = function(a)
        local M, id, kind, seen = GuildOS.Marks, text(a.args.id, 60), a.args.kind, tonumber(a.args.price)
        if not (id and seen) then return "refused", "The app did not say what to buy." end
        local price
        for _, q in ipairs(M:MyRotation()) do if q.id == id then price = q.price end end
        local L = M:Limited()
        if L and L.id == id then price = L.price end
        if not price then return "refused", "That one is not on your shelf any more. Nothing was paid." end
        if price > seen then return "refused", "It costs " .. price .. " Marks now. Nothing was paid." end
        local item = id:match("^item:(.+)$")
        local P, ok, why, name = GuildOS.Pets, nil, nil, nil
        if kind == "petitem" and item then local w = P.ITEM_BY[item]; name = w and w[2]; ok, why = M:BuyPetItem(item)
        elseif kind == "petwear" then local w = P.WEAR_BY[id]; name = w and w.name; ok, why = M:BuyPetWear(id)
        elseif kind == "style" then ok, why = M:BuyShelfOpt(id); name = ok and why
        elseif kind == "keepsake" then ok, why = M:BuyKeepsake(id); name = ok and why
        else return "refused", "This OutlawOS does not know that." end
        if not ok then return "refused", tostring(why or "That did not work.") end
        if M.onChange then pcall(M.onChange) end
        return "done", "You bought " .. tostring(name or "it") .. " for " .. price .. " Marks."
    end },
    -- { tier = 1 to 7, gift = true } opens one that waits, { tier, price } buys one
    crate_open = { own = true, fn = function(a)
        local M, tier, gift, seen = GuildOS.Marks, tonumber(a.args.tier), a.args.gift == true, tonumber(a.args.price)
        if tier == 7 then
            local P, key = GuildOS.Pets, nil
            if gift then
                local g = M:PetInbox()[1]
                if not g then return "refused", "No Pet Crate is waiting for you any more." end
                key = g.key
            elseif not seen or P.CRATE.price > seen then return "refused", "It costs " .. P.CRATE.price .. " Marks now. Nothing was paid." end
            local got, why = M:BuyPetCrate(nil, key)
            if not got then return "refused", tostring(why or "That did not work.") end
            return "done", petLine(got)
        end
        local cr = tier and M.CRATES[tier]
        if not cr then return "refused", "The app did not say which crate." end
        local ok, name, prize, gold
        if gift then
            local key
            for _, g in ipairs(M:CrateInbox()) do if g.tier == tier then key = g.key break end end
            if not key then return "refused", "No " .. cr.name .. " is waiting for you any more." end
            ok, name, prize, gold = M:OpenGift(key)
        else
            if not seen or cr.price > seen then return "refused", "It costs " .. cr.price .. " Marks now. Nothing was paid." end
            ok, name, prize, gold = M:BuyCrate(tier)
        end
        if not ok then return "refused", tostring(name or "That did not work.") end
        if M.onChange then pcall(M.onChange) end
        local rar = prize and M:PrizeRarity(prize)
        return "done", "In your " .. cr.name .. ": " .. tostring(name) .. (rar and " (" .. rar .. ")" or "") .. (gold and ", and gold" or "") .. "."
    end },
    -- A crate that was opened on the phone (3.17.00). The server drew what is in it, with the same odds: { tier, gift, daily, price, prize },
    -- and for a Pet Crate (tier 7) { pet, treats = "021000", dye, look, more } instead of prize. a.at is when.
    crate_app = { own = true, fn = function(a)
        local M, q = GuildOS.Marks, a.args
        local tier, price = tonumber(q.tier), tonumber(q.price)
        if tier == 7 then
            local function w(v, pat) return type(v) == "string" and v:match(pat) or "" end
            local got, why = M:AppPetCrate({ at = a.at, gift = q.gift == true, price = price,
                text = "app/" .. math.floor(a.at) .. "/" .. w(q.pet, "^%l+$") .. "/" .. w(q.treats, "^%d+$") .. "/" .. w(q.dye, "^%l+$") .. "/" .. w(q.look, "^%l:%l+$") .. "/" .. (q.more == true and 1 or 0) })
            if not got then return "refused", tostring(why or "That did not work.") end
            return "done", petLine(got)
        end
        local ok, name, prize, gold = M:AppCrate({ tier = tier, at = a.at, gift = q.gift == true, daily = q.daily == true, price = price, prize = q.prize })
        if not ok then return "refused", tostring(name or "That did not work.") end
        if M.onChange then pcall(M.onChange) end
        return "done", "You got " .. tostring(name) .. "." .. (gold and " And there was gold in the crate too! Look in your Inventory." or "")
    end },
    -- { act = stroke|feed|pal|name, kind, name, to }
    pet_care = { own = true, fn = function(a)
        local P = GuildOS.Pets
        local d = P and P:DB()
        if not d or not next(d.own) then return "refused", "You have no pets yet. Pick your first in game with /pets." end
        local id = type(a.args.kind) == "string" and best(d.own, a.args.kind, P.CleanName(a.args.name))
        if not id then return "refused", "The game did not find that pet." end
        local act, out = a.args.act, nil
        if act == "stroke" then
            local n, treat = P:Stroke(id)
            if (n or 0) == 0 then return "refused", P:Called(id) .. " was petted today already. Come back tomorrow!" end
            out = P:Called(id) .. " loved that." .. (treat and " It found a " .. P.TREAT_NAME[treat] .. " for you." or "")
        elseif act == "feed" then
            local have, t = P:Treats(), nil
            local fav = P.FAV[id]
            if fav and (have[fav] or 0) > 0 then t = fav else for _, k in ipairs(P.TREATS) do if (have[k] or 0) > 0 and (not t or have[k] > have[t]) then t = k end end end
            if not t then return "refused", "You have no treats. Pet Crates have some inside." end
            local n, like = P:Feed(id, t)
            if not n then return "refused", tostring(like) end
            out = P:Called(id) .. " ate a " .. P.TREAT_NAME[t] .. (like and ", its favorite!" or ".")
        elseif act == "pal" then
            d.pal = id
            out = P:Called(id) .. " is your companion now."
        elseif act == "name" then
            local n = P.CleanName(a.args.to)
            if not n then return "refused", "That name does not work. Letters and spaces, up to 24." end
            d.own[id].n = n
            out = "Your pet is called " .. n .. " now."
        else return "refused", "This OutlawOS does not know that." end
        if GuildOS.PetsPage and GuildOS.PetsPage.IsOpen and GuildOS.PetsPage:IsOpen() then GuildOS.PetsPage:Paint() end
        if GuildOS.PetPal and GuildOS.PetPal.Refresh then pcall(GuildOS.PetPal.Refresh, GuildOS.PetPal) end
        if GuildOS.PetNews and GuildOS.PetNews.Changed then pcall(GuildOS.PetNews.Changed, GuildOS.PetNews) end
        return "done", out
    end },
    -- { ev, s = yes|maybe|no, role }: an answer on the calendar. Like one from Discord: any officer's game enters it, and the newest
    -- answer counts, wherever it was given (Modules/DiscordRaids.lua, Seats).
    rsvp = { fn = function(a)
        local Cal, D, id, s = GuildOS.Calendar, GuildOS.DiscordRaids, text(a.args.ev, 64), a.args.s
        local e = id and Cal and Cal:GetEvents()[id]
        if not (e and D and D.Seats) or e.canceled then return "refused", "That event is not on the calendar any more." end
        if (tonumber(e.when) or 0) < now() - 3600 then return "refused", "That event is over." end
        local role = ({ TANK = "T", HEALER = "H" })[a.args.role] or "D"
        D:Seats({ ev = id, seen = {} }, { signups = { { n = a.who, r = role, s = s == "yes" and "yes" or s == "maybe" and "wait" or "no", at = a.at } } })
        local r
        for _, x in pairs(e.rsvps or {}) do if type(x) == "table" and x.name and x.name:lower() == a.who:lower() then r = x end end
        local title = text(e.title, 60) or "the event"
        if not r then if s == "no" then return "done", "You're not down for " .. title .. "." end return "refused", "The game did not find you on the roster." end
        return "done", (r.status == "yes" and "You're going to " or r.status == "wait" and "You're on standby for " or "You're not coming to ") .. title .. "."
    end },
    -- { role = 1 to 4 }: my part in the Great Heist
    fest_role = { own = true, fn = function(a)
        local H, n = GuildOS.Heist, tonumber(a.args.role)
        if not (H and H.SetRole and n and H.ROLES[n]) then return "refused", "No festival is on." end
        local ok, why = H:SetRole(n)
        if not ok then return "refused", tostring(why or "That did not work.") end
        return "done", "You are the " .. H.ROLES[n].name .. ". Your jobs for today are in game too: type /heist."
    end },
    -- the day's mini-game, won on the phone. { role }: whoever changed roles since plays the new one
    fest_game = { own = true, fn = function(a)
        local H = GuildOS.Heist
        if not (H and H.PhoneGame) then return "refused", "No festival is on." end
        if tonumber(a.args.role) ~= H:Mine().r then return "refused", "That was another role's mini-game." end
        local ok, why = H:PhoneGame(a.at)
        return ok and "done" or "refused", why
    end },
    -- everything that is open to me: doors, days, my cut
    fest_collect = { own = true, fn = function()
        local H = GuildOS.Heist
        if not (H and H.CollectAll) then return "refused", "No festival is on." end
        local ok, why = H:CollectAll()
        return ok and "done" or "refused", why
    end },
    -- a battle against the computer on the phone: { kind, name, won, skill }. It counts as practice, with the day's limit of practice.
    pet_battle = { own = true, fn = function(a)
        local P = GuildOS.Pets
        local d = P and P:DB()
        local id = d and type(a.args.kind) == "string" and best(d.own, a.args.kind, P.CleanName(a.args.name))
        if not id then return "refused", "The game did not find that pet." end
        local n, before, lv = P:Learn(id, a.args.won == true, true, ({ easy = 0.6, normal = 1, hard = 1.5 })[a.args.skill] or 1)
        if (n or 0) <= 0 then return "refused", P:Called(id) .. " has practiced enough for today." end
        return "done", P:Called(id) .. " learned " .. n .. " experience." .. (lv > before and " It is level " .. lv .. " now!" or "")
    end },
}
function AL:Receipts()
    local s, out = store(), {}
    for id, r in pairs(s and s.receipts or {}) do out[#out + 1] = { id = id, st = r.st, text = r.text, at = r.at } end
    table.sort(out, function(a, b) return a.at < b.at end)
    return #out > 0 and out or nil
end
local function good(a) return type(a) == "table" and type(a.id) == "string" and a.id:match("^[%w%-]+$") and #a.id <= 40 and type(a.who) == "string" and #a.who <= 48 and type(a.kind) == "string" end
local function mine() local M = GuildOS.Marks; return M and M.MyFam and M:MyFam() or nil end
-- Does one action here, once. Returns how it went, or nil when this game cannot do it (now).
function AL:Run(a)
    local s, K = store(), self.KINDS[a.kind]
    if not (s and K) or s.done[a.id] then return nil end
    local act = { id = a.id, who = text(a.who, 48) or "?", fam = famOf(a.who), kind = a.kind, args = type(a.args) == "table" and a.args or {}, at = tonumber(a.at) or now() }
    if K.own and (not act.fam or act.fam ~= mine()) then return nil end
    s.done[a.id] = now()      -- first: an error must not make it happen twice
    local ok, st, line = pcall(K.fn, act)
    if not ok then if GuildOS.RecordError then GuildOS:RecordError("app action " .. a.kind .. ": " .. tostring(st)) end st, line = "refused", "Something went wrong in the game." end
    st, line = st == "done" and "done" or "refused", text(line, 200)
    if K.own and line then GuildOS:Print("|cffffd070From your Outlaws app:|r " .. line) end
    local q = { id = a.id, st = st, text = line, at = now() }
    if K.own then s.mineR = s.mineR or {}; s.mineR[a.id] = q end      -- for whoever asks again: the first answer can get lost
    return q
end
function AL:Note(q) local s = store(); if s and q and not (s.receipts[q.id] and s.receipts[q.id].st == "done") then s.receipts[q.id] = { st = q.st, text = q.text, at = q.at or now() } end end
function AL:Take()
    local box, s = _G.OutlawOSAppInbox, store()
    if type(box) ~= "table" or box.v ~= self.V or type(box.actions) ~= "table" or not s then return 0 end
    if not officer() then return 0 end
    if not mine() then return 0, true end      -- my own Marks are still loading: look again in a while
    local t, n = now(), 0
    for id, at in pairs(s.done) do if t - at > 60 * DAY then s.done[id] = nil end end
    for id, q in pairs(s.receipts) do if t - q.at > 14 * DAY then s.receipts[id] = nil end end
    self.relay = {}
    for i = 1, min(#box.actions, 200) do
        local a = box.actions[i]
        if good(a) and not s.done[a.id] and not s.receipts[a.id] then
            local K = self.KINDS[a.kind]
            if K then
                local q = self:Run(a)
                if q then self:Note(q); n = n + 1
                elseif K.own and famOf(a.who) then self.relay[#self.relay + 1] = a end      -- for somebody else's game
            end
        end
    end
    self:Relay()
    return n
end
-- Passes on what is for others, while somebody of that family is on.
local function online(f)
    local R = GuildOS:RosterSnapshot()
    for i = 1, R.n do local m = R.rows[i]; if m and m.online and famOf(m.name) == f then return true end end
    return false
end
function AL:Relay()
    local S, out, here = GuildOS.SyncService, {}, {}
    if not (S and self.relay and self.relay[1] and officer()) then return 0 end
    for _, a in ipairs(self.relay) do
        local f = famOf(a.who)
        if here[f] == nil then here[f] = online(f) end
        if here[f] and #out < 15 and now() - (a.told or 0) > 240 then a.told = now(); out[#out + 1] = { id = a.id, who = a.who, kind = a.kind, args = a.args, at = a.at } end
    end
    if #out > 0 then S:Publish("petbox", "act", { l = out }) end
    return #out
end
function AL:HearAct(env, sender)
    local d = env.data
    if env.act == "act" and officer(sender) and type(d.l) == "table" then
        local out = {}
        for i = 1, min(#d.l, 15) do
            local a = d.l[i]
            if good(a) and self.KINDS[a.kind] and self.KINDS[a.kind].own and mine() and famOf(a.who) == mine() then
                local s = store()
                out[#out + 1] = s and s.mineR and s.mineR[a.id] or self:Run(a)
            end
        end
        if #out > 0 then GuildOS.SyncService:Publish("petbox", "rcpt", { r = out }) end
    elseif env.act == "rcpt" and type(d.r) == "table" then
        local s, f = store(), famOf(sender)
        for i = 1, min(#d.r, 15) do
            local q = d.r[i]
            if type(q) == "table" and type(q.id) == "string" and q.id:match("^[%w%-]+$") and #q.id <= 40 and (q.st == "done" or q.st == "refused") then
                if f and f == mine() and s then s.done[q.id] = s.done[q.id] or now() end      -- another computer of mine did it
                if officer() then
                    for j = #(self.relay or {}), 1, -1 do
                        local a = self.relay[j]
                        if a.id == q.id and famOf(a.who) == f then self:Note({ id = q.id, st = q.st, text = text(q.text, 200), at = now() }); table.remove(self.relay, j) end
                    end
                end
            end
        end
    end
end

function AL:Initialize()
    local S = GuildOS.SyncService
    if S then S.GUILD_ONLY_DOMAINS.petbox = true; S:On("petbox", function(env, sender)
        if (env.act == "act" or env.act == "rcpt") and type(env.data) == "table" then AL:HearAct(env, sender) else AL:Hear(env, sender) end
    end) end
    local tries = 0
    local function take() tries = tries + 1; GuildOS:SafeCall(function() local _, wait = AL:Take(); if wait and tries < 20 then after(15, take) end end) end
    after(30, take)
    GuildOS.Compat.NewIdleTicker(300, function() GuildOS:SafeCall(function() AL:Relay() end) end)
    after(60, function() local s = store(); for id, q in pairs(s and s.mineR or {}) do if now() - (q.at or 0) > 21 * DAY then s.mineR[id] = nil end end end)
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
