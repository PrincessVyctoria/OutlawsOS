-- UI/PetStarter.lua: a free first pet. Somebody with no pet yet picks one of three, each a different type. It opens by itself
-- a little after logging in (three logins at most), and any time a pet battle is started without a pet. Its pictures are
-- loaded when it opens and let go when it closes.
-- Three steps: look around (stats, evolutions, a try of the special move), name it and confirm, then the welcome.
local GuildOS = _G.GuildOS
local P, B, ART = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetArt
if not (P and B and ART) then return end
local S = {}
GuildOS.PetStarter = S

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.80, 0.76, 0.68 }
local W, H, SCENE, SIZE, FOOT = 900, 700, 600, 216, 364      -- the painted scene is the top 600; the footer is under it
local COL = { 185, 451, 716 }
local RED, DARK = { 0.95, 0.55, 0.45 }, { 0.05, 0.08, 0.15 }
local ABOUT = {
    cat = "Quick and sneaky. Hits hard when it counts.",
    crow = "Fast and clever. Hits, then slips away.",
    turtle = "Tough and patient. Blocks, then hits back.",
}
local STYLE = { cat = "Hits hard", crow = "Fast and tricky", turtle = "Tough" }
local ICON = { fang = "ui_i_claws", feather = "ui_i_wing", shell = "ui_i_shell" }
-- the same full bars as on the My Pets page
local STATS = { { "Health", "hp", 125, { 0.45, 0.80, 0.42 } }, { "Attack", "pow", 27, { 0.90, 0.45, 0.32 } }, { "Defense", "grd", 14.5, { 0.42, 0.62, 0.92 } }, { "Speed", "spd", 20, { 0.95, 0.80, 0.35 } } }
local WAVE = 3
local MAX_OFFERS = 3
local BOX_TOP, BOX_H = 394, 200
-- the special move, as in a battle: how long each picture stays, which one, and how far across it has jumped
local DUR, ATK, ACROSS = { 0.13, 0.15, 0.10, 0.06, 0.17, 0.12, 0.12, 0.13 }, { 1, 2, 3, 4, 4, 5, 5, 6 }, { 0, 0, 0.5, 0.96, 1, 0.85, 0.5, 0 }
local HIT, DEMO = 0.44, 1.15
local BITS = 46
local sin, max, min, floor, random = math.sin, math.max, math.min, math.floor, math.random

