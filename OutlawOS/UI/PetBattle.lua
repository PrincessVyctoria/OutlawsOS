-- UI/PetBattle.lua: Outlaw Pets, the battle window. Right-click a guildmate > "Invite to Pet Battle". When they accept, both
-- pick a pet, and then both choose a move each turn. /pets opens a practice battle.
-- Fair play: a pick or a move is sent as a locked secret first and shown only when both are locked. Both clients then work
-- the turn out from the same numbers (Modules/Pets.lua), so nobody can see a move early or choose a roll.
-- Every picture is loaded when the window opens and let go when it closes; nothing here runs while it is closed.
local GuildOS = _G.GuildOS
if not GuildOS then return end
local P, T, ART = GuildOS.Pets, GuildOS.MarksTable, GuildOS.PetArt
if not (P and T and ART) then return end
local B = {}
GuildOS.PetBattle = B

local PREFIX = "OOSPET"
local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT, RED, BLUE = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.72, 0.68, 0.60 }, { 0.92, 0.55, 0.50 }, { 0.63, 0.83, 1.00 }
local AW, AH, BAR = 800, 500, 104
local LX, RX, FOOT, SIZE = 207, 593, 414, 252
local TURN_SEC, GONE_SEC, ASK_SEC = 30, 80, 60
local floor, min, max, sin, cos, abs, random = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.random

local function say(m) if GuildOS.Print then GuildOS:Print(m) end end
local function settings() return GuildOS.db and GuildOS.db.settings or {} end
local function tnow() return (GetTime and GetTime()) or 0 end
local function short(n) return T.Names.short(n) end
local function smooth(x) x = max(0, min(1, x)); return x * x * (3 - 2 * x) end




