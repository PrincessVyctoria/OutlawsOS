-- Modules/Donors.lua: who gave gold to the guild bank, and the badge and plaque that come with it.
-- The gold comes from the bank's own ledger (Modules/GuildBank.lua), which goes back to when the guild started using it; an
-- officer can add what was given before that, a line for the plaque, and one special sign. A whole alt family counts as one.
-- What officers hold travels in the shared record "donors" (UI/EKO.lua, SetShared), so everybody sees the same wall:
--   { m = { [family] = { a = gold the ledger has shown, g = gold an officer added, l = line, h = hidden, t = when } }, sign = { s = text, t = when } }
local GuildOS = _G.GuildOS
if not GuildOS then return end
local D = {}
GuildOS.Donors = D

local floor, max, min = math.floor, math.max, math.min
local function now() return (GetServerTime and GetServerTime()) or time() end
local function eko() return GuildOS.EKO end
local function marks() return GuildOS.Marks end
D.TIERS = {
    { gold = 25,   id = "copper", name = "Copper Donor",    rgb = { 0.93, 0.58, 0.36 } },
    { gold = 50,   id = "silver", name = "Silver Donor",    rgb = { 0.84, 0.86, 0.92 } },
    { gold = 100,  id = "gold",   name = "Gold Donor",      rgb = { 1.00, 0.84, 0.40 } },
    { gold = 500,  id = "ruby",   name = "Ruby Donor",      rgb = { 1.00, 0.45, 0.48 } },
    { gold = 1000, id = "legend", name = "Legendary Donor", rgb = { 0.80, 0.58, 1.00 } },
}
D.LINE, D.SIGN, D.MOST = 44, 90, 1000000

function D.TierOf(gold)
    local n = 0
    for i, t in ipairs(D.TIERS) do if (gold or 0) >= t.gold then n = i end end
    return n