local function txt(p, size, col, just, head) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", head) end
local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or not PlaySoundFile then return end
    if name:sub(1, 2) == "v_" and st.petNoVoice then return end
    pcall(PlaySoundFile, MEDIA .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end
local function smooth(x) x = max(0, min(1, x)); return x * x * (3 - 2 * x) end


function S:Needs()
    local M, d = GuildOS.Marks, P:DB()
    if not (d and M and M.MyFam and M:MyFam()) then return false end
    P:Sync()
    return next(d.own) == nil
end

-- One column: the pet on its table, and under it the card.
function S:Column(i, id)
    local a = self.f.area
    local c = CreateFrame("Button", nil, a)
    c.id, c.x, c.dim = id, COL[i], 1
    c:SetSize(250, BOX_TOP + BOX_H - 140); c:SetPoint("TOP", a, "TOPLEFT", COL[i], -140)
    c.glow = a:CreateTexture(nil, "ARTWORK", nil, -2); c.glow:SetBlendMode("ADD"); c.glow:SetSize(380, 380); c.glow:SetPoint("CENTER", a, "TOPLEFT", COL[i], -(FOOT - 92)); c.glow:SetVertexColor(1, 0.80, 0.40); c.glow:Hide()
    c.shadow = a:CreateTexture(nil, "ARTWORK", nil, -1); c.shadow:SetSize(SIZE * 0.72, SIZE * 0.17); c.shadow:SetPoint("CENTER", a, "TOPLEFT", COL[i], -(FOOT + 1))
    c.tex = a:CreateTexture(nil, "ARTWORK", nil, 1)
    c.box = c:CreateTexture(nil, "BACKGROUND"); c.box:SetPoint("BOTTOMLEFT"); c.box:SetPoint("BOTTOMRIGHT"); c.box:SetHeight(BOX_H); c.box:SetColorTexture(DARK[1], DARK[2], DARK[3], 0.93)
    c.edge = c:CreateTexture(nil, "BACKGROUND", nil, -1); c.edge:SetPoint("TOPLEFT", c.box, -2, 2); c.edge:SetPoint("BOTTOMRIGHT", c.box, 2, -2)
    local ty, st = P.SPECIES[id][1], P.Stats(id, 1)
    c.name = txt(c, 20, GOLD, "CENTER", true); c.name:SetPoint("TOP", c.box, 0, -6); c.name:SetWidth(240); c.name:SetText(P.NameOf(id, 1))
    c.type = txt(c, 14, IVORY, "CENTER", true); c.type:SetPoint("TOP", c.box, 0, -30); c.type:SetWidth(240); c.type:SetText(P.TYPE_NAME[ty] .. ": |cffffd678" .. STYLE[id] .. "|r")
    c.about = txt(c, 13, SOFT, "CENTER", true); c.about:SetPoint("TOP", c.box, 0, -49); c.about:SetWidth(234); c.about:SetWordWrap(true); c.about:SetText(ABOUT[id])
    for k, d in ipairs(STATS) do
        local x, y = (k - 1) % 2 * 120 + 10, -86 - floor((k - 1) / 2) * 17
        local l = txt(c, 12, SOFT, "LEFT", true); l:SetPoint("TOPLEFT", c.box, x, y); l:SetWidth(46); l:SetText(d[1])
        local back = c:CreateTexture(nil, "BORDER"); back:SetSize(62, 7); back:SetPoint("TOPLEFT", c.box, x + 46, y - 4); back:SetColorTexture(0, 0, 0, 0.6)
        local fill = c:CreateTexture(nil, "ARTWORK"); fill:SetPoint("LEFT", back); fill:SetSize(62 * min(1, st[d[2]] / d[3]), 7); fill:SetColorTexture(d[4][1], d[4][2], d[4][3], 1)
    end
    -- what it grows into
    c.evo = CreateFrame("Frame", nil, c); c.evo:SetSize(250, 74); c.evo:SetPoint("BOTTOM", 0, 4)
    c.forms = {}
    for n = 1, 3 do
        local x = 45 + (n - 1) * 80
        local t = c.evo:CreateTexture(nil, "ARTWORK"); c.forms[n] = t; t.x = x
        local l = txt(c.evo, 11, n == 1 and SOFT or GOLD, "CENTER", true); l:SetPoint("BOTTOM", c.evo, "BOTTOMLEFT", x, 1); l:SetWidth(80); l:SetText(n == 1 and "Now" or "Level " .. P.EVOLVE[n - 1])
        if n > 1 then local ar = txt(c.evo, 16, GOLD, "CENTER", true); ar:SetPoint("CENTER", c.evo, "BOTTOMLEFT", x - 40, 38); ar:SetText(">") end
    end
    c.try = GuildOS.MarksPanel.mkBtn(c, "Try " .. P.SPECIAL[id], 130, 24, "dark", 12); c.try:SetPoint("BOTTOM", c.box, "TOP", 0, 1)
    c.try.tipText = P.SPECIAL_TIP[ty]
    c.try:SetScript("OnClick", function() S:Demo(i) end)
    c:SetScript("OnEnter", function()
        c.over = true
        if S.step == "look" and (S.said or -9) + 0.8 < S.t then S.said = S.t; sound("v_" .. id .. "_a") end
    end)
    c:SetScript("OnLeave", function() c.over = nil end)
    c:SetScript("OnClick", function() S:Select(i) end)
    return c
end

function S:Build()
    local f = CreateFrame("Frame", "OutlawOSPetStarter", UIParent)
    self.f = f
    f:SetSize(W + 8, H + 8); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local tall = UIParent:GetHeight() or 0
    if tall > 0 and tall < H + 40 then f:SetScale(tall / (H + 40)) end
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local a = CreateFrame("Frame", nil, f); a:SetSize(W, H); a:SetPoint("TOPLEFT", 4, -4); f.area = a
    f.bg = f:CreateTexture(nil, "BACKGROUND", nil, 1); f.bg:SetPoint("TOPLEFT", a); f.bg:SetSize(W, SCENE)
    local foot = f:CreateTexture(nil, "BACKGROUND", nil, 2); foot:SetPoint("BOTTOMLEFT", a); foot:SetPoint("BOTTOMRIGHT", a); foot:SetHeight(H - SCENE - 2); foot:SetColorTexture(DARK[1], DARK[2], DARK[3], 1)
    f.title = txt(a, 34, GOLD, "CENTER", true); f.title:SetPoint("TOP", 0, -20); f.title:SetWidth(W - 60)
    f.sub = txt(a, 16, IVORY, "CENTER", true); f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -8); f.sub:SetWidth(W - 80)
    f.cols = {}
    for i, id in ipairs(P.STARTERS) do f.cols[i] = self:Column(i, id) end
    f.fx = a:CreateTexture(nil, "OVERLAY"); f.fx:Hide()

    -- who beats whom
    local w = CreateFrame("Frame", nil, a); f.wheel = w; w:SetSize(290, 84); w:SetPoint("BOTTOMLEFT", 16, 7)
    local h = txt(w, 13, SOFT, "CENTER", true); h:SetPoint("TOP", 0, -4); h:SetText("Each type is strong against the next")
    w.icons = {}
    local ty = "fang"
    for n = 1, 4 do
        local x = 30 + (n - 1) * 76
        local ic = w:CreateTexture(nil, "ARTWORK"); w.icons[n] = ic; ic.key = ICON[ty]; ic:SetPoint("CENTER", w, "TOPLEFT", x, -40)
        local l = txt(w, 12, IVORY, "CENTER", true); l:SetPoint("TOP", w, "TOPLEFT", x, -60); l:SetText(P.TYPE_NAME[ty])
        if n < 4 then local ar = txt(w, 16, GOLD, "CENTER", true); ar:SetPoint("CENTER", w, "TOPLEFT", x + 38, -40); ar:SetText(">") end
        ty = P.BEATS[ty]
    end

    -- its name, asked with the confirmation
    local n = CreateFrame("Frame", nil, a); f.namer = n; n:SetSize(270, 150); n:SetPoint("TOPLEFT", a, "TOPLEFT", 606, -394)
    local nb = n:CreateTexture(nil, "BACKGROUND", nil, 1); nb:SetAllPoints(); nb:SetColorTexture(DARK[1], DARK[2], DARK[3], 0.93)
    local ne = n:CreateTexture(nil, "BACKGROUND"); ne:SetPoint("TOPLEFT", -2, 2); ne:SetPoint("BOTTOMRIGHT", 2, -2); ne:SetColorTexture(0.80, 0.62, 0.28, 1)
    local nt = txt(n, 18, GOLD, "CENTER", true); nt:SetPoint("TOP", 0, -12); nt:SetText("Give it a name")
    n.hint = txt(n, 13, SOFT, "CENTER", true); n.hint:SetPoint("BOTTOM", 0, 14); n.hint:SetWidth(250); n.hint:SetWordWrap(true)
    local eb = CreateFrame("EditBox", nil, n); f.edit = eb
    eb:SetSize(230, 34); eb:SetPoint("TOP", 0, -44); eb:SetAutoFocus(false); eb:SetMaxLetters(16); eb:SetJustifyH("CENTER")
    local f1, _, f3 = nt:GetFont(); eb:SetFont(f1 or STANDARD_TEXT_FONT, 20, f3 or ""); eb:SetTextColor(IVORY[1], IVORY[2], IVORY[3])
    local g = eb:CreateTexture(nil, "BACKGROUND"); g:SetAllPoints(); g:SetColorTexture(0.02, 0.03, 0.06, 1)
    local u = eb:CreateTexture(nil, "BORDER"); u:SetPoint("BOTTOMLEFT"); u:SetPoint("BOTTOMRIGHT"); u:SetHeight(1); u:SetColorTexture(0.80, 0.62, 0.28, 1)
    eb:SetScript("OnEscapePressed", function() eb:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function() eb:ClearFocus(); S:Take() end)
    eb:SetScript("OnTextChanged", function() S:Hint() end)

    f.bits = {}
    local btn = GuildOS.MarksPanel.mkBtn
    f.yes = btn(a, "", 260, 46, "gold", 17); f.yes:SetPoint("BOTTOM", 0, 24); f.yes:SetScript("OnClick", function() if f.yes.go then f.yes.go() end end)
    f.no = btn(a, "", 130, 34, "dark", 13); f.no:SetPoint("BOTTOMRIGHT", -22, 30); f.no:SetScript("OnClick", function() if f.no.go then f.no.go() end end)
    f.pal = btn(a, "", 200, 38, "dark", 14); f.pal:SetPoint("RIGHT", f.yes, "LEFT", -20, 0); f.pal:SetScript("OnClick", function() if S.step == "look" then S:Never() else S:Befriend() end end)
    f:Hide()      -- before the script: hiding it would close what is just being opened
    f:SetScript("OnHide", function() S:Close() end)
