-- UI/PetHome.lua: a home for your pets. Pick a room, put furniture where you like (drag it; right-click turns it round, shift-
-- click puts it away) and your pets stroll about in it. Guildmates can come and look. What a home is, is in Modules/PetLife.lua.
local GuildOS = _G.GuildOS
local P, B, V, L = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage, GuildOS and GuildOS.PetLife
if not (P and B and V and L) then return end
local H = {}
GuildOS.PetHome = H

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local ART = GuildOS.PetArt
local IVORY, GOLD, SOFT, GREEN, RED = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.72, 0.70, 0.64 }, { 0.62, 0.92, 0.62 }, { 0.95, 0.55, 0.45 }
local floor, min, max, sin, abs, random = math.floor, math.min, math.max, math.sin, math.abs, math.random
local RW, RH, BAR = 880, 550, 118
local TOP, LOW = 330, 530                                 -- how far back and how far in front something can stand
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function plain(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "LEFT") end
local function button(p, t, w, h, style, size) return GuildOS.MarksPanel.mkBtn(p, t, w, h, style or "dark", size or 14) end
local function clock() return GetTime and GetTime() or 0 end
local function depth(y) return 0.78 + 0.32 * (y - TOP) / (LOW - TOP) end
local function balance() local M = GuildOS.Marks; return M:Balance(M.me()) end

function H:Build()
    local f = CreateFrame("Frame", "OutlawOSPetHome", UIParent); self.f = f
    f:SetSize(RW + 8, RH + BAR + 8); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.05, 0.08, 0.15, 1)
    local a = CreateFrame("Frame", nil, f); f.area = a; a:SetSize(RW, RH); a:SetPoint("TOPLEFT", 4, -4); if a.SetClipsChildren then a:SetClipsChildren(true) end
    f.bg = a:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    f.hud = CreateFrame("Frame", nil, f); f.hud:SetAllPoints(a); f.hud:SetFrameLevel(a:GetFrameLevel() + 40)
    local v = f.hud:CreateTexture(nil, "BACKGROUND"); v:SetPoint("TOPLEFT"); v:SetPoint("TOPRIGHT"); v:SetHeight(56); v:SetColorTexture(0.02, 0.03, 0.07, 0.6)
    f.title = txt(f.hud, 26, GOLD, "LEFT"); f.title:SetPoint("TOPLEFT", 18, -12)
    f.msg = txt(f.hud, 15, IVORY); f.msg:SetPoint("BOTTOM", 0, 12); f.msg:SetWidth(700)
    local x = button(f.hud, "X", 34, 34); x:SetPoint("TOPRIGHT", -10, -10); x:SetScript("OnClick", function() f:Hide() end)
    f.edit = button(f.hud, "Decorate", 120, 34, "gold", 14); f.edit:SetPoint("RIGHT", x, "LEFT", -8, 0); f.edit:SetScript("OnClick", function() H.mode = not H.mode and "d" or nil; H:Paint() end)
    f.treat = button(f.hud, "Give a treat", 140, 34, "gold", 14); f.treat:SetPoint("RIGHT", x, "LEFT", -8, 0); f.treat:SetScript("OnClick", function() H:Treat() end)
    f.trade = button(f.hud, "Trade", 96, 34, "dark", 14); f.trade:SetPoint("RIGHT", f.treat, "LEFT", -8, 0); f.trade:SetScript("OnClick", function() H.swap = not H.swap; H.page, H.ask = 1, nil; H:Paint() end)
    f.pets, f.items, f.cells = {}, {}, {}
    f.tabD = button(f, "Furniture", 104, 28, "dark", 13); f.tabD:SetPoint("BOTTOMLEFT", 12, BAR - 34); f.tabD:SetScript("OnClick", function() H.mode, H.page = "d", 1; H:Paint() end)
    f.tabG = button(f, "Rooms", 104, 28, "dark", 13); f.tabG:SetPoint("LEFT", f.tabD, "RIGHT", 6, 0); f.tabG:SetScript("OnClick", function() H.mode, H.page = "g", 1; H:Paint() end)
    f.hint = plain(f, 12, SOFT); f.hint:SetPoint("LEFT", f.tabG, "RIGHT", 14, 0); f.hint:SetWidth(470)
    f.marks = plain(f, 13, IVORY, "RIGHT"); f.marks:SetPoint("BOTTOMRIGHT", -16, BAR - 27)
    f.about = txt(f, 16, IVORY); f.about:SetPoint("BOTTOM", 0, 46); f.about:SetWidth(RW - 40); f.about:SetWordWrap(true)
    f:Hide()
    f:SetScript("OnHide", function() H:Drop() end)
    if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSPetHome") end
