----------------------------------------------------------------------
-- OutlawOS - the Great Heist's four mini-games (Modules/Heist.lua has the rules, UI/HeistPanel.lua the pages).
-- One frame of 1344 x 756 (the size of the painted pages) that plays one game at a time: G.New(parent), then g:Play(role, title, done). done(won) is called
-- once it is over. Everything is a click; nothing takes the keyboard.
----------------------------------------------------------------------
local GuildOS = _G.GuildOS
local KU = GuildOS.FestKitUI
local H = GuildOS.Heist
if not (KU and H) then return end
local G = {}
GuildOS.HeistGames = G

local txt, at, fill = KU.txt, KU.at, KU.fill
local CREAM, GOLD, DIM = KU.CREAM, KU.GOLD, KU.DIM
local RED, ICE = { 1, 0.45, 0.35 }, { 0.62, 0.85, 1 }
local sin, cos, pi, floor, max, min, random = math.sin, math.cos, math.pi, math.floor, math.max, math.min, math.random
local W, HH = 1344, 756
local FX, FY, FW, FH = 74, 96, 1196, 588      -- where a scene is inside the painted frame

-- The pictures: { file in Media\Heist (with an @: in Media), left, right, top, bottom, width / height }. What has none shows
-- one of the game's own, or a scene from the pets.
G.ART = {
    key = { "@ks_htkey", 0, 1, 0, 1, 1 }, title = { "@ks_htplan", 0, 1, 0, 1, 1 },
    lit = { "ui1", 0.0024, 0.3120, 0.0024, 0.5103, 0.61, 318, 521 },
    card_got = { "ui1", 0.3169, 0.4487, 0.0024, 0.1694, 0.791, 136, 172 },
    card_can = { "ui1", 0.4536, 0.5854, 0.0024, 0.1694, 0.791, 136, 172 },
    card_not = { "ui1", 0.5903, 0.7222, 0.0024, 0.1694, 0.791, 136, 172 },
    pick2 = { "ui1", 0.0024, 0.3687, 0.5151, 0.6704, 2.35, 376, 160 },
    sled2 = { "ui1", 0.7271, 0.8628, 0.0024, 0.1128, 1.228, 140, 114 },
    who1 = { "ui1", 0.3735, 0.5405, 0.5151, 0.6138, 1.686, 172, 102 },
    who2 = { "ui1", 0.5454, 0.7124, 0.5151, 0.6138, 1.686, 172, 102 },
    who3 = { "ui1", 0.7173, 0.8843, 0.5151, 0.6138, 1.686, 172, 102 },
    who4 = { "ui1", 0.0024, 0.1694, 0.6753, 0.7739, 1.686, 172, 102 },
    loot1 = { "ui1", 0.8677, 0.9839, 0.0024, 0.0854, 1.395, 120, 86 },
    loot2 = { "ui1", 0.1743, 0.2905, 0.6753, 0.7583, 1.395, 120, 86 },
    loot3 = { "ui1", 0.2954, 0.4116, 0.6753, 0.7583, 1.395, 120, 86 },
    loot4 = { "ui1", 0.4165, 0.5327, 0.6753, 0.7583, 1.395, 120, 86 },
    loot5 = { "ui1", 0.5376, 0.6538, 0.6753, 0.7583, 1.395, 120, 86 },
    loot6 = { "ui1", 0.6587, 0.7749, 0.6753, 0.7583, 1.395, 120, 86 },
    med1 = { "ui1", 0.8892, 0.9663, 0.5151, 0.5942, 0.976, 80, 82 },
    med2 = { "ui1", 0.7798, 0.8569, 0.6753, 0.7544, 0.976, 80, 82 },
    med3 = { "ui1", 0.8618, 0.9390, 0.6753, 0.7544, 0.976, 80, 82 },
    med4 = { "ui1", 0.0024, 0.0796, 0.7788, 0.8579, 0.976, 80, 82 },
    med5 = { "ui1", 0.0845, 0.1616, 0.7788, 0.8579, 0.976, 80, 82 },
    med6 = { "ui1", 0.1665, 0.2437, 0.7788, 0.8579, 0.976, 80, 82 },
    role_look = { "ui1", 0.2485, 0.3218, 0.7788, 0.8521, 1, 76, 76 },
    role_muscle = { "ui1", 0.3267, 0.3999, 0.7788, 0.8521, 1, 76, 76 },
    role_drive = { "ui1", 0.4048, 0.4780, 0.7788, 0.8521, 1, 76, 76 },
    crewrow = { "ui1", 0.4829, 0.9468, 0.7788, 0.8501, 6.432, 476, 74 },
    tab = { "ui1", 0.0024, 0.1685, 0.8628, 0.9263, 2.591, 171, 66 },
    tabon = { "ui1", 0.1733, 0.3394, 0.8628, 0.9263, 2.591, 171, 66 },
    face1 = { "ui1", 0.3442, 0.4077, 0.8628, 0.9263, 1, 66, 66 },
    face2 = { "ui1", 0.4126, 0.4761, 0.8628, 0.9263, 1, 66, 66 },
    face3 = { "ui1", 0.4810, 0.5444, 0.8628, 0.9263, 1, 66, 66 },
    face4 = { "ui1", 0.5493, 0.6128, 0.8628, 0.9263, 1, 66, 66 },
    rowon = { "ui1", 0.0024, 0.4097, 0.9312, 0.9946, 6.333, 418, 66 },
    rowoff = { "ui1", 0.4146, 0.8218, 0.9312, 0.9946, 6.333, 418, 66 },
    toprow = { "ui1", 0.6177, 0.8979, 0.8628, 0.9263, 4.364, 288, 66 },
    pointer = { "ui1", 0.8267, 0.9644, 0.9312, 0.9849, 2.536, 142, 56 },
    crest1 = { "ui1", 0.9438, 0.9956, 0.6753, 0.7271, 1, 54, 54 },
    crest2 = { "ui1", 0.9028, 0.9546, 0.8628, 0.9146, 1, 54, 54 },
    crest3 = { "ui2", 0.0024, 0.0542, 0.0098, 0.2168, 1, 54, 54 },
    crest4 = { "ui2", 0.0591, 0.1108, 0.0098, 0.2168, 1, 54, 54 },
    crest5 = { "ui2", 0.1157, 0.1675, 0.0098, 0.2168, 1, 54, 54 },
    medal1 = { "ui1", 0.9517, 0.9897, 0.7788, 0.8306, 0.741, 40, 54 },
    medal2 = { "ui1", 0.9595, 0.9976, 0.8628, 0.9146, 0.741, 40, 54 },
    medal3 = { "ui2", 0.1724, 0.2104, 0.0098, 0.2168, 0.741, 40, 54 },
    life = { "ui2", 0.2153, 0.2632, 0.0098, 0.1934, 1.042, 50, 48 },
    big = { "ui2", 0.2681, 0.4780, 0.0098, 0.1699, 5.143, 216, 42 },
    stabon = { "ui2", 0.4829, 0.5991, 0.0098, 0.1621, 3, 120, 40 },
    stab = { "ui2", 0.6040, 0.7202, 0.0098, 0.1543, 3.158, 120, 38 },
    join = { "ui2", 0.7251, 0.8081, 0.0098, 0.1465, 2.389, 86, 36 },
    tick = { "ui2", 0.8130, 0.8511, 0.0098, 0.1387, 1.176, 40, 34 },
    tickoff = { "ui2", 0.8560, 0.8940, 0.0098, 0.1387, 1.176, 40, 34 },
    coins = { "ui2", 0.8989, 0.9282, 0.0098, 0.1309, 0.969, 31, 32 },
    tool = { "ui2", 0.9331, 0.9624, 0.0098, 0.1309, 0.969, 31, 32 },
    open = { "ui2", 0.0024, 0.0825, 0.2363, 0.3496, 2.767, 83, 30 },
    i_lock = { "ui1", 0.9692, 0.9966, 0.9312, 0.9585, 1, 29, 29 },
    i_muscle = { "ui2", 0.9673, 0.9946, 0.0098, 0.1191, 1, 29, 29 },
    i_look = { "ui2", 0.0874, 0.1147, 0.2363, 0.3457, 1, 29, 29 },
    i_drive = { "ui2", 0.1196, 0.1470, 0.2363, 0.3457, 1, 29, 29 },
    i_none = { "ui2", 0.1519, 0.1792, 0.2363, 0.3457, 1, 29, 29 },
    chkon = { "ui1", 0.9712, 0.9927, 0.5151, 0.5366, 1, 23, 23 },
    chkoff = { "ui2", 0.1841, 0.2056, 0.2363, 0.3223, 1, 23, 23 },
    padlock = { "ui2", 0.2104, 0.2300, 0.2363, 0.3184, 0.955, 21, 22 },
    goldbar = { "ui2", 0.2349, 0.3315, 0.2363, 0.3184, 4.545, 100, 22 },
    people = { "ui2", 0.3364, 0.3579, 0.2363, 0.3066, 1.211, 23, 19 },
    barw = { "ui2", 0.3628, 0.4937, 0.2363, 0.3027, 7.5, 135, 18 },
    barfill = { "ui2", 0.4985, 0.5708, 0.2363, 0.2715, 7.5, 75, 10 },
    lock = { "bits", 0.0024, 0.1938, 0.0049, 0.3896, 0.995 },
    look = { "bits", 0.2017, 0.3931, 0.0049, 0.3896, 0.995 },
    muscle = { "bits", 0.4009, 0.5923, 0.0049, 0.3896, 0.995 },
    drive = { "bits", 0.6001, 0.7915, 0.0049, 0.3896, 0.995 },
    loot = { "bits", 0.7993, 0.9907, 0.0049, 0.3896, 0.995 },
    rock = { "bits", 0.0024, 0.1812, 0.4033, 0.7881, 0.929 },
    log = { "bits", 0.2017, 0.3940, 0.4033, 0.6572, 1.511 },
    gold = { "bits", 0.4009, 0.5933, 0.4033, 0.7842, 1.01 },
    k_muscle = { "bits", 0.6001, 0.7603, 0.4033, 0.7881, 0.833 },
    gift2 = { "@Pets\\items", 0.5586, 0.7148, 0.7129, 0.8457, 1.176 },
    gift4 = { "@Pets\\fx_petcrate", 0, 0.3105, 0.7129, 0.9902, 1.12 },
    gift5 = { "@Pets\\wear", 0.0039, 0.1914, 0.6719, 0.75, 2.4 },
    gift1 = { "@mk_coin", 0, 1, 0, 1, 1 },
    gift3 = { "@Pets\\ar_frozen", 0.25, 0.75, 0, 1, 1 },
    penguin = { "@Pets\\pet_penguin1", 0.3564, 0.5273, 0.002, 0.3789, 0.907 },
    corridor = { "corridor", 0, 1, 0, 1, 2 },
    game2 = { "game2", 0, 1, 0, 1, 2 },
    game3 = { "game3", 0, 1, 0, 1, 2 },
    game4 = { "game4", 0, 1, 0, 1, 2 },
    vault = { "vault", 0, 1, 0, 1, 2 }, room6 = { "vault", 0, 1, 0, 1, 2 },
    room1 = { "room1", 0, 1, 0, 1, 2 },
    room2 = { "room2", 0, 1, 0, 1, 2 },
    room3 = { "room3", 0, 1, 0, 1, 2 },
    room4 = { "room4", 0, 1, 0, 1, 2 },
    room5 = { "room5", 0, 1, 0, 1, 2 },
    hideout = { "hideout", 0, 1, 0, 1, 2 },
    road2 = { "road2", 0, 1, 0, 1, 2 },
    desk = { "desk", 0, 1, 0, 1, 2 },
em1 = { "bits2", 0.0469, 0.1123, 0.0020, 0.1582, 0.419 },
    em2 = { "bits2", 0.1660, 0.3223, 0.0342, 0.1250, 1.72 },
    em3 = { "bits2", 0.3477, 0.4688, 0.0020, 0.1582, 0.775 },
    em4 = { "bits2", 0.4941, 0.6504, 0.0293, 0.1309, 1.538 },
    em5 = { "bits2", 0.6680, 0.8047, 0.0020, 0.1582, 0.875 },
    em6 = { "bits2", 0.8574, 0.9424, 0.0020, 0.1582, 0.544 },
    em7 = { "bits2", 0.0264, 0.1328, 0.1660, 0.3223, 0.681 },
    em8 = { "bits2", 0.1777, 0.3096, 0.1660, 0.3223, 0.844 },
    em9 = { "bits2", 0.3301, 0.4863, 0.1748, 0.3125, 1.135 },
    em10 = { "bits2", 0.4951, 0.6484, 0.1660, 0.3223, 0.981 },
    shield = { "bits2", 0.6738, 0.7979, 0.1660, 0.3223, 0.794 },
    rim = { "bits2", 0.8379, 0.9619, 0.1660, 0.3223, 0.794 },
    flame = { "bits2", 0.0244, 0.1357, 0.3301, 0.4863, 0.713 },
    flame2 = { "bits2", 0.1875, 0.2998, 0.3301, 0.4863, 0.719 },
    swap = { "bits2", 0.3301, 0.4854, 0.3301, 0.4863, 0.994 },
    star = { "bits2", 0.4980, 0.6455, 0.3301, 0.4863, 0.944 },
    letter = { "bits2", 0.6582, 0.8145, 0.3516, 0.4639, 1.391 },
    watch = { "bits2", 0.8252, 0.9756, 0.3301, 0.4863, 0.963 },
    quiz = { "bits2", 0.0020, 0.1582, 0.5039, 0.6406, 1.143 },
    traitor = { "bits2", 0.1660, 0.3223, 0.5029, 0.6416, 1.127 },
    suspect1 = { "bits2", 0.0020, 0.2461, 0.7188, 0.9629, 1 },
    suspect2 = { "bits2", 0.2500, 0.4941, 0.7188, 0.9629, 1 },
    suspect3 = { "bits2", 0.4980, 0.7422, 0.7188, 0.9629, 1 },
    suspect4 = { "bits2", 0.7461, 0.9902, 0.7188, 0.9629, 1 },
    paper1 = { "paper", 0.0020, 0.4941, 0.0020, 0.7246, 0.681 },
    paper2 = { "paper", 0.5020, 0.9980, 0.0020, 0.7246, 0.686 },
}
local ICONS = "Interface\\Icons\\"
local STAND = {
    lock = ICONS .. "INV_Misc_Key_03", look = ICONS .. "INV_Misc_Spyglass_03", muscle = ICONS .. "INV_Gauntlets_04", drive = ICONS .. "INV_Misc_Horseshoe_01",
    crew = ICONS .. "INV_Misc_GroupLooking", heat = ICONS .. "Spell_Fire_Fire", loot = ICONS .. "INV_Misc_Bag_10", bell = ICONS .. "INV_Misc_Bell_01",
    guard = ICONS .. "INV_Misc_Lantern_01", sled = ICONS .. "INV_Crate_01", rock = ICONS .. "INV_Stone_15", log = ICONS .. "INV_TradeskillItem_02", gold = ICONS .. "INV_Misc_Coin_02",
    ice = ICONS .. "Spell_Frost_FrostShock", warden = ICONS .. "Spell_Frost_SummonWaterElemental", key = ICONS .. "INV_Misc_Key_10", penguin = ICONS .. "INV_Egg_02", title = ICONS .. "INV_Scroll_03", mask = ICONS .. "INV_Helmet_08",
}
local SCENE = { corridor = "ar_frozen", vault = "ar_frozen", road = "ar_snow", game1 = "ar_frozen", game2 = "ar_frozen", game3 = "ar_snow", game4 = "ar_snow" }
local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\"
for _, k in ipairs({ "htkey", "htplan", "htlock", "htlook", "htmuscle", "htdrive", "htgem", "htmedal" }) do G.ART["ks_" .. k] = { "@ks_" .. k, 0, 1, 0, 1, 1 } end
-- Which picture is on what: closing the window lets go of them all, opening it puts them back (G.Drop, G.Fetch).
local on = setmetatable({}, { __mode = "k" })
function G.Put(t, file) if on[t] ~= file then on[t] = file; t:SetTexture(file) end end
function G.Pic(t, key)
    local a = G.ART[key]
    if a then G.Put(t, a[1]:sub(1, 1) == "@" and MEDIA .. a[1]:sub(2) or MEDIA .. "Heist\\" .. a[1]); t:SetTexCoord(a[2] or 0, a[3] or 1, a[4] or 0, a[5] or 1); return true end
    if SCENE[key] then G.Put(t, MEDIA .. "Pets\\" .. SCENE[key]); t:SetTexCoord(0, 1, 0, 1); return end
    G.Put(t, STAND[key] or key); t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end