end

local function place(c, x)
    if c.at == x then return end
    c.at, c.x = x, x
    local a = S.f.area
    c:SetPoint("TOP", a, "TOPLEFT", x, -140); c.glow:SetPoint("CENTER", a, "TOPLEFT", x, -(FOOT - 92)); c.shadow:SetPoint("CENTER", a, "TOPLEFT", x, -(FOOT + 1))
end
local function bit(tex, i) local x, y = (i % 4) / 4, floor(i / 4) / 2; tex:SetTexture(MEDIA .. "bits"); tex:SetTexCoord(x + 0.002, x + 0.248, y + 0.004, y + 0.496) end
local function fxFile(tex, name)
    if tex.name == name then return end
    tex.name = name
    tex:SetTexture(name and (MEDIA .. "fx_" .. name) or nil)
    tex:SetBlendMode(name and ART.solid[name] and "BLEND" or "ADD")
end
local function called(c) return S.name or P.NameOf(c.id, 1) end


-- preview: for /petpreview. Shows the pop-up to somebody who already has pets; nothing is given or saved.
function S:Open(after, preview)
    if not preview and not self:Needs() then return false end
    self.preview = preview and true or nil
    if not self.f then self:Build() end
    local f = self.f
    self.after, self.t, self.acc, self.said = after, 0, 1, nil
    f.bg:SetTexture(MEDIA .. "pg_starter")
    for _, ic in ipairs(f.wheel.icons) do B.Item(ic, ic.key, 34) end
    for _, c in ipairs(f.cols) do
        c.tex:SetTexture(MEDIA .. "pet_" .. c.id .. "1"); bit(c.glow, 5); bit(c.shadow, 6)
        for n, t in ipairs(c.forms) do t:SetTexture(MEDIA .. "pet_" .. c.id .. n); B.Put(t, c.evo, c.id .. n, 1, t.x, 54, 50, false) end
    end
    self.swept = nil
    f.edit:SetText("")
    f:Show(); f:Raise()
    self:Look()
    f:SetScript("OnUpdate", function(_, el) S:Tick(el) end)
    sound("turn")
    return true