end
function H:Drop()
    local f = self.f
    f:SetScript("OnUpdate", nil); f.bg:SetTexture(nil); self.bgOn = nil
    for _, p in ipairs(f.pets) do p.tex:SetTexture(nil); p:Hide() end
    for _, i in ipairs(f.items) do B.Item(i.tex, nil); i:Hide() end
    for _, c in ipairs(f.cells) do B.Item(c.ic, nil); c.ic:SetTexture(nil) end
    self.mode, self.sel, self.swap = nil, nil, nil
end
-- who: nil for my own.
function H:Open(who)
    if not self.f then self:Build() end
    local me = GuildOS.Compat.PlayerName() or ""
    if who and who:match("^([^-]+)"):lower() == me:lower() then who = nil end
    self.who, self.mode, self.page, self.sel, self.swap = who, nil, 1, nil, nil
    self.home = who and L:HomeOf(who) or L:Home()
    local list = {}
    if who then for _, e in ipairs(GuildOS.PetNews and GuildOS.PetNews:Of(who) or {}) do list[#list + 1] = { id = e.id, lv = e.lv, name = e.name, w = e.w } end
    else
        local d, had = P:DB(), {}
        local function add(id) if id and d.own[id] and not had[id] and #list < 6 then had[id] = true; list[#list + 1] = { id = id, lv = P:Level(id), name = P:Called(id), w = P:Outfit(id) } end end
        add(d.pal); for _, id in ipairs(P:Shown()) do add(id) end
        local rest = {}; for id in pairs(d.own) do rest[#rest + 1] = id end
        table.sort(rest, function(a, b) local x, y = P:Level(a), P:Level(b); if x ~= y then return x > y end return a < b end)
        for _, id in ipairs(rest) do add(id) end
    end
    self.list = list
    self.f:Show(); self.f:Raise(); self:Settle(); self:Paint()
    self.f:SetScript("OnUpdate", function(_, el) H:Tick(el) end)
end

local function petFrame(f, i)
    local p = f.pets[i]
    if p then return p end
    p = CreateFrame("Button", nil, f.area); f.pets[i] = p
    p:SetSize(110, 120)
    p.sh = p:CreateTexture(nil, "BACKGROUND"); p.sh:SetTexture(MEDIA .. "bits"); p.sh:SetTexCoord(0.502, 0.748, 0.504, 0.996)
    p.tex = p:CreateTexture(nil, "ARTWORK"); p.n = txt(p, 13, IVORY); p.n:SetPoint("BOTTOM", p, "TOP", 0, 2)
    p:SetScript("OnClick", function()
        p.joy = clock(); H.sel = i
        if not H.who then
            local n, t = P:Stroke(p.d.id)
            if n > 0 then H:Say(t and (p.d.name .. " found a " .. P.TREAT_NAME[t]:lower() .. " for you!") or p.d.name .. " loves that.  +" .. n .. " friendship") end
        else H:Say(p.d.name .. ", " .. P.NameOf(p.d.id, p.d.lv) .. ", level " .. p.d.lv) end
        H:Paint()
    end)
    p:SetScript("OnEnter", function() p.over = true end); p:SetScript("OnLeave", function() p.over = nil end)
    return p
end
-- Everybody finds a place, not on top of one another.
function H:Settle()
    local f, n = self.f, #self.list
    for i = 1, max(n, #f.pets) do
        local d = self.list[i]
        if d then
            local p = petFrame(f, i)
            p.d, p.key = d, B.Sheet(d.id, d.lv, d.f)
            p.tex:SetTexture(MEDIA .. "pet_" .. p.key); p.tex.outfit = d.w
            p.x, p.y = RW * (i - 0.5) / n + random(-20, 20), random(TOP + 50, LOW - 10)
            p.tx, p.ty, p.wait, p.face, p.joy = p.x, p.y, random() * 4, random() < 0.5, nil
            p.n:SetText(d.name); p:Show()
        else f.pets[i]:Hide() end
    end
end
function H:Say(t, bad) local m = self.f.msg; m:SetText(t); local c = bad and RED or IVORY; m:SetTextColor(c[1], c[2], c[3]); self.said = clock() end
function H:Treat()
    local d = self.list[self.sel or 1]
    if not (self.who and d) then return end
    local ok, t = L:Send(self.who, d.id, d)
    self:Say(t, not ok)
end
L.tell[#L.tell + 1] = function(t, good)
    if not (H.f and H.f:IsShown() and H.who) then return end
    if good then local p = H.f.pets[H.sel or 1]; if p then p.joy = clock() end H:Paint(); t = "It loved the treat!" end
    H:Say(t, good == false)
end

----------------------------------------------------------------------
-- Furniture
----------------------------------------------------------------------
local function itemFrame(f, i)
    local o = f.items[i]
    if o then return o end
    o = CreateFrame("Button", nil, f.area); f.items[i] = o; o.i = i
    o.tex = o:CreateTexture(nil, "ARTWORK"); o.tex:SetPoint("BOTTOM")
    o.glow = o:CreateTexture(nil, "BACKGROUND"); o.glow:SetAllPoints(); o.glow:SetColorTexture(1, 0.84, 0.4, 0.16); o.glow:Hide()
    o:RegisterForClicks("LeftButtonUp", "RightButtonUp"); o:RegisterForDrag("LeftButton")
    local function at()
        local s = f.area:GetEffectiveScale() or 1
        local x, y = GetCursorPosition()
        return x / s - (f.area:GetLeft() or 0), (f.area:GetTop() or 0) - y / s
    end
    o:SetScript("OnDragStart", function() if H.mode and not H.who then local x, y = at(); o.dx, o.dy, o.drag = o.px - x, o.py - y, true end end)
    o:SetScript("OnUpdate", function()
        if not o.drag then return end
        local x, y = at()
        H:Move(i, x + o.dx, y + o.dy)
    end)
    o:SetScript("OnDragStop", function() if o.drag then o.drag = nil; H:Changed() end end)
    o:SetScript("OnClick", function(_, btn)
        if not H.mode or H.who then return end
        if btn == "RightButton" then local e = H.home.it[i]; e[4] = not e[4] or nil; H:Paint(); H:Changed()
        elseif IsShiftKeyDown and IsShiftKeyDown() then table.remove(H.home.it, i); H:Paint(); H:Changed() end
    end)
    o:SetScript("OnEnter", function() if H.mode and not H.who then o.glow:Show() end end); o:SetScript("OnLeave", function() o.glow:Hide() end)
    return o
end
function H:Move(i, px, py)
    local e = self.home.it[i]
    e[2] = floor(max(0, min(100, px / RW * 100)) + 0.5); e[3] = floor(max(0, min(100, (py - TOP) / (LOW - TOP) * 100)) + 0.5)
    self:PlaceItem(i)
end
function H:PlaceItem(i)
    local f, e = self.f, self.home.it[i]
    local o, d = itemFrame(f, i), L.DECOR_BY[e[1]]
    local a = ART.items[d[4]]
    o.px, o.py = e[2] / 100 * RW, TOP + e[3] / 100 * (LOW - TOP)
    local h = d[5] * depth(o.py) * 1.25
    local w = h * a[4] / a[5]
    o:SetSize(w, h); o:ClearAllPoints(); o:SetPoint("BOTTOM", f.area, "TOPLEFT", o.px, -o.py)
    B.Item(o.tex, d[4], 10); o.tex:SetSize(w, h)
    local l, r = a[2] / 512, (a[2] + a[4]) / 512
    if e[4] then l, r = r, l end
    o.tex:SetTexCoord(l, r, a[3] / 512, (a[3] + a[5]) / 512)
    o:SetFrameLevel(f.area:GetFrameLevel() + 2 + floor((o.py - TOP) / (LOW - TOP) * 30)); o:EnableMouse(self.mode ~= nil and not self.who); o:Show()
end
function H:Changed() if GuildOS.PetNews then GuildOS.PetNews:Changed() end end

local PER = 9
local function cell(f, i)
    local c = f.cells[i]
    if c then return c end
    c = CreateFrame("Button", nil, f); f.cells[i] = c
    c:SetSize(90, 72); c:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 96, 8)
    c.edge = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.edge:SetAllPoints()
    c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 3); c.bg:SetPoint("TOPLEFT", 1, -1); c.bg:SetPoint("BOTTOMRIGHT", -1, 1); c.bg:SetColorTexture(0.08, 0.12, 0.20, 1)
    c.ic = c:CreateTexture(nil, "ARTWORK"); c.ic:SetPoint("CENTER", 0, 8)
    c.t = txt(c, 12, IVORY); c.t:SetPoint("BOTTOM", 0, 4); c.t:SetWidth(86)
    c:SetScript("OnClick", function() if c.go then c.go() end end)
    c:SetScript("OnEnter", function() c.bg:SetColorTexture(0.15, 0.21, 0.34, 1); if c.tip and GameTooltip then GameTooltip:SetOwner(c, "ANCHOR_TOP"); GameTooltip:SetText(c.tip[1], 1, 0.84, 0.47); GameTooltip:AddLine(c.tip[2], 1, 1, 1); GameTooltip:Show() end end)
    c:SetScript("OnLeave", function() c.bg:SetColorTexture(0.08, 0.12, 0.20, 1); if GameTooltip then GameTooltip:Hide() end end)
    return c
end
-- The first click on something new asks, the second buys.
function H:Buy(key, name, price)
    price = GuildOS.Marks:PetPrice(key) or price      -- it may be on sale this week
    if self.ask ~= key or clock() - (self.askAt or 0) > 5 then
        self.ask, self.askAt = key, clock()
        self:Say(name .. " costs " .. price .. " Marks. Click again to buy it.")
        return false
    end
    self.ask = nil
    local ok, why = GuildOS.Marks:BuyPetWear(key)
    self:Say(ok and (name .. " is yours!") or why, not ok)
    return ok
end
function H:Add(k)
    if #self.home.it >= L.MAX then self:Say("A home holds " .. L.MAX .. " pieces. Shift-click one to put it away.", true); return end
    table.insert(self.home.it, { k, random(20, 80), random(15, 60) })
    self:Paint(); self:Changed()
end
function H:Paint()
    local f, h = self.f, self.home
    if not (f and f:IsShown()) then return end
    local mine = not self.who
    if self.bgOn ~= h.bg then self.bgOn = h.bg; f.bg:SetTexture(MEDIA .. L.ROOM_BY[h.bg][4]) end
    f.title:SetText(mine and "Pet Home" or L.Proper(self.who) .. "'s Pet Home")
    f.edit:SetShown(mine); f.edit.label:SetText(self.mode and "Done" or "Decorate"); f.treat:SetShown(not mine and #self.list > 0); f.trade:SetShown(not mine and #self.list > 0 and GuildOS.PetTrade ~= nil); f.trade.label:SetText(self.swap and "Cancel" or "Trade")
    for i = 1, max(#h.it, #f.items) do if h.it[i] then self:PlaceItem(i) else f.items[i]:Hide() end end
    local dec = self.mode ~= nil and mine
    f.tabD:SetShown(dec); f.tabG:SetShown(dec); f.hint:SetShown(dec); f.marks:SetShown(dec); f.about:SetShown(not dec and not self.swap)
    f.marks:SetText(balance() .. " Marks")
    f.hint:ClearAllPoints(); f.hint:SetPoint("LEFT", f.tabG, "RIGHT", 14, 0); f.hint:SetWidth(470)
    f.hint:SetText(self.mode == "g" and "Pick a room. Your furniture moves along." or "Drag to move, right-click to turn round, shift-click to put away.")
    f.about:SetText(mine and "Click a pet to pet it. Guildmates can visit from your member card." or #self.list == 0 and "Nobody is home." or "Click a pet to say hello. You can send " .. L:Left() .. " more treats today.")
    if self.swap and not mine then self:Offers(); return end
    local src = self.mode == "g" and L.ROOMS or L.DECOR
    local pages = math.ceil(#src / (PER - 1))
    for i = 1, PER do
        local c = cell(f, i)
        local e = dec and (i < PER and src[((self.page or 1) - 1) * (PER - 1) + i]) or nil
        c:SetShown(e ~= nil or (dec and i == PER and pages > 1))
        if e then
            local g = self.mode == "g"
            local own = g and L:HasRoom(e[1]) or not g and L:HasDecor(e[1])
            local on = g and h.bg == e[1]
            local price, was = GuildOS.Marks:PetPrice((g and "g:" or "d:") .. e[1]); price = price or e[3]
            if g then B.Item(c.ic, nil); c.ic:SetTexture(MEDIA .. e[4]); c.ic:SetTexCoord(0.15, 0.85, 0.05, 0.95); c.ic:SetSize(74, 44) else B.Item(c.ic, e[4], 44) end
            c.ic:SetAlpha(own and 1 or 0.6)
            c.t:SetText(own and (g and (on and "Here" or "Yours") or "Put it in") or g and e[5] and "The Heist" or price .. (was and " (sale)" or " Marks")); local k = on and GREEN or own and IVORY or GOLD; c.t:SetTextColor(k[1], k[2], k[3])
            c.edge:SetColorTexture(on and 0.4 or 0.30, on and 0.75 or 0.34, on and 0.45 or 0.42, 1)
            c.tip = { e[2], own and (g and "Click to move in." or "Click to put one in the room.") or g and e[5] and "Loot from the Great Heist." or "Bought once, " .. price .. " Marks" .. (was and " instead of " .. was .. " this week." or ".") }
            c.go = function()
                if g and e[5] and not own then H:Say("That one is loot from the Great Heist.", true); return end
                if g then if L:HasRoom(e[1]) or H:Buy("g:" .. e[1], e[2], e[3]) then h.bg = e[1]; H:Changed() end
                elseif L:HasDecor(e[1]) or H:Buy("d:" .. e[1], e[2], e[3]) then H:Add(e[1]) end
                H:Paint()
            end
        elseif c:IsShown() then
            B.Item(c.ic, "ui_arrow", 40); c.ic:SetAlpha(1); c.t:SetText("More"); c.t:SetTextColor(IVORY[1], IVORY[2], IVORY[3]); c.edge:SetColorTexture(0.30, 0.34, 0.42, 1); c.tip = nil
            c.go = function() H.page = (H.page or 1) % pages + 1; H:Paint() end
        end
    end
end

-- Trading: which of mine for the one I clicked (or their first).
function H:Offers()
    local f, d = self.f, self.list[self.sel or 1]
    f.hint:SetShown(true); f.hint:ClearAllPoints(); f.hint:SetPoint("BOTTOMLEFT", 16, BAR - 28); f.hint:SetWidth(RW - 30)
    f.hint:SetText("Which of yours do you offer for |cffffd070" .. d.name .. "|r (" .. P.NameOf(d.id, d.lv) .. ", level " .. d.lv .. ")? Click another pet in the room to ask for that one.")
    local own = {}
    for _, id in ipairs(P:All()) do own[#own + 1] = id end
    local pages = math.ceil(#own / (PER - 1))
    for i = 1, PER do
        local c, id = cell(f, i), i < PER and own[(self.page - 1) * (PER - 1) + i] or nil
        c:SetShown(id ~= nil or i == PER and pages > 1)
        if id then
            B.Item(c.ic, nil); V.Face(c.ic, B.Sheet(id, P:Level(id), P:Founder(id)), 46); c.ic:SetTexture(MEDIA .. "pet_" .. B.Sheet(id, P:Level(id), P:Founder(id))); c.ic:SetAlpha(1)
            c.t:SetText("Level " .. P:Level(id)); c.t:SetTextColor(IVORY[1], IVORY[2], IVORY[3]); c.edge:SetColorTexture(0.30, 0.34, 0.42, 1); c.tip = { P:Called(id), "Click twice to offer it." }
            c.go = function()
                if self.ask ~= id .. d.id then self.ask = id .. d.id; self:Say("Offer " .. P:Called(id) .. " for " .. d.name .. "? Click it again to send. Its clothes stay with you."); return end
                self.ask = nil
                local ok, why = GuildOS.PetTrade:Offer(self.who, id, d.id, d)
                self:Say(why, not ok); if ok then self.swap = nil; self:Paint() end
            end
        elseif c:IsShown() then B.Item(c.ic, "ui_arrow", 40); c.ic:SetAlpha(1); c.t:SetText("More"); c.tip = nil; c.go = function() self.page = self.page % pages + 1; self:Paint() end end
    end
end

function H:Tick(el)
    self.acc = (self.acc or 0) + el
    if self.acc < 0.033 then return end
    local dt = min(0.1, self.acc); self.acc = 0
    local f, t = self.f, clock()
    if self.said and t - self.said > 5 then self.said = nil; f.msg:SetText("") end
    for i = 1, #self.list do
        local p = f.pets[i]
        local walk = false
        if not (self.mode or p.over) then
            local dx, dy = p.tx - p.x, p.ty - p.y
            local far = (dx * dx + dy * dy) ^ 0.5
            if far > 3 then
                walk = true
                local v = min(far, 46 * dt) / far
                p.x, p.y, p.face = p.x + dx * v, p.y + dy * v, dx < 0
            else
                p.wait = p.wait - dt
                if p.wait <= 0 then p.wait = 3 + random() * 6; p.tx = max(60, min(RW - 60, p.x + random(-240, 240))); p.ty = random(TOP + 40, LOW - 6) end
            end
        end
        local u = p.joy and t - p.joy
        local glad = u and u < 1.4
        local z = 108 * depth(p.y)
        p:ClearAllPoints(); p:SetPoint("BOTTOM", f.area, "TOPLEFT", p.x, -p.y); p:SetFrameLevel(f.area:GetFrameLevel() + 2 + floor((p.y - TOP) / (LOW - TOP) * 30))
        local hop = glad and 9 * abs(sin(u * 8)) or walk and 4 * abs(sin(t * 9 + i)) or 0
        B.Put(p.tex, p, p.key, (glad or p.over) and 3 or (t + i) % 3.7 < 0.15 and 2 or 1, 55, 113 - hop, z, p.face)
        p.sh:SetSize(z * 0.72, z * 0.17); p.sh:ClearAllPoints(); p.sh:SetPoint("CENTER", p, "BOTTOM", 0, 6)
        p.n:SetAlpha(p.over and 1 or 0.55)
    end
end
