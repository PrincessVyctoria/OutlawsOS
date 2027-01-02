-- UI/PetEggs.lua: the nest. The egg you carry, how warm it is, the others that wait, and the moment one hatches.
local GuildOS = _G.GuildOS
local P, B, V, E = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage, GuildOS and GuildOS.PetEggs
if not (P and B and V and E) then return end
local N = {}
GuildOS.PetNest = N

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT, GREEN = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.80, 0.76, 0.68 }, { 0.62, 0.92, 0.62 }
local W, H, SCENE = 700, 560, 360
local CX, FOOT = W / 2, 326
local OUT = 2.6                                      -- when the shell bursts
local sin, max, min, floor = math.sin, math.max, math.min, math.floor
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, MEDIA .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end
local function bit(tex, i) local x, y = (i % 4) / 4, floor(i / 4) / 2; tex:SetTexture(MEDIA .. "bits"); tex:SetTexCoord(x + 0.002, x + 0.248, y + 0.004, y + 0.496) end
-- One of the six pictures of an egg: whole, two tilts, a crack, more cracks, bursting.
local function egg(tex, kind, i) local y = kind == "raid" and 0.5 or 0; tex:SetTexture(MEDIA .. "eggs"); tex:SetTexCoord((i - 1) / 6 + 0.002, i / 6 - 0.002, y + 0.004, y + 0.496) end
N.Egg = egg