end
local function clean(s, n)
    if type(s) ~= "string" then return nil end
    s = s:gsub("[|%c]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if s == "" then return nil end
    s = s:sub(1, n)
    return (s:gsub("[\194-\244][\128-\191]*$", function(c) local need = c:byte() >= 240 and 4 or c:byte() >= 224 and 3 or 2; return #c >= need and c or "" end))
end
local function num(v, lo, hi) v = tonumber(v); if not v or v ~= v then return nil end return max(lo, min(hi, floor(v))) end

-- The shared record, checked: it came from another client.
function D:Data()
    local e = eko()
    local r = e and e.GetShared and e:GetShared("donors")
    local out = { m = {} }
    if type(r) ~= "table" then return out end
    for k, v in pairs(type(r.m) == "table" and r.m or {}) do
        if type(k) == "string" and #k <= 60 and type(v) == "table" then
            out.m[k] = { a = num(v.a, 0, D.MOST) or 0, g = num(v.g, -D.MOST, D.MOST) or 0, l = clean(v.l, D.LINE), h = v.h and true or nil, t = num(v.t, 0, 2 ^ 40) or 0 }
        end
    end
    if type(r.sign) == "table" then out.sign = { s = clean(r.sign.s, D.SIGN), t = num(r.sign.t, 0, 2 ^ 40) or 0 } end
    return out
end
-- Two officers' copies: the newer word on each family, and the most gold either ledger has shown.
function D.Merge(mine, theirs)
    local out = { m = {} }
    for _, r in ipairs({ mine, theirs }) do
        for k, v in pairs(type(r.m) == "table" and r.m or {}) do
            if type(v) == "table" then
                local c = out.m[k]
                local a = max(c and c.a or 0, num(v.a, 0, D.MOST) or 0)
                local w = (not c or (tonumber(v.t) or 0) >= c.t) and v or c
                out.m[k] = { a = a, g = num(w.g, -D.MOST, D.MOST) or 0, l = w.l, h = w.h, t = tonumber(w.t) or 0 }
            end
        end
        if type(r.sign) == "table" and (not out.sign or (tonumber(r.sign.t) or 0) >= (tonumber(out.sign.t) or 0)) then out.sign = r.sign end
    end
    return out
end
if GuildOS.EKO then GuildOS.EKO.SharedMerge = GuildOS.EKO.SharedMerge or {}; GuildOS.EKO.SharedMerge.donors = D.Merge end

-- Gold my own copy of the bank's ledger has seen, by family.
function D:Ledger()
    local B, M, out = GuildOS.GuildBank, marks(), {}
    if not (B and B.Contributions and M) then return out end
    local ok, all = pcall(B.Contributions, B)
    for name, r in pairs(ok and type(all) == "table" and all or {}) do
        local f = (r.dg or 0) > 0 and M:Fam(name)
        if f then out[f] = (out[f] or 0) + r.dg / 10000 end
    end
    for f, g in pairs(out) do out[f] = min(D.MOST, floor(g + 0.0001)) end
    return out
end
-- The day the ledger starts: what was given before that has to be added by hand.
function D:Since()
    local B = GuildOS.GuildBank
    local ok, s = pcall(function() return B:Store() end)
    local first
    for _, e in ipairs(ok and type(s) == "table" and s.ledger or {}) do if e.k == 0 and e.t and (not first or e.t < first) then first = e.t end end
    return first
end
function D:Total(fam, data, led)
    data, led = data or self:Data(), led or self:Ledger()
    local v = data.m[fam]
    return max(0, max(v and v.a or 0, led[fam] or 0) + (v and v.g or 0)), v
end
-- Everybody with a plaque, most first: { { fam, name, gold, tier, line, hidden }, ... }. `all`: also hidden ones and the first steps.
function D:List(all)
    local M = marks()
    if not M then return {} end
    local data, led, seen, out = self:Data(), self:Ledger(), {}, {}
    local function add(f)
        if seen[f] then return end
        seen[f] = true
        local g, v = self:Total(f, data, led)
        local t = D.TierOf(g)
        if (all or (t > 0 and not (v and v.h))) and M:Member(f) then out[#out + 1] = { fam = f, name = M:Proper(f), gold = g, tier = t, line = v and v.l, hidden = v and v.h, extra = v and v.g or 0 } end
    end
    for f in pairs(data.m) do add(f) end
    for f in pairs(led) do add(f) end
    table.sort(out, function(a, b) if a.gold ~= b.gold then return a.gold > b.gold end return a.fam < b.fam end)
    return out
end
-- The badge of a member, or nil.
function D:Badge(name)
    local M = marks()
    local f = M and name and M:Fam(name)
    if not f then return nil end
    local g, v = self:Total(f)
    local t = D.TierOf(g)
    if t == 0 or (v and v.h) then return nil end
    return t, D.TIERS[t], v and v.l
end

local function save(data) local e = eko(); return e and e.SetShared and e:SetShared("donors", data, "NORMAL") or false end
-- What the ledger shows goes into the record too, so it stays when old lines leave the ledger, and members who never
-- open the bank see it. Returns whether anything grew.
local function fill(data, led)
    local more = false
    for f, g in pairs(led) do
        local v = data.m[f]
        if g > (v and v.a or 0) then data.m[f] = v or { a = 0, g = 0, t = 0 }; data.m[f].a = g; more = true end
    end
    return more
end
function D:Share()
    if not GuildOS:IsOfficer() then return end
    local data = self:Data()
    if fill(data, self:Ledger()) then save(data) end
end
-- gold: given before the ledger (may be below 0, to take off gold that was the guild's own). Returns true, or false and why.
function D:Set(name, gold, line, hidden)
    if not GuildOS:IsOfficer() then return false, "Officers only." end
    local M = marks()
    local m = M and name and M:Member(name)
    if not m then return false, "Nobody in the guild is called that." end
    local f = M:Fam(m.name or name)
    local data = self:Data()
    fill(data, self:Ledger())
    local v = data.m[f] or { a = 0 }
    v.g, v.l, v.h, v.t = num(gold, -D.MOST, D.MOST) or 0, clean(line, D.LINE), hidden and true or nil, now()
    data.m[f] = v
    if not save(data) then return false, "Could not save." end
    return true, f
end
function D:SetSign(text)
    if not GuildOS:IsOfficer() then return false, "Officers only." end
    local data = self:Data()
    fill(data, self:Ledger())
    data.sign = { s = clean(text, D.SIGN), t = now() }
    return save(data)
end
function D:Sign() local s = self:Data().sign; return s and s.s or nil end

-- A thank you, once for every badge I reach.
function D:Thank()
    local db, M = GuildOS.db, marks()
    local f = db and M and M:MyFam()
    if not f then return end
    local t = D.TierOf((self:Total(f)))
    if t <= (tonumber(db.donorTier) or 0) then return end
    db.donorTier = t
    if GuildOS.Print then GuildOS:Print("Thank you for your gold! You earned the |cffffd070" .. D.TIERS[t].name .. "|r badge and a plaque on the Donor Wall. See it with /donors.") end
    return t
end
if GuildOS.Compat and GuildOS.Compat.After then
    GuildOS.Compat.After(100, function() GuildOS:SafeCall(D.Thank, D) end)
    GuildOS.Compat.After(150 + math.random(0, 120), function() GuildOS:SafeCall(D.Share, D) end)
end

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("donors", function()
        if D.TierOf(24) ~= 0 or D.TierOf(25) ~= 1 or D.TierOf(99) ~= 2 or D.TierOf(100) ~= 3 or D.TierOf(1000) ~= 5 then return false, "tiers" end
        local a = { m = { x = { a = 10, g = 5, t = 1, l = "old" }, y = { a = 1, g = 0, t = 1 } } }
        local b = { m = { x = { a = 7, g = 9, t = 2, l = "new" } }, sign = { s = "hi", t = 3 } }
        local p, q = D.Merge(a, b), D.Merge(b, a)
        if p.m.x.a ~= 10 or p.m.x.g ~= 9 or q.m.x.l ~= "new" or not q.m.y or p.sign.s ~= "hi" or q.sign.s ~= "hi" then return false, "merge" end
        return true
    end)
end