end

-- Step 1: all three, to look at and choose from. keep: coming back from the confirmation, the choice stays marked.
function S:Look(keep)
    local f = self.f
    self.step, self.demo, self.name, self.friend, self.t0 = "look", nil, nil, nil, nil
    if not keep then self.sel = nil end
    for i, c in ipairs(f.cols) do
        place(c, COL[i])
        c.over, c.dim = nil, 1
        c.tex:SetVertexColor(1, 1, 1)
        c:Show(); c.tex:Show(); c.shadow:Show(); c.glow:Hide(); c.try:Show()
    end
    for _, b in ipairs(f.bits) do b:Hide() end
    f.fx:Hide(); f.edit:ClearFocus()
    self:Paint()
end

function S:Select(i)
    if self.step ~= "look" then return end
    if self.sel ~= i then self.demo = nil; self.f.fx:Hide() end
    self.sel = i
    sound("turn")
    self:Paint()
end

function S:Demo(i)
    if self.step ~= "look" then return end
    self:Select(i)
    local c = self.f.cols[i]
    self.demo = { i = i, t = 0 }
    fxFile(self.f.fx, P.SPECIAL_FX[c.id])
    sound("v_" .. c.id .. "_a")
end

function S:Hint()
    local n = self.f.namer
    local t = self.f.edit:GetText() or ""
    self.bad = not t:match("^%s*$") and not P.CleanName(t)
    local c = self.bad and RED or SOFT
    n.hint:SetTextColor(c[1], c[2], c[3])
    n.hint:SetText(self.bad and "Letters, spaces, hyphens and apostrophes only." or "Or leave it empty. You can change it any time on My Pets.")