local function quiet() local st = settings(); return st.marksSoundOff or st.petMute end
local ALWAYS = { start = true, turn = true, win = true, lose = true, level = true, evolve = true }
local function snd(name)
    if quiet() or not PlaySoundFile then return end
    local st = settings()
    if name:sub(1, 2) == "v_" then if st.petNoVoice then return end elseif st.petNoHits and not ALWAYS[name] then return end
    pcall(PlaySoundFile, MEDIA .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end
local amb = {}
local function stopAmb()
    if amb.h and StopSound then pcall(StopSound, amb.h, 400) end
    amb.h, amb.name = nil, nil
end
local function playAmb(name)
    stopAmb()
    if quiet() or settings().petNoAmb or not PlaySoundFile then return end
    amb.name, amb.t = name, 18.3
    local A = B.ARENAS[name]
    name = A and A.amb or name
    local ok, _, h = pcall(PlaySoundFile, MEDIA .. "bg_" .. name .. ".mp3", "Ambience")
    amb.h = ok and h or nil
end
local function stopSong() if B.song then B.song = nil; if StopMusic then pcall(StopMusic) end end end
local function playSong(name)
    if quiet() or settings().petNoMusic or not PlayMusic then return end
    B.song = name; pcall(PlayMusic, MEDIA .. "mus_" .. name .. ".mp3")
end
local VOICE = { phoenix = "gryphon", cat = "cat", crow = "crow", turtle = "turtle", fox = "fox", owl = "owl", hog = "hog", wolf = "wolf", gryphon = "gryphon", drake = "dragon", hare = "fox", dove = "owl", beetle = "hog", bat = "owl", golem = "turtle", badger = "wolf", stoat = "fox", toad = "turtle", whelp = "dragon", coon = "fox", duck = "crow", dillo = "hog", pup = "wolf" }
P.PerKind(VOICE)
B.VOICE = VOICE




-- A Founder's pet (f) has its own pictures: the same poses, in gold. Only the first three pets have them.
local GILDED = { cat = 3, crow = 3, turtle = 3 }
for id, n in pairs(GILDED) do for i = 1, n do for _, t in ipairs({ ART.pets, ART.head or {}, ART.ears or {} }) do t[id .. i .. "f"] = t[id .. i .. "f"] or t[id .. i] end end end
local function sheet(id, level, f) id = P.Base(id); return id .. P.Stage(id, level) .. (f and GILDED[id] and "f" or "") end
B.Sheet = sheet

-- Pictures of the game's own, for what has no painted one yet.
local GI = "Interface\\Icons\\"
B.ICON = {
    status_bleed = GI .. "Ability_Gouge", status_poison = GI .. "Ability_Creature_Poison_02", status_crack = GI .. "Ability_Warrior_Sunder", status_tough = GI .. "INV_Shield_06",
    status_rage = GI .. "Ability_Warrior_BattleShout", status_regen = GI .. "Spell_Nature_Rejuvenation", status_ember = GI .. "Spell_Fire_Fire",
    bag_snack = GI .. "INV_Misc_Food_15", bag_smoke = GI .. "Ability_Vanish", bag_horn = GI .. "INV_Misc_Horn_01", bag_salve = GI .. "INV_Potion_54", bag_pepper = GI .. "Spell_Fire_Fire", bag_herbs = GI .. "INV_Misc_Flower_02",
    bag_tonic = GI .. "INV_Shield_05", bag_vial = GI .. "Ability_Creature_Poison_02", bag_drum = GI .. "INV_Misc_Drum_01", bag_ember = GI .. "Spell_Fire_SelfDestruct", bag_feast = GI .. "INV_Misc_Food_11",
}
function B.Item(tex, key, h)
    local a = key and ART.items[key]
    if tex.item == key then return end
    tex.item = key
    if B.ICON[key or ""] and not a then tex:SetTexture(B.ICON[key]); tex:SetTexCoord(0.08, 0.92, 0.08, 0.92); tex:SetSize(h * 0.86, h * 0.86); return end
    if not a then tex:SetTexture(nil); return end
    tex:SetTexture(MEDIA .. a[1]); tex:SetTexCoord(a[2] / 512, (a[2] + a[4]) / 512, a[3] / 512, (a[3] + a[5]) / 512)
    local k = h / max(a[4], a[5])
    tex:SetSize(a[4] * k, a[5] * k)
end

-- The same picture inside a line of text.
function B.IconText(key, h)
    local p, a = B.ICON[key or ""], ART.items[key or ""]
    if a then return "|T" .. MEDIA .. a[1] .. ":" .. h .. ":" .. h .. ":0:0:512:512:" .. a[2] .. ":" .. a[2] + a[4] .. ":" .. a[3] .. ":" .. a[3] + a[5] .. "|t" end
    return p and "|T" .. p .. ":" .. h .. ":" .. h .. ":0:0:64:64:5:59:5:59|t" or ""
end
function B.Put(tex, area, key, frame, x, foot, size, mirror)
    local a = ART.pets[key]
    if not a then return end
    local own = ART.sets[key]
    if own and own.idle and frame <= 2 then      -- a loop of its own: it stands, then ruffles its feathers and blinks
        local u = tnow() % 5
        frame = own.idle + 1 + (u < 1.56 and floor(u / 0.13) or 0)
    end
    local o = (frame - 1) * 8
    local l, t, w, h, ox, oy = a[o + 1], a[o + 2], a[o + 3], a[o + 4], a[o + 5], a[o + 6]
    local z = ART.size[key]
    local W, H = z and z[1] or 1024, z and z[2] or 512
    local L, R = (l + 0.5) / W, (l + w - 0.5) / W
    if mirror then L, R, ox = R, L, -ox end
    tex:SetTexCoord(L, R, (t + 0.5) / H, (t + h - 0.5) / H)
    tex:SetSize(a[o + 7] * size, a[o + 8] * size)
    tex:ClearAllPoints()
    tex:SetPoint("BOTTOM", area, "TOPLEFT", x + ox * size, -(foot + 0.06 * size) + oy * size)
end
local function putFx(tex, area, name, frame, x, y, size, mirror)
    local a = ART.fx[name]
    local o = (frame - 1) * 8
    local l, t, w, h, ox, oy = a[o + 1], a[o + 2], a[o + 3], a[o + 4], a[o + 5], a[o + 6]
    local z = ART.size["fx_" .. name]
    local W, H = z and z[1] or 512, z and z[2] or 512
    local L, R = (l + 0.5) / W, (l + w - 0.5) / W
    if mirror then L, R, ox = R, L, -ox end
    tex:SetTexCoord(L, R, (t + 0.5) / H, (t + h - 0.5) / H)
    tex:SetSize(a[o + 7] * size, a[o + 8] * size)
    tex:ClearAllPoints()
    tex:SetPoint("BOTTOM", area, "TOPLEFT", x + ox * size, -(y + size / 2) + oy * size)
end
B.PutFx = putFx
local function fxFile(tex, name)
    if tex.name == name then return end
    tex.name = name
    tex:SetTexture(name and (MEDIA .. "fx_" .. name) or nil)
    tex:SetBlendMode(name and ART.solid[name] and "BLEND" or "ADD")
end





local WARM, FIRE = { 1.00, 0.72, 0.34 }, { 1.00, 0.52, 0.18 }
B.ARENAS = {
    hideout  = { name = "The Hideout", lights = { { 170, 140, 150 }, { 1079, 140, 150 }, { 403, 220, 130 }, { 845, 220, 130 } }, parts = { { "dust", 16, WARM, 5 } } },
    clearing = { name = "Moonlit Clearing", lights = { { 690, 140, 240, { 0.60, 0.82, 0.92 }, 0.3 } }, parts = { { "firefly", 20, { 0.80, 0.95, 0.40 }, 16 } } },
    deck     = { name = "Smuggler's Deck", lights = { { 765, 285, 420, { 1.00, 0.58, 0.30 }, 0.35 } }, parts = { { "water", 26, { 1.00, 0.80, 0.55 }, 16 } }, rock = 1 },
    canyon   = { name = "Bandit Canyon", lights = { { 829, 236, 120, FIRE } }, parts = { { "sand", 26, { 1.00, 0.82, 0.60 }, 34 }, { "spark", 8, FIRE, 5 } }, fog = { 0.92, 0.70, 0.50, 0.22, 300, 60 } },
    snow     = { name = "Frostbite Pass", lights = { { 820, 244, 90, WARM } }, parts = { { "snow", 62, { 1, 1, 1 }, 9 } }, dim = 0.14 },
    forge    = { name = "The Emberforge", lights = { { 440, 370, 190, FIRE }, { 860, 420, 200, FIRE }, { 800, 360, 170, FIRE } }, parts = { { "ember", 36, { 1.00, 0.62, 0.25 }, 8 } } },
    grave    = { name = "Whispering Graveyard", lights = { { 823, 222, 60, WARM } }, parts = { { "leaf", 10, { 1, 1, 1 }, 20 } }, fog = { 0.72, 0.86, 0.82, 0.42, 235, 26 } },
    throne   = { name = "The Matriarch's Throne", amb = "canyon", dim = 0.22, lights = { { 292, 320, 190, FIRE }, { 982, 320, 190, FIRE }, { 632, 70, 420, { 1.00, 0.80, 0.45 }, 0.45 } }, parts = { { "glint", 14, { 1.00, 0.88, 0.55 }, 22 }, { "ember", 14, { 1.00, 0.70, 0.30 }, 6 } } },
    vault    = { name = "The Gold Vault", lights = { { 101, 215, 120 }, { 424, 217, 120 }, { 1026, 232, 110 }, { 1149, 215, 120 } }, parts = { { "glint", 18, { 1.00, 0.92, 0.66 }, 26 }, { "dust", 8, WARM, 4 } } },
}
B.ARENA_ORDER = { "hideout", "clearing", "deck", "canyon", "snow", "forge", "grave" }

function B.PickArena(seed, legendary)
    if legendary or seed % 20 == 7 then return "vault" end
    return B.ARENA_ORDER[floor(seed / 20) % #B.ARENA_ORDER + 1]
end
local GOLDPILE = { { 20, 270, 445, 500 }, { 430, 640, 300, 390 }, { 860, 1000, 370, 420 }, { 1080, 1230, 430, 480 } }
local PK = AW / 1248
local function px(x, y) return x * PK, (y - 27) * PK end
local BIT = { dust = 0, firefly = 0, ember = 0, spark = 0, snow = 1, water = 2, sand = 2, leaf = 3, glint = 4 }
local FRONT = { snow = true, leaf = true, sand = true }

local function bit(tex, i)
    local x, y = (i % 4) / 4, floor(i / 4) / 2
    tex:SetTexture(MEDIA .. "bits"); tex:SetTexCoord(x + 0.002, x + 0.248, y + 0.004, y + 0.496)
end
function B:SetArena(key)
    local f, A = self.f, B.ARENAS[key]
    self.arena = key
    f.bg:SetTexture(MEDIA .. "ar_" .. key)
    f.dim:SetAlpha(A.dim or 0); self.dimBase = A.dim or 0
    for i, l in ipairs(f.lights) do
        local d = A.lights[i]
        l:SetShown(d ~= nil)
        if d then
            local x, y = px(d[1], d[2])
            local c, r = d[4] or WARM, d[3] * PK * 1.5
            bit(l, 5); l:SetSize(r, r); l:ClearAllPoints(); l:SetPoint("CENTER", f.area, "TOPLEFT", x, -y); l:SetVertexColor(c[1], c[2], c[3]); l.k = d[5] or 1
        end
    end
    local n = 0
    for _, d in ipairs(A.parts) do
        for i = 1, settings().petCalm and 0 or d[2] do
            n = n + 1
            local p = f.parts[n]
            if not p then
                p = { tex = f.area:CreateTexture(nil, "ARTWORK") }
                f.parts[n] = p
            end
            local t = p.tex
            p.kind, p.a, p.b, p.z, p.c, p.size, p.i = d[1], random(), random(), 0.55 + 0.45 * random(), random(), d[4], i
            bit(t, BIT[p.kind])
            t:SetDrawLayer(FRONT[p.kind] and "OVERLAY" or "BORDER", FRONT[p.kind] and 3 or 3)
            t:SetBlendMode((p.kind == "snow" or p.kind == "leaf") and "BLEND" or "ADD")
            t:SetVertexColor(d[3][1], d[3][2], d[3][3])
            local s = p.size * p.z
            t:SetSize(s, p.kind == "sand" and s / 7 or p.kind == "water" and 4 or s)
            if t.SetRotation then t:SetRotation(0) end
            if p.kind == "glint" then
                local g = GOLDPILE[i % #GOLDPILE + 1]
                p.x, p.y = px(g[1] + (g[2] - g[1]) * p.a, g[3] + (g[4] - g[3]) * p.b)
            elseif p.kind == "water" then p.x, p.y = px(470 + 760 * p.a, 312 + 50 * p.b) end
            t:Show()
        end
    end
    f.nparts = n
    for i = n + 1, #f.parts do f.parts[i].tex:Hide() end
    local g = not settings().petCalm and A.fog or nil
    for i = 1, 2 do
        local t = f.fog[i]
        t:SetShown(g ~= nil)
        if g then t:SetTexture(MEDIA .. "fog", "REPEAT", "CLAMP"); t:SetVertexColor(g[1], g[2], g[3]); t:SetAlpha(g[4]); t:ClearAllPoints(); t:SetPoint("LEFT", f.area, "TOPLEFT", 0, -g[5]); t:SetSize(AW, 230) end
    end
end

local function flicker(t, s) return 0.5 + 0.28 * sin(6.283 * (1.3 * t + s)) + 0.17 * sin(6.283 * (3.1 * t + s * 2.3)) + 0.10 * sin(6.283 * (7.3 * t + s * 5)) end
function B:Living(t)
    local f, A = self.f, B.ARENAS[self.arena]
    if not A then return end
    for i = 1, #A.lights do local l = f.lights[i]; l:SetAlpha(max(0, 0.02 + 0.13 * flicker(t, i * 0.37)) * l.k) end
    if A.rock and not settings().petCalm then
        f.bg:ClearAllPoints(); f.bg:SetPoint("TOPLEFT", f.area, -8, 6 + 5 * sin(t * 1.35)); f.bg:SetPoint("BOTTOMRIGHT", f.area, 8, -6 + 5 * sin(t * 1.35 + 0.3))
    end
    if A.fog and f.fog[1]:IsShown() then
        local u = t * A.fog[6] / 900
        f.fog[1]:SetTexCoord(u, u + 1, 0, 1); f.fog[2]:SetTexCoord(1 - u * 0.6, 2.2 - u * 0.6, 1, 0)
    end
    for i = 1, f.nparts or 0 do
        local p = f.parts[i]
        local k, z, x, y, al = p.kind, p.z, nil, nil, 1
        if k == "snow" then x = (p.a * AW + t * 66 * z + 15 * sin(t * 2.2 + p.c * 6)) % AW; y = (p.b * (AH + 40) + t * 112 * z) % (AH + 40) - 20; al = 0.85 * z
        elseif k == "ember" or k == "dust" or k == "spark" then
            local sp = k == "ember" and 0.22 or k == "spark" and 0.5 or 0.05
            local q = (p.b + t * sp * z) % 1
            if k == "spark" then x, y = px(829 + 20 * sin(t * 4 + p.c * 6), 225 - q * 120) else x = (p.a * AW + 26 * q + 9 * sin(t * 1.7 + p.c * 6)) % AW; y = AH - 30 - q * (AH - 80) end
            al = min(1, q * 6, (1 - q) * 4) * z * (k == "dust" and 0.5 or 0.95)
        elseif k == "firefly" then
            x = p.a * AW + 56 * sin(t * 0.9 + p.c * 6); y = 110 + p.b * 320 + 36 * sin(t * 1.4 + p.a * 6); al = max(0, sin(t * 2.6 + p.c * 6)) * 0.9
        elseif k == "sand" then x = (p.a * AW + t * 420 * z) % (AW + 80) - 40; y = 190 + p.b * 300 + 10 * sin(t * 2 + i); al = 0.30 * z
        elseif k == "leaf" then
            local q = (p.b + t * 0.16 * z) % 1
            x = (p.a * AW + 26 * sin(t * 2 + p.c * 6) + 70 * q) % AW; y = q * (AH + 40) - 20
            if p.tex.SetRotation then p.tex:SetRotation(t * 1.7 + p.c * 6) end
        elseif k == "water" then x, y = p.x, p.y; al = max(0, sin(t * (2.4 + 2 * p.c) + p.b * 6)); al = al * al * 0.7
        else x, y = p.x, p.y; al = max(0, sin(t * (1.6 + p.c) + p.a * 6)) ^ 7 end
        local tx = p.tex
        tx:SetPoint("CENTER", f.area, "TOPLEFT", x, -y); tx:SetAlpha(al)
    end
end




local function label(parent, size, col, just)
    return GuildOS.MarksPanel.txt(parent, size, col, just, true)
end
local function button(parent, text, w, h, style) return GuildOS.MarksPanel.mkBtn(parent, text, w, h, style or "dark", 15) end
local function tipOf(b, title, line)
    b:SetScript("OnEnter", function() b.over = true; if b.Look then b.Look() end
        if GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:ClearLines(); GameTooltip:AddLine(type(title) == "function" and title() or title, 1, 0.84, 0.47); GameTooltip:AddLine(type(line) == "function" and line() or line, 1, 1, 1, true); GameTooltip:Show() end end)
end

local function plate(f, right)
    local o = CreateFrame("Frame", nil, f.hud); o:SetSize(280, 54)
    o:SetPoint(right and "TOPRIGHT" or "TOPLEFT", right and -14 or 14, -14)
    local e = o:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 0.95)
    local b = o:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 1, -1); b:SetPoint("BOTTOMRIGHT", -1, 1); b:SetColorTexture(0.05, 0.08, 0.15, 0.94)
    o.name = label(o, 16, IVORY, right and "RIGHT" or "LEFT"); o.name:SetPoint("TOPLEFT", 10, -6); o.name:SetWidth(260)
    local bg = o:CreateTexture(nil, "ARTWORK"); bg:SetPoint("BOTTOMLEFT", 10, 8); bg:SetSize(260, 15); bg:SetColorTexture(0.20, 0.10, 0.12, 1)
    o.fill = o:CreateTexture(nil, "ARTWORK", nil, 1); o.fill:SetPoint(right and "RIGHT" or "LEFT", bg); o.fill:SetHeight(15)
    o.mark = o:CreateTexture(nil, "OVERLAY"); o.mark:SetPoint(right and "TOPRIGHT" or "TOPLEFT", o, right and "BOTTOMRIGHT" or "BOTTOMLEFT", right and -4 or 4, -6)
    o.hp = GuildOS.MarksPanel.txt(o, 12, IVORY, "CENTER"); o.hp:SetPoint("CENTER", bg, 0, 0)
    o.fb = o:CreateTexture(nil, "OVERLAY", nil, 2); o.fb:SetPoint(right and "TOPLEFT" or "TOPRIGHT", o, right and "TOPLEFT" or "TOPRIGHT", right and 8 or -8, 9)
    function o:Set(hp, mx)
        local k = max(0, min(1, hp / mx))
        self.fill:SetShown(k > 0); self.fill:SetWidth(max(1, 260 * k))
        if settings().petColor then
            if k > 0.5 then self.fill:SetColorTexture(0.25, 0.55, 0.92) elseif k > 0.22 then self.fill:SetColorTexture(0.95, 0.82, 0.25) else self.fill:SetColorTexture(0.78, 0.32, 0.62) end
        elseif k > 0.5 then self.fill:SetColorTexture(0.38, 0.70, 0.42) elseif k > 0.22 then self.fill:SetColorTexture(0.86, 0.66, 0.26) else self.fill:SetColorTexture(0.80, 0.30, 0.26) end
        local n = floor(hp + 0.5)
        if n ~= self.n or mx ~= self.mx then self.n, self.mx = n, mx; self.hp:SetText(n .. " / " .. mx) end
    end
    return o
end

function B:Build()
    local f = CreateFrame("Frame", "OutlawOSPetBattle", UIParent)
    self.f = f
    f:SetSize(AW + 8, AH + BAR + 8); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local e2 = f:CreateTexture(nil, "BACKGROUND", nil, 1); e2:SetPoint("TOPLEFT", 2, -2); e2:SetPoint("BOTTOMRIGHT", -2, 2); e2:SetColorTexture(0.05, 0.08, 0.15, 1)
    f.area = CreateFrame("Frame", nil, f); f.area:SetSize(AW, AH); f.area:SetPoint("TOPLEFT", 4, -4)
    if f.area.SetClipsChildren then f.area:SetClipsChildren(true) end
    local a = f.area
    f.bg = a:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    f.lights = {}
    for i = 1, 6 do local l = a:CreateTexture(nil, "BORDER"); l:SetBlendMode("ADD"); f.lights[i] = l end
    f.fog = {}
    for i = 1, 2 do f.fog[i] = a:CreateTexture(nil, "BORDER", nil, 2) end
    f.dim = a:CreateTexture(nil, "BORDER", nil, 5); f.dim:SetAllPoints(); f.dim:SetColorTexture(0.02, 0.03, 0.08, 1); f.dim:SetAlpha(0)
    f.rays = a:CreateTexture(nil, "ARTWORK", nil, -3); f.rays:SetBlendMode("ADD"); f.rays:Hide()
    f.parts, f.nparts = {}, 0
    f.side = {}
    for _, w in ipairs({ "L", "R" }) do
        local o = {}
        o.shadow = a:CreateTexture(nil, "ARTWORK", nil, -2); bit(o.shadow, 6)
        o.last = a:CreateTexture(nil, "ARTWORK", nil, -1); bit(o.last, 5); o.last:SetBlendMode("ADD"); o.last:SetVertexColor(1, 0.30, 0.16); o.last:Hide()
        o.tex = a:CreateTexture(nil, "ARTWORK", nil, w == "L" and 1 or 0)
        o.stars = a:CreateTexture(nil, "OVERLAY", nil, 1); o.stars:Hide()
        o.fx = a:CreateTexture(nil, "OVERLAY", nil, 2); o.fx:Hide()
        o.num = nil
        f.side[w] = o
    end
    f.white = {}
    for i = 1, 6 do local t = a:CreateTexture(nil, "ARTWORK", nil, 2 + (i > 4 and 4 or i)); t:SetBlendMode("ADD"); if t.SetDesaturated then t:SetDesaturated(true) end; t:Hide(); f.white[i] = t end
    f.motes = {}
    f.flash = a:CreateTexture(nil, "OVERLAY", nil, 6); f.flash:SetAllPoints(); f.flash:SetColorTexture(1, 0.97, 0.90, 1); f.flash:SetAlpha(0)
    f.hud = CreateFrame("Frame", nil, f); f.hud:SetAllPoints(a); f.hud:SetFrameLevel(a:GetFrameLevel() + 6)
    f.side.L.plate, f.side.R.plate = plate(f, false), plate(f, true)
    for _, w in ipairs({ "L", "R" }) do local n = label(f.hud, 34, GOLD, "CENTER"); n:Hide(); f.side[w].num = n end
    f.banner = label(f.hud, 52, GOLD, "CENTER"); f.banner:SetPoint("CENTER", a, "TOP", 0, -132); f.banner:SetWidth(AW - 40)
    f.sub = label(f.hud, 20, IVORY, "CENTER"); f.sub:SetPoint("TOP", f.banner, "BOTTOM", 0, -8); f.sub:SetWidth(AW - 80); f.sub:SetWordWrap(true)
    f.place = label(f.hud, 15, SOFT, "CENTER"); f.place:SetPoint("TOP", 0, -28); f.place:SetWidth(210)
    f.evo = label(f.hud, 28, IVORY, "CENTER"); f.evo:SetPoint("TOP", 0, -34); f.evo:SetWidth(AW - 60)

    f.status = label(f, 15, IVORY, "CENTER"); f.status:SetPoint("BOTTOM", 0, BAR - 26); f.status:SetWidth(AW - 40)
    f.moves = {}
    for i, m in ipairs(P.MOVES) do
        local b = button(f, m, 143, 42, "gold"); b:SetPoint("BOTTOMLEFT", 16 + (i - 1) * 147, 22)
        b:SetScript("OnClick", function() B:Choose(m) end); f.moves[m] = b
    end
    local TIP = { strike = "A quick, steady hit.", heavy = "Hits half again as hard, but goes last and can miss.", guard = "Blocks half the damage, and your next hit is a quarter stronger." }
    local NAME = { strike = "Strike", heavy = "Heavy", guard = "Guard" }
    for m, b in pairs(f.moves) do
        if m == "special" then
            tipOf(b, function() return B.s and B.s.mine and P.SpecialOf(B.s.mine.id, B.s.mine.alt) or "Special" end,
                function() local mine = B.s and B.s.mine; return (mine and P.SpecialTip(mine.id, mine.alt) or "") .. " Ready from turn 2, then every third turn." .. B:RangeText(m) end)
        elseif m == "ultimate" then
            tipOf(b, function() return B.s and B.s.mine and P.UltOf(B.s.mine.id) or "Ultimate" end, function() local sg = B.s and B.s.mine and P.SIGN[B.s.mine.id]; return (sg and sg[4] and sg[4] .. " " or "") .. "Nearly twice as hard as a Strike, goes first and never misses. Charges when you hit, get hit or guard." .. B:RangeText(m) end)
        else b.label:SetText(NAME[m]); tipOf(b, NAME[m], function() return TIP[m] .. B:RangeText(m) end) end
    end
    f.close = button(f, "X", 34, 34, "dark"); f.close:SetPoint("BOTTOMRIGHT", -14, 26); f.close:SetScript("OnClick", function() B:Close(true) end)
    tipOf(f.close, "Leave", "Leaving in the middle of a battle gives your opponent the win.")
    f.yes = button(f, "", 200, 42, "gold"); f.yes:SetPoint("BOTTOM", -110, 22); f.no = button(f, "", 200, 42, "dark"); f.no:SetPoint("BOTTOM", 110, 22)
    f.yes:SetScript("OnClick", function() if f.yes.go then f.yes.go() end end); f.no:SetScript("OnClick", function() if f.no.go then f.no.go() end end)
    f.third = button(f, "", 200, 42, "dark"); f.third:SetPoint("BOTTOM", 0, 22); f.third:SetScript("OnClick", function() if f.third.go then f.third.go() end end)
    f.mute = button(f.hud, "", 92, 24, "dark"); f.mute:SetPoint("BOTTOMRIGHT", -10, 8)
    f.mute:SetScript("OnClick", function()
        local st = settings(); st.petMute = not st.petMute or nil
        B:Hush(); B:Paint()
    end)
    B:Extras(f)
    f.cards = {}
    f:Hide()      -- before the script: hiding it would close what is just being opened
    f:SetScript("OnHide", function() B:Close(true) end)
end


local function card(f, i)
    local c = f.cards[i]
    if c then return c end
    c = CreateFrame("Button", nil, f.hud); c:SetSize(140, 146)
    c.edge = c:CreateTexture(nil, "BACKGROUND"); c.edge:SetAllPoints(); c.edge:SetColorTexture(0.80, 0.62, 0.28, 1)
    c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.bg:SetPoint("TOPLEFT", 2, -2); c.bg:SetPoint("BOTTOMRIGHT", -2, 2); c.bg:SetColorTexture(0.07, 0.11, 0.20, 0.96)
    c.tex = c:CreateTexture(nil, "ARTWORK")
    c.name = label(c, 14, GOLD, "CENTER"); c.name:SetPoint("BOTTOM", 0, 34); c.name:SetWidth(134)
    c.lv = label(c, 12, SOFT, "CENTER"); c.lv:SetPoint("BOTTOM", 0, 20); c.lv:SetWidth(134)
    c.tip = label(c, 11, SOFT, "CENTER"); c.tip:SetPoint("BOTTOM", 0, 6); c.tip:SetWidth(134)
    c:SetScript("OnEnter", function() c.bg:SetColorTexture(0.13, 0.19, 0.32, 0.98) end)
    c:SetScript("OnLeave", function() c.bg:SetColorTexture(0.07, 0.11, 0.20, 0.96) end)
    c:SetScript("OnClick", function() B:Pick(c.id) end)
    f.cards[i] = c
    return c
end


function B:Hush()
    stopAmb(); stopSong()
    if self.arena then playAmb(self.arena) end
    if self.s and self.s.b and not self.s.b.over then playSong(self.s.song) end
end

function B:Show()
    if not self.f then self:Build() end
    local f = self.f
    f:Show(); f:Raise()
    f:SetScript("OnUpdate", function(_, el) B:Tick(el) end)
    self:Paint()
end

local function two(f, a, ago, b, bgo, c, cgo)
    f.third:SetShown(c ~= nil)
    if c then f.third.label:SetText(c); f.third.go = cgo end
    f.yes:SetShown(a ~= nil); f.no:SetShown(b ~= nil)
    if a then f.yes.label:SetText(a); f.yes.go = ago end
    if b then f.no.label:SetText(b); f.no.go = bgo end
    f.yes:ClearAllPoints(); f.yes:SetPoint("BOTTOM", c and -210 or b and -110 or 0, 22)
    f.no:ClearAllPoints(); f.no:SetPoint("BOTTOM", c and 210 or 110, 22)
end

function B:Paint()
    local f, s = self.f, self.s
    if not (f and s) then return end
    local fight = s.phase == "fight"
    local stage = s.b ~= nil
    for _, w in ipairs({ "L", "R" }) do
        local o = f.side[w]
        local on = stage and not (s.evo and w == "R")
        o.plate:SetShown(stage and not s.evo); o.shadow:SetShown(on); o.tex:SetShown(on)
        if not on or s.evo then o.last:Hide() end
    end
    if not stage then for _, w in ipairs({ "L", "R" }) do f.side[w].fx:Hide(); f.side[w].stars:Hide(); f.side[w].num:Hide() end end
    for m, b in pairs(f.moves) do
        b:SetShown(fight and not s.watch)
        if fight then
            local on = not s.watch and not s.busy and (s.wait == nil or (not s.practice and s.chosen ~= m))
            if m == "special" then
                b.label:SetText(P.SpecialOf(s.mine.id, s.mine.alt) .. (P.CanUse(s.b, s.me, "special") and "" or (" (" .. (s.b[s.me].ready - s.b.turn) .. ")")))
                on = on and P.CanUse(s.b, s.me, "special")
            elseif m == "ultimate" then
                local full = P.CanUse(s.b, s.me, m)
                b.label:SetText(full and "Ultimate!" or "Ultimate " .. floor(s.b[s.me].charge) .. "%")
                on = on and full
            end
            b.on = on; b.Look()
            b.key:SetShown(not s.wait)
        end
    end
    f.mute.label:SetText(settings().petMute and "Sound: off" or "Sound: on")
    f.close:SetShown(s.phase ~= "asked" and s.phase ~= "setup")
    self:PaintExtras()
    f.place:SetText("")
    two(f)
    for _, c in ipairs(f.cards) do c:Hide() end
    if s.phase == "asked" then
        f.banner:SetText("Pet Battle!"); f.sub:SetText(s.foe .. " wants a pet battle with you." .. (B.RulesText(s) ~= "" and ("\n" .. B.RulesText(s)) or ""))
        f.status:SetText("Winning pays Marks and experience. Losing costs nothing.")
        two(f, "Accept", function() B:Accept() end, "No thanks", function() B:Close(true) end)
    elseif s.phase == "setup" then
        f.banner:SetText(""); f.sub:SetText(""); f.place:SetText("")
        f.status:SetText(s.solo and "Practice gives a little experience, no Marks." or ("Pet battle with " .. s.foe .. "."))
        two(f, s.solo and "Choose my pet" or "Send invite", function() if s.solo then B:PracticeStart() else B:SendInvite() end end, "Cancel", function() B:Close(false) end)
    elseif s.phase == "watch" then f.banner:SetText(""); f.sub:SetText("Finding a seat..."); f.status:SetText("")
    elseif s.phase == "wait" then
        f.banner:SetText(""); f.sub:SetText("Waiting for " .. s.foe .. " to accept...")
        f.status:SetText(s.slow and "No answer yet. They may be busy, or need the newest OutlawOS." or "")
    elseif s.phase == "pick" then
        local list, loan = P:Playable()
        if s.draft then list, loan = P.Draft(s.id), false end
        f.banner:SetText(""); f.sub:SetText(""); f.place:SetText((s.n or 1) > 1 and "Choose " .. min(s.n, #list) .. " pets" or "Choose your pet")
        f.status:SetText(loan and "You have no pets yet, so these are on loan. They fight, but they do not learn." or s.practice and ("Next up: " .. (s.bot.gold and "a rare golden " or "") .. (s.bot.name or P.NameOf(s.bot.id, s.bot.lv)) .. ", level " .. s.bot.lv .. ", " .. P.TYPE_NAME[P.SPECIES[s.bot.id][1]] .. ".") or ("Against " .. s.foe .. ". " .. B.RulesText(s)))
        local foeType = s.practice and P.SPECIES[s.bot.id][1]
        local per = #list <= 3 and #list or #list <= 4 and 2 or #list <= 8 and 4 or 5
        local rows = math.ceil(#list / per)
        for i, id in ipairs(list) do
            local c = card(f, i)
            local col, row = (i - 1) % per, floor((i - 1) / per)
            local inRow = min(per, #list - row * per)
            c:ClearAllPoints(); c:SetPoint("CENTER", f.hud, "CENTER", (col - (inRow - 1) / 2) * 150, -10 + ((rows - 1) / 2 - row) * 156)
            local lv = s.draft and P.DRAFT_LV or P:Level(id)
            local fo = not s.draft and P:Founder(id) or nil
            c.id = id; c.tex.outfit = not s.draft and P:Outfit(id) or nil; c.tex:SetTexture(MEDIA .. "pet_" .. sheet(id, lv, fo)); B.Put(c.tex, c, sheet(id, lv, fo), 1, 70, 88, 92)
            local nth; for k, v in ipairs(s.picks or {}) do if v == id then nth = k end end
            c.name:SetText((nth and nth .. ". " or "") .. (s.draft and P.NameOf(id, lv) or P:Called(id))); c.lv:SetText("Level " .. lv .. ", " .. P.TYPE_NAME[P.SPECIES[id][1]])
            local ty = P.SPECIES[id][1]
            local good, bad = foeType and P.BEATS[ty] == foeType, foeType and P.BEATS[foeType] == ty
            c.tip:SetText(good and "Strong here!" or bad and "Weak here" or ("Strong against " .. P.TYPE_NAME[P.BEATS[ty]]))
            local tc = good and { 0.60, 0.92, 0.60 } or bad and RED or SOFT
            c.tip:SetTextColor(tc[1], tc[2], tc[3])
            c.edge:SetColorTexture(P.Grand(id) and 0.95 or 0.80, P.Grand(id) and 0.50 or 0.62, P.Grand(id) and 0.15 or 0.28, 1)
            if nth then c.edge:SetColorTexture(0.40, 0.90, 0.50, 1) end
            c:Show()
        end
    elseif s.phase == "ready" then f.sub:SetText("Waiting for " .. s.foe .. " to pick a pet..."); f.status:SetText("")
    elseif fight then
        if s.watch then f.status:SetText("You are watching " .. s.foe .. " against " .. (s.other or "somebody") .. ".")
        elseif s.busy then f.status:SetText("") elseif s.pend then f.status:SetText("Changing your move...")
        elseif s.wait then f.status:SetText((s.late and "Too late to change, " .. s.foe .. " locked in too." or s.practice and "Locked in." or ("Locked in. You can still change it until " .. s.foe .. " picks."))) else f.status:SetText(B.PlanText(s) or "Your turn") end
    end
end
-- In a puzzle you know what is coming.
function B.PlanText(s)
    local m = s.mode
    if m and m.turns then return "Turn " .. s.b.turn .. " of " .. m.turns end
    if not (m and m.plan and m.limit) then return nil end
    local N, t = { strike = "Strike", heavy = "Heavy", guard = "Guard" }, {}
    for i = s.b.turn, m.limit do t[#t + 1] = N[m.plan[i]] end
    local left = m.limit - s.b.turn + 1
    return "Win in " .. left .. (left == 1 and " turn" or " turns") .. ". They will: " .. table.concat(t, ", ")
end
-- With its title, if that fits on the plate.
function B.FullName(d)
    local ti = d.ti and P.TitleOf and P.TitleOf(d.ti)
    return ti and #d.name + #ti < 24 and d.name .. " " .. ti or d.name
end
-- For quests and achievements: what my pet did.
function B:Count(l)
    local s = self.s
    if not P.Note or s.preview then return end
    if l.move == "gets" then local k = P.STATE_BY[l.what]; if l.who ~= s.me and k and not k[4] then P:Note("status") end return end
    if l.who ~= s.me then return end
    if l.move == "special" or l.move == "ultimate" or l.move == "guard" then P:Note(l.move) end
    if l.crit then P:Note("crit") end
    if l.combo then P:Note("combo") end
end





local bot
local lock
local function raw(msg)
    local s = B.s
    if not s or s.replay then return end
    if s.practice then bot(msg) return end
    local C = GuildOS.Compat
    local target = T.Names.whisperTo(s.foe)
    if GuildOS.NoteWhisper then pcall(GuildOS.NoteWhisper, GuildOS, target) end
    pcall(C.SendAddonMessage, PREFIX, msg, "WHISPER", target, "ALERT")
end
function B:Tell(msg) raw(msg) end
function B:SendEmote(i) if self.s then raw("E|" .. self.s.id .. "|" .. i) end end
local function reply(to, msg)
    local target = T.Names.whisperTo(to)
    if GuildOS.NoteWhisper then pcall(GuildOS.NoteWhisper, GuildOS, target) end
    pcall(GuildOS.Compat.SendAddonMessage, PREFIX, msg, "WHISPER", target, "ALERT")
end
local function newBattle(id, host, foe, phase) return { id = id, host = host, me = host and "a" or "b", foe = foe, phase = phase, at = tnow(), com = {}, rev = {}, my = {}, base = 0, need = 1, round = 1, won = 0, lost = 0 } end
local function newId() return string.format("%x%x", time() % 0xffffff, random(0, 0xffff)) end
local function fighting() return InCombatLockdown and InCombatLockdown() and true or false end

function B:Invite(name)
    local M = GuildOS.Marks
    name = T.Names.fullName(short(name) or "")
    if self.s then say("You already have a pet battle open."); return end
    if fighting() then say("Finish your fight first."); return end
    if GuildOS.PetStarter and GuildOS.PetStarter:Open(function() B:Invite(name) end) then return end
    local f, mine = M and M:Fam(name), M and M:MyFam()
    if not f or f == mine then say("You can only battle another guildmate, not your own characters."); return end
    self.s = newBattle(newId(), true, name, "setup")
    self:Show(); self:Backdrop(settings().petArena or "hideout")
end
-- Guildmates who are online now, not my own characters. Those who show pets on their card come first: they have OutlawOS.
local function online()
    local M, K, out, has = GuildOS.Marks, GuildOS.Keepsakes, {}, {}
    local mine, seen = M and M.MyFam and M:MyFam(), K and K.SeenPins and K:SeenPins() or {}
    for i = 1, GetNumGuildMembers and GetNumGuildMembers() or 0 do
        local n, _, _, _, _, _, _, _, on = GetGuildRosterInfo(i)
        n = n and n:match("^([^-]+)")
        if n and on and not (M and M.Fam and M:Fam(n) == mine) then
            out[#out + 1] = n
            local r = seen[n:lower()]; has[n] = type(r) == "table" and r.pets and true or false
        end
    end
    table.sort(out, function(a, b) if has[a] ~= has[b] then return has[a] end return a:lower() < b:lower() end)
    return out
end
-- What fits the letters typed so far: names that start with them, then a last name that does, then the rest.
function B.Who(typed, most)
    typed = (typed or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local a, b, c = {}, {}, {}
    for _, n in ipairs(online()) do
        local at = n:lower():find(typed, 1, true)
        if n:lower() == typed then return {}, n end
        if at == 1 then a[#a + 1] = n elseif at and n:sub(at - 1, at - 1) == " " then b[#b + 1] = n elseif at then c[#c + 1] = n end
    end
    for _, l in ipairs({ b, c }) do for _, n in ipairs(l) do a[#a + 1] = n end end
    for i = #a, most + 1, -1 do a[i] = nil end
    return a
end
-- The Battle button on My Toon: who shall it be? Then the usual choices (teams, rounds, arena) and the invite.
function B:AskWho(start)
    if self.s then say("You already have a pet battle open."); return end
    if fighting() then say("Finish your fight first."); return end
    if GuildOS.PetStarter and GuildOS.PetStarter:Open(function() B:AskWho() end) then return end
    if GuildRoster then pcall(GuildRoster) elseif C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
    GuildOS.MarksPanel:Ask("Pet battle", "Type a name and pick one, or press Tab for the first. These guildmates are online now.", "Name", 40, function(v)
        v = (v or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if v == "" then return end
        local l, exact = B.Who(v, 5)
        if exact or #l == 1 then B:Invite(exact or l[1])
        elseif #l > 1 then say("More than one guildmate fits \"" .. v .. "\". Pick one."); B:AskWho(v)
        else say("No guildmate called " .. v .. " is online right now."); B:AskWho(v) end
    end, start, nil, B.Who, "Invite")
end
function B:SendInvite()
    local s, st = self.s, settings()
    if not (s and s.phase == "setup") then return end
    s.need, s.match, s.n = st.petBest3 and 2 or 1, st.petMatch or nil, max(1, min(3, tonumber(st.petTeam) or 1))
    s.draft = st.petDraft or nil; if s.draft then s.n, s.match = 1, nil end
    s.phase, s.at = "wait", tnow()
    raw("I|" .. s.id .. "|" .. P.RULES .. "|" .. (s.need == 2 and "3" or "1") .. (s.match and "m" or "-") .. s.n .. (s.draft and "d" or ""))
    self:Paint()
end
function B.RulesText(s)
    return ((s.n or 1) == 3 and "Teams of three. " or s.n == 2 and "Two on two. " or "") .. (s.need == 2 and "Best of 3. " or "") .. (s.match and "Even levels." or "") .. (s.draft and "Draft: you both choose from the same five pets." or "")
end
function B:Backdrop(key) if self.arena ~= key then self:SetArena(key) end; playAmb(key) end
function B:Accept()
    local s = self.s
    if not (s and s.phase == "asked") then return end
    raw("A|" .. s.id .. "|" .. P.RULES); s.phase, s.at = "pick", tnow()
    self:Paint()
end

function B:Close(tell)
    local s = self.s
    self.s = nil
    if s and s.tape and s.host and not s.watch and GuildOS.PetRank and GuildOS.PetRank.Off then GuildOS.PetRank:Off(s) end
    if s and s.eyes and s.phase ~= "over" then 
        local crowd
        for who, how in pairs(s.eyes) do if how == true then reply(who, "N|" .. s.id) else crowd = true end end
        if crowd and GuildOS.PetTalk then GuildOS.PetTalk:Over(s) end
    end
    if s then
        if tell and not s.practice and s.phase ~= "setup" and not s.gone then
            self.s = s; raw((s.watch and "X|" or "N|") .. s.id .. (s.phase == "over" and "|bye" or "")); self.s = nil
            if s.phase == "fight" and s.mine and not s.loan and not s.watch then P:Learn(s.mine.id, false, false) end
        end
    end
    if s and s.mode and GuildOS.PetAdventures then GuildOS.Compat.After(0, function() if B.s or s.mode.kind == "lesson" then return end if s.mode.kind == "boss" then GuildOS.PetArena:Open("boss") else GuildOS.PetAdventures:Open(s.mode.kind) end end) end
    stopAmb(); stopSong(); self.arena = nil
    local f = self.f
    if f then
        f:SetScript("OnUpdate", nil)
        if f:IsShown() then f:Hide() end

        f.bg:SetTexture(nil); f.rays:Hide(); f.flash:SetAlpha(0)
        for _, w in ipairs({ "L", "R" }) do local o = f.side[w]; o.tex:SetTexture(nil); o.fx:SetTexture(nil); o.fx.name = nil; o.stars:SetTexture(nil); o.stars:Hide(); o.fx:Hide(); o.num:Hide(); o.last:Hide(); o.key = nil end
        for _, w in ipairs({ "L", "R" }) do B.Item(f.side[w].plate.mark, nil) end
        self:HideExtras()
        for _, t in ipairs(f.white) do t:SetTexture(nil); t:Hide() end
        for _, c in ipairs(f.cards) do c.tex:SetTexture(nil) end
        for _, m in ipairs(f.motes) do m:Hide() end
        f.banner:SetText(""); f.sub:SetText(""); f.evo:SetText(""); f.banner:SetPoint("CENTER", f.area, "TOP", 0, -132)
    end
end


function B:Void()
    if self.s then raw("N|" .. self.s.id .. "|void") end
    self:Close(false)
end


lock = function(n, text)
    local s = B.s
    s.my[n] = { text = text, lock = tostring(T.Hash(n .. "/" .. text)) }
    s.order = s.order or {}; s.order[#s.order + 1] = n
    s.lockAt, s.nudges = tnow(), 0
    raw("C|" .. s.id .. "|" .. n .. "|" .. s.my[n].lock)
    B:Step(n)
end
-- A message can get lost on the way (3.00.14). Whoever has waited a few seconds says the last things again and asks for what
-- is missing: Q|battle|number, answered with that number's lock and, once shown, what was behind it. Saying it twice
-- changes nothing on the other side. An older OutlawOS does not know Q, but takes what is said again.
function B:Again(n)
    local s = self.s
    local my = s.my[n]
    if not my then return end
    raw("C|" .. s.id .. "|" .. n .. "|" .. my.lock)
    if my.sent then raw("R|" .. s.id .. "|" .. n .. "|" .. my.text) end
end
local NUDGE = { 5, 12, 25, 45, 65, 85 }
function B:Nudge()
    local s = self.s
    if s.practice or s.watch or not s.lockAt then return end
    if not (s.phase == "ready" or (s.phase == "fight" and s.wait and not s.busy) or (s.phase == "over" and s.again)) then return end
    local at = NUDGE[s.nudges + 1]
    -- on a turn three times at most: an older client starts its 30 seconds again with everything it hears
    if not at or (s.phase == "fight" and s.nudges >= 3) or tnow() - s.lockAt < at then return end
    s.nudges = s.nudges + 1
    if s.pend then raw("U|" .. s.id .. "|" .. (s.base + s.b.turn)); return end
    for i = max(1, #s.order - (s.n or 1)), #s.order do local n = s.order[i]; if n >= s.base - 100 then self:Again(n) end end
    for i = max(1, #s.order - (s.n or 1) + 1), #s.order do
        local n = s.order[i]
        if n >= s.base and s.done ~= n and not s.rev[n] then raw("Q|" .. s.id .. "|" .. n) end
    end
end
local PICKS = { 0, 97, 98 }                     -- the numbers a team's pets are locked under
function B:Pick(id, lent)
    local s = self.s
    if not (s and s.phase == "pick" and P.SPECIES[id]) then return end
    if s.draft and not lent then local ok = false; for _, k in ipairs(P.Draft(s.id)) do ok = ok or k == id end; if not ok then return end; lent = P.DraftFit(id) end
    if (s.n or 1) > 1 and not lent then
        s.picks = s.picks or {}
        for i, k in ipairs(s.picks) do if k == id then table.remove(s.picks, i); self:Paint(); return end end
        s.picks[#s.picks + 1] = id
        if #s.picks < min(s.n, #(P:Playable())) then self:Paint(); return end
        s.mineT = {}
        local text = {}
        for i = 1, s.n do if s.picks[i] then s.mineT[i], text[i] = self:Spec(s.picks[i]) else text[i] = "-" end end
        s.mine = s.mineT[1]; s.phase, s.at = "ready", tnow(); self:Paint()
        for i = 1, s.n do lock(PICKS[i], text[i]) end
        return
    end
    local mine, text = self:Spec(id, lent)
    s.mine, s.mineT = mine, { mine }
    s.phase, s.at = "ready", tnow()
    self:Paint()
    lock(0, text)
end
-- What goes into the battle, and the same in a message.
function B:Spec(id, lent)
    local s = self.s
    local _, loan = P:Playable()
    local o = P:Own(id)
    s.loan = loan or lent ~= nil
    local fit = lent or P:Fit(id)
    local m = { q = fit.q, g = fit.g, id = id, lv = P:Level(id), name = P:Called(id), f = o and o.f or nil, w = P:Outfit(id), alt = fit.alt, perk = fit.perk }
    if lent then m.lv, m.name, m.f, m.w = lent.lv, P.NameOf(id, lent.lv), nil, nil end
    m.from = s.mode and s.mode.from
    m.ti = GuildOS.PetSolo and not lent and GuildOS.PetSolo:Title() or nil
    return m, table.concat({ P.Base(id), m.lv, random(1, 2147483000), random(1, 2147483000), m.f and 1 or 0, settings().petArena or "", not lent and o and o.n or "", P.OutfitCode(m.w), fit.alt and 2 or 1, fit.perk or "", m.ti or "", fit.q or "", fit.g or "" }, ":")
end
function B:Choose(move)
    local s = self.s
    if not (s and s.phase == "fight" and not s.watch and not s.busy and P.CanUse(s.b, s.me, move)) then return end
    if P.ITEM_BY[move] and P:Stock(move) < 1 then return end
    local n = s.base + s.b.turn
    if s.wait then
        if s.practice or move == s.chosen or s.late or not s.my[n] or s.my[n].sent then return end
        s.want = move
        if not s.pend then s.pend = true; raw("U|" .. s.id .. "|" .. n) end
        self:Paint()
        return
    end
    s.wait, s.chosen, s.late = true, move, nil; s.at = tnow()
    self:Paint()
    lock(n, table.concat({ move, random(1, 2147483000), random(1, 2147483000) }, ":"))
end

local function cut(text)
    local out = {}
    for part in (text .. ":"):gmatch("([^:]*):") do out[#out + 1] = part end
    return out
end

-- Both sides have shown every pet they bring.
function B:Picked()
    local s = self.s
    for i = 1, s.n or 1 do if not s.pickN[i] then return end end
    if s.seed0 then self:Begin(s.seed0) end
end

function B:Step(n)
    local s = self.s
    local my = s and s.my[n]
    if not (my and s.com[n]) or s.pend then return end
    if not my.sent then my.sent = true; raw("R|" .. s.id .. "|" .. n .. "|" .. my.text) end
    s = self.s
    if not s or not s.rev[n] or s.done == n then return end
    if tostring(T.Hash(n .. "/" .. s.rev[n])) ~= s.com[n] then say(s.foe .. "'s move did not check out. The battle was called off."); self:Void(); return end
    local mine, theirs = cut(my.text), cut(s.rev[n])
    if n % 100 == 99 then
        local lv = tonumber(theirs[4])
        if s.phase ~= "over" or not lv or lv ~= floor(lv) or lv < s.his.lv or lv > min(P.MAX_LEVEL, s.his.lv + 3) then self:Void(); return end
        s.done = n
        if lv ~= s.his.lv then if s.his.name == P.NameOf(s.his.id, s.his.lv) then s.his.name = P.NameOf(s.his.id, lv) end; s.his.lv = lv end
        s.round, s.won, s.lost, s.again, s.wants = 1, 0, 0, nil, nil
        self:NewRound(((tonumber(mine[2]) or 0) + (tonumber(theirs[2]) or 0)) % 2147483647)
    elseif n == 0 or n == 97 or n == 98 then
        local slot = n == 0 and 1 or n - 95
        s.hisT, s.pickN = s.hisT or {}, s.pickN or {}
        if s.pickN[slot] or slot > (s.n or 1) then return end
        if theirs[1] == "-" and slot > 1 then s.pickN[slot] = true; self:Picked(); return end
        local lv = tonumber(theirs[2])
        if not (P.SPECIES[theirs[1]] and lv and lv >= 1 and lv <= P.MAX_LEVEL and lv == floor(lv)) then self:Void(); return end
        if P.SPECIES[theirs[1]][7] == "matriarch" and not s.practice and P.IsMatriarch(s.foe) == false then say("Only the Matriarch has that pet."); self:Void(); return end
        s.pickN[slot] = true
        local h = { id = theirs[1], lv = lv, name = P.CleanName(theirs[7]) or P.NameOf(theirs[1], lv), f = theirs[5] == "1" or nil, gold = s.bot and s.bot.gold, w = P.ReadOutfit(theirs[8]) }
        if s.draft then local ok = lv == P.DRAFT_LV; local has = false; for _, k in ipairs(P.Draft(s.id)) do has = has or k == theirs[1] end; if not (ok and has) then self:Void(); return end end
        local fit = P.CleanOpt(lv, theirs[9] == "2", theirs[10], theirs[12], theirs[13])
        h.q, h.g = fit.q, fit.g
        h.alt, h.perk, h.hpk = fit.alt, fit.perk, s.bot and s.bot.hpk
        h.ti = P.TitleOf and P.TitleOf(theirs[11]) and theirs[11] or nil
        s.hisT[slot] = h
        if slot > 1 then self:Picked(); return end
        s.his = h
        local seed = ((tonumber(mine[3]) or 0) + (tonumber(theirs[3]) or 0)) % 2147483647

        local a, d = mine[6], theirs[6]
        if not s.host then a, d = d, a end
        a, d = B.ARENAS[a] and a ~= "vault" and a ~= "throne" and a or nil, B.ARENAS[d] and d ~= "vault" and d ~= "throne" and d or nil
        s.vote = a and d and (seed % 2 == 0 and a or d) or a or d
        s.seed0 = seed
        self:Picked()
    elseif s.phase == "fight" and n == s.base + s.b.turn then
        local mv = theirs[1]
        if not (mv == "strike" or mv == "heavy" or mv == "guard" or mv == "special" or mv == "ultimate" or P.ITEM_BY[mv] or mv:match("^to[123]$")) then self:Void(); return end
        s.done = n
        local det = s.mode and s.mode.det       -- the daily challenge: the same luck for everybody
        local stir = det and det + s.b.turn * 7717 or ((tonumber(mine[2]) or 0) + (tonumber(theirs[2]) or 0)) % 2147483647
        P.Stir(s.b, stir)
        if s.host and not s.practice then self:Tape("T|" .. mine[1] .. "|" .. mv .. "|" .. stir) end
        if s.rec then s.rec[#s.rec + 1] = "T|" .. (s.host and mine[1] or mv) .. "|" .. (s.host and mv or mine[1]) .. "|" .. stir end
        local log
        if s.me == "a" then log = P.Turn(s.b, mine[1], mv) else log = P.Turn(s.b, mv, mine[1]) end
        self:Play(log)
    end
end

function B:OnMessage(text, sender)
    local kind, id, rest = text:match("^(%u)|(%x+)|?(.*)$")
    local who = short(sender)
    if not (kind and who) then return end
    local s = self.s
    if kind == "I" then
        local M = GuildOS.Marks
        local f = M and M:Fam(who)
        local inside = not settings().petInDungeon and IsInInstance and IsInInstance()
        if (rest:match("^%d+")) ~= tostring(P.RULES) then
            reply(who, "N|" .. id .. "|old")
            if not P.Off("petNoInvites") and not s then say(who .. " wanted a pet battle, but one of you needs the newest OutlawOS.") end
            return
        end
        -- another pet against the same guildmate: the old battle makes room
        if s and s.phase == "over" and not s.evo and not s.practice and who == s.foe and not P.Off("petNoInvites") then self:Close(false); s = nil end
        if s or fighting() or inside or P.Off("petNoInvites") or not f or f == M:MyFam() then reply(who, "N|" .. id .. "|busy"); return end
        self.s = newBattle(id, false, who, "asked")
        local best, even = rest:match("|([13])([m%-])[123]d?$")
        self.s.need, self.s.match = best == "3" and 2 or 1, even == "m" or nil
        self.s.n = tonumber(rest:match("([123])d?$")) or 1; self.s.draft = rest:match("d$") and true or nil
        snd("start"); self:Show(); self:Backdrop("hideout")
        return
    end
    if s and s.id == id and kind == "W" and s.host and not s.practice and not s.watch then
        if settings().petNoWatch or not (GuildOS.Marks and GuildOS.Marks:Fam(who)) then return end
        s.eyes = s.eyes or {}
        -- 3.00.29 and later hear the tape on the guild's addon channel, once for all of them (UI/PetTalk.lua)
        if not rest:find("r" .. P.RULES .. "$") then reply(who, "N|" .. id); return end      -- they would work it out by other rules
        if rest:sub(1, 1) == "2" and GuildOS.PetTalk then
            if not s.eyes[who] and s.phase ~= "over" and GuildOS.PetTalk.Line then GuildOS.PetTalk:Line(nil, who .. " is watching.") end
            s.eyes[who] = "g"; GuildOS.PetTalk:Serve(s); self:PaintHud()
            return
        end
        local n = 0; for _, how in pairs(s.eyes) do if how == true then n = n + 1 end end
        if n >= B.WATCHERS or s.eyes[who] == true then return end      -- "g" asking again without the 2: the guild channel did not reach them
        s.eyes[who] = true
        for i, l in ipairs(s.tape or {}) do reply(who, "V|" .. id .. "|" .. i .. "|" .. l) end
        self:PaintHud()
        return
    end
    if s and s.id == id and kind == "X" and s.eyes then s.eyes[who] = nil; self:PaintHud(); return end
    if kind == "W" and not (s and s.id == id) then reply(who, "N|" .. id); return end      -- came too late
    if not s or s.id ~= id or (not s.practice and who ~= s.foe) then return end
    if s.watch then
        if kind == "V" then
            local i, line = rest:match("^(%d+)|(.*)$")
            i = tonumber(i)
            if i and i <= 400 then s.reel[i] = line; s.at = tnow(); if not s.b then self:Reel() end end
        elseif kind == "N" and s.phase ~= "over" then say("That battle is over."); if GuildOS.PetRank and GuildOS.PetRank.Ended then GuildOS.PetRank:Ended(s.foe, s.id) end; self:Close(false) end
        return
    end
    if kind == "E" then self:Emote(tonumber(rest), true); return end
    if kind == "U" then
        local n = tonumber(rest)
        if not n then return end
        if s.my[n] and s.my[n].sent then raw("K|" .. s.id .. "|" .. n .. "|0") else s.com[n] = nil; raw("K|" .. s.id .. "|" .. n .. "|1") end
        return
    end
    if kind == "Q" then
        local n = tonumber(rest)
        if n then self:Again(n) end
        return
    end
    if kind == "C" or kind == "R" then
        -- said again: nothing new, and no new time to think either
        local n = tonumber(rest:match("^(%d+)|"))
        if n and (n < s.base or (kind == "C" and s.com or s.rev)[n] ~= nil) then return end
        -- their yes to the invite was lost, and they are picking already
        if s.phase == "wait" then s.phase = "pick"; snd("turn"); self:Paint() end
    end
    s.at = tnow()
    if kind == "K" then
        local n, ok = rest:match("^(%d+)|([01])$")
        n = tonumber(n)
        if not (s.pend and s.phase == "fight" and n == s.base + s.b.turn) then return end
        s.pend = nil
        if ok == "1" then s.my[n], s.wait = nil, nil; self:Choose(s.want) else s.late = true; self:Paint(); self:Step(n) end
        return
    end
    if kind == "A" then
        if s.phase ~= "wait" then return end
        if rest ~= tostring(P.RULES) then say(s.foe .. " needs the newest OutlawOS for pet battles."); self:Void(); return end
        s.phase = "pick"; snd("turn"); self:Paint()
    elseif kind == "S" then
        if s.phase == "fight" then say(s.foe .. " gave up. You win!"); s.b.over, s.b.winner, s.left = true, s.me, true; s.q, s.e = {}, nil; self:Finish() end
    elseif kind == "N" then
        if s.phase == "over" then s.gone = true; if s.asked_ then self:Asked() end; return end
        if rest == "void" then say("The battle was called off."); self:Close(false)
        elseif s.phase == "fight" then say(s.foe .. " left the battle. You win!"); s.b.over, s.b.winner = true, s.me; s.q = {}; s.e = nil; s.left = true; self:Finish()
        else say(s.phase == "wait" and (s.foe .. (rest == "busy" and " is busy right now." or rest == "old" and " needs the newest OutlawOS for pet battles." or " can't battle right now.")) or (s.foe .. " left.")); self:Close(false) end
    elseif kind == "C" or kind == "R" then
        local n, body = rest:match("^(%d+)|(.*)$")
        n = tonumber(n)
        if not n or n < s.base or n >= s.base + 200 or #body > 200 then return end
        local t = kind == "C" and s.com or s.rev
        if kind == "R" and not s.com[n] then return end
        if t[n] == nil then t[n] = body end
        if kind == "C" and n == s.base + 99 and s.phase == "over" and not s.again then s.wants = true; if s.asked_ then self:Asked() end end
        self:Step(n)
    end
end


bot = function(msg)
    local s = B.s
    local kind, n = msg:match("^(%u)|%x+|?(%d*)")
    n = tonumber(n)
    local function answer(m) GuildOS.Compat.After(0.05, function() if B.s == s then B:OnMessage(m, s.foe) end end) end
    if kind == "C" then
        local text
        if n % 100 == 99 then text = table.concat({ "go", random(1, 2147483000), random(1, 2147483000), s.bot.lv }, ":")
        elseif n == 0 or n == 97 or n == 98 then
            local q = n == 0 and s.bot or s.bots and s.bots[n - 95]
            text = q and table.concat({ q.id, q.lv, random(1, 2147483000), random(1, 2147483000), 0, "", q.name or "", P.OutfitCode(q.w), q.fit.alt and 2 or 1, q.fit.perk or "", "", q.fit.q or "" }, ":") or "-"
        else text = table.concat({ s.mode and s.mode.plan and s.mode.plan[s.b.turn] or P.Think(s.b, "b", s.mode and s.mode.det and (s.mode.det * (s.b.turn + 3) * 31 % 9973) / 9973 or random(), s.skill), random(1, 2147483000), random(1, 2147483000) }, ":") end
        s.botText = s.botText or {}; s.botText[n] = text
        answer("C|" .. s.id .. "|" .. n .. "|" .. T.Hash(n .. "/" .. text))
    elseif kind == "R" then answer("R|" .. s.id .. "|" .. n .. "|" .. s.botText[n])
    elseif kind == "E" and random() < 0.6 then GuildOS.Compat.After(1.2 + random(), function() if B.s == s then B:Emote(random(1, #B.EMOTES), true) end end) end
end
-- Pet Adventures (Modules/PetSolo.lua): a battle alone with rules of its own. m: { kind, foe, line, skill, arena, bot = { id, lv,
-- name, hpk, w, fit }, mine = a borrowed pet or nil, pet = one of mine, from = share of its health, det = seed, plan, limit, setup }
function B:Solo(m)
    if self.s then if self.s.practice then self.s.mode = nil; self:Close(false) else say("You already have a pet battle open."); return end end
    if fighting() then say("Finish your fight first."); return end
    local s = newBattle(newId(), true, m.foe, "pick")
    self.s = s
    s.practice, s.solo, s.mode, s.skill, s.bot, s.need, s.place = true, true, m, m.skill or "normal", m.bot, 1, m.arena
    self:Show(); self:Backdrop(m.arena)
    if m.mine then self:Pick(m.mine.id, m.mine) elseif m.pet and P:Own(m.pet) then self:Pick(m.pet) end
end
function B:Practice()
    if not self.s and GuildOS.PetStarter and GuildOS.PetStarter:Open(function() B:Practice() end) then return end
    if self.s then if self.s.practice then self.s.mode = nil; self:Close(false) else say("You already have a pet battle open."); return end end
    self.s = newBattle(newId(), true, T.BOTS[random(1, #T.BOTS)], "setup")
    self.s.practice, self.s.solo = true, true
    self:Show(); self:Backdrop(settings().petArena or "hideout")
end
-- preview: plays the evolution scene for any pet on a borrowed copy. Nothing is saved, learned or told to the guild.
function B:PreviewEvolve(id)
    if self.s then say("Close your pet battle first."); return end
    if P.SPECIES[id] and #P.SPECIES[id][2] == 1 then id = "cat" end      -- the Toad King never changes
    local sp = P.SPECIES[id]
    if not sp then return end
    local to = #sp[2] == 2 and P.EVOLVE[2] or P.EVOLVE[random(1, 2)]     -- the two-form pets only evolve at the second step
    local from = to - 1
    local s = newBattle(newId(), true, "Preview", "setup")
    s.practice, s.solo, s.loan, s.preview, s.skill = true, true, true, true, "normal"
    s.mine = { id = id, lv = from, name = P.NameOf(id, from) }
    s.his = { id = id, lv = from, name = P.NameOf(id, from) }
    self.s = s
    self:Show()
    self:Begin(random(1, 2147483000))
    stopSong()
    s.q, s.busy, s.bt, s.phase = {}, nil, nil, "over"
    self:Evolve(id, from, to)
end
B.SKILL = { easy = { "Easy", -3, 0.6 }, normal = { "Normal", 0, 1 }, hard = { "Hard", 2, 1.5 } }

function B:PracticeStart()
    local s, st = self.s, settings()
    if not (s and s.solo) then return end
    local list = P:Playable()
    local best = 1
    for _, id in ipairs(list) do best = max(best, P:Level(id)) end
    local id = P.ORDER[random(1, random() < 0.12 and P.WILD or 6)]

    s.skill = B.SKILL[st.petSkill] and st.petSkill or "normal"
    s.need, s.phase, s.at = st.petBest3 and 2 or 1, "pick", tnow()
    s.bot = { id = id, lv = max(1, min(P.MAX_LEVEL, best + random(-2, 1) + B.SKILL[s.skill][2])), gold = random(1, 30) == 1 or nil }
    s.bot.fit = P.RandomFit(s.bot.lv)
    s.n = max(1, min(3, tonumber(st.petTeam) or 1))
    if s.n > 1 then
        s.bots = { s.bot }
        for i = 2, min(s.n, #list) do
            local k repeat k = P.ORDER[random(1, P.WILD)]; local again = false; for _, q in ipairs(s.bots) do if q.id == k then again = true end end until not again
            s.bots[i] = { id = k, lv = max(1, min(P.MAX_LEVEL, s.bot.lv + random(-1, 1))), w = P.RandomOutfit() }
            s.bots[i].fit = P.RandomFit(s.bots[i].lv)
        end
    end
    if not s.bot.gold then s.bot.w = P.RandomOutfit() end
    self:Paint()
end





local ATK = { 1, 2, 3, 4, 4, 5, 5, 6 }
local DUR = { 0.13, 0.15, 0.10, 0.06, 0.17, 0.12, 0.12, 0.13 }
-- A pet with 12 pictures for each move (ART.sets): the first and last of each of those eight steps, and how long the first two take.
local LONG = {
    strike = { { 2, 3 }, { 4, 4 }, { 5, 5 }, { 6, 6 }, { 7, 7 }, { 8, 8 }, { 9, 10 }, { 11, 12 } },
    heavy = { { 2, 3 }, { 4, 5 }, { 6, 7 }, { 8, 8 }, { 9, 9 }, { 10, 10 }, { 11, 11 }, { 12, 12 } },
    special = { { 2, 3 }, { 4, 6 }, { 6, 6 }, { 7, 7 }, { 8, 8 }, { 9, 9 }, { 10, 10 }, { 11, 12 } },
    ultimate = { { 2, 3 }, { 4, 5 }, { 6, 6 }, { 7, 7 }, { 8, 9 }, { 10, 10 }, { 11, 11 }, { 12, 12 } },
}
local LONG_SLOW, LONG_WAY = { special = 2.2, ultimate = 3.4 }, { special = 0.25, ultimate = 0.35 }
local ACROSS = { 0, 0, 0.5, 0.96, 1, 0.85, 0.5, 0 }
local HIT = 0.44
local HEAVY = 1.9

-- "Level 24 against 12: the higher one hits 12% harder and takes 12% less."
function B.EdgeText(s)
    local x, y = s.b.a, s.b.b
    local n = min(P.EDGE_MAX, abs(x.level - y.level))
    if n < 3 or s.b.edge ~= true then return "" end
    return "Level " .. max(x.level, y.level) .. " against " .. min(x.level, y.level) .. ": the higher one hits " .. floor(n * P.EDGE * 100 + 0.5) .. "% harder, the lower one as much weaker.\n"
end
function B:Begin(seed)
    local s, f = self.s, self.f
    s.mine, s.his = s.mineT and s.mineT[1] or s.mine, s.hisT and s.hisT[1] or s.his
    s.vis = { a = 1, b = 1 }
    local A, D = s.host and s.mine or s.his, s.host and s.his or s.mine
    local even = s.match and max(A.lv, D.lv)
    if s.mode and s.host then s.vote = s.mode.arena end
    local legend = P.Grand(A.id) or P.Grand(D.id)
    if (A.id == "phoenix" or D.id == "phoenix") and not s.mode and (s.n or 1) == 1 then s.place = "throne" end      -- the Matriarch receives at home
    s.place = s.place or s.vote or B.PickArena(seed, legend)      -- first: every arena has a rule of its own
    s.b = P.NewBattle(seed, A.id, even or A.lv, D.id, even or D.lv, A, D, s.place)
    if (s.n or 1) > 1 then
        local function team(l)
            local top, out = 0, {}
            for _, L_ in ipairs({ s.mineT, s.hisT }) do for _, q in ipairs(L_) do top = max(top, q.lv) end end
            for i, q in ipairs(l) do out[i] = { id = q.id, lv = s.match and top or q.lv, alt = q.alt, perk = q.perk, q = q.q, g = q.g } end
            return out
        end
        s.b = P.NewTeams(seed, team(s.host and s.mineT or s.hisT), team(s.host and s.hisT or s.mineT), s.place)
    end
    s.b.plain = (s.match or s.draft) and true or nil      -- even levels and drafts: nothing that was bought
    if not s.mode then s.b.wx = P.Weather(seed) end
    if s.host and not s.practice and not s.watch then self:Air(seed) end
    if s.mode and s.mode.det then s.b.noItems = true end
    if s.mode and s.mode.det then s.b.rng = s.mode.det % 2147483646 + 1 end
    if s.mode and s.mode.kind ~= "puzzle" then s.b.edge = s.me end      -- alone, only your own head start counts
    if s.mode and s.mode.setup then s.mode.setup(s.b) end
    s.phase, s.at = "fight", tnow()
    s.hp = { a = s.b.a.hp, b = s.b.b.hp }; s.shown = { a = s.hp.a, b = s.hp.b }
    s.wxNow = nil
    s.guard, s.q, s.busy, s.wait, s.pend, s.late, s.asked_ = {}, {}, true, nil, nil, nil, nil
    s.ko, s.kot, s.e, s.end_, s.evo, s.shake, s.hist = nil, nil, nil, nil, nil, nil, s.hist or {}
    f.area:SetPoint("TOPLEFT", 4, -4); f.rays:Hide(); f.flash:SetAlpha(0); f.evo:SetText(""); f.banner:SetPoint("CENTER", f.area, "TOP", 0, -132)
    for _, t in ipairs(f.white) do t:Hide() end
    for _, m in ipairs(f.motes) do m:Hide() end
    for _, w in ipairs({ "L", "R" }) do local o = f.side[w]; o.stars:Hide(); o.fx:Hide(); o.fx:SetAlpha(1); o.num:Hide(); o.nt = nil end
    s.song = legend and "legend" or "battle"
    self:Backdrop(s.place); f.dim:SetAlpha(self.dimBase or 0)
    for w, d in pairs({ L = s.mine, R = s.his }) do
        self:Front(w, d)
    end
    f.sub:SetText(""); f.banner:SetText(s.need == 2 and ("Round " .. s.round) or "Fight!"); f.banner:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    f.sub:SetText((s.mode and s.mode.line and "\"" .. s.mode.line .. "\"\n" or "") .. (s.match and A.lv ~= D.lv and "Even levels: both fight at level " .. even .. ".\n" or "") .. B.EdgeText(s) .. (P.ARENA[s.place] and P.ARENA[s.place].text or ""))
    s.giving, s.gave, s.left, s.flash, s.bonus, s.rank, s.belt, s.trial = nil, nil, nil, nil, nil, nil, nil, nil
    self:States(true)
    s.intro = s.round == 1 and (self.clock or 0) or nil
    s.bt, s.bfor = 0, s.mode and s.mode.line and 3.6 or 2.2
    snd("start"); playSong(s.song)
    s.q[1] = { k = "pause", len = s.mode and s.mode.line and 3.4 or 2.2 }
    self:Paint()
    f.place:SetText(B.ARENAS[self.arena].name)
end

-- The pet in front, on one side of the screen.
function B:Front(w, d)
    local s, o = self.s, self.f.side[w]
    o.key = sheet(d.id, d.lv, d.f); o.id = d.id
    o.tex:SetTexture(MEDIA .. "pet_" .. o.key)
    o.tex.outfit = not s.preview and d.w or nil
    if d.gold then o.tex:SetVertexColor(1, 0.84, 0.42) else o.tex:SetVertexColor(1, 1, 1) end
    o.plate.name:SetText((d.gold and "Golden " or "") .. B.FullName(d) .. "  Lv " .. d.lv)
    if d.f then o.plate.name:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) else o.plate.name:SetTextColor(IVORY[1], IVORY[2], IVORY[3]) end
    o.plate.n = nil
    B.Item(o.plate.fb, d.f and "ui_founder" or d.ti == "trial" and "ui_trial" or nil, 38)
end
-- The numbers of the pet that is seen in front: a turn is worked out before it is shown, so the next one may be in already.
local function seen(s, w) return s.b.team and s.b.team[w][s.vis[w]] or s.b[w] end
B.Seen = seen

----------------------------------------------------------------------
-- Watching. The host keeps a tape of the battle (the pets, the seed, both moves of each turn) and whispers it to who asks.
----------------------------------------------------------------------
B.WATCHERS = 10
function B:Tape(line)
    local s = self.s
    if not s.tape then return end
    s.tape[#s.tape + 1] = line
    local crowd
    for who, how in pairs(s.eyes or {}) do if how == true then reply(who, "V|" .. s.id .. "|" .. #s.tape .. "|" .. line) else crowd = true end end
    if crowd and GuildOS.PetTalk then GuildOS.PetTalk:Tape(s, #s.tape) end
end
function B:Air(seed)
    local s = self.s
    local first = not s.tape
    s.tape = s.tape or {}
    local function one(q) return table.concat({ P.Base(q.id), q.lv, q.name, P.OutfitCode(q.w), q.alt and 2 or 1, q.perk or "", q.ti or "", q.q or "", q.g or "" }, ":") end
    for i, q in ipairs(s.mineT) do self:Tape("P|a|" .. i .. "|" .. one(q)) end
    for i, q in ipairs(s.hisT) do self:Tape("P|b|" .. i .. "|" .. one(q)) end
    self:Tape("S|" .. seed .. "|" .. s.place .. "|" .. (s.n or 1) .. "|" .. (s.match and 1 or 0) .. "|" .. s.foe)
    if first and not settings().petNoWatch and GuildOS.PetRank then GuildOS.PetRank:Live(s.id, s.foe, s.mine.id) end
end
function B:Watch(host, id)
    if self.s then say("Close your pet battle first."); return end
    self.s = newBattle(id, true, host, "watch")
    self.s.watch, self.s.reel, self.s.next = true, {}, 1
    self:Show(); self:Backdrop("hideout")
    reply(host, "W|" .. id .. "|2r" .. P.RULES)
end
function B:Film(rec)      -- an old battle, from UI/PetReplay.lua: watched like any other, without a word to anybody
    if self.s then say("Close your pet battle first."); return end
    self.s = newBattle(newId(), true, rec.a, "watch")
    local s = self.s
    s.watch, s.replay, s.reel, s.next, s.film, s.fi = true, rec, {}, 1, {}, 1
    for l in rec.l:gmatch("[^\n]+") do s.film[#s.film + 1] = l end
    self:Show(); self:Backdrop("hideout")
    return true
end
local function readPet(t)
    local q = cut(t)
    local lv = tonumber(q[2])
    if not (P.SPECIES[q[1]] and lv and lv >= 1 and lv <= P.MAX_LEVEL and lv == floor(lv)) then return nil end
    local fit = P.CleanOpt(lv, q[5] == "2", q[6], q[8], q[9])
    return { q = fit.q, g = fit.g, id = q[1], lv = lv, name = P.CleanName(q[3]) or P.NameOf(q[1], lv), w = P.ReadOutfit(q[4]), alt = fit.alt, perk = fit.perk, ti = P.TitleOf and P.TitleOf(q[7]) and q[7] or nil }
end
-- Plays the next piece of tape. Coming in late: everything up to the last turn is worked out at once.
function B:Reel()
    local s = self.s
    while s and s.watch and not s.busy and s.reel[s.next] do
        local line = s.reel[s.next]
        s.next = s.next + 1; s.at = tnow()
        local k, rest = line:match("^(%u)|(.*)$")
        if k == "P" then
            local w, i, t = rest:match("^([ab])|([123])|(.*)$")
            local q = t and readPet(t)
            if not q then self:Close(false); return end
            if s.b then s.b, s.mineT, s.hisT, s.phase, s.end_ = nil, nil, nil, "watch", nil end      -- the next round
            local l = w == "a" and "mineT" or "hisT"; s[l] = s[l] or {}; s[l][tonumber(i)] = q
        elseif k == "S" then
            local seed, place, n, even, foe = rest:match("^(%d+)|(%l+)|([123])|([01])|(.*)$")
            if not (seed and s.mineT and s.hisT and B.ARENAS[place]) then self:Close(false); return end
            s.place, s.n, s.match, s.other = place, tonumber(n), even == "1" or nil, foe
            self:Begin(tonumber(seed))
            if #s.reel - s.next > 0 then s.q, s.busy = {}, nil end
        elseif k == "T" and s.b and not s.b.over then
            local a, b_, st = rest:match("^(%w+)|(%w+)|(%d+)$")
            if not a then self:Close(false); return end
            P.Stir(s.b, tonumber(st))
            local log = P.Turn(s.b, a, b_)
            if #s.reel - s.next >= 0 then
                s.vis = { a = s.b.at_ and s.b.at_.a or 1, b = s.b.at_ and s.b.at_.b or 1 }
                s.mine, s.his = s.mineT[s.vis.a], s.hisT[s.vis.b]; self:Front("L", s.mine); self:Front("R", s.his)
                s.hp = { a = s.b.a.hp, b = s.b.b.hp }; s.shown = { a = s.hp.a, b = s.hp.b }; self:States()
            else self:Play(log) end
        end
    end
end

function B:NewRound(seed)
    local s = self.s
    s.base = s.base + 100
    s.com[s.base - 1], s.rev[s.base - 1] = nil, nil
    self:Begin(seed)
end
function B:Rematch()
    local s = self.s
    if not (s and s.phase == "over" and s.asked_ and not s.again and not s.gone) then return end
    s.again = true
    self:Asked()
    lock(s.base + 99, table.concat({ "go", random(1, 2147483000), random(1, 2147483000), s.mine.lv }, ":"))
end

local function sideOf(s, w) return w == s.me and "L" or "R" end
local function sound(e, at, name) e.sn = (e.sn or 0) + 1; e[e.sn] = name; e["t" .. e.sn] = at end
-- What each effect looks and sounds like when it lands or hurts.
B.EFX = { burn = "fire", bleed = "bite", poison = "thorn", chill = "crystal", crack = "heavy", dizzy = "gale", tough = "level", rage = "level", regen = "level", ember = "fire" }
function B:Play(log)
    local s = self.s
    s.busy, s.wait = true, nil
    local cur = { a = s.vis.a, b = s.vis.b }
    local function idOf(w) return s.b.team and s.b.team[w][cur[w]].id or s.b[w].id end
    for _, l in ipairs(log) do
        if not s.watch then self:Count(l) end
        l.turn = s.b.turn - 1
        if s.b.team then local q = (l.who == s.me and s.mineT or s.hisT)[l.move == "enters" and l.to or cur[l.who]]; l.nm, l.pid = q.name, q.id end
        s.hist[#s.hist + 1] = l
        if #s.hist > 80 then table.remove(s.hist, 1) end
        local e = { who = l.who, on = l.who == "a" and "b" or "a", dmg = l.dmg, log = l }
        if l.move == "guard" then e.k, e.len = "guard", 0.45; sound(e, 0, "turn")
        elseif l.move == "thorns" then e.k, e.len = "thorns", 0.8; e.fx = "strike"; sound(e, 0, "strike")
        elseif l.move == "enters" then
            cur[l.who] = l.to
            e.k, e.len, e.at_ = "enters", l.ko and 1.7 or 0.9, l.ko and 0.8 or 0.1; sound(e, l.ko and 0 or 0.05, l.ko and "ko" or "gale"); if l.ko then sound(e, 0.8, "start") end
        elseif l.move == "item" then
            e.k, e.len, e.on = "item", 0.95, l.who; sound(e, 0, (l.dmg or 0) > 0 and "level" or l.what == "smoke" and "gale" or "win")
            if l.who == s.me and not (s.watch or s.preview or s.replay) then P:UseUp(l.what) end
        elseif l.move == "gets" then e.k, e.len, e.on = "gets", 0.75, l.who; sound(e, 0, B.EFX[l.what] or "gale")
        elseif l.move == "burn" then e.k, e.len, e.on = "burn", 0.8, l.who; sound(e, 0, B.EFX[l.what or "burn"])
        elseif l.move == "mend" then e.k, e.len, e.on = "mend", 0.8, l.who; sound(e, 0, "turn")
        elseif l.move == "rise" then e.k, e.len, e.on = "rise", 1.5, l.who; sound(e, 0.5, "win")
        else
            local id = idOf(l.who)
            local ult = l.move == "ultimate"
            e.k = "hit"
            e.slow = (l.move == "heavy" or ult) and HEAVY or 1
            local own = ART.sets[self.f.side[sideOf(s, l.who)].key or ""]; if own and own[l.move] then e.slow = LONG_SLOW[l.move] or e.slow end
            e.hit = (DUR[1] + DUR[2]) * e.slow + DUR[3] + DUR[4]
            e.fx = ult and (id == "phoenix" and "dawn" or P.SIGN[id] and P.SIGN[id][3] or "lightning") or l.move == "special" and (l.alt and P.SECOND[id][3] or P.SPECIAL_FX[id]) or l.move == "heavy" and "heavy" or "strike"
            if l.guarded and l.move ~= "special" and not ult then e.fx = "block" elseif l.crit and l.move ~= "special" and not ult then e.fx = "crit" end
            if e.fx == "bulwark" then e.own = true end
            local lead = max(0, (ART.hit[e.fx] or 0) - e.hit)
            e.lead = lead; e.len = lead + e.hit + 1.05
            sound(e, lead, "v_" .. VOICE[id] .. "_a")
            if not l.miss then
                sound(e, max(0, lead + e.hit - (ART.hit[e.fx] or 0)), e.fx == "royal" and "gale" or e.fx == "dawn" and "lantern" or e.fx)
                if e.own then sound(e, max(0, lead + e.hit - ART.hit.strike), "strike") end
                if not l.guarded then sound(e, lead + e.hit + 0.07, "v_" .. VOICE[idOf(e.on)] .. "_h") end
            end
        end
        s.q[#s.q + 1] = e
    end
    self:Paint()
end

local function pose(s, w, t)
    local o = B.f.side[sideOf(s, w)]
    if s.ko == w or s.hp[w] <= 0 then return 6 end
    if s.ko and s.ko ~= "none" then return 3 end
    if s.guard[w] then return 4 end
    return (t + (w == "a" and 0 or 1.3)) % 3.1 < 0.13 and 2 or 1, o
end

local function number(o, text, col, x)
    o.num:SetText(text); o.num:SetTextColor(col[1], col[2], col[3]); o.nt, o.nx = 0, x; o.num:Show()
end
function B:Hurt(w, n, l)
    local s = self.s
    local o = self.f.side[sideOf(s, w)]
    s.hp[w] = max(0, s.hp[w] - (n or 0))
    local x = sideOf(s, w) == "L" and LX or RX
    if l.miss then number(o, "Missed!", SOFT, x)
    elseif l.guarded then number(o, "Blocked! " .. n, BLUE, x)
    elseif l.move == "burn" then number(o, (l.what == "bleed" and "Bleed " or l.what == "poison" and "Poison " or "Burn ") .. n, l.what == "poison" and { 0.65, 0.95, 0.40 } or RED, x)
    elseif l.combo then number(o, l.combo .. "! " .. n, { 0.75, 0.95, 1 }, x)
    elseif l.move == "ultimate" then number(o, "Ultimate! " .. n, GOLD, x)
    elseif l.crit then number(o, "Critical! " .. n, GOLD, x)
    else number(o, (l.strong and "Strong! " or "") .. n, l.move == "thorns" and { 0.6, 0.95, 0.6 } or GOLD, x) end
end


function B:DrawPet(w, t)
    local s = self.s
    local L = sideOf(s, w) == "L"
    local o, x, dir = self.f.side[L and "L" or "R"], L and LX or RX, L and 1 or -1
    local e, fr, dx, size = s.e, nil, 0, SIZE
    local K = ART.sets[o.key]
    if e and e.k == "hit" and e.t then
        local u = e.t - e.lead
        if e.who == w and u >= 0 then
            local at, prev = 0, 0
            for i = 1, 8 do
                local d = DUR[i] * (i <= 2 and e.slow or 1)
                if u < at + d then fr = 6 + ATK[i]
                    local m = K and K[e.log.move] and LONG[e.log.move] and LONG[e.log.move][i]
                    if m then fr = K[e.log.move] + m[1] + min(m[2] - m[1], floor((u - at) / d * (m[2] - m[1] + 1))) end
                    dx = prev + (ACROSS[i] - prev) * smooth((u - at) / d); break end
                at, prev = at + d, ACROSS[i]
            end
            dx = dx * (e.log.move == "special" and seen(s, w).type == "shell" and 0.8 or 1) * (K and K[e.log.move] and (K.way or LONG_WAY)[e.log.move] or 1) * 236
        elseif e.on == w and u >= e.hit and u < e.hit + 0.6 and not e.log.miss then
            if not s.guard[w] then fr = 5 end
            dx = -10 * (1 - (u - e.hit) / 0.6) * (s.guard[w] and 0.5 or 1)
        elseif e.on == w and e.log.miss and u >= e.hit - 0.1 and u < e.hit + 0.4 then dx = -46 * sin((u - e.hit + 0.1) / 0.5 * math.pi) end
    elseif e and e.k == "thorns" and e.on == w and e.t < 0.5 then fr = 5 end
    if not fr then fr = pose(s, w, t) end
    if K and K.hurt then
        local hitNow = e and e.k == "hit" and e.t and e.on == w and not e.log.miss and e.t - e.lead - e.hit or -1
        if fr == 6 then o.ks = o.ks or t; fr = K.hurt + min(12, 6 + floor((t - o.ks) / 0.13)) else o.ks = nil end
        if fr == 4 then
            o.gs = o.gs or t
            local u = t - o.gs
            fr = K.guard + (hitNow >= 0 and hitNow < 0.35 and 9 or u < 0.45 and 2 + floor(u / 0.09) or 7 + floor(t / 0.22) % 2)
        elseif not s.guard[w] then o.gs = nil end
        if fr == 3 and s.ko then o.vs = o.vs or t; fr = K.win + min(12, 1 + floor((t - o.vs) / 0.16)) else o.vs = nil end
        if fr <= 2 and s.intro and s.phase == "fight" and t - s.intro < 1.56 then fr = K.enter + 1 + floor((t - s.intro) / 0.13) end      -- out of the ashes
        if fr == 5 then fr = K.hurt + (hitNow >= 0 and min(4, 2 + floor(hitNow / 0.2)) or 2) end
    end
    if fr <= 2 then size = SIZE + 3 * sin(t * 3 + (L and 0 or 1.5)) end
    local up, turn = 0, false
    local D, look = GuildOS.PetDress, L and s.mine.w or not L and s.his.w or nil
    if D and look then
        local sx, sy, flip, pic, solid, fx
        if s.intro and look.e then
            sx, sy, flip, pic, solid, fx = D.Entrance(look.e, t - s.intro)
            if fx then fxFile(o.fx, fx); o.fx:Show(); putFx(o.fx, self.f.area, fx, D.Pic(fx, t - s.intro), x, FOOT - 120, 320, false)
            elseif not sx and o.came then o.came = nil; o.fx:Hide() end
            if sx and not o.came then o.came = true; if fx then snd(fx == "lightning" and "lightning" or "gale") end end
        elseif s.ko and s.ko ~= w and s.ko ~= "none" and look.v and s.phase == "over" then
            o.won = o.won or t
            sx, sy, flip, pic, solid = D.Victory(look.v, t - o.won)
        end
        if sx then dx, up, turn, fr = dx + sx, sy, flip, pic or fr; o.tex:SetAlpha(solid); o.faded = true
        elseif o.faded then o.faded = nil; o.tex:SetAlpha(1) end
    end
    if not (s.ko and s.phase == "over") then o.won = nil end
    B.Put(o.tex, self.f.area, o.key, fr, x + dir * dx, FOOT - up, size, (not L) ~= turn)
    o.shadow:SetSize(SIZE * 0.72, SIZE * 0.17); o.shadow:ClearAllPoints(); o.shadow:SetPoint("CENTER", self.f.area, "TOPLEFT", x + dir * dx, -(FOOT + 1))
    o.tex:SetDrawLayer("ARTWORK", e and e.who == w and 2 or 1)

    local sh = s.shown
    local low = s.phase == "fight" and s.hp[w] > 0 and s.hp[w] <= seen(s, w).max * 0.22
    local gold = L == false and s.his.gold and not s.ko
    o.last:SetShown(low or gold or false); B.Item(o.plate.mark, low and "status_last" or nil, 34)
    if low or gold then
        local k = low and 1 or 2
        if o.lk ~= k then o.lk = k; if low then o.last:SetVertexColor(1, 0.30, 0.16) else o.last:SetVertexColor(1, 0.80, 0.25) end end
        local q = SIZE * (1.75 + 0.08 * sin(t * 5))
        o.last:SetSize(q, q); o.last:ClearAllPoints(); o.last:SetPoint("CENTER", self.f.area, "TOPLEFT", x + dir * dx, -(FOOT - SIZE * 0.42)); o.last:SetAlpha((low and 0.75 or 0.6) + 0.2 * sin(t * 5))
    end
    if sh[w] ~= s.hp[w] then
        sh[w] = sh[w] + (s.hp[w] - sh[w]) * min(1, self.el * 9)
        if abs(sh[w] - s.hp[w]) < 0.3 then sh[w] = s.hp[w] end
    end
    if w == "b" and s.mode and s.mode.pool then      -- the guild boss: what the whole guild has left to take, not this one try
        o.plate:Set(max(0, s.mode.pool - (seen(s, w).max - sh[w])), GuildOS.PetRank.BOSS_HP)
    else o.plate:Set(sh[w], seen(s, w).max) end
    if o.nt then
        o.nt = o.nt + self.el
        if o.nt > 1.1 then o.nt = nil; o.num:Hide()
        else o.num:ClearAllPoints(); o.num:SetPoint("CENTER", self.f.area, "TOPLEFT", o.nx, -(168 - 40 * o.nt)); o.num:SetAlpha(min(1, (1.1 - o.nt) * 3)) end
    end
    if s.ko == w and s.kot then
        local st = o.stars
        s.kot = s.kot + self.el
        if s.kot > 0.35 then
            if not st:IsShown() then st:SetTexture(MEDIA .. "fx_stars"); st:SetBlendMode("ADD"); st:Show() end
            putFx(st, self.f.area, "stars", floor(t * 6.5) % 4 + 1, x + dir * 52, FOOT - 80, 150, false)
        end
    end
end

function B:Effects()
    local s, e = self.s, self.s.e
    if not e then return end
    if e.k == "hit" then
        local u = e.t - e.lead - e.hit
        if u >= 0 and not e.done then
            e.done = true
            self:Hurt(e.on, e.dmg, e.log)
            if e.own then s.guard[e.who] = true end
            if not e.log.miss and (e.log.move == "heavy" or e.log.move == "ultimate" or e.log.crit) then s.shake = e.log.move == "ultimate" and 0.8 or 0.5 end
            if e.log.move == "ultimate" then self.f.flash:SetAlpha(settings().petCalm and 0 or 0.35); s.flash = 0.35 end
        end
        local w = e.own and e.who or e.on
        local o = self.f.side[sideOf(s, w)]
        if ART.size["fx_" .. e.fx] then
            -- her own effects have twelve pictures: the feathers cross over and burst, the sun rises round the other pet
            local fly = e.fx == "royal"
            local v = fly and u + 0.36 or u + 0.50
            local n = fly and (v < 0.36 and 5 + floor(v / 0.09) or 9 + floor((v - 0.36) / 0.10)) or 1 + floor(v / 0.075)
            if v >= 0 and n <= 12 and not e.log.miss then
                local from, to = e.who == s.me and LX or RX, w == s.me and LX or RX
                fxFile(o.fx, e.fx); o.fx:Show()
                putFx(o.fx, self.f.area, e.fx, n, fly and v < 0.36 and from + (to - from) * (0.25 + 0.75 * v / 0.36) or to, FOOT - 125, fly and 300 or 430, sideOf(s, w) == "L")
            else o.fx:Hide() end
        elseif u >= 0 and u < 0.54 and not e.log.miss then
            fxFile(o.fx, e.fx); o.fx:Show()
            putFx(o.fx, self.f.area, e.fx, min(6, floor(u / 0.09) + 1), w == s.me and LX or RX, FOOT - 125, e.log.move == "ultimate" and 400 or 288, sideOf(s, w) == "L")
        else o.fx:Hide() end
    elseif e.k == "guard" then s.guard[e.who] = true
    elseif e.k == "enters" then
        local w = sideOf(s, e.who)
        if not e.done and e.t >= e.at_ then
            e.done = true
            s.vis[e.who] = e.log.to; s.hp[e.who], s.shown[e.who] = e.log.hp, e.log.hp; s.guard[e.who] = nil
            local d = (w == "L" and s.mineT or s.hisT)[e.log.to]
            if w == "L" then s.mine = d else s.his = d end
            self:Front(w, d); self:States(); self:Paint()
        end
        local o, u = self.f.side[w], e.t - e.at_
        if u >= 0 and u < 0.54 then fxFile(o.fx, "smoke"); o.fx:Show(); putFx(o.fx, self.f.area, "smoke", min(6, floor(u / 0.09) + 1), w == "L" and LX or RX, FOOT - 110, 260, false) else o.fx:Hide() end
    elseif e.k == "item" then
        local o, x = self.f.side[sideOf(s, e.who)], e.who == s.me and LX or RX
        local it = e.log.what
        if not e.done then
            e.done = true
            if (e.dmg or 0) > 0 then s.hp[e.who] = min(seen(s, e.who).max, s.hp[e.who] + e.dmg) end
            number(o, B.IconText("bag_" .. it, 34) .. " " .. ((e.dmg or 0) > 0 and "+" .. e.dmg or P.ITEM_BY[it][2] .. "!"), { 0.6, 0.95, 0.6 }, x)
        end
        local fx = it == "smoke" and "smoke" or "level"
        if e.t < 0.6 then fxFile(o.fx, fx); o.fx:Show(); putFx(o.fx, self.f.area, fx, min(6, floor(e.t / 0.1) + 1), x, FOOT - 120, 250, false) else o.fx:Hide() end
    elseif e.k == "gets" or e.k == "burn" then
        if not e.done then
            e.done = true
            if e.k == "burn" then self:Hurt(e.on, e.dmg, e.log) else self:Gets(e.on, e.log.what) end
        end
        local o = self.f.side[sideOf(s, e.on)]
        local fx = B.EFX[e.log.what or "burn"] or "gale"
        if e.t < 0.54 then fxFile(o.fx, fx); o.fx:Show(); putFx(o.fx, self.f.area, fx, min(6, floor(e.t / 0.09) + 1), e.on == s.me and LX or RX, FOOT - 100, 170, false) else o.fx:Hide() end
    elseif e.k == "mend" or e.k == "rise" then
        local o, x = self.f.side[sideOf(s, e.on)], e.on == s.me and LX or RX
        local at = e.k == "rise" and 0.5 or 0
        if not e.done and e.t >= at then
            e.done = true
            s.hp[e.on] = min(seen(s, e.on).max, s.hp[e.on] + e.dmg)
            number(o, e.k == "rise" and "Back on its feet!" or "+" .. e.dmg, e.k == "rise" and GOLD or { 0.6, 0.95, 0.6 }, x)
        end
        local u, fx = e.t - at, e.k == "rise" and "fire" or "level"
        if u >= 0 and u < 0.6 then fxFile(o.fx, fx); o.fx:Show(); putFx(o.fx, self.f.area, fx, min(6, floor(u / 0.1) + 1), x, FOOT - 120, e.k == "rise" and 320 or 190, false) else o.fx:Hide() end
    elseif e.k == "thorns" then
        if not e.done then e.done = true; self:Hurt(e.on, e.dmg, e.log) end
        local o = self.f.side[sideOf(s, e.on)]
        if e.t < 0.54 then fxFile(o.fx, "strike"); o.fx:Show(); putFx(o.fx, self.f.area, "strike", min(6, floor(e.t / 0.09) + 1), e.on == s.me and LX or RX, FOOT - 125, 220, false) else o.fx:Hide() end
    end
end

local function banner(f, s, text, sub, col, hold)
    f.banner:SetText(text); f.banner:SetTextColor(col[1], col[2], col[3]); f.sub:SetText(sub or ""); s.bt, s.bfor = 0, hold
end

function B:Next()
    local s, f = self.s, self.f
    if s.e then f.side.L.fx:Hide(); f.side.R.fx:Hide() end
    s.e = table.remove(s.q, 1)
    if s.e then s.e.t = 0; s.e.si = 1; return end
    s.guard.a, s.guard.b = nil, nil
    if s.phase == "fight" then
        if not s.b.over then for _, w in ipairs({ "a", "b" }) do s.hp[w] = seen(s, w).hp end end      -- the bars never drift from the fight itself
        if s.b.over then self:Finish() elseif s.busy then
            s.busy = nil; s.at = tnow(); snd("turn")
            local wt, ws; if GuildOS.PetWeather then wt, ws = GuildOS.PetWeather:Turn(s) end
            self:States(); self:Paint()
            if wt then banner(f, s, wt, ws, IVORY, 2.2) end
            if s.b.turn == P.SUDDEN + 1 then banner(f, s, "Sudden death!", "Every hit grows stronger now.", RED, 2) end
            self:Step(s.base + s.b.turn)
        end
    end
end

function B:Finish()
    local s, f = self.s, self.f
    if s.phase == "over" then return end
    s.phase = "over"; s.busy, s.wait = nil, nil
    f.side.L.fx:Hide(); f.side.R.fx:Hide()
    local win, draw = s.b.winner == s.me, s.b.winner == "draw"
    s.ko = draw and "none" or (win and (s.me == "a" and "b" or "a") or s.me)
    s.kot, s.hp[s.ko] = 0, draw and nil or 0
    if not draw then snd("ko") end
    if win then s.won = s.won + 1 elseif not draw then s.lost = s.lost + 1 end
    local gain, before, after = 0, s.mine.lv, s.mine.lv
    if s.need == 2 and not s.left and s.won < 2 and s.lost < 2 and s.round < 5 then
        s.end_ = { t = 0, win = win, draw = draw, line = s.won .. " to " .. s.lost, before = before, after = after, step = 0, more = true, seed = s.b.rng }
        self:Paint()
        return
    end
    if s.need == 2 and not s.left then win, draw = s.won > s.lost, s.won == s.lost end
    stopSong()
    if s.watch then
        local n = s.b.winner == "a" and s.foe or s.other
        s.end_ = { t = 0, win = true, draw = draw, line = draw and "" or n .. " wins!", before = 1, after = 1, step = 0 }
        self:Paint(); return
    end
    s.mine, s.his = s.mineT and s.mineT[1] or s.mine, s.hisT and s.hisT[1] or s.his
    if not s.practice and GuildOS.PetRank then GuildOS:SafeCall(GuildOS.PetRank.Result, GuildOS.PetRank, s, win, draw); if GuildOS.PetRank.Trial then GuildOS:SafeCall(GuildOS.PetRank.Trial, GuildOS.PetRank, s, win) end end
    if not s.loan then gain, before, after = P:Learn(s.mine.id, win, s.practice, s.practice and B.SKILL[s.skill][3] * (s.his.gold and 2 or 1), s.gave, not s.match and not s.draft and (s.his.lv or 0) - (s.mine.lv or 0) or 0) end
    if not s.preview and P.Note and not (s.mode and s.mode.mine) then
        P:Note("battle"); if win then P:Note("win"); P:Note(P.SPECIES[s.mine.id][1]) end
    end
    if s.mineT and #s.mineT > 1 and not s.loan and gain > 0 then for i = 2, #s.mineT do P:AddXP(s.mineT[i].id, floor(gain * 0.6)) end end
    local paid = win and not s.practice and not s.loan and GuildOS.Marks:PetWin(s.foe)
    local line = {}
    if s.need == 2 and not s.left then line[1] = s.won .. " to " .. s.lost end
    if paid then line[#line + 1] = "+" .. GuildOS.Marks.PET_MARKS .. " Marks" end
    if s.mode then
        for _, t in ipairs(GuildOS.PetSolo:Done(s, win) or {}) do line[#line + 1] = t end
        if s.bonus and not s.loan then local g, _, now_ = P:AddXP(s.mine.id, s.bonus); if g > 0 then after = now_ end end
    end
    if s.rank then line[#line + 1] = s.rank end
    if s.trial then line[#line + 1] = "You passed the Matriarch's Trial!" end
    if s.belt then line[#line + 1] = "The champion's belt is yours!" end
    if gain > 0 then line[#line + 1] = "+" .. gain .. " experience" end
    if not s.loan and P.firstWin then line[#line + 1] = "First win today: a " .. P.TREAT_NAME[P.firstWin]:lower() .. " for your pets"; P.firstWin = nil end
    if win and s.practice and not s.mode and gain == 0 and not s.loan and before < P.MAX_LEVEL then line[#line + 1] = "That's all the practice experience for today" end
    s.end_ = { t = 0, title = s.mode and s.mode.kind == "boss" and (s.mode.pool and s.b.b.max - s.b.b.hp >= s.mode.pool and "The boss is beaten!" or s.b.b.hp <= 0 and "Incredible!" or s.b.a.hp <= 0 and "Knocked out!" or "Time!") or nil, win = win, draw = draw, line = table.concat(line, "   "), before = before, after = after, step = 0 }
    self:Paint()
end


function B:After(el)
    local s, f = self.s, self.f
    local E = s.end_
    E.t = E.t + el
    if E.step == 0 and E.t > 1.4 then
        E.step = 1
        if E.more then banner(f, s, E.draw and "Nobody wins this one" or E.win and "Round won!" or "Round lost", E.line, E.win and GOLD or E.draw and IVORY or RED, 99); snd(E.win and "win" or "turn")
        elseif E.title then banner(f, s, E.title, E.line, GOLD, 99); snd("win")
        elseif E.draw then banner(f, s, "A draw", E.line, IVORY, 99) elseif E.win then banner(f, s, "Victory!", E.line, GOLD, 99); snd("win") else banner(f, s, "Defeated", E.line, RED, 99); snd("lose") end
        E.at = E.t
    elseif E.more then
        if E.step == 1 and E.t > E.at + 2.4 then s.round = s.round + 1; self:NewRound(E.seed) end
        return
    elseif E.step == 1 and E.t > E.at + 3.4 then
        E.step = 2
        if E.after > E.before then
            banner(f, s, "Level " .. E.after .. "!", nil, GOLD, 99); snd("level"); E.lv = -0.5
            E.at = E.t + 0.6
        else E.at = E.t - 9 end
    elseif E.step == 2 and E.t > E.at + 1.8 then
        E.step = 3
        if P.Stage(s.mine.id, E.after) > P.Stage(s.mine.id, E.before) then self:Evolve(s.mine.id, E.before, E.after)
        else self:Ending() end
    end
    if E.lv then
        E.lv = E.lv + el
        local o = f.side.L
        if E.lv >= 0 and E.lv < 1.2 then fxFile(o.fx, "level"); o.fx:Show(); putFx(o.fx, f.area, "level", min(6, floor(E.lv / 0.2) + 1), LX, FOOT - 130, 296, false)
        elseif E.lv >= 1.2 then E.lv = nil; o.fx:Hide() end
    end
end
function B:Ending()
    local s, f = self.s, self.f
    s.mine.lv = s.end_ and s.end_.after or s.mine.lv
    if not s.loan then s.mine.name = P:Called(s.mine.id) end
    s.asked_ = true
    f.status:SetText(s.watch and "" or s.mine.name .. " is level " .. s.mine.lv .. ".")
    self:Asked()
end

function B:Asked()
    local s, f = self.s, self.f
    if s.preview then two(f, "Play another", function() B:Close(false); B:PreviewEvolve(P.ORDER[random(1, #P.ORDER)]) end, "Close", function() B:Close(false) end); return end
    if s.mode then
        local go, text = GuildOS.PetAdventures:After(s)
        two(f, go and text or "Back", go or function() B:Close(false) end, go and "Back" or nil, function() B:Close(false) end)
        return
    end
    local more = #P:Playable() > 1
    if s.practice then two(f, "Rematch", function() B:Rematch() end, "New opponent", function() B:Close(false); B:Practice() end, more and "Another pet" or nil, function() B:Another() end); return end
    if s.replay then two(f, "Watch again", function() local r = s.replay; B:Close(false); B:Film(r) end, "Close", function() B:Close(false) end); return end
    if s.watch then two(f, "Close", function() B:Close(false) end); return end
    if s.gone then f.status:SetText(s.foe .. " left."); two(f, "Close", function() B:Close(false) end); return end
    if s.again then f.status:SetText("Waiting for " .. s.foe .. " to say yes..."); two(f, "Close", function() B:Close(true) end); return end
    if s.wants then f.status:SetText(s.foe .. " wants a rematch!") end
    two(f, "Rematch", function() B:Rematch() end, "Close", function() B:Close(true) end, more and "Another pet" or nil, function() B:Another() end)
end
-- The same opponent again, with another pet. Against a guildmate that is a new invite, sent at once.
function B:Another()
    local o = self.s
    if not (o and o.phase == "over" and o.asked_) then return end
    if o.practice then
        self:Close(false)
        self.s = newBattle(newId(), true, o.foe, "pick")
        local s = self.s
        s.practice, s.solo, s.skill, s.bot, s.need, s.n, s.bots = true, true, o.skill, o.bot, o.need, o.n, o.bots
        self:Show(); self:Backdrop(settings().petArena or "hideout")
    else
        self:Close(true)
        self.s = newBattle(newId(), true, o.foe, "setup")
        self:Show(); self:Backdrop(settings().petArena or "hideout"); self:SendInvite()
    end
end




local TINT = P.PerKind { cat = { 1, 0.78, 0.47 }, fox = { 1, 0.55, 0.20 }, phoenix = { 1, 0.78, 0.30 }, hog = { 0.51, 0.90, 0.43 }, drake = { 0.75, 0.59, 1 }, crow = { 0.67, 0.55, 1 }, turtle = { 0.35, 0.90, 0.82 }, owl = { 1, 0.84, 0.47 }, wolf = { 0.59, 0.86, 1 }, gryphon = { 0.51, 0.75, 1 }, hare = { 1, 0.80, 0.35 }, dove = { 1, 0.55, 0.65 }, beetle = { 1, 0.70, 0.30 }, bat = { 1, 0.60, 0.25 }, golem = { 1, 0.80, 0.35 }, badger = { 1, 0.45, 0.40 }, stoat = { 0.60, 0.68, 1 }, toad = { 1, 0.84, 0.40 }, whelp = { 1, 0.52, 0.16 }, coon = { 0.45, 0.80, 0.45 }, duck = { 0.30, 0.80, 0.60 }, dillo = { 1, 0.78, 0.45 }, pup = { 0.35, 0.75, 1 } }
function B:Evolve(id, from, to)
    local s, f = self.s, self.f
    if not s.loan and GuildOS.PetNews then GuildOS.PetNews:Tell(id, to) end
    s.evo = { t = 0, id = id, name = s.mine.name, a = sheet(id, from, s.mine.f), b = sheet(id, to, s.mine.f), lv = to, old = P.NameOf(id, from), new = P.NameOf(id, to), fx = P.SPECIAL_FX[id] }
    f.side.L.tex.outfit = nil      -- it changes shape: the hat waits outside
    f.side.L.tex:SetAlpha(1)
    local c = TINT[id]
    for i = 1, #f.motes < 40 and 40 or 0 do
        local m = f.area:CreateTexture(nil, "OVERLAY", nil, 1); bit(m, 0); m:SetBlendMode("ADD"); m.a, m.r, m.z, m.p = random() * 6.283, 165 + 230 * random(), 0.6 + 0.4 * random(), random(); f.motes[i] = m
    end
    for _, m in ipairs(f.motes) do m:SetVertexColor(c[1] * 0.5 + 0.5, c[2] * 0.5 + 0.5, c[3] * 0.5 + 0.5); m:Show() end
    bit(f.rays, 5); f.rays:SetVertexColor(c[1], c[2], c[3]); f.rays:Show()
    f.side.R.tex:Hide(); f.side.R.shadow:Hide(); f.side.R.stars:Hide(); f.side.R.fx:Hide()
    fxFile(f.side.R.fx, "evolve")
    for _, t in ipairs(f.white) do t.key = nil; t:SetVertexColor(0.35 * c[1] + 0.65, 0.35 * c[2] + 0.65, 0.35 * c[3] + 0.65) end
    f.banner:SetText(""); f.sub:SetText(""); f.place:SetText(""); f.status:SetText("")
    self:Paint()
    f.place:SetText("")
end
local LEAD, BURST = 0.6, 0.6 + 2.18
function B:EvoTick(el)
    local s, f = self.s, self.f
    local V = s.evo
    V.t = V.t + el
    local t, after = V.t, V.t - BURST
    local g = (t - LEAD) / (BURST - LEAD)
    if not V.snd and t >= LEAD then V.snd = true; snd("evolve") end
    if not V.said then V.said = true; f.evo:SetText(V.old .. " is evolving!"); f.banner:SetPoint("CENTER", f.area, "TOP", 0, -58) end
    local cx, foot = AW / 2, FOOT
    local key, k, lift, shake, size, fr = V.a, 0, 0, 0, 290, 1
    if after < 0 then
        k = smooth((g - 0.12) / 0.55); lift = 16 * smooth(g * 1.2); shake = 5 * max(0, g) ^ 2 * sin(t * 62)
        if g > 0.42 then local ph = (g - 0.42) / 0.58; if floor(ph * ph * 9 + ph * 2.2) % 2 == 1 then key = V.b end end
        size = 290 * (1 + 0.03 * sin(t * (6 + 10 * max(0, g))) * smooth(g * 2))
        f.dim:SetAlpha(max(self.dimBase, 0.62 * smooth(g * 2)))
    else
        key = V.b; k = 1 - smooth((after - 0.12) / 0.5); lift = 16 * (1 - smooth(after / 0.9)); size = 300 * (1 + 0.28 * math.exp(-after * 4.2) * cos(after * 9))
        fr = after > 1.35 and 3 or 1
        f.dim:SetAlpha(max(self.dimBase, 0.62 * (1 - smooth((after - 1) / 1.2))))
        if not V.said2 then V.said2 = true; f.evo:SetText("") end
        if after > 0.75 and not V.said3 then V.said3 = true; banner(f, s, V.new .. "!", "Level " .. V.lv, GOLD, 99) end
    end
    local o = f.side.L
    if o.key ~= key then o.key = key; o.tex:SetTexture(MEDIA .. "pet_" .. key) end
    B.Put(o.tex, f.area, key, fr, cx + shake, foot - lift, size, false)
    o.shadow:SetPoint("CENTER", f.area, "TOPLEFT", cx, -(foot + 1))

    for i, w in ipairs(f.white) do
        w:SetShown(k > 0.02)
        if k > 0.02 then
            if w.key ~= key then w.key = key; w:SetTexture(MEDIA .. "pet_" .. key) end
            B.Put(w, f.area, key, fr, cx + shake, foot - lift, size, false); w:SetAlpha(k)
        end
    end
    local glow = after < 0 and smooth(g) or max(0.12, 1 - smooth((after - 0.5) / 1.5))
    f.rays:SetAlpha(0.8 * glow); f.rays:SetSize(300 + 380 * glow, 300 + 380 * glow); f.rays:ClearAllPoints(); f.rays:SetPoint("CENTER", f.area, "TOPLEFT", cx, -(288 - lift))
    for _, m in ipairs(f.motes) do
        local r, al, an
        if after < 0 then
            local u = (t * (0.45 + 0.5 * max(0, g)) + m.p) % 1
            r, an, al = m.r * (1 - u), m.a + u * 3.2 + t * 0.8, g > 0 and smooth(g * 2.2) * min(1, u * 4) * m.z or 0
        else r, an, al = m.r * 1.25 * (1 - math.exp(-after * 3.2)), m.a, max(0, 1 - after / 1.5) * m.z end
        m:SetAlpha(al); m:SetSize(12 * m.z, 12 * m.z); m:ClearAllPoints(); m:SetPoint("CENTER", f.area, "TOPLEFT", cx + r * cos(an), -(288 - lift + r * 0.8 * sin(an) + (after > 0 and after * after * 26 or 0)))
    end
    f.flash:SetAlpha(after < 0 and max(0, 1 - abs(after + 0.02) / 0.10) * 0.42 or max(0, 1 - after / 0.42) * 0.42)
    local x = f.side.R.fx
    if after >= 0 and after < 0.6 then x:Show(); putFx(x, f.area, "evolve", 4 + min(2, floor(after / 0.2)), cx, 280, 480, false)
    elseif after >= 0.6 and after < 1.2 and V.fx ~= "bulwark" then
        fxFile(x, V.fx); if not V.snd2 then V.snd2 = true; snd("crit") end
        x:Show(); x:SetAlpha(0.8); putFx(x, f.area, V.fx, min(6, floor((after - 0.6) / 0.1) + 1), cx, 280, 400, false)
    else x:Hide(); x:SetAlpha(1) end
    if after > 3.2 and not V.over then
        V.over = true
        for _, m in ipairs(f.motes) do m:Hide() end
        self:Ending()
        f.status:SetText(V.name == V.old and (V.old .. " became a " .. V.new .. "!") or (s.mine.name .. " is a " .. V.new .. " now!"))
    end
end




function B:Tick(el)
    local s, f = self.s, self.f
    if not s then return end
    el = min(el, 0.1)
    self.el = el
    self.clock = (self.clock or 0) + el
    local t = self.clock

    self.lt = (self.lt or 0) + el
    if self.lt >= 0.033 then self.lt = 0; self:Living(t) end
    if amb.name then amb.t = amb.t - el; if amb.t <= 0 then playAmb(amb.name) end end
    if s.bt then
        s.bt = s.bt + el
        f.banner:SetAlpha(min(1, s.bt * 6, max(0, (s.bfor - s.bt) * 5)))
        if s.bt > s.bfor then s.bt = nil; f.banner:SetText(""); f.banner:SetAlpha(1); if s.phase == "fight" then f.sub:SetText("") end end
    end
    local wait = tnow() - s.at
    if s.phase == "asked" and wait > ASK_SEC then self:Close(true); return end
    if s.phase == "wait" then
        if wait > 12 and not s.slow then s.slow = true; self:Paint() end
        if wait > ASK_SEC then say(s.foe .. " did not answer."); self:Close(true); return end
    elseif (s.phase == "pick" or s.phase == "ready") and not s.practice and wait > GONE_SEC * 1.5 then say(s.foe .. " is gone."); self:Close(true); return end
    if s.watch and not s.replay and not s.b then
        if wait > 5 and not s.knock then s.knock = true; reply(s.foe, "W|" .. s.id .. "|1r" .. P.RULES); f.sub:SetText("Still looking for a seat...") end
        if wait > 14 then
            say(s.foe .. "'s battle isn't on any more, or they are busy. It's off the list.")
            if GuildOS.PetRank and GuildOS.PetRank.Ended then GuildOS.PetRank:Ended(s.foe, s.id) end
            self:Close(true); return
        end
    elseif s.watch and not s.replay and s.phase ~= "over" and wait > GONE_SEC * 1.5 then say("Nothing more to see there."); self:Close(true); return end
    self:Nudge()
    if not s.b then return end
    if s.evo then self:EvoTick(el) return end
    local e = s.e
    if e then
        e.t = e.t + el
        while e.sn and e.si <= e.sn and e["t" .. e.si] <= e.t do snd(e[e.si]); e.si = e.si + 1 end
        self:Effects()
        if e.t >= e.len then self:Next() end
    elseif s.phase == "fight" and s.busy then self:Next()
    elseif s.phase == "fight" and not s.practice and not s.watch then
        if not s.wait then
            local left = TURN_SEC - floor(wait)
            if left ~= s.left_ then s.left_ = left; f.status:SetText(left <= 10 and ("Your turn: " .. max(0, left)) or "Your turn") end
            if left <= 0 then self:Choose("strike"); return end
        elseif wait > GONE_SEC then say(s.foe .. " is gone. The battle does not count."); self:Close(false); return end
    end
    if self.s ~= s or not s.b then return end
    self:TickEmotes(el)
    if s.flash then s.flash = s.flash - el * 1.2; if s.flash <= 0 then s.flash = nil end; f.flash:SetAlpha(s.flash or 0) end
    if s.shake then
        s.shake = s.shake - el
        if s.shake <= 0 then s.shake = nil; f.area:SetPoint("TOPLEFT", 4, -4) else f.area:SetPoint("TOPLEFT", 4 + 7 * s.shake * 2 * sin(t * 70), -4 + 4 * s.shake * 2 * cos(t * 83)) end
    end
    self:DrawPet("a", t); self:DrawPet("b", t)
    if s.watch and not s.busy and (s.phase ~= "over" or s.reel[s.next] and s.end_ and s.end_.t > 3) then self:Reel() end
    if self.s == s and s.end_ and s.phase == "over" then self:After(el) end
end




do
    local C = GuildOS.Compat
    if C and C.RegisterAddonPrefix then pcall(C.RegisterAddonPrefix, PREFIX) end
    local ev = CreateFrame("Frame")
    if C and C.RegisterEvent then C.RegisterEvent(ev, "CHAT_MSG_ADDON") end
    ev:SetScript("OnEvent", function(_, _, prefix, msg, channel, sender)
        if C.IsSecret(prefix, msg, channel, sender) or prefix ~= PREFIX or channel ~= "WHISPER" or type(msg) ~= "string" or #msg > 250 then return end
        GuildOS:SafeCall(B.OnMessage, B, msg, sender)
    end)
    local function addLine(_, root, ctx)
        pcall(function()
            local name = ctx and ((ctx.unit and T.Names.unitWhole(ctx.unit)) or ctx.name)
            if type(name) ~= "string" or name == "" then return end
            local M = GuildOS.Marks
            local f = M and M:Fam(name)
            if not f or f == M:MyFam() or not T.Guildmate(ctx, name) then return end
            root:CreateButton("Invite to Pet Battle", function() B:Invite(name) end)
        end)
    end
    if Menu and Menu.ModifyMenu and T.MenuTags then for _, tag in ipairs(T.MenuTags) do pcall(Menu.ModifyMenu, tag, addLine) end end
end
SLASH_OUTLAWOSPETS1, SLASH_OUTLAWOSPETS2 = "/pets", "/petbattle"
SlashCmdList["OUTLAWOSPETS"] = function(msg)
    if (msg or ""):match("^%s*$") and GuildOS.PetsPage then GuildOS.PetsPage:Go(); return end
    local arg = (msg or ""):match("^%s*(.-)%s*$")
    if arg == "" or arg:lower() == "practice" then B:Practice() else B:Invite(arg) end
end
