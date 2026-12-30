-- UI/PetStarter.lua: a free first pet. Somebody with no pet yet picks one of three, each a different type. It opens by itself
-- a little after logging in (three logins at most), and any time a pet battle is started without a pet. Its pictures are
-- loaded when it opens and let go when it closes.
local GuildOS = _G.GuildOS
local P, B, ART = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetArt
if not (P and B and ART) then return end
local S = {}
GuildOS.PetStarter = S

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.80, 0.76, 0.68 }
local W, H, SIZE, FOOT = 900, 600, 216, 364
local COL = { 185, 451, 716 }
local ABOUT = {
    cat = "Quick and sneaky. Hits hard when it counts.",
    crow = "Fast and clever. Strikes, then slips out of the way.",
    turtle = "Tough and patient. Blocks hits and sends some back.",
}
local WAVE = 3
local MAX_OFFERS = 3
local sin, max, min = math.sin, math.max, math.min

local function txt(p, size, col, just, head) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", head) end
local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, MEDIA .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end


function S:Needs()
    local M, d = GuildOS.Marks, P:DB()
    if not (d and M and M.MyFam and M:MyFam()) then return false end
    P:Sync()
    return next(d.own) == nil
end

function S:Build()
    local f = CreateFrame("Frame", "OutlawOSPetStarter", UIParent)
    self.f = f
    f:SetSize(W + 8, H + 8); f:SetPoint("CENTER", 0, 30); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    f.bg = f:CreateTexture(nil, "BACKGROUND", nil, 1); f.bg:SetPoint("TOPLEFT", 4, -4); f.bg:SetPoint("BOTTOMRIGHT", -4, 4)
    local a = CreateFrame("Frame", nil, f); a:SetSize(W, H); a:SetPoint("TOPLEFT", 4, -4); f.area = a
    f.title = txt(a, 34, GOLD, "CENTER", true); f.title:SetPoint("TOP", 0, -20); f.title:SetWidth(W - 60)
    f.sub = txt(a, 16, IVORY, "CENTER", true); f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -8); f.sub:SetWidth(W - 80)
    f.cols = {}
    for i, id in ipairs(P.STARTERS) do
        local c = CreateFrame("Button", nil, a); f.cols[i] = c
        c.id, c.x = id, COL[i]
        c:SetSize(250, 372); c:SetPoint("TOP", a, "TOPLEFT", COL[i], -140)
        c.glow = a:CreateTexture(nil, "ARTWORK", nil, -2); c.glow:SetBlendMode("ADD"); c.glow:SetSize(380, 380); c.glow:SetPoint("CENTER", a, "TOPLEFT", COL[i], -(FOOT - 92)); c.glow:SetVertexColor(1, 0.80, 0.40); c.glow:Hide()
        c.shadow = a:CreateTexture(nil, "ARTWORK", nil, -1); c.shadow:SetSize(SIZE * 0.72, SIZE * 0.17); c.shadow:SetPoint("CENTER", a, "TOPLEFT", COL[i], -(FOOT + 1))
        c.tex = a:CreateTexture(nil, "ARTWORK", nil, 1)
        c.box = c:CreateTexture(nil, "BACKGROUND"); c.box:SetPoint("BOTTOMLEFT"); c.box:SetPoint("BOTTOMRIGHT"); c.box:SetHeight(100); c.box:SetColorTexture(0.05, 0.08, 0.15, 0.90)
        c.edge = c:CreateTexture(nil, "BACKGROUND", nil, -1); c.edge:SetPoint("TOPLEFT", c.box, -2, 2); c.edge:SetPoint("BOTTOMRIGHT", c.box, 2, -2)
        c.name = txt(c, 20, GOLD, "CENTER", true); c.name:SetPoint("TOP", c.box, 0, -9); c.name:SetWidth(240); c.name:SetText(P.NameOf(id, 1))
        c.type = txt(c, 13, SOFT, "CENTER", true); c.type:SetPoint("TOP", c.name, "BOTTOM", 0, -3); c.type:SetWidth(240)
        local ty = P.SPECIES[id][1]
        c.type:SetText(P.TYPE_NAME[ty] .. ", strong against " .. P.TYPE_NAME[P.BEATS[ty]])
        c.about = txt(c, 14, IVORY, "CENTER", true); c.about:SetPoint("TOP", c.type, "BOTTOM", 0, -5); c.about:SetWidth(232); c.about:SetWordWrap(true); c.about:SetText(ABOUT[id])
        c:SetScript("OnEnter", function() c.over = true end); c:SetScript("OnLeave", function() c.over = nil end)
        c:SetScript("OnClick", function() S:Select(i) end)
    end
    f.fx = a:CreateTexture(nil, "OVERLAY"); f.fx:Hide()
    local btn = GuildOS.MarksPanel.mkBtn
    f.yes = btn(a, "", 260, 46, "gold", 17); f.yes:SetPoint("BOTTOM", 0, 20); f.yes:SetScript("OnClick", function() if f.yes.go then f.yes.go() end end)
    f.no = btn(a, "", 130, 34, "dark", 13); f.no:SetPoint("BOTTOMRIGHT", -22, 26); f.no:SetScript("OnClick", function() S:Close() end)
    f:SetScript("OnHide", function() S:Close() end)
    f:Hide()