end

-- Step 2: only the chosen one, asked for certain, with its name.
function S:Ask()
    local f, i = self.f, self.sel
    if self.step ~= "look" or not i then return end
    self.step, self.t0, self.demo = "ask", self.t, nil
    f.fx:Hide()
    for j, o in ipairs(f.cols) do
        o.try:Hide()
        if j ~= i then o:Hide(); o.tex:Hide(); o.shadow:Hide(); o.glow:Hide() end
    end
    sound("v_" .. f.cols[i].id .. "_a")
    self:Hint(); self:Paint()
end

function S:Paint()
    local f, sel, step = self.f, self.sel, self.step
    for i, c in ipairs(f.cols) do
        local on = i == sel
        c.edge:SetColorTexture(on and 1 or 0.60, on and 0.84 or 0.47, on and 0.47 or 0.22, 1)
    end
    f.wheel:SetShown(step == "look"); f.namer:SetShown(step == "ask"); f.pal:SetShown(step == "done" or (step == "look" and self.auto or false))
    f.yes:SetEnabled(true)
    local c = sel and f.cols[sel]
    local kind = c and P.NameOf(c.id, 1)
    local pv = self.preview and "PREVIEW: nothing is given or saved. " or ""
    if step == "look" then
        f.title:SetText("Choose your first pet")
        f.sub:SetText(pv ~= "" and pv .. "Click a pet to see what happens next." or "It's free, and it's yours to keep. You can find more in Pet Crates, so pick the one you like most!")
        f.yes.label:SetText(c and ("Choose the " .. kind) or "Click a pet"); f.yes:SetEnabled(c ~= nil and c ~= false)
        f.yes.go = function() S:Ask() end
        f.no.label:SetText("Decide later"); f.no.go = function() S:Close() end
        f.pal.label:SetText("Don't ask again"); f.pal:SetEnabled(true)
    elseif step == "ask" then
        f.title:SetText("Take the " .. kind .. " home?")
        f.sub:SetText(pv .. "This is your one free pick, and it can't be swapped later.")
        f.yes.label:SetText("Yes, take it home"); f.yes.go = function() S:Take() end
        f.no.label:SetText("Go back"); f.no.go = function() S:Look(true) end
    else
        f.title:SetText("Welcome, " .. called(c) .. "!")
        f.sub:SetText(pv .. "Win battles to level it up. It grows into " .. (P.NameOf(c.id, P.EVOLVE[1]):find("^[AEIOU]") and "an " or "a ") .. P.NameOf(c.id, P.EVOLVE[1]) .. " at level " .. P.EVOLVE[1] .. ".")
        f.yes.label:SetText(self.preview and "Close the preview" or self.after and "Continue" or "Play the first lesson")
        f.yes.go = function() local go, was = S.after, S.preview; S:Close(); if was then return end; if go then go() elseif GuildOS.PetWeather then GuildOS.PetWeather:Lesson() else B:Practice() end end
        f.no.label:SetText("Close"); f.no.go = function() S:Close() end
        f.pal.label:SetText(self.friend and "It's by your side!" or "Set as Companion"); f.pal:SetEnabled(not self.friend)
    end
end

