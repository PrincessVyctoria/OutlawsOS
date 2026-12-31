-- UI/PetCompare.lua: two pets side by side. Their stats, their moves, and who would win: the answer comes from playing it out.
local GuildOS = _G.GuildOS
local P, B, V = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage
if not (P and B and V and P.RULES) then return end
local C = {}
GuildOS.PetCompare = C

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT, GREEN = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.72, 0.70, 0.64 }, { 0.62, 0.92, 0.62 }
local floor, max, min, sin = math.floor, math.max, math.min, math.sin
local function clock() return GetTime and GetTime() or 0 end
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function plain(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER") end
local STAT = { { "Health", "hp", 125 }, { "Power", "pow", 27 }, { "Defense", "grd", 14.5 }, { "Speed", "spd", 20 } }
C.FIGHTS = 240
-- How often a beats b, out of 100, when both play well.
function C.Odds(a, b)
    local w = 0
    local R = math.random
    for i = 1, C.FIGHTS do
        local flip = i % 2 == 0
        local x, y = flip and b or a, flip and a or b
        local g = P.NewBattle(R(1, 2e9), x.id, x.lv, y.id, y.lv, x.fit, y.fit)
        while not g.over do P.Stir(g, R(1, 2e9)); P.Turn(g, P.Think(g, "a", R(), "hard"), P.Think(g, "b", R(), "hard")) end
        w = w + (g.winner == "draw" and 0.5 or (g.winner == "a") ~= flip and 1 or 0)
    end
    return floor(100 * w / C.FIGHTS + 0.5)
end
local function info(id, lv) local own = P:Own(id); return { id = id, lv = own and P:Level(id) or lv or 1, fit = own and P:Fit(id) or {}, own = own ~= nil } end

function C:Build()
    local f = CreateFrame("Frame", "OutlawOSPetCompare", UIParent); self.f = f
    f:SetSize(740, 560); f:SetPoint("CENTER", 0, 30); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.05, 0.08, 0.15, 1)
    local t = txt(f, 26, GOLD); t:SetPoint("TOP", 0, -14); t:SetText("Compare")
    local x = GuildOS.MarksPanel.mkBtn(f, "X", 34, 34, "dark", 14); x:SetPoint("TOPRIGHT", -12, -12); x:SetScript("OnClick", function() f:Hide() end)
    f.side = {}
    for i = 1, 2 do
        local o = {}; f.side[i] = o
        local cx = i == 1 and 185 or 555
        o.box = CreateFrame("Frame", nil, f); o.box:SetSize(300, 200); o.box:SetPoint("TOP", f, "TOPLEFT", cx, -50)
        o.tex = o.box:CreateTexture(nil, "ARTWORK")
        o.n = txt(f, 20, IVORY); o.n:SetPoint("TOP", o.box, "BOTTOM", 0, -4); o.n:SetWidth(260)
        o.k = plain(f, 13, SOFT); o.k:SetPoint("TOP", o.n, "BOTTOM", 0, -4); o.k:SetWidth(320)
        for d = -1, 1, 2 do
            local q = GuildOS.MarksPanel.mkBtn(f, d < 0 and "<" or ">", 38, 38, "dark", 18); q:SetPoint("CENTER", o.box, "CENTER", d * 138, 0); q:SetScript("OnClick", function() C:Step(i, d) end)
        end
    end
    f.rows = {}
    for i, s in ipairs(STAT) do
        local r, y = {}, -318 - (i - 1) * 32
        f.rows[i] = r
        r.n = plain(f, 14, SOFT); r.n:SetPoint("TOP", 0, y); r.n:SetText(s[1])
        for k = 1, 2 do
            local bg = f:CreateTexture(nil, "ARTWORK"); bg:SetSize(230, 12); bg:SetPoint(k == 1 and "TOPRIGHT" or "TOPLEFT", f, "TOP", k == 1 and -48 or 48, y - 2); bg:SetColorTexture(0.10, 0.14, 0.22, 1)
            local fl = f:CreateTexture(nil, "ARTWORK", nil, 1); fl:SetHeight(12); fl:SetPoint(k == 1 and "RIGHT" or "LEFT", bg)
            local v = plain(f, 14, IVORY, k == 1 and "RIGHT" or "LEFT"); v:SetPoint(k == 1 and "RIGHT" or "LEFT", bg, k == 1 and "LEFT" or "RIGHT", k == 1 and -8 or 8, 0)
            r[k] = { fill = fl, v = v }
        end
    end
    f.odds = txt(f, 20, GOLD); f.odds:SetPoint("TOP", 0, -460); f.odds:SetWidth(690)
    f.why = plain(f, 13, SOFT); f.why:SetPoint("TOP", f.odds, "BOTTOM", 0, -6); f.why:SetWidth(690); f.why:SetWordWrap(true)
    f:Hide()
    f:SetScript("OnHide", function() f:SetScript("OnUpdate", nil); for _, o in ipairs(f.side) do o.tex:SetTexture(nil) end end)
    if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSPetCompare") end