end

local function place(c, x)
    if c.at == x then return end
    c.at, c.x = x, x
    local a = S.f.area
    c:SetPoint("TOP", a, "TOPLEFT", x, -140); c.glow:SetPoint("CENTER", a, "TOPLEFT", x, -(FOOT - 92)); c.shadow:SetPoint("CENTER", a, "TOPLEFT", x, -(FOOT + 1))
end
local function bit(tex, i) local x, y = (i % 4) / 4, math.floor(i / 4) / 2; tex:SetTexture(MEDIA .. "bits"); tex:SetTexCoord(x + 0.002, x + 0.248, y + 0.004, y + 0.496) end


-- preview: for /petpreview. Shows the pop-up to somebody who already has pets; nothing is given or saved.
function S:Open(after, preview)
    if not preview and not self:Needs() then return false end
    self.preview = preview and true or nil
    if not self.f then self:Build() end
    local f = self.f
    self.after, self.sel, self.done, self.t, self.acc = after, nil, nil, 0, 1
    f.bg:SetTexture(MEDIA .. "pg_starter")
    for i, c in ipairs(f.cols) do
        place(c, COL[i])
        c.tex:SetTexture(MEDIA .. "pet_" .. c.id .. "1"); bit(c.glow, 5); bit(c.shadow, 6)
        c:Show(); c.tex:Show(); c.shadow:Show(); c.glow:Hide(); c.fr = nil
    end
    f.fx:Hide()
    f:Show(); f:Raise(); self:Paint()
    f:SetScript("OnUpdate", function(_, el) S:Tick(el) end)
    sound("turn")
    return true
end
function S:Select(i)
    if self.done then return end
    self.sel = i
    sound("v_" .. self.f.cols[i].id .. "_a")
    self:Paint()
end
function S:Paint()
    local f, sel = self.f, self.sel
    for i, c in ipairs(f.cols) do
        local on = i == sel
        c.edge:SetColorTexture(on and 1 or 0.60, on and 0.84 or 0.47, on and 0.47 or 0.22, 1)
    end
    if self.done then return end
    f.title:SetText("Choose your first pet"); f.sub:SetText(self.preview and "PREVIEW: nothing is given or saved. Click a pet to see what happens next." or "It's free, and it's yours to keep. You can only pick one, so choose well!")
    f.yes.label:SetText(sel and ("Choose the " .. P.NameOf(f.cols[sel].id, 1)) or "Click a pet"); f.yes:SetEnabled(sel ~= nil)
    f.yes.go = function() S:Take() end
    f.no.label:SetText("Decide later"); f.no:Show()