-- Step 3: it is theirs.
function S:Take()
    local f, i = self.f, self.sel
    local c = i and f.cols[i]
    if not c or self.step ~= "ask" then return end
    self:Hint()
    if self.bad then sound("lose"); return end
    local n = P.CleanName(f.edit:GetText() or "")
    if n == P.NameOf(c.id, 1) then n = nil end
    if not self.preview then
        if not self:Needs() then self:Close(); return end
        if not P:Give(c.id) then return end
        P:DB().starter = c.id
        P:Own(c.id).n = n
        if GuildOS.PetNews then GuildOS.PetNews:Changed() end      -- on my card and in my home from now on
    end
    self.name = n
    f.edit:ClearFocus()
    self.step, self.t0 = "done", self.t
    fxFile(f.fx, "level")
    self:Confetti()
    sound("level")
    self:Paint()
end

function S:Befriend()
    local c = self.sel and self.f.cols[self.sel]
    if self.step ~= "done" or self.friend or not c then return end
    self.friend = true
    if not self.preview then
        P:DB().pal = c.id
        if GuildOS.PetPal then GuildOS:SafeCall(GuildOS.PetPal.Refresh, GuildOS.PetPal) end
    end
    sound("v_" .. c.id .. "_a")
    self.f.sub:SetText("It keeps you company on the OutlawOS window. Drag it anywhere, and click it to pet it.")
    self.f.pal.label:SetText("It's by your side!"); self.f.pal:SetEnabled(false)
end