end
function C:Open()
    local all = P:Listed()
    if not self.f then self:Build() end
    if self.f:IsShown() then self.f:Hide(); return end
    self.a = V.sel or all[1]
    if not self.b or self.b == self.a then
        self.b = nil
        for _, id in ipairs(all) do if id ~= self.a and P:Own(id) and not self.b then self.b = id end end
        self.b = self.b or (all[1] ~= self.a and all[1] or all[2])
    end
    self.f:Show(); self.f:Raise(); self:Paint()
    self.f:SetScript("OnUpdate", function(_, el) C:Tick(el) end)
end
function C:Step(i, d)
    local all, key = P:Listed(), i == 1 and "a" or "b"
    local other, at = i == 1 and self.b or self.a, 1
    for k, id in ipairs(all) do if id == self[key] then at = k end end
    repeat at = (at - 1 + d) % #all + 1 until all[at] ~= other
    self[key] = all[at]; self:Paint()
end
function C:Paint()
    local f = self.f
    local x = info(self.a)
    local y = info(self.b, x.lv)
    if not x.own then x = info(self.a, y.lv) end
    self.x, self.y = x, y
    local sx, sy = P.Stats(x.id, x.lv), P.Stats(y.id, y.lv)
    for i, d in ipairs({ x, y }) do
        local o = f.side[i]
        o.key = B.Sheet(d.id, d.lv, d.own and P:Founder(d.id)); o.tex:SetTexture(MEDIA .. "pet_" .. o.key); o.tex.outfit = d.own and P:Outfit(d.id) or nil
        o.n:SetText(d.own and P:Called(d.id) or P.NameOf(d.id, d.lv))
        o.k:SetText(P.TYPE_NAME[P.SPECIES[d.id][1]] .. ", level " .. d.lv .. (d.own and "" or " (not yours yet)") .. "  \194\183  " .. P.SpecialOf(d.id, d.fit.alt) .. (d.fit.perk and ("  \194\183  " .. P.PERK_BY[d.fit.perk][2]) or ""))
    end
    for i, s in ipairs(STAT) do
        local a, b = sx[s[2]], sy[s[2]]
        for k, v in ipairs({ a, b }) do
            local r = f.rows[i][k]
            local better = k == 1 and a > b + 0.05 or k == 2 and b > a + 0.05
            r.fill:SetWidth(max(1, 230 * min(1, v / s[3]))); r.fill:SetColorTexture(better and 0.40 or 0.70, better and 0.72 or 0.56, better and 0.45 or 0.28, 1)
            r.v:SetText(floor(v + 0.5)); local c = better and GREEN or IVORY; r.v:SetTextColor(c[1], c[2], c[3])
        end
    end
    local p = C.Odds(x, y)
    local n1, n2 = f.side[1].n:GetText(), f.side[2].n:GetText()
    f.odds:SetText(p >= 47 and p <= 53 and "An even match!" or (p > 50 and n1 or n2) .. " wins about " .. max(p, 100 - p) .. " in 100")
    local ta, tb = P.SPECIES[x.id][1], P.SPECIES[y.id][1]
    local up = P.BEATS[ta] == tb and ta or P.BEATS[tb] == ta and tb
    f.why:SetText((up and (P.TYPE_NAME[up] .. " is strong against " .. P.TYPE_NAME[P.BEATS[up]] .. ". ") or "Neither type has an edge. ") .. "Worked out by playing " .. C.FIGHTS .. " battles just now. The player matters more.")
end
function C:Tick(el)
    self.acc = (self.acc or 0) + el
    if self.acc < 0.05 then return end
    self.acc = 0
    local t = clock()
    for i, o in ipairs(self.f.side) do B.Put(o.tex, o.box, o.key, (t + i * 1.3) % 3.6 < 0.15 and 2 or 1, 150, 190, 186 + 2 * sin(t * 2.6 + i), i == 2) end
end