-- The same, and as big as fits in a square of this size without getting out of shape.
function G.Fit(t, key, size)
    G.Pic(t, key)
    local a = (G.ART[key] or {})[6] or 1
    t:SetSize(size * min(1, a), size * min(1, 1 / a))
end
-- A piece of a painted page at its own size, where it is on that page.
function G.UI(p, key, x, y, layer, sub)
    local t = p:CreateTexture(nil, layer or "ARTWORK", nil, sub or 1)
    G.Pic(t, key); t:SetSize(G.ART[key][7], G.ART[key][8]); at(t, p, x, y)
    return t
end
-- What this window has in memory. A picture is only held while the window is open: closing it lets go of all of them.
local held = {}
local function hold(t, file) t:SetTexture(file); held[#held + 1] = { t, file } end
function G.Drop() if G.dropped then return end for _, h in ipairs(held) do h[1]:SetTexture(nil) end for t in pairs(on) do t:SetTexture(nil) end G.dropped = true end
function G.Fetch() if G.dropped then G.dropped = nil; for _, h in ipairs(held) do if h[2] then h[1]:SetTexture(h[2]) end end for t, f in pairs(on) do t:SetTexture(f) end end end
-- A whole painted page (pg_<name>) behind everything in f. The file is the page at its own size: the left 1024 across, and
-- under that the last 320, cut in three.
function G.Page(f, name, layer, sub)
    local l, file = {}, MEDIA .. "Heist\\pg_" .. name
    local function part(x, y, w, h, u, v)
        local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or -8); hold(t, file); t:SetTexCoord(u / 1024, (u + w) / 1024, v / 1024, (v + h) / 1024); t:SetSize(w, h); at(t, f, x, y); l[#l + 1] = t
    end
    part(0, 0, 1024, 756, 0, 0)
    for i = 0, 2 do part(1024, i * 252, 320, 252, i * 328, 764) end
    return l
end
-- The narrow letters of the painted pages.
function G.Narrow(p, size, col, just, flags)
    local f = p:CreateFontString(nil, "OVERLAY")
    if not pcall(f.SetFont, f, "Fonts\\ARIALN.TTF", size, flags or "") or not f:GetFont() then f:SetFont(STANDARD_TEXT_FONT, size, "") end
    col = col or CREAM; f:SetTextColor(col[1], col[2], col[3]); f:SetShadowOffset(1, -1); f:SetShadowColor(0, 0, 0, 0.9); f:SetJustifyH(just or "LEFT"); f:SetJustifyV("TOP")
    return f
end
G.TAN = { 0.87, 0.75, 0.53 }
-- The moving pictures: where the cut out part is in a frame of 256 (left, top, width, height), then for every frame the
-- sheet (reel1 and on) and its place there.
G.REEL = {
    gem = { 64, 1, 127, 254, { "_gem", 0, 1 }, { "_gem", 128, 1 }, { "_gem", 256, 1 }, { "_gem", 384, 1 }, { "_gem", 512, 1 }, { "_gem", 640, 1 }, { "_gem", 768, 1 }, { "_gem", 896, 1 }, { "_gem", 0, 257 }, { "_gem", 128, 257 }, { "_gem", 256, 257 }, { "_gem", 384, 257 }, { "_gem", 512, 257 }, { "_gem", 640, 257 }, { "_gem", 768, 257 }, { "_gem", 896, 257 }, { "_gem", 0, 1 } },      -- a sixth of a turn, and then it looks the same again
    door1 = { 28, 14, 201, 241, { 1, 188, 513 }, { 1, 391, 513 }, { 1, 594, 513 }, { 1, 797, 513 }, { 1, 1, 769 }, { 1, 204, 769 }, { 1, 407, 769 }, { 1, 610, 769 }, { 1, 813, 769 }, { 2, 1, 1 } },
    door2 = { 34, 11, 185, 244, { 1, 1, 11 }, { 1, 188, 11 }, { 1, 375, 11 }, { 1, 562, 11 }, { 1, 749, 11 }, { 1, 1, 267 }, { 1, 188, 267 }, { 1, 375, 267 }, { 1, 562, 267 }, { 1, 749, 267 }, { 1, 749, 267 }, { 1, 1, 523 } },
    door3 = { 23, 19, 187, 224, { 6, 1, 455 }, { 6, 190, 455 }, { 6, 379, 455 }, { 6, 568, 455 }, { 6, 757, 455 }, { 6, 1, 681 }, { 6, 190, 681 }, { 6, 379, 681 }, { 6, 568, 681 } },
    door4 = { 23, 21, 195, 231, { 3, 766, 237 }, { 3, 1, 473 }, { 3, 198, 473 }, { 3, 395, 473 }, { 3, 592, 473 }, { 3, 789, 473 }, { 3, 1, 706 }, { 3, 198, 706 }, { 3, 395, 706 }, { 3, 592, 706 }, { 3, 592, 706 }, { 3, 789, 706 } },
    door5 = { 32, 17, 192, 238, { 2, 204, 1 }, { 2, 398, 1 }, { 2, 592, 1 }, { 2, 786, 1 }, { 2, 1, 244 }, { 2, 195, 244 }, { 2, 389, 244 }, { 2, 583, 244 }, { 2, 777, 244 }, { 2, 1, 484 } },
    door6 = { 11, 21, 243, 226, { 4, 631, 467 }, { 4, 1, 700 }, { 4, 246, 700 }, { 4, 491, 700 }, { 4, 736, 700 }, { 5, 1, 1 }, { 5, 246, 1 }, { 5, 1, 1 }, { 5, 1, 1 }, { 5, 491, 1 }, { 5, 736, 1 }, { 5, 1, 229 }, { 5, 246, 229 }, { 5, 491, 229 }, { 5, 736, 229 }, { 5, 1, 457 } },
    warden = { 1, 19, 253, 234, { 2, 195, 484 }, { 2, 450, 484 }, { 2, 195, 484 }, { 2, 450, 484 }, { 2, 705, 484 }, { 2, 1, 724 }, { 2, 256, 724 }, { 2, 511, 724 }, { 2, 766, 724 }, { 3, 1, 1 }, { 3, 256, 1 }, { 3, 511, 1 }, { 3, 766, 1 }, { 3, 1, 237 }, { 3, 256, 237 }, { 3, 511, 237 } },
    guard = { 18, 26, 238, 225, { 5, 246, 457 }, { 5, 486, 457 }, { 5, 726, 457 }, { 5, 1, 685 }, { 5, 246, 457 }, { 5, 246, 457 }, { 5, 246, 457 }, { 5, 246, 457 }, { 5, 241, 685 }, { 5, 241, 685 }, { 5, 481, 685 } },
    ice = { 10, 28, 237, 219, { 6, 757, 681 }, { 7, 1, 1 }, { 7, 240, 1 }, { 7, 479, 1 }, { 7, 718, 1 }, { 7, 1, 222 }, { 7, 240, 222 }, { 7, 479, 222 }, { 7, 718, 222 }, { 7, 1, 443 }, { 7, 240, 443 }, { 7, 479, 443 } },
    sled = { 0, 30, 248, 225, { 5, 721, 685 }, { 6, 1, 1 }, { 5, 721, 685 }, { 6, 1, 1 }, { 6, 251, 1 }, { 6, 501, 1 }, { 6, 751, 1 }, { 6, 1, 228 }, { 6, 251, 228 }, { 6, 501, 228 }, { 6, 751, 228 } },
    dial = { 20, 19, 217, 218, { 7, 718, 443 }, { 7, 1, 664 }, { 7, 1, 664 }, { 7, 220, 664 }, { 7, 439, 664 }, { 7, 658, 664 }, { 8, 1, 1 }, { 8, 220, 1 }, { 8, 439, 1 }, { 8, 658, 1 }, { 8, 1, 221 }, { 8, 220, 221 } },
    sack = { 24, 6, 208, 231, { 4, 1, 1 }, { 4, 211, 1 }, { 4, 1, 1 }, { 4, 421, 1 }, { 4, 631, 1 }, { 4, 1, 234 }, { 4, 211, 234 }, { 4, 421, 234 }, { 4, 631, 234 }, { 4, 1, 467 }, { 4, 211, 467 }, { 4, 421, 467 } },
}
local LOW = { [8] = 512, _gem = 512 }      -- the last sheet is only half as high
-- One that plays: o:Set(name, 3.4) shows the third frame with the fourth coming through (hard: no mixing, for a figure);
-- o:Play(name, { frames }, per second, hard, what happens after). It stays on the last one.
function G.Reel(p, size, layer, sub)
    local o = { box = p:CreateTexture(nil, layer or "ARTWORK", nil, sub or 1), a = p:CreateTexture(nil, layer or "ARTWORK", nil, sub or 1), b = p:CreateTexture(nil, layer or "ARTWORK", nil, (sub or 1) + 1), k = 1 }
    o.a.h_, o.b.h_ = { o.a }, { o.b }; held[#held + 1] = o.a.h_; held[#held + 1] = o.b.h_
    o.b:SetAlpha(0); o.b:Hide()
    local function cell(t, c, R)
        local file, H = MEDIA .. "Heist\\reel" .. c[1], LOW[c[1]] or 1024
        if t.h_[2] ~= file then t.h_[2] = file; t:SetTexture(file) end
        t:SetTexCoord(c[2] / 1024, (c[2] + R[3]) / 1024, c[3] / H, (c[3] + R[4]) / H)
    end
    local function fit()
        local R = o.name and G.REEL[o.name]
        if not R then return end
        local k = o.size / 256
        for _, t in ipairs({ o.a, o.b }) do t:SetSize(R[3] * k, R[4] * k); t:ClearAllPoints(); t:SetPoint("TOPLEFT", o.box, "TOPLEFT", R[1] * k, -R[2] * k) end
    end
    function o:Size(n) if self.size ~= n then self.size = n; self.box:SetSize(n, n); fit() end end
    function o:Point(...) self.box:ClearAllPoints(); self.box:SetPoint(...) end
    function o:Alpha(n) self.k = n; self.a:SetAlpha(n); self.b:SetAlpha(n * (self.mix or 0)) end
    function o:Color(...) self.a:SetVertexColor(...); self.b:SetVertexColor(...) end
    function o:Shown(on) self.off = not on; self.a:SetShown(on); self.b:SetShown(on and (self.mix or 0) > 0) end
    function o:Set(name, at, hard)
        local R = G.REEL[name]
        local n = #R - 4; at = max(1, min(n, at))
        local i = floor(at)
        local mix = not hard and i < n and at - i or 0
        if self.name ~= name then self.name, self.i = name, nil; fit() end
        if self.i ~= i then self.i, self.j = i, nil; cell(self.a, R[4 + i], R) end
        if mix > 0 and not self.j then self.j = true; cell(self.b, R[5 + i], R) end      -- the second one only when it is needed
        if mix ~= self.mix then self.mix = mix; self.b:SetAlpha(self.k * mix); self.b:SetShown(mix > 0 and not self.off) end
    end
    function o:Play(name, list, fps, hard, done) self.run = { name, list, fps, hard, done, 0 }; self:Set(name, list[1], true) end
    G.Live(p, function(_, el)
        local r = o.run
        if not r then return end
        r[6] = r[6] + el * r[3]
        local i = floor(r[6]) + 1
        local a, b = r[2][i], r[2][i + 1]
        if not a then o.run = nil; o:Set(r[1], r[2][#r[2]], true); if r[5] then r[5]() end
        else o:Set(r[1], b == a + 1 and not r[4] and a + r[6] % 1 or a, r[4]) end
    end)
    o:Size(size); return o
end
-- The Heart of the Vault: it turns, floats, and glows in time with a slow heartbeat. h is its height; h:Live(time, how much of it
-- shows) moves it. Sparks circle it, behind it and in front.
function G.Heart(p, h, at_, x, y)
    local o, full = {}, h * 256 / 192
    o.wave = KU.glow(p, h, 0.30, 0.62, 1, 1, "ARTWORK", 2); o.halo = KU.glow(p, h * 2.4, 0.22, 0.52, 1, 1, "ARTWORK", 2)
    o.pool = KU.glow(p, h, 0.30, 0.75, 1, 1, "ARTWORK", 2); o.pool:SetSize(h * 2.1, h * 0.42); o.pool:SetPoint("CENTER", at_, "CENTER", x, y - h * 0.86)
    o.gem = G.Reel(p, full, "ARTWORK", 3); o.core = KU.glow(p, h, 0.45, 0.80, 1, 1, "ARTWORK", 5)
    for _, t in ipairs({ o.gem.a, o.gem.b }) do if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end end      -- or it would grow in little jumps
    o.sparks = {}
    for i = 1, 9 do o.sparks[i] = KU.glow(p, h * (0.10 + 0.03 * (i % 3)), 0.75, 0.92, 1, 1, "ARTWORK", 6) end
    function o:Live(t, k)
        local on = k > 0
        for _, q in ipairs({ self.wave, self.halo, self.pool, self.core }) do q:SetShown(on) end
        for _, q in ipairs(self.sparks) do q:SetShown(on) end
        self.gem:Shown(on)
        if not on then return end
        local u = t % 2.4 / 2.4                                  -- one beat: quickly up, slowly down
        local beat = u < 0.16 and sin(u / 0.16 * 1.5708) or (1 - (u - 0.16) / 0.84) ^ 2
        local yy = y + h * 0.035 * sin(t * 1.3)
        self.gem:Set("gem", 1 + t * 12 % 16); self.gem:Size(full * (1 + 0.05 * beat)); self.gem:Alpha(k); self.gem:Point("CENTER", at_, "CENTER", x, yy)
        local function put(q, size, a) if size then q:SetSize(size, size) end q:SetAlpha(a * k); if q ~= self.pool then q:ClearAllPoints(); q:SetPoint("CENTER", at_, "CENTER", x, yy) end end
        put(self.halo, h * (2.2 + 0.35 * beat), 0.42 + 0.40 * beat); put(self.core, h * (0.75 + 0.25 * beat), 0.10 + 0.34 * beat); put(self.pool, nil, 0.25 + 0.35 * beat)
        put(self.wave, h * (1.2 + 2.6 * u), 0.5 * (1 - u) ^ 2)
        for i, q in ipairs(self.sparks) do
            local a = t * (0.7 + 0.12 * (i % 4)) + i * 2.4
            local z = sin(a + 1.5708)                            -- 1 is in front, -1 behind
            q:SetDrawLayer("ARTWORK", z > 0 and 6 or 2); q:ClearAllPoints()
            q:SetPoint("CENTER", at_, "CENTER", x + h * (0.48 + 0.05 * (i % 3)) * sin(a), yy + h * (0.42 * sin(i * 1.9 + t * 0.35) - 0.07 * z))
            q:SetAlpha(k * (0.55 + 0.35 * z) * (0.7 + 0.3 * sin(t * 5 + i * 2)))
        end
    end
    o:Live(0, 0); return o
end
-- The fountain of coins: sixteen frames of light.
function G.Fountain(p, size)
    local o = { t = p:CreateTexture(nil, "OVERLAY", nil, 5), n = p:CreateTexture(nil, "OVERLAY", nil, 6) }
    for _, t in ipairs({ o.t, o.n }) do hold(t, MEDIA .. "Heist\\fountain"); t:SetBlendMode("ADD"); t:SetSize(size, size); t:Hide() end
    o.n:SetAllPoints(o.t)
    local function put(t, i, a) local c, r = (i - 1) % 4, floor((i - 1) / 4); t:SetTexCoord(c / 4 + 0.001, (c + 1) / 4 - 0.001, r / 4 + 0.001, (r + 1) / 4 - 0.001); t:SetAlpha(a); t:SetShown(a > 0) end
    function o:Go(rel, x, y) self.t:ClearAllPoints(); self.t:SetPoint("BOTTOM", rel, "TOPLEFT", x, -y); self.u = 0 end
    G.Live(p, function(_, el)
        if not o.u then return end
        o.u = o.u + el * 11
        local i = floor(o.u) + 1
        if i > 16 then o.u = nil; o.t:Hide(); o.n:Hide() return end
        put(o.t, i, 1 - o.u % 1); put(o.n, min(16, i + 1), o.u % 1)
    end)
    return o
end
-- A part of a scene that fills w x h: mid = the middle of what shows (0 to 1, across and down), wide = how much of its width.
function G.Scene(t, key, w, h, mid, down, wide)
    G.Pic(t, key); wide = wide or min(1, w / h / 2)
    local high = wide * 2 * h / w
    mid, down = max(wide / 2, min(1 - wide / 2, mid or 0.5)), max(high / 2, min(1 - high / 2, down or 0.5))
    t:SetTexCoord(mid - wide / 2, mid + wide / 2, down - high / 2, down + high / 2)
end
-- What moves on a page: every function in here is called with the time and the step while the page shows, thirty times a
-- second at most however fast the game runs.
local STEP = 1 / 31
function G.Live(f, go)
    if not f.live then
        f.live = {}
        local t, wait = 0, 0
        f:HookScript("OnUpdate", function(_, el)
            wait = wait + el
            if wait < STEP then return end
            local k = min(wait, 0.1); wait = 0; t = t + k
            for i = 1, #f.live do f.live[i](t, k) end
        end)
    end
    f.live[#f.live + 1] = go
end
-- Snow over w x h, n flakes.
function G.Snow(f, x, y, w, h, n)
    local l = {}
    for i = 1, n do
        local size = 5 + random() * 7
        local t = KU.glow(f, size, 0.9, 0.96, 1, 0.35 + random() * 0.45, "OVERLAY", 1)
        l[i] = { t = t, x = random() * w, y = random() * h, v = 16 + size * 3.5, k = random() * 6 }
    end
    G.Live(f, function(t, el)
        for _, o in ipairs(l) do
            o.y = o.y + o.v * el; if o.y > h - 8 then o.y = 0; o.x = random() * w end
            o.t:SetPoint("CENTER", f, "TOPLEFT", x + max(6, min(w - 6, o.x + 14 * sin(t * 0.7 + o.k))), -(y + 6 + o.y))
        end
    end)
end
-- The light of a torch.
function G.Torch(f, x, y, size)
    local g = KU.glow(f, size, 1, 0.58, 0.20, 0.5, "ARTWORK", 1); g:SetPoint("CENTER", f, "TOPLEFT", x, -y)
    local k = random() * 9
    G.Live(f, function(t) g:SetAlpha(0.72 + 0.16 * sin(t * 7 + k) + 0.12 * sin(t * 17 + k * 2)) end)
    return g
end
-- Gold or ice that flies off a hit.
function G.Shards(f, n)
    local l = {}
    for i = 1, n do local t = f:CreateTexture(nil, "OVERLAY", nil, 5); t:Hide(); l[i] = { t = t } end
    G.Live(f, function(_, el)
        for _, o in ipairs(l) do if o.u then
            o.u = o.u + el; o.x, o.y, o.vy = o.x + o.vx * el, o.y + o.vy * el, o.vy + 620 * el
            if o.u > 0.9 then o.u = nil; o.t:Hide() else o.t:ClearAllPoints(); o.t:SetPoint("CENTER", f, "TOPLEFT", o.x, -o.y); o.t:SetAlpha(min(1, (0.9 - o.u) * 3)) end
        end end
    end)
    return function(key, x, y, many, size)
        for i = 1, min(many, n) do local o = l[i]
            G.Fit(o.t, key, size * (0.6 + random() * 0.7)); o.u, o.x, o.y = 0, x, y
            local a = random() * 2 * pi; o.vx, o.vy = cos(a) * (90 + random() * 200), sin(a) * 200 - 160; o.t:Show()
        end
    end
end
local function spin(t, a) pcall(t.SetRotation, t, a) end

local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or st.festQuiet or not PlaySoundFile then return end
    pcall(PlaySoundFile, "Interface\\AddOns\\OutlawOS\\Media\\Pets\\" .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end
G.Sound = sound
-- Every game: build(f, self) once, start(s), tick(s, el), and what its clicks do. s = { lives, won }
local GAMES = {}

-- Lockpick: three brass rings, one inside the other. Each turns; click while its green notch is at the pick.
local CX, CY = 671.5, 379.5
local RING = { { "ring1", 471, 197 }, { "ring2", 341, 138 }, { "ring3", 223, 84 } }      -- the picture, how big, and how far from the middle its notch is
GAMES[1] = {
    help = "Click when the green notch is at the tip of the pick. Three rings, three picks, 30 seconds. The inner ones change direction!", lives = 3, secs = 30, press = "Click!",
    build = function(f, g)
        f.hub = f:CreateTexture(nil, "ARTWORK", nil, 0); f.hub:SetTexture(KU.GLOW); f.hub:SetVertexColor(0.9, 0.65, 0.3, 0.35); f.hub:SetSize(560, 560); f.hub:SetPoint("CENTER", f, "TOPLEFT", CX, -CY)
        f.rings = {}
        for i, q in ipairs(RING) do
            local d = f:CreateTexture(nil, "ARTWORK", nil, i); hold(d, MEDIA .. "Heist\\" .. q[1]); d:SetSize(q[2], q[2]); d:SetPoint("CENTER", f, "TOPLEFT", CX, -CY); f.rings[i] = { t = d, a = i * 2 }
        end
        f.dial = G.Reel(f, 560, "ARTWORK", 5); f.dial:Point("CENTER", f, "TOPLEFT", CX, -CY); f.dial:Shown(false)
        f.lit = KU.glow(f, 150, 0.35, 1, 0.45, 0.9, "OVERLAY", 1); f.lit:SetAlpha(0)
        f.pick = G.UI(f, "pick2", 842, 226, "OVERLAY", 3)
        f.spark = KU.glow(f, 70, 1, 0.75, 0.3, 0.8, "OVERLAY", 4)
    end,
    ring = function(f, s)
        s.at = pi / 2; s.w = ({ 0.17, 0.15, 0.14 })[s.ring]; s.v = ({ 2.2, -2.9, 3.6 })[s.ring]; s.turn = s.ring > 1 and 1 + random() * 1.5 or nil
        s.a = s.at + pi * (0.7 + random() * 0.6); s.to = CX + RING[s.ring][3]
        f.lit:ClearAllPoints(); f.lit:SetPoint("CENTER", f, "TOPLEFT", s.to, -CY)
    end,
    start = function(f, s) s.ring, s.u = 1, 0; f.dial:Shown(false); f.dial.run = nil; for i, o in ipairs(f.rings) do o.a = i * 2; o.done = nil; o.t:Show(); o.t:SetVertexColor(1, 1, 1) end GAMES[1].ring(f, s); s.tip = s.to + 60 end,
    tick = function(f, s, el, g)
        s.a = (s.a + s.v * el * (g.twist == "rust" and (sin(s.u * 5) > -0.2 and 0.45 or 2.1) or 1)) % (2 * pi); s.u = s.u + el
        if g.twist == "flicker" then local u = s.u % 1.7; g.shade:SetAlpha(u > 1.15 and 0.92 or u > 1.0 and random() * 0.8 or 0) end
        -- the two inner rings turn round now and then, but never when the notch is about to reach the pick
        if s.turn then
            s.turn = s.turn - el
            local to = ((s.at - s.a) * (s.v > 0 and 1 or -1)) % (2 * pi)
            if s.turn <= 0 and to > 1.3 and to < 2 * pi - 0.5 then s.v = -s.v; s.turn = 1 + random() * 1.5 end
        end
        s.tip = s.tip + (s.to - s.tip) * min(1, el * 7)
        for i, o in ipairs(f.rings) do
            if i == s.ring then o.a = s.a
            elseif o.done then o.a = o.a + (s.at - o.a) * min(1, el * 10)
            else o.a = o.a + el * (i % 2 == 0 and -0.25 or 0.25) end
            spin(o.t, -o.a); local d = i > s.ring and 0.62 or o.done and 0.85 or 1; o.t:SetVertexColor(d, d, d)
        end
        local off = math.abs((s.a - s.at + pi) % (2 * pi) - pi)
        f.lit:SetAlpha(off <= s.w and 0.9 or 0)
        s.push = s.push and s.push > el and s.push - el or nil; s.bad = s.bad and s.bad > el and s.bad - el or nil
        local x, y = s.tip + (s.push and -12 * sin(s.push / 0.25 * pi) or 1.5 * sin(s.u * 3)), CY - 3 + (s.bad and 5 * sin(s.u * 60) or 0)
        f.pick:ClearAllPoints(); at(f.pick, f, x - 11, y - 150); f.spark:ClearAllPoints(); f.spark:SetPoint("CENTER", f, "TOPLEFT", x, -y); f.spark:SetAlpha(s.push and 1 or 0.25 + 0.2 * sin(s.u * 9))
    end,
    hit = function(f, s, g)
        local off = math.abs((s.a - s.at + pi) % (2 * pi) - pi)
        s.push = 0.25
        if off <= s.w + 0.02 then
            local o = f.rings[s.ring]; o.done = true; o.a = s.at + ((s.a - s.at + pi) % (2 * pi) - pi); g.Spark("gold", s.to, CY, 8, 30)
            if s.ring == 3 then
                s.over = true; g:Say("Click. Click. Click!", GOLD); sound("heavy")
                f.dial:Shown(true); f.dial:Play("dial", { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 12 }, 11, nil, function() g:End(true) end) return
            end
            s.ring = s.ring + 1; sound("turn"); g:Say("It gives way!", GOLD); GAMES[1].ring(f, s)
        else s.bad = 0.35; g:Miss("Snap! There goes a pick.") end
    end,
}

-- Lookout: the guards show themselves one after the other; click the doorways in the same order. Three, four, then five.
GAMES[2] = {
    help = "Watch where the guards look out, then click the doorways in the same order.", lives = 2, secs = 45,
    build = function(f, g)
        f.fire = CreateFrame("Frame", nil, f); f.fire:SetAllPoints()
        f.gate = {}
        for i = 1, 6 do
            local b = CreateFrame("Button", nil, f); b:SetSize(150, 200); at(b, f, FX + FW * ({ 0.283, 0.5, 0.72 })[(i - 1) % 3 + 1] - 75, FY + FH * (i > 3 and 0.915 or 0.425) - 196)
            b.glow = KU.glow(b, 300, 1, 0.70, 0.28, 0.9, "ARTWORK", 0); b.glow:SetPoint("CENTER", 0, -6); b.glow:Hide()
            b.face = G.Reel(b, 184, "ARTWORK", 2); b.face:Set("guard", 1); b.face:Shown(false)
            local hl = KU.glow(b, 260, 0.6, 0.8, 1, 0.30, "HIGHLIGHT"); hl:SetPoint("CENTER", 0, -6)
            b:SetScript("OnClick", function() g:Hit(i) end)
            f.gate[i] = b
        end
        for _, q in ipairs({ { 0.383, 0.18 }, { 0.613, 0.18 }, { 0.383, 0.65 }, { 0.613, 0.65 }, { 0.108, 0.60 }, { 0.887, 0.60 } }) do G.Torch(f.fire, FX + FW * q[1], FY + FH * q[2], 170) end
        -- a guard steps out of the dark, and back
        G.Live(f, function(t, el)
            for _, b in ipairs(f.gate) do
                b.u = max(0, min(1, (b.u or 0) + (b.on and el or -el) * 7))
                b.face:Shown(b.u > 0); b.glow:SetShown(b.u > 0); b.face:Alpha(b.u); b.glow:SetAlpha(b.u * (0.85 + 0.15 * sin(t * 9)))
                b.shout = b.shout and b.shout > el and b.shout - el or nil
                b.face:Set("guard", b.shout and 9 or b.on and min(4, 1 + b.u * 2 + (t * 3) % 1) or 11, true)
                b.face:Point("BOTTOM", b, "BOTTOM", 22 * (1 - b.u), -4)
            end
        end)
    end,
    show = function(f, i) for k, b in ipairs(f.gate) do b.on = k == i end end,
    round = function(f, s, g)
        s.seq = {}
        for i = 1, s.len do local k repeat k = random(1, 6) until k ~= s.seq[i - 1]; s.seq[i] = k end
        s.pos, s.u, s.show = 1, -0.7, true; g:Say("Watch closely...", CREAM); g:Press("Watch...")
    end,
    start = function(f, s, g) s.len = g.twist == "sleepy" and 4 or 3; s.top = s.len + 2; f.fire:SetShown(g.twist ~= "dark"); GAMES[2].round(f, s, g) end,
    tick = function(f, s, el, g)
        if s.lit then s.lit = s.lit - el; if s.lit <= 0 then s.lit = nil; GAMES[2].show(f) end end
        if not s.show then return end
        s.u = s.u + el
        local step = (s.len == s.top and 0.62 or 0.75) * (g.twist == "sleepy" and 1.35 or 1)
        local i = floor(s.u / step) + 1
        if s.u < 0 then return end
        if i > #s.seq then s.show = nil; GAMES[2].show(f); g:Say("Your turn!", GOLD); g:Press("Your turn!"); return end
        local on = s.u % step < step - 0.18
        GAMES[2].show(f, on and s.seq[i] or nil)
        if on and s.last ~= i then s.last = i; sound("turn") elseif not on then s.last = nil end
    end,
    hit = function(f, s, g, i)
        if s.show then return end
        GAMES[2].show(f, i); s.lit = 0.3
        if s.seq[s.pos] ~= i then
            s.lit = 0.8; f.gate[i].shout = 0.8
            if g:Miss("Spotted! Watch them again.") then s.show, s.u, s.pos = true, -1, 1 end return end
        s.pos = s.pos + 1
        if s.pos > #s.seq then
            if s.len == s.top then return g:End(true) end
            s.len = s.len + 1; GAMES[2].round(f, s, g); g:Say("Good eyes! One more guard...", GOLD)
        end
    end,
}

-- Muscle: a mark swings back and forth; swing the crowbar while it is in the green. Four good hits.
GAMES[3] = {
    help = "Swing when the mark is in the green. Five good hits break the ice. After the first one, the green moves!", lives = 3, secs = 25, press = "Swing!",
    build = function(f, g)
        f.cold = KU.glow(f, 640, 0.5, 0.8, 1, 0.4, "BORDER", 1); f.cold:SetPoint("CENTER", f, "TOPLEFT", 672, -340)
        f.ice = G.Reel(f, 430, "ARTWORK", 1)
        f.bars = f:CreateTexture(nil, "ARTWORK", nil, 3); f.bars:SetSize(210 * 0.833, 210); G.Pic(f.bars, "k_muscle")
        f.flash = KU.glow(f, 520, 1, 1, 1, 1, "OVERLAY", 4); f.flash:SetPoint("CENTER", f, "TOPLEFT", 672, -340); f.flash:SetAlpha(0)
        for _, q in ipairs({ { 0.075, 0.43 }, { 0.928, 0.43 }, { 0.133, 0.80 }, { 0.875, 0.80 } }) do G.Torch(f, FX + FW * q[1], FY + FH * q[2], 230) end
        f.bar = fill(f, 0.55, 0.43, 0.20, 1, "ARTWORK", 0); f.bar:SetSize(486, 38); at(f.bar, f, 429, 571)
        f.well = fill(f, 0.05, 0.07, 0.14, 1, "ARTWORK", 1); f.well:SetSize(480, 32); at(f.well, f, 432, 574)
        f.zone = fill(f, 0.30, 0.80, 0.38, 1, "ARTWORK", 2); f.zone:SetHeight(32)
        f.mark = fill(f, 1, 0.95, 0.8, 1, "OVERLAY", 3); f.mark:SetSize(6, 46)
    end,
    set = function(f, s, g)
        -- hard on purpose; from the fourth lost try in a row on, the green gets a little wider each time
        local n = min(5, s.hit); s.w = ({ 66, 55, 46, 39, 40 })[n] * min(2, 1 + 0.12 * max(0, (g.lost or 0) - 2)) * (g.twist == "thick" and 1.25 or 1); s.x = random(20, floor(460 - s.w)); s.v = ({ 2.4, 2.9, 3.3, 3.7, 3.7 })[n]; s.d = ({ 0, 20, 40, 60, 55 })[n] * (random() < 0.5 and -1 or 1)
        f.zone:SetWidth(s.w); f.zone:ClearAllPoints(); at(f.zone, f, 432 + s.x, 574); if s.hit == 1 then f.ice.run = nil; f.ice:Set("ice", 1) end
    end,
    start = function(f, s, g) s.hit, s.u, s.need = 1, 0, g.twist == "thick" and 6 or 5; GAMES[3].set(f, s, g) end,
    tick = function(f, s, el, g)
        s.u = s.u + el * s.v; local c = cos(s.u); if g.twist == "slip" then c = (c < 0 and -1 or 1) * math.abs(c) ^ 0.6 end s.m = 240 - 237 * c
        if s.d ~= 0 and not s.over then
            s.x = s.x + s.d * el; if s.x < 8 or s.x > 472 - s.w then s.d = -s.d; s.x = max(8, min(472 - s.w, s.x)) end
            at(f.zone, f, 432 + s.x, 574)
        end
        f.mark:ClearAllPoints(); f.mark:SetPoint("CENTER", f, "TOPLEFT", 432 + s.m, -590)
        if s.jolt then s.jolt = s.jolt - el; if s.jolt <= 0 then s.jolt = nil end end
        f.ice:Point("CENTER", f, "TOPLEFT", 672 + (s.jolt and random(-8, 8) or 0), -352); f.flash:SetAlpha(s.jolt and s.jolt * 3 or 0)
        if s.swing then s.swing = s.swing - el; if s.swing <= 0 then s.swing = nil end end
        local k = s.swing and sin(min(1, s.swing / 0.3) * pi) or 0
        f.bars:SetAlpha(f.ice.run and 0 or 1); f.bars:ClearAllPoints(); f.bars:SetPoint("CENTER", f, "TOPLEFT", 930 - 130 * k, -(300 + 40 * k + 4 * sin(s.u * 2)))
    end,
    hit = function(f, s, g)
        s.swing = 0.3
        if s.m >= s.x - 2 and s.m <= s.x + s.w + 2 then
            g.Spark("rock", 700, 330, 12, 60)
            local n = s.need == 6 and s.hit > 2 and s.hit - 1 or s.hit
            f.ice:Play("ice", ({ { 3, 3, 2 }, { 3, 3, 4 }, { 5, 5, 6 }, { 7, 7, 8 }, { 9, 9, 10, 11, 12, 12, 12 } })[n], 9, true, s.hit == s.need and function() g:End(true) end or nil); s.jolt = 0.25; sound("heavy")
            if s.hit == s.need then s.over = true; g:Say("Through!", GOLD) return end
            s.hit = s.hit + 1; g:Say(({ "Crack!", "It's coming loose!", "Keep going!", "One more!" })[s.hit == s.need and 4 or min(3, s.hit - 1)], GOLD); GAMES[3].set(f, s, g)
        else g:Miss("Clang! Right off the edge.") end
    end,
}

-- Getaway Driver: three lanes downhill. Click a lane to steer there. Dodge the ice for 20 seconds, pick up gold on the way.
-- The three runs of the painted hill: how far down (0 to 1), how far down the picture, how far the outer two are from the middle.
local RUN = { { 0, 0.13, 0.06 }, { 0.25, 0.27, 0.135 }, { 0.45, 0.41, 0.16 }, { 0.7, 0.57, 0.15 }, { 0.88, 0.76, 0.215 }, { 1.05, 0.98, 0.28 } }
local function where(lane, p)
    for i = 2, #RUN do local a, b = RUN[i - 1], RUN[i]
        if p <= b[1] or i == #RUN then local u = (p - a[1]) / (b[1] - a[1]); return W / 2 + (lane - 2) * FW * (a[3] + (b[3] - a[3]) * u), FY + FH * (a[2] + (b[2] - a[2]) * u) end
    end
end
GAMES[4] = {
    help = "Move your mouse left and right to steer, or press A and D. Dodge the ice and the logs for 22 seconds.", lives = 3, secs = 22, press = "Hold on!",
    build = function(f, g)
        -- the road you steer to glows, and two arrows show the way at the start
        f.road = {}
        for i = 1, 7 do f.road[i] = KU.glow(f, 10, 1, 0.62, 0.16, 1, "ARTWORK", 1); f.road[i]:Hide() end
        f.arrow = {}
        for i = 1, 4 do -- 1 and 2 are the dark edge behind 3 and 4
            local a = f:CreateTexture(nil, "OVERLAY", nil, i > 2 and 6 or 5); a:SetTexture(MEDIA .. "chevron_gold"); a:SetSize(i > 2 and 66 or 82, i > 2 and 84 or 100); a:Hide(); f.arrow[i] = a
            if i <= 2 then a:SetVertexColor(0.24, 0.13, 0.03) end
            if i % 2 == 1 then a:SetTexCoord(1, 0, 0, 1) end
        end
        -- A and D (and the arrow keys) steer too, and only then do not walk your character. Never in a fight: the game does not allow it.
        local function fighting() return InCombatLockdown and InCombatLockdown() end
        local function keys(on)
            if on == (f.keys or false) or not (f.EnableKeyboard and f.SetPropagateKeyboardInput) or fighting() then return end
            f.keys = on; if on then f:SetPropagateKeyboardInput(true) end f:EnableKeyboard(on)
        end
        local KEY = { A = -1, LEFT = -1, D = 1, RIGHT = 1 }
        f:SetScript("OnKeyDown", function(_, key)
            local d = KEY[key]
            if not d or not (g.s and g.role == 4) or fighting() or (IsModifierKeyDown and IsModifierKeyDown()) then return end
            f:SetPropagateKeyboardInput(false)
            GuildOS.Compat.After(0, function() if not fighting() then f:SetPropagateKeyboardInput(true) end end)
            g:Hit(max(1, min(3, g.s.lane + d)))
        end)
        f:RegisterEvent("PLAYER_REGEN_DISABLED")
        f:SetScript("OnEvent", function() if f.keys then f.keys = false; pcall(f.SetPropagateKeyboardInput, f, true); pcall(f.EnableKeyboard, f, false) end end)
        f:HookScript("OnHide", function() keys(false) end)
        G.Live(f, function()
            local on = g.s ~= nil and g.role == 4; keys(on)
            if not on then for _, o in ipairs(f.road) do o:Hide() end for _, a in ipairs(f.arrow) do a:Hide() end end
        end)
        f.sled = G.Reel(f, 236, "OVERLAY", 4)
        f.ob = {}
        for i = 1, 10 do local o = f:CreateTexture(nil, "OVERLAY", nil, 2); o:Hide(); f.ob[i] = { t = o } end
        f.spray = {}
        for i = 1, 14 do local o = KU.glow(f, 34, 0.95, 0.98, 1, 0.9, "OVERLAY", 3); f.spray[i] = { t = o, u = i / 14 } end
        f.lamp = KU.glow(f, 620, 1, 0.78, 0.42, 1, "ARTWORK", 0); f.lamp:Hide()
        f.fog = {}; for i = 1, 7 do local o = KU.glow(f, 520, 0.86, 0.92, 1, 1, "OVERLAY", 1); o:SetBlendMode("BLEND"); o:SetSize(620, 260); o:Hide(); f.fog[i] = o end
        G.Snow(f, FX, FY, FW, FH, 60)
    end,
    start = function(f, s, g) f.lamp:SetShown(g.twist == "night"); for _, o in ipairs(f.fog) do o:SetShown(g.twist == "fog") end s.lane, s.x, s.t, s.next, s.gold = 2, 2, 0, 1.6, 0; for _, o in ipairs(f.ob) do o.y = nil; o.t:Hide() end end,
    tick = function(f, s, el, g)
        s.t = s.t + el; s.safe = s.safe and s.safe > el and s.safe - el or nil
        -- the sled goes to the road nearest the mouse, once that moves: the keys work while it lies still
        local mx, sc, left = GetCursorPosition and GetCursorPosition(), f:GetEffectiveScale(), f:GetLeft()
        if mx and left and sc and sc > 0 and mx ~= s.mx then
            local was = s.mx; s.mx = mx
            mx = mx / sc - left
            local l = mx < 543 and 1 or mx < 800 and 2 or 3
            if was and l ~= s.over_ and (not s.over_ or math.abs(mx - (min(l, s.over_) == 1 and 543 or 800)) > 14) then s.over_ = l; g:Hit(l) end
        end
        s.x = s.x + (s.lane - s.x) * min(1, el * 12)
        local sx, sy = where(s.x, 0.88)
        for i, o in ipairs(f.road) do local p = 0.34 + i * 0.09; local x, y = where(s.lane, p); local z = 60 + 290 * p * p; o:SetSize(z, z); o:ClearAllPoints(); o:SetPoint("CENTER", f, "TOPLEFT", x, -y); o:SetAlpha(0.06 + 0.10 * p); o:Show() end
        for i, a in ipairs(f.arrow) do
            local d = i % 2 == 1 and -1 or 1
            local k = (s.lane + d < 1 or s.lane + d > 3) and 0 or max(0, min(1, (2.6 - s.t) * 2))
            a:SetShown(k > 0); a:SetAlpha(k); a:ClearAllPoints(); a:SetPoint("CENTER", f, "TOPLEFT", sx + d * (185 + 10 * sin(s.t * 8)), -sy)
        end
        f.sled:Point("CENTER", f, "TOPLEFT", sx, -(sy - 30 + 3 * sin(s.t * 13)))
        if g.twist == "night" then f.lamp:ClearAllPoints(); f.lamp:SetPoint("CENTER", f, "TOPLEFT", sx, -(sy - 90)); f.lamp:SetAlpha(0.30 + 0.04 * sin(s.t * 11)) end
        if g.twist == "fog" then for i, o in ipairs(f.fog) do o:ClearAllPoints(); o:SetPoint("CENTER", f, "TOPLEFT", FX + FW * (0.5 + 0.30 * sin(i * 1.7 + s.t * 0.25 * (i % 2 == 0 and 1 or -1))), -(205 + 26 * (i % 3))); o:SetAlpha(0.75) end end
        local lean, k = s.lane - s.x, floor(s.t * 10) % 2
        f.sled:Set("sled", s.safe and s.safe > 0.9 and 9 + min(2, floor((1.3 - s.safe) * 7.5)) or lean < -0.15 and 5 + k or lean > 0.15 and 7 + k or 1 + floor(s.t * 10) % 4, true); 
        for _, o in ipairs(f.spray) do o.u = o.u + el * 2.2; if o.u > 1 then o.u = o.u - 1; o.k = random() * 2 - 1 end o.t:ClearAllPoints(); o.t:SetPoint("CENTER", f, "TOPLEFT", sx + (o.k or 0) * (50 + 80 * o.u), -(sy + 50 + 50 * o.u)); o.t:SetAlpha((1 - o.u) * 0.8) end
        f.sled:Alpha(s.safe and (floor(s.t * 12) % 2 == 0 and 0.4 or 1) or 1)
        if s.t >= 22 then return g:End(true, s.gold > 0 and "Made it, with " .. s.gold .. (s.gold == 1 and " sack" or " sacks") .. " of gold!" or nil) end
        if s.t >= s.next and s.t < 20.6 then
            s.next = s.t + max(0.50, 0.90 - s.t * 0.021)
            local a = random(1, 3)
            local two = s.t > 5 and random() < 0.42
            for i = 1, 3 do
                if i == a or (two and i == a % 3 + 1) then
                    for _, o in ipairs(f.ob) do if not o.y then o.y, o.l, o.gold = 74, i, nil; o.key = random() < 0.5 and "rock" or "log"; o.t:Show(); break end end
                end
            end
            if random() < (g.twist == "rush" and 0.85 or 0.35) then local l = a % 3 + (two and 2 or 1); if l > 3 then l = l - 3 end for _, o in ipairs(f.ob) do if not o.y then o.y, o.l, o.gold = 74, l, true; o.key = "gold"; o.t:Show(); break end end end
        end
        for _, o in ipairs(f.ob) do
            if o.y then
                o.y = o.y + el * (252 + s.t * 8)
                local p = ((o.y - 74) / 321) ^ 1.25
                local x, y = where(o.l, p)
                if g.twist == "fog" then o.t:SetAlpha(max(0, min(1, (p - 0.24) * 5))) else o.t:SetAlpha(1) end
                local k = g.twist == "night" and max(0.06, min(1, (p - 0.18) * 2.2)) or 1; o.t:SetVertexColor(k, k, min(1, k * 1.1))
                G.Fit(o.t, o.key, 26 + 130 * p); o.t:ClearAllPoints(); o.t:SetPoint("CENTER", f, "TOPLEFT", x, -y)
                if o.y > 315 and o.y < 385 and math.abs(s.x - o.l) < 0.45 then
                    if o.gold then s.gold = s.gold + 1; g.Spark("gold", sx, sy - 60, 7, 34); o.y = nil; o.t:Hide(); sound("turn")
                    elseif not s.safe then s.safe = 1.3; if not g:Miss("Ouch! Hold on tight.") then return end end
                end
                if o.y and o.y > 395 then o.y = nil; o.t:Hide() end
            end
        end
    end,
    hit = function(f, s, g, i) s.lane = i end,
}

-- The painted frame around a game: open in the middle, with a plate at each side and one for the button.
function G.Frame(g, up)
    local f = CreateFrame("Frame", nil, g); f:SetAllPoints(); f:SetFrameLevel(g:GetFrameLevel() + up)
    for _, q in ipairs({ { 0, 0, 672, 184, 0, 0 }, { 672, 0, 672, 184, 0, 188 }, { 0, 652, 672, 104, 0, 376 }, { 672, 652, 672, 104, 672, 376, true }, { 0, 184, 80, 468, 676, 0 }, { 1264, 184, 80, 468, 760, 0 } }) do
        local t = f:CreateTexture(nil, "ARTWORK", nil, 1); hold(t, MEDIA .. "Heist\\gameframe"); t:SetSize(q[3], q[4]); at(t, f, q[1], q[2])
        if q[7] then t:SetTexCoord(672 / 1024, 0, q[6] / 512, (q[6] + q[4]) / 512) else t:SetTexCoord(q[5] / 1024, (q[5] + q[3]) / 1024, q[6] / 512, (q[6] + q[4]) / 512) end
    end
    return f
end
-- own: the game of the day, with the day's twist. The one on the night itself has none.
function G.New(parent, own)
    local g = CreateFrame("Frame", nil, parent)
    g:SetSize(W, HH); g:EnableMouse(true)
    g.lock = G.Page(g, "lock"); g.back = g:CreateTexture(nil, "BACKGROUND", nil, -7); g.back:SetSize(FW + 8, FH + 8); at(g.back, g, FX - 4, FY - 4)
    g.front = G.Frame(g, 6)
    g.top = CreateFrame("Frame", nil, g); g.top:SetAllPoints(); g.top:SetFrameLevel(g:GetFrameLevel() + 8)
    g.title = txt(g.top, 36, "serifBold", G.TAN, "CENTER"); g.title:SetPoint("CENTER", g.top, "TOPLEFT", 671, -59)
    local lv = txt(g.top, 25, "serifBold", G.TAN); at(lv, g.top, 115, 108); lv:SetText("LIVES")
    g.clock = txt(g.top, 32, "serifBold", G.TAN, "CENTER"); g.clock:SetPoint("CENTER", g.top, "TOPLEFT", 1188, -122)
    g.msg = G.Narrow(g.top, 20, CREAM, "CENTER"); g.msg:SetWidth(400); g.msg:SetPoint("CENTER", g.top, "TOPLEFT", 290, -706)
    g.note = G.Narrow(g.top, 16, DIM, "CENTER"); g.note:SetWidth(300); g.note:SetPoint("CENTER", g.top, "TOPLEFT", 1000, -706)
    g.hearts = {}
    for i = 1, 3 do local h = g.top:CreateTexture(nil, "ARTWORK", nil, 2); h:SetPoint("CENTER", g.top, "TOPLEFT", 216 + (i - 1) * 29, -122); g.hearts[i] = h end
    g.shade = CreateFrame("Frame", nil, g); g.shade:SetSize(FW, FH); at(g.shade, g, FX, FY); g.shade:SetFrameLevel(g:GetFrameLevel() + 4); local sh = fill(g.shade, 0, 0.01, 0.04, 1); sh:SetAllPoints(); g.shade:SetAlpha(0)
    -- before and after: the scene goes dark
    local o = CreateFrame("Frame", nil, g); g.over = o; o:SetSize(FW, FH); at(o, g, FX, FY); o:SetFrameLevel(g:GetFrameLevel() + 5); o:EnableMouse(true)
    local ob = fill(o, 0.02, 0.03, 0.08, 0.66); ob:SetAllPoints()
    o.bg = KU.glow(o, 10, 0.35, 0.55, 0.9, 0.16, "BACKGROUND", 1); o.bg:SetAllPoints()
    o.h = txt(o, 52, "serifBold", GOLD, "CENTER"); o.h:SetWidth(1000); o.h:SetPoint("TOP", 0, -190)
    o.t = txt(o, 24, "serif", CREAM, "CENTER"); o.t:SetWidth(700); o.t:SetWordWrap(true); o.t:SetSpacing(4); o.t:SetPoint("TOP", 0, -270)
    -- the big painted button: it starts the game, and is what you click in it
    local b = CreateFrame("Button", nil, g.top); g.go = b; b:SetSize(264, 78); b:SetPoint("CENTER", g.top, "TOPLEFT", 671, -692); b:SetFrameLevel(g:GetFrameLevel() + 14)
    b.hot = KU.glow(b, 10, 1, 0.8, 0.35, 0.5, "HIGHLIGHT"); b.hot:SetPoint("TOPLEFT", -40, 30); b.hot:SetPoint("BOTTOMRIGHT", 40, -30)
    b.label = txt(b, 38, "serifBold", { 1, 0.93, 0.72 }, "CENTER"); b.label:SetPoint("CENTER", 0, 1)
    b:SetScript("OnMouseDown", function() b.label:SetPoint("CENTER", 0, -1); if g.s then if GAMES[g.role].press == "Click!" or GAMES[g.role].press == "Swing!" then g:Hit() end end end)
    b:SetScript("OnMouseUp", function() b.label:SetPoint("CENTER", 0, 1) end)
    b:SetScript("OnClick", function() if not g.s and b.start then g:Begin() end end)
    local x = CreateFrame("Button", nil, g.top); g.x = x; x:SetSize(86, 36); at(x, g.top, 1172, 688); x:SetFrameLevel(g:GetFrameLevel() + 14)
    local xt = x:CreateTexture(nil, "ARTWORK", nil, 1); xt:SetAllPoints(); G.Pic(xt, "join"); local xl = txt(x, 18, "serifBold", { 0.20, 0.13, 0.05 }, "CENTER", true); xl:SetPoint("CENTER"); xl:SetText("BACK")
    local xh = KU.glow(x, 10, 1, 0.9, 0.5, 0.35, "HIGHLIGHT"); xh:SetAllPoints()
    x:SetScript("OnClick", function() if g.onBack then g:Stop(); g.onBack() end end)
    g.parts = {}
    g.Spark = G.Shards(g.top, 12)
    local cf = CreateFrame("Frame", nil, g); cf:SetAllPoints(); cf:SetFrameLevel(g:GetFrameLevel() + 7); g.cheer = G.Fountain(cf, 620)
    G.Live(g, function(t) b.label:SetAlpha(not g.s and 0.85 + 0.15 * sin(t * 4) or 1) end)
    function g:Say(t, col) self.msg:SetText(t); col = col or CREAM; self.msg:SetTextColor(col[1], col[2], col[3]) end
    function g:Press(t) self.go.label:SetText(t:upper()) end
    function g:Lives()
        local n, D = self.s and self.s.lives or GAMES[self.role].lives, GAMES[self.role]
        for i, h in ipairs(self.hearts) do
            h:SetShown(i <= D.lives); G.Fit(h, ({ "life", "look", "muscle", "drive" })[self.role], self.role == 1 and 50 or 30); h:SetDesaturated(i > n); h:SetAlpha(i > n and 0.25 or 1)
        end
    end
    function g:Time() local D = GAMES[self.role]; local left = math.ceil(max(0, D.secs - (self.s and self.s.clock or 0))); self.clock:SetText(string.format("%d:%02d", floor(left / 60), left % 60)) end
    function g:Dark(h, t, go) o.h:SetText(h); o.t:SetText(t); self.go.start = go ~= nil; self.go.label:SetText((go or "Done"):upper()); o:Show() end
    -- title: what it is called. done(won) once it is over. again: the text of the button for another go, nil for none.
    function g:Play(role, title, done, again)
        self.role, self.done, self.again, self.s, self.lost = role, done, again, nil, 0
        for r, p in pairs(self.parts) do p:SetShown(r == role) end
        for _, t in ipairs(self.lock) do t:SetShown(role == 1) end
        self.front:SetShown(role ~= 1); self.back:SetShown(role ~= 1); if role ~= 1 then G.Pic(self.back, "game" .. role) end
        self.title:SetText(role == 1 and "" or ({ "", "MIND THE GUARDS", "BREAK THE ICE", "THE SLED RUN" })[role]); self:Say(""); self:Lives(); self:Time()
        self.tw = own and GuildOS.Heist.Twist and GuildOS.Heist:Twist(role) or nil; self.twist = self.tw and self.tw[1]
        local k = (self.twist == "dark" or self.twist == "night") and 0.30 or 1; self.back:SetVertexColor(k, k, min(1, k * 1.25)); self.shade:SetAlpha(0)
        self.help = GAMES[role].help .. (self.tw and "\n\n|cffffd25cToday: " .. self.tw[2] .. ".|r " .. self.tw[3] or "")
        self:Dark(title, self.help, "Start!")
    end
    function g:Begin()
        local r = self.role
        local D = GAMES[r]
        if not self.parts[r] then local p = CreateFrame("Frame", nil, self); p:SetAllPoints(); p:SetFrameLevel(self:GetFrameLevel() + 2); self.parts[r] = p; D.build(p, self) end
        for k, p in pairs(self.parts) do p:SetShown(k == r) end
        self.s = { lives = D.lives, clock = 0 }
        self:Say(""); self:Lives(); self:Time(); self:Press(D.press or ""); o:Hide()
        D.start(self.parts[r], self.s, self)
    end
    function g:Hit(x) if self.s and not self.s.over then GAMES[self.role].hit(self.parts[self.role], self.s, self, x) end end
    -- False when that was the last one.
    function g:Miss(t)
        local s = self.s
        s.lives = s.lives - 1; self:Lives(); self:Say(t, RED); sound("block")
        if s.lives <= 0 then self:End(false) return false end
        return true
    end
    function g:End(won, text)
        local s0 = self.s or {}; self.last = { clock = s0.clock, gold = s0.gold, lost = GAMES[self.role].lives - (s0.lives or 0) }; self.shade:SetAlpha(0)
        self.s = nil; self.lost = won and 0 or (self.lost or 0) + 1
        if won then self.cheer:Go(self.top, W / 2, 600) end
        sound(won and "win" or "lose"); self:Say("")
        self:Dark(won and "You did it!" or "Not this time", text or (won and "Smooth as butter." or "Take a breath and have another go. You can try as often as you like."), won and self.again or not won and "Again!" or nil)
        if self.done then self.done(won, self.last) end
    end
    function g:Stop() self.shade:SetAlpha(0); if self.s then self.s = nil; self:Say(""); self:Lives(); self:Time(); self:Dark(({ "Crack the lock", "Mind the guards", "Break the ice", "The sled run" })[self.role], self.help, "Start!") end end
    g:SetScript("OnUpdate", function(_, el)
        if not g.s then return end
        local ok, err = pcall(GAMES[g.role].tick, g.parts[g.role], g.s, min(el, 0.1), g)
        if ok and g.s and not g.s.over then
            g.s.clock = g.s.clock + min(el, 0.1); g:Time()
            if g.role ~= 4 and g.s.clock >= GAMES[g.role].secs then g:End(false, "Out of time! Have another go, as often as you like.") end
        end
        if not ok then g.s = nil; GuildOS:Print("The Great Heist: " .. tostring(err)) end
    end)
    g:SetScript("OnHide", function() g:Stop() end)
    return g
end
G.GAMES = GAMES