local PAPER = { { 1, 0.84, 0.40 }, { 0.90, 0.30, 0.30 }, { 0.36, 0.68, 0.95 }, { 0.45, 0.82, 0.45 }, { 0.78, 0.52, 0.95 }, { 1, 1, 1 } }
function S:Confetti()
    local f = self.f
    for i = 1, BITS do
        local b = f.bits[i]
        if not b then
            b = f.area:CreateTexture(nil, "OVERLAY", nil, 2); f.bits[i] = b
            local p = PAPER[i % #PAPER + 1]; b:SetColorTexture(p[1], p[2], p[3], 1)
        end
        -- up and out from behind the pet, then down
        b.vx, b.vy, b.spin, b.at = (random() - 0.5) * 760, 260 + random() * 330, 5 + random() * 7, random() * 0.15
        b.pw, b.ph = 6 + random() * 5, 9 + random() * 6
        b:SetAlpha(1); b:Hide()
    end
end

function S:Close()
    local f = self.f
    if not f or self.closing then return end
    self.closing = true
    f:SetScript("OnUpdate", nil); f:Hide()
    f.edit:ClearFocus()
    f.bg:SetTexture(nil); fxFile(f.fx, nil); f.fx:Hide()
    for _, ic in ipairs(f.wheel.icons) do B.Item(ic, nil) end
    for _, c in ipairs(f.cols) do
        c.tex:SetTexture(nil); c.glow:SetTexture(nil); c.shadow:SetTexture(nil)
        for _, t in ipairs(c.forms) do t:SetTexture(nil) end
    end
    for _, b in ipairs(f.bits) do b:Hide() end
    self.after, self.closing, self.preview, self.demo, self.step, self.auto = nil, nil, nil, nil, nil, nil
end

-- The special move on its table: which picture, and how far it has jumped.
function S:Pose(el)
    local d = self.demo
    d.t = d.t + el
    if d.t >= DEMO then self.demo = nil; self.f.fx:Hide(); return nil, 0 end
    local at, prev = 0, 0
    for i = 1, 8 do
        if d.t < at + DUR[i] then return 6 + ATK[i], (prev + (ACROSS[i] - prev) * smooth((d.t - at) / DUR[i])) * 34 end
        at, prev = at + DUR[i], ACROSS[i]
    end
    return 1, 0
end

function S:Tick(el)
    self.t = self.t + el; self.acc = self.acc + el
    if self.acc < 0.033 then return end
    el, self.acc = self.acc, 0
    local f, t, step = self.f, self.t, self.step
    local any = self.sel ~= nil
    for _, c in ipairs(f.cols) do any = any or c.over end
    for i, c in ipairs(f.cols) do
        if c.tex:IsShown() then
            local on = i == self.sel
            local lit = on or c.over or step ~= "look"
            local fr = (step == "done" or c.over) and WAVE or (t + i * 0.9) % 3.4 < 0.13 and 2 or 1
            local dx, dir = 0, i == 3 and -1 or 1
            if self.demo and self.demo.i == i then
                local x
                x, dx = self:Pose(el); fr = x or fr
                local d = self.demo
                if d then
                    local u = d.t - HIT
                    if u >= 0 and not d.rang then d.rang = true; sound(P.SPECIAL_FX[c.id]) end
                    f.fx:SetShown(u >= 0 and u < 0.6)
                    if u >= 0 and u < 0.6 then B.PutFx(f.fx, f.area, P.SPECIAL_FX[c.id], min(6, floor(u / 0.1) + 1), c.x + dir * 60, FOOT - 100, 250, dir < 0) end
                end
            end
            local size = SIZE + 3 * sin(t * 2.6 + i) + (on and step == "look" and 12 or 0) + (c.over and step == "look" and 8 or 0)
            B.Put(c.tex, f.area, c.id .. "1", fr, c.x + dir * dx, FOOT, size, i == 3)
            -- the others step back while one is looked at
            c.dim = c.dim + ((any and not lit and 0.45 or 1) - c.dim) * min(1, el * 9)
            c.tex:SetVertexColor(c.dim, c.dim, c.dim)
            c.glow:SetShown(lit or false)
            if lit then c.glow:SetAlpha((on and 0.60 or 0.28) + 0.08 * sin(t * 4)) end
        end
    end
    if step == "look" or not self.sel then return end
    local u, c = t - self.t0, f.cols[self.sel]
    if step == "ask" then
        place(c, COL[self.sel] + (COL[2] - COL[self.sel]) * smooth(u / 0.5))
        return
    end
    place(c, COL[2])
    f.fx:SetShown(u < 1.2)
    if u < 1.2 then B.PutFx(f.fx, f.area, "level", min(6, floor(u / 0.2) + 1), c.x, FOOT - 100, 280, false) end
    if u < 4.2 then
        for _, b in ipairs(f.bits) do
            local v = u - b.at
            local x, y = COL[2] + b.vx * (1 - math.exp(-v * 1.1)), FOOT - 120 - b.vy * v + 230 * v * v
            local seen = v > 0 and y < SCENE - 14 and y > 6 and x > 10 and x < W - 10
            b:SetShown(seen)
            if seen then
                b:ClearAllPoints(); b:SetPoint("CENTER", f.area, "TOPLEFT", x, -y)
                b:SetSize(b.pw, max(2, b.ph * math.abs(sin(v * b.spin)))); b:SetAlpha(min(1, (4 - u) * 1.5 > 0 and (4 - u) * 1.5 or 0))
            end
        end
    elseif not self.swept then self.swept = true; for _, b in ipairs(f.bits) do b:Hide() end end
end




local function busy()
    if (InCombatLockdown and InCombatLockdown()) or (IsInInstance and IsInInstance()) or B.s then return true end
    for _, n in ipairs({ "GuildOSDigestArtFrame", "GuildOSDigestFrame" }) do local w = _G[n]; if w and w.IsShown and w:IsShown() then return true end end
    return false
end
function S:Offer(tries)
    local d = P:DB()
    if not d or (d.offered or 0) >= MAX_OFFERS or P.Off() or not GuildOS:InEKO() then return end
    if next(d.own) or (self.f and self.f:IsShown()) then return end
    if busy() or not (GuildOS.Marks and GuildOS.Marks:MyFam()) then
        if tries > 0 then GuildOS.Compat.After(20, function() S:Offer(tries - 1) end) end
        return
    end
    if self:Open() then d.offered = (d.offered or 0) + 1; self.auto = true; self:Look() end
end
-- "Don't ask again", on the offer that came by itself.
function S:Never()
    local d = P:DB()
    if d then d.offered = MAX_OFFERS end
    self:Close()
    if GuildOS.Print then GuildOS:Print("Okie, you won't be asked again. Your free pet waits at My Toon > My Pets. To turn pets off, go to Settings.") end
end
local ev = CreateFrame("Frame"); ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(e) e:UnregisterAllEvents(); GuildOS.Compat.After(25, function() S:Offer(30) end) end)
