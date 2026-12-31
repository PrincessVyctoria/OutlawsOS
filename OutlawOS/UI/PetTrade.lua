-- UI/PetTrade.lua: the pop-up when a guildmate wants to swap pets, and the row of my own pets to offer when I visit theirs.
local GuildOS = _G.GuildOS
local P, B, X, L = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetTrade, GuildOS and GuildOS.PetLife
if not (P and B and X and L) then return end
local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.72, 0.70, 0.64 }
local function txt(p, size, col) return GuildOS.MarksPanel.txt(p, size, col, "CENTER", true) end

local f
X.onAsk = function(q)
    if not f then
        f = CreateFrame("Frame", "OutlawOSPetTrade", UIParent)
        f:SetSize(520, 360); f:SetPoint("CENTER", 0, 80); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
        local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
        local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.05, 0.08, 0.15, 1)
        f.t = txt(f, 22, GOLD); f.t:SetPoint("TOP", 0, -16); f.t:SetWidth(490)
        f.s = {}
        for i = 1, 2 do
            local x = i == 1 and 140 or 380
            local o = CreateFrame("Frame", nil, f); o:SetSize(170, 160); o:SetPoint("TOP", f, "TOPLEFT", x, -72); f.s[i] = o
            o.head = txt(f, 14, SOFT); o.head:SetPoint("BOTTOM", o, "TOP", 0, 2); o.head:SetWidth(230)
            o.tex = o:CreateTexture(nil, "ARTWORK"); o.n = txt(f, 18, IVORY); o.n:SetPoint("TOP", o, "BOTTOM", 0, -2); o.n:SetWidth(230)
            o.k = GuildOS.MarksPanel.txt(f, 13, SOFT, "CENTER"); o.k:SetPoint("TOP", o, "BOTTOM", 0, -26); o.k:SetWidth(230)
        end
        f.ar = f:CreateTexture(nil, "ARTWORK"); f.ar:SetPoint("CENTER", f, "TOP", 0, -156)
        f.yes = GuildOS.MarksPanel.mkBtn(f, "Trade", 180, 42, "gold", 16); f.yes:SetPoint("BOTTOMLEFT", 60, 18)
        f.no = GuildOS.MarksPanel.mkBtn(f, "No thanks", 180, 42, "dark", 16); f.no:SetPoint("BOTTOMRIGHT", -60, 18)
        f:Hide()
        f:SetScript("OnHide", function() X.open = nil; for _, o in ipairs(f.s) do o.tex:SetTexture(nil) end B.Item(f.ar, nil); if f.q then local w = f.q; f.q = nil; X:Answer(w, false) end end)
    end
    f.q = q; X.open = true
    f.t:SetText(L.Proper(q.who) .. " wants to trade pets")
    local mine, lv = q.want, P:Level(q.want)
    for i, d in ipairs({ { q.pet.id, q.pet.lv, q.pet.n or P.NameOf(q.pet.id, q.pet.lv), "You get" }, { mine, lv, P:Called(mine), "You give" } }) do
        local o, key = f.s[i], B.Sheet(d[1], d[2])
        o.head:SetText(d[4]); o.n:SetText(d[3]); o.k:SetText(P.NameOf(d[1], d[2]) .. ", level " .. d[2] .. ", " .. P.TYPE_NAME[P.SPECIES[d[1]][1]])
        o.tex:SetTexture(MEDIA .. "pet_" .. key); B.Put(o.tex, o, key, i == 1 and 3 or 1, 85, 152, 150, i == 2)
    end
    B.Item(f.ar, "ui_arrow", 54)
    f.yes:SetScript("OnClick", function() local w = f.q; f.q = nil; f:Hide(); X:Answer(w, true) end)
    f.no:SetScript("OnClick", function() f:Hide() end)
    f:Show(); f:Raise()
    GuildOS.Compat.After(X.ASK - 2, function() if f.q == q then f:Hide() end end)
end