-- What sets a pet apart, in words: "+3% Power, -2% Speed".
local NAME = { hp = "Health", pow = "Power", grd = "Defense", spd = "Speed" }
function N.Genes(o)
    local g, t = P.ReadGenes(o and o.g), {}
    if g then for _, k in ipairs(P.GENES) do if g[k] ~= 0 then t[#t + 1] = (g[k] > 0 and "+" or "") .. g[k] .. "% " .. NAME[k] end end end
    return #t > 0 and table.concat(t, ", ") or "Even in everything"
end

function N:Build()
    local f = CreateFrame("Frame", "OutlawOSPetNest", UIParent)
    self.f = f
    f:SetSize(W + 8, H + 8); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local a = CreateFrame("Frame", nil, f); a:SetSize(W, H); a:SetPoint("TOPLEFT", 4, -4); f.area = a
    local base = f:CreateTexture(nil, "BACKGROUND", nil, 1); base:SetAllPoints(a); base:SetColorTexture(0.05, 0.08, 0.15, 1)
    f.bg = f:CreateTexture(nil, "BACKGROUND", nil, 2); f.bg:SetPoint("TOPLEFT", a); f.bg:SetSize(W, SCENE)
    local veil = f:CreateTexture(nil, "BACKGROUND", nil, 3); veil:SetPoint("TOPLEFT", a); veil:SetSize(W, 86); veil:SetColorTexture(0.03, 0.05, 0.10, 0.72)
    f.title = txt(a, 30, GOLD); f.title:SetPoint("TOP", 0, -14); f.title:SetWidth(W - 100)
    f.sub = txt(a, 15, IVORY); f.sub:SetPoint("TOP", 0, -54); f.sub:SetWidth(W - 60)
    f.shadow = a:CreateTexture(nil, "ARTWORK", nil, -3); f.shadow:SetSize(230, 44); f.shadow:SetPoint("CENTER", a, "TOPLEFT", CX, -(FOOT + 2))
    f.rays = a:CreateTexture(nil, "ARTWORK", nil, -2); f.rays:SetBlendMode("ADD"); f.rays:Hide()
    f.pet = a:CreateTexture(nil, "ARTWORK", nil, 2); f.pet:Hide()
    f.egg = a:CreateTexture(nil, "ARTWORK", nil, 3); f.egg:SetSize(156, 234)
    f.flash = a:CreateTexture(nil, "OVERLAY"); f.flash:SetPoint("TOPLEFT"); f.flash:SetSize(W, SCENE); f.flash:SetColorTexture(1, 0.96, 0.82, 1); f.flash:SetAlpha(0)
    f.barB = a:CreateTexture(nil, "ARTWORK", nil, 4); f.barB:SetSize(364, 20); f.barB:SetPoint("TOP", 0, -(SCENE + 14)); f.barB:SetColorTexture(0.80, 0.62, 0.28, 1)
    f.barD = a:CreateTexture(nil, "ARTWORK", nil, 5); f.barD:SetSize(360, 16); f.barD:SetPoint("CENTER", f.barB); f.barD:SetColorTexture(0.05, 0.08, 0.15, 1)
    f.bar = a:CreateTexture(nil, "ARTWORK", nil, 6); f.bar:SetPoint("LEFT", f.barD); f.bar:SetHeight(16); f.bar:SetColorTexture(0.86, 0.56, 0.20, 1)
    f.barT = txt(a, 13, IVORY); f.barT:SetPoint("CENTER", f.barB)
    f.info = txt(a, 14, SOFT); f.info:SetPoint("TOP", 0, -(SCENE + 42)); f.info:SetWidth(W - 60)
    f.eggs = {}
    for i = 1, E.NEST do
        local c = CreateFrame("Button", nil, a); f.eggs[i] = c
        c:SetSize(52, 60); c:SetPoint("BOTTOMLEFT", 18 + (i - 1) * 56, 14)
        c.edge = c:CreateTexture(nil, "BACKGROUND"); c.edge:SetAllPoints()
        c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.bg:SetPoint("TOPLEFT", 2, -2); c.bg:SetPoint("BOTTOMRIGHT", -2, 2); c.bg:SetColorTexture(0.07, 0.11, 0.20, 1)
        c.t = c:CreateTexture(nil, "ARTWORK"); c.t:SetSize(36, 54); c.t:SetPoint("CENTER")
        c:SetScript("OnClick", function() if not N.op and i > 1 and E:DB().list[i] then E:Carry(i); N.key = nil; N:Paint() end end)
        c:SetScript("OnEnter", function()
            local q = E:DB().list[i]
            if not GameTooltip then return end
            GameTooltip:SetOwner(c, "ANCHOR_TOP"); GameTooltip:SetText(q and E.KIND[q.k][1] or "Empty place", 1, 0.84, 0.47)
            GameTooltip:AddLine(q and ((q.p or 0) .. " of " .. E:Need(q) .. " warmth. " .. (i == 1 and "You carry this one." or "Click to carry this one.")) or "Dungeon and raid bosses sometimes leave an egg. So do recruits who stay.", 1, 1, 1, true); GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    local btn = GuildOS.MarksPanel.mkBtn
    f.yes = btn(a, "Hatch!", 210, 46, "gold", 17); f.yes:SetPoint("BOTTOMRIGHT", -150, 18); f.yes:SetScript("OnClick", function() N:Hatch() end)
    f.no = btn(a, "Close", 120, 34, "dark", 13); f.no:SetPoint("BOTTOMRIGHT", -18, 24); f.no:SetScript("OnClick", function() N:Close() end)
    f:Hide()
    f:SetScript("OnHide", function() N:Close() end)
end
function N:Open()
    if not self.f then self:Build() end
    local f = self.f
    self.t, self.op, self.key = 0, nil, nil
    f.bg:SetTexture(MEDIA .. "pg_stage"); bit(f.shadow, 6); bit(f.rays, 5)
    f:Show(); f:Raise(); self:Paint()
    f:SetScript("OnUpdate", function(_, el) N:Tick(el) end)
end
function N:Close()
    local f = self.f
    if not f or self.closing then return end
    self.closing = true
    f:SetScript("OnUpdate", nil); f:Hide()
    f.bg:SetTexture(nil); f.pet:SetTexture(nil); f.egg:SetTexture(nil); for _, c in ipairs(f.eggs) do c.t:SetTexture(nil) end
    self.op, self.key, self.closing = nil, nil, nil
    if V:IsOpen() then V:Paint() end
end
function N:Hatch()
    if self.key then      -- the button says "Visit" by then
        local id = self.key
        self:Close(); V.sel = id; if V:IsOpen() then V:Paint() else V:Go() end
        return
    end
    if self.op then return end
    local key, kind = E:Hatch()
    if not key then if self.f then self.f.sub:SetText(kind) end return end
    self.new, self.kind, self.op, self.did = key, kind, 0, 0
    sound("turn"); self:Paint()
end
function N:Paint()
    local f = self.f
    if not (f and f:IsShown()) then return end
    local list = E:DB().list
    local e, busy, key = list[1], self.op ~= nil, self.key
    for i, c in ipairs(f.eggs) do
        local q = list[i]
        if q then egg(c.t, q.k, E:Ready(q) and 4 or 1) end
        c.t:SetShown(q ~= nil); local on = i == 1 and q; c.edge:SetColorTexture(on and 0.95 or 0.36, on and 0.74 or 0.32, on and 0.32 or 0.26, 1); c:SetAlpha(q and 1 or 0.5)
    end
    f.rays:SetShown(key ~= nil); f.pet:SetShown(key ~= nil); f.egg:SetShown(not key and (busy or e ~= nil)); f.shadow:SetShown(key ~= nil or busy or e ~= nil)
    local bar = not busy and not key and e
    for _, o in ipairs({ f.barB, f.barD, f.bar, f.barT }) do o:SetShown(bar and true or false) end
    f.yes:SetShown(not busy and (key ~= nil or e ~= nil and E:Ready(e))); f.yes.label:SetText(key and "Say hello" or "Hatch!")
    f.no:SetShown(not busy)
    f.sub:SetTextColor(IVORY[1], IVORY[2], IVORY[3])
    if key then
        local o, sp = P:Own(key), P.SPECIES[key]
        local tr = P.TRAIT_BY[o.q]
        f.sheet = B.Sheet(key, 1); f.pet:SetTexture(MEDIA .. "pet_" .. f.sheet)
        f.title:SetText(P.NameOf(key, 1) .. "!"); f.sub:SetText((P.Grand(key) and "Legendary! " or "") .. P.TYPE_NAME[sp[1]] .. ", strong against " .. P.TYPE_NAME[P.BEATS[sp[1]]])
        f.info:SetText("|cffffd678" .. tr[2] .. "|r: " .. tr[3] .. "\n" .. N.Genes(o))
    elseif busy then f.title:SetText("It's hatching!"); f.sub:SetText(""); f.info:SetText("")
    elseif e then
        local need, p = E:Need(e), e.p or 0
        f.title:SetText(E.KIND[e.k][1])
        f.sub:SetText(E:Ready(e) and "Something inside wants out." or "It gets warmer with every battle you win and every boss you beat.")
        f.bar:SetWidth(max(1, 360 * p / need)); f.barT:SetText(p .. " of " .. need .. " warmth")
        f.info:SetText("A guildmate beaten: +" .. E.WARM.win .. ". A dungeon or raid boss: +" .. E.WARM.boss .. ". Practice: +" .. E.WARM.practice .. ", up to " .. E.PRACTICE_DAY .. " a day.\n" .. (e.k == "raid" and "A quarter of all raid eggs hold a legendary. The Three-Headed Pup is only in these." or "Half of these hold a raccoon, a duck or an armadillo. Raid eggs can hold a legendary."))
    else
        f.title:SetText("Your nest is empty"); f.sub:SetText("Dungeon bosses leave an egg " .. E.CHANCE.party .. "% of the time, raid bosses " .. E.CHANCE.raid .. "%.")
        f.info:SetText("An egg hatches into a random pet with a trait and stats of its own.\nYou can have several of the same kind.")
    end
end
function N:Tick(el)
    local f = self.f
    self.t = self.t + min(el, 0.1)
    local t = self.t
    if self.op then
        self.op = self.op + min(el, 0.1)
        local o = self.op
        local i = o < 1.2 and (sin(o * 16) > 0 and 2 or 3) or o < 1.9 and 4 or o < OUT and 5 or 6
        egg(f.egg, self.kind, i)
        if i > 3 and self.did < i then self.did = i; sound(i == 6 and "level" or "heavy") end
        local shake = o > 1.2 and o < OUT and sin(o * 60) * 3 or 0
        f.egg:ClearAllPoints(); f.egg:SetPoint("BOTTOM", f.area, "TOPLEFT", CX + shake, -(FOOT + 18))
        f.flash:SetAlpha(max(0, 1 - math.abs(o - OUT) / 0.3) * 0.7)
        if o > OUT + 0.75 then self.op, self.key, self.t1 = nil, self.new, t; self:Paint(); sound("v_" .. (B.VOICE[self.key] or "cat") .. "_a") end
        return
    end
    if self.key then
        local u = t - (self.t1 or t)
        f.flash:SetAlpha(max(0, 0.5 - u))
        local s = 320 + 14 * sin(t * 1.4); f.rays:SetSize(s, s); f.rays:ClearAllPoints(); f.rays:SetPoint("CENTER", f.area, "TOPLEFT", CX, -(FOOT - 90)); f.rays:SetVertexColor(1, P.Grand(self.key) and 0.55 or 0.80, P.Grand(self.key) and 0.20 or 0.40); f.rays:SetAlpha(0.7)
        B.Put(f.pet, f.area, f.sheet, u < 2 and 3 or t % 3.4 < 0.13 and 2 or 1, CX, FOOT - math.abs(sin(min(u, 1.2) * 5.2)) * 26, 190, false)
        return
    end
    f.flash:SetAlpha(0)
    local e = E:DB().list[1]
    if e then
        local wig = E:Ready(e) and t % 1.6 < 0.5
        egg(f.egg, e.k, wig and (t % 0.25 < 0.125 and 2 or 3) or E:Ready(e) and 4 or 1)
        f.egg:ClearAllPoints(); f.egg:SetPoint("BOTTOM", f.area, "TOPLEFT", CX, -(FOOT + 18))
    end
end
E.onChange = function() if N.f and N.f:IsShown() and not N.op then N:Paint() end end
SLASH_OUTLAWOSPETEGGS1 = "/peteggs"
SlashCmdList["OUTLAWOSPETEGGS"] = function() N:Open() end