end
function S:Take()
    local f, i = self.f, self.sel
    local c = i and f.cols[i]
    if not c or self.done then return end
    if not self.preview then
        if not self:Needs() then return end
        if not P:Give(c.id) then return end
        P:DB().starter = c.id
    end
    self.done, self.t0 = i, self.t
    for j, o in ipairs(f.cols) do if j ~= i then o:Hide(); o.tex:Hide(); o.shadow:Hide(); o.glow:Hide(); o.tex:SetTexture(nil) end end
    f.fx:SetTexture(MEDIA .. "fx_level"); f.fx:SetBlendMode("ADD")
    f.title:SetText("Welcome, " .. P.NameOf(c.id, 1) .. "!"); f.sub:SetText("Your new friend is ready. Win battles to level it up, and it will evolve at level 10.")
    local go = self.after
    f.yes.label:SetText(self.preview and "Close the preview" or go and "Continue" or "Try a practice battle"); f.yes:SetEnabled(true)
    f.yes.go = function() local pv = S.preview; S:Close(); if pv then return end; if go then go() else B:Practice() end end
    f.no.label:SetText("Close")
    sound("level")
    self:Paint()
end
function S:Close()
    local f = self.f
    if not f or self.closing then return end
    self.closing = true
    f:SetScript("OnUpdate", nil); f:Hide()
    f.bg:SetTexture(nil); f.fx:SetTexture(nil); f.fx:Hide()
    for _, c in ipairs(f.cols) do c.tex:SetTexture(nil); c.glow:SetTexture(nil); c.shadow:SetTexture(nil) end
    self.after, self.closing, self.preview = nil, nil, nil
end

function S:Tick(el)
    self.t = self.t + el; self.acc = self.acc + el
    if self.acc < 0.033 then return end
    self.acc = 0
    local f, t = self.f, self.t
    for i, c in ipairs(f.cols) do
        if c.tex:IsShown() then
            local on = i == self.sel
            local fr = (self.done == i or on or c.over) and WAVE or (t + i * 0.9) % 3.4 < 0.13 and 2 or 1
            B.Put(c.tex, f.area, c.id .. "1", fr, c.x, FOOT, SIZE + 3 * sin(t * 2.6 + i) + (on and 14 or 0), i == 3)
            c.glow:SetShown(on or c.over or false)
            if on or c.over then c.glow:SetAlpha((on and 0.60 or 0.28) + 0.08 * sin(t * 4)) end
        end
    end
    if self.done then
        local u = t - self.t0
        local k, from = min(1, u / 0.5), COL[self.done]
        k = k * k * (3 - 2 * k); place(f.cols[self.done], from + (COL[2] - from) * k)
        if u < 1.2 then f.fx:Show(); B.PutFx(f.fx, f.area, "level", min(6, math.floor(u / 0.2) + 1), f.cols[self.done].x, FOOT - 100, 280, false) else f.fx:Hide() end
    end
end




local function busy()
    if (InCombatLockdown and InCombatLockdown()) or (IsInInstance and IsInInstance()) or B.s then return true end
    for _, n in ipairs({ "GuildOSDigestArtFrame", "GuildOSDigestFrame" }) do local w = _G[n]; if w and w.IsShown and w:IsShown() then return true end end
    return false
end
function S:Offer(tries)
    local d = P:DB()
    if not d or (d.offered or 0) >= MAX_OFFERS or not GuildOS:InEKO() then return end
    if next(d.own) or (self.f and self.f:IsShown()) then return end
    if busy() or not (GuildOS.Marks and GuildOS.Marks:MyFam()) then
        if tries > 0 then GuildOS.Compat.After(20, function() S:Offer(tries - 1) end) end
        return
    end
    if self:Open() then d.offered = (d.offered or 0) + 1 end
end
local ev = CreateFrame("Frame"); ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(e) e:UnregisterAllEvents(); GuildOS.Compat.After(25, function() S:Offer(30) end) end)
