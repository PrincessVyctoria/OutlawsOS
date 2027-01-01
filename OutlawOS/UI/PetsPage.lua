-- UI/PetsPage.lua: the My Pets tab. Everybody's pets: the collection, the one that is picked on its stage, what it grows
-- into, its stats and its moves. Laid out once at 1296 x 612 and scaled to the page, so it looks the same at every size.
-- Made when it is first opened; its pictures are let go when it closes, and it only moves while it can be seen.
local GuildOS = _G.GuildOS
local P, B, ART = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetArt
if not (P and B and ART) then return end
local V = {}
GuildOS.PetsPage = V

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local CREAM, GOLD, IVORY, SOFT = { 0.96, 0.92, 0.82 }, { 0.93, 0.76, 0.42 }, { 0.90, 0.90, 0.88 }, { 0.62, 0.66, 0.72 }
local DW, DH, PER = 1296, 612, 9
local floor, max, min, sin = math.floor, math.max, math.min, math.sin
local function txt(p, size, col, just, head) return GuildOS.MarksPanel.txt(p, size, col, just or "LEFT", head) end
local Item = B.Item


local FACE = { hare1 = 1, toad1 = 0.95 }
function V.Face(tex, key, size)
    local a = ART.pets[key]
    if not a then tex:SetTexture(nil); return end
    local z = min(a[3], a[4]) * (FACE[key] or 0.68)
    local l = a[1] + a[3] - z
    tex:SetTexture(MEDIA .. "pet_" .. key)
    local q = ART.size[key]
    local W, H = q and q[1] or 1024, q and q[2] or 512
    tex:SetTexCoord((l + 0.5) / W, (l + z - 0.5) / W, (a[2] + 0.5) / H, (a[2] + z - 0.5) / H)
    tex:SetSize(size, size)
end


local function slice(parent, key, w, h, layer, cap)
    local o, t = { h = h }, {}
    for i = 1, 3 do t[i] = parent:CreateTexture(nil, layer or "BACKGROUND"); t[i]:SetTexture(MEDIA .. "petui") end
    function o:Key(k)
        local a = ART.items[k]
        local c = cap or a[5] * 0.7
        local cw = c * h / a[5]
        local x, y, e = a[2], a[3], a[3] + a[5]
        t[1]:SetTexCoord(x / 512, (x + c) / 512, y / 512, e / 512); t[2]:SetTexCoord((x + c) / 512, (x + a[4] - c) / 512, y / 512, e / 512); t[3]:SetTexCoord((x + a[4] - c) / 512, (x + a[4]) / 512, y / 512, e / 512)
        t[1]:SetSize(cw, h); t[3]:SetSize(cw, h); t[2]:SetHeight(h)
    end
    o:Key(key)
    t[1]:SetPoint("LEFT"); t[3]:SetPoint("RIGHT"); t[2]:SetPoint("LEFT", t[1], "RIGHT"); t[2]:SetPoint("RIGHT", t[3], "LEFT")
    return o
end
local function barOf(parent, frame, fill, w, h, inset)
    local f = CreateFrame("Frame", nil, parent); f:SetSize(w, h)
    slice(f, frame, w, h, "BACKGROUND")
    local a = ART.items[fill]
    f.fill = f:CreateTexture(nil, "ARTWORK"); f.fill:SetTexture(MEDIA .. "petui"); f.fill:SetTexCoord(a[2] / 512, (a[2] + a[4]) / 512, a[3] / 512, (a[3] + a[5]) / 512)
    f.fill:SetPoint("LEFT", inset, 0); f.fill:SetHeight(h * 0.52)
    function f:Set(k) k = max(0, min(1, k)); self.fill:SetShown(k > 0); self.fill:SetWidth(max(1, (w - inset * 2) * k)) end
    return f
end
local function button(parent, text, w, go)
    local b = CreateFrame("Button", nil, parent); b:SetSize(w, 34)
    local s = slice(b, "ui_b_gold", w, 34)
    b.label = txt(b, 15, { 0.16, 0.10, 0.04 }, "CENTER", true); b.label:SetPoint("CENTER", 0, 0); b.label:SetText(text); b.label:SetShadowOffset(0, 0)
    b:SetScript("OnMouseDown", function() s:Key("ui_b_press"); b.label:SetTextColor(IVORY[1], IVORY[2], IVORY[3]) end)
    b:SetScript("OnMouseUp", function() s:Key("ui_b_gold"); b.label:SetTextColor(0.16, 0.10, 0.04) end)
    b:SetScript("OnEnter", function() b.label:SetTextColor(0.40, 0.18, 0.02) end); b:SetScript("OnLeave", function() s:Key("ui_b_gold"); b.label:SetTextColor(0.16, 0.10, 0.04) end)
    b:SetScript("OnClick", go)
    return b
end
local function icon(p, key, size, layer) local t = p:CreateTexture(nil, layer or "ARTWORK"); Item(t, "ui_" .. key, size); return t end
local function say(m) GuildOS:Print(m) end

local HOW = {
    starter = "Comes with its mascot in the Shop, for 200 Marks.", rare = "Found in Pet Crates.", legendary = "A rare find in Pet Crates.",
}
function V.How(id) return P:HowText(id) or HOW[P.SPECIES[id][7]] or "" end
local MOVE_KEYS = { "strike", "heavy", "guard", "special", "ultimate" }
local function pc(k) return floor(k * 100 + 0.5) .. "%" end
-- The line under a move, and what pointing at a stat or a move says. The numbers are P.Facts: against an average pet of its level.
function V.MoveLine(q, k)
    if k == "guard" then return "Blocks " .. pc(q.block) .. ", next hit 25% harder" end
    local m = q.moves[k]
    return m.lo .. " to " .. m.hi .. " damage, " .. (k == "ultimate" and "never misses" or k == "special" and "every 3rd turn" or pc(m.land) .. " to hit")
end
local function tip(at, title, lines)
    if not GameTooltip then return end
    GameTooltip:SetOwner(at, "ANCHOR_LEFT"); GameTooltip:SetText(title, 1, 0.84, 0.47)
    for _, l in ipairs(lines) do
        if type(l) == "table" then GameTooltip:AddDoubleLine(l[1], l[2], 0.80, 0.78, 0.72, 1, 1, 1) else GameTooltip:AddLine(l, 1, 1, 1, true) end
    end
    GameTooltip:AddLine("Against an average pet of the same level. The better type hits " .. floor((P.STRONG - 1) * 100 + 0.5) .. "% harder, the weaker one " .. floor((1 - P.WEAK) * 100 + 0.5) .. "% softer.", 0.62, 0.60, 0.55, true)
    GameTooltip:Show()
end
local function facts() local id = V.sel; if id and P:Own(id) then return P.Facts(id, P:Level(id), P:Fit(id)), id end end
function V:StatTip(at, i)
    local q, id = facts()
    if not q then return end
    local s, b = q.moves.strike, P.PERK_BY[q.perk or ""]
    local perk = b and ((i == 1 and q.perk == "heart") or (i == 4 and q.perk == "boot") or (i == 2 and q.perk == "claw")) and { b[2], b[3] } or nil
    if i == 1 then tip(at, "Health: " .. floor(q.hp + 0.5), { "How much damage it can take. At 0 it is knocked out.", { "Lasts about", string.format("%.0f Strikes", q.lasts) }, perk })
    elseif i == 2 then tip(at, "Power: " .. floor(q.pow + 0.5), { "How hard every attack hits.", { "A Strike does", s.lo .. " to " .. s.hi }, { "A Heavy does", q.moves.heavy.lo .. " to " .. q.moves.heavy.hi }, perk })
    elseif i == 3 then tip(at, "Defense: " .. floor(q.grd + 0.5), { "Takes something off every hit, whether it guards or not.", { "Hits on it do", pc(q.soak) .. " less" }, { "With Guard as well", pc(1 - (1 - q.soak) * (1 - q.block)) .. " less" } })
    else tip(at, "Speed: " .. floor(q.spd + 0.5), { "The faster pet attacks first, with a little luck each turn. If it knocks the other one out, that one doesn't get to hit back.", { "Goes first", "about " .. pc(q.first) .. " of the time" }, "Ultimates always go first, then specials. Heavy goes last.", perk }) end
end
function V:MoveTip(at, k)
    local q, id = facts()
    if not q then return end
    local kind, fit, m = P.SPECIES[id][1], P:Fit(id), q.moves[k]
    local out, name = {}, ({ strike = "Strike", heavy = "Heavy", guard = "Guard", special = P.SpecialOf(id, fit.alt), ultimate = P.UltOf(id) })[k]
    if k == "strike" then out[1] = "A quick, steady hit."
    elseif k == "heavy" then out[1] = "Hits 50% harder than a Strike, but goes last and can miss."
    elseif k == "guard" then out[1] = "Blocks part of every hit this turn, and the next hit is stronger."
    elseif k == "special" then out[1] = P.SpecialTip(id, fit.alt)
    else out[1] = P.SIGN[id] and P.SIGN[id][4] and "Nearly twice as hard as a Strike. It goes first and never misses. " .. P.SIGN[id][4] or "Twice as hard as a Strike. It goes first and never misses." end
    if m then
        out[#out + 1] = { "Damage", m.lo .. " to " .. m.hi }
        out[#out + 1] = { "Chance to hit", pc(m.land) }
        out[#out + 1] = { "Critical hit", pc(q.crit) .. ", up to " .. m.crit }
    else
        out[#out + 1] = { "Blocks", pc(q.block) .. " of the damage" }
        out[#out + 1] = { "Your next hit", "25% harder" }
    end
    if k == "special" then out[#out + 1] = { "Ready", "from turn 2, then every 3rd turn" }
    elseif k == "ultimate" then out[#out + 1] = "Charge it to 100 first:"; out[#out + 1] = { "Landing a hit", "+" .. P.CHARGE.give }; out[#out + 1] = { "Being hit", "+" .. P.CHARGE.take }; out[#out + 1] = { "Guarding", "+" .. P.CHARGE.guard } end
    local N = { strike = "Strike", heavy = "Heavy", guard = "Guard", special = "Special" }
    for _, c in ipairs(P.COMBOS) do if c[4] == k then out[#out + 1] = "|cffbfefff" .. c[1] .. ": " .. N[c[2]] .. ", " .. N[c[3]] .. ", " .. N[c[4]] .. ".|r " .. c[5] end end
    local b = P.PERK_BY[q.perk or ""]
    if b and ((k == "strike" and q.perk == "claw") or (k == "heavy" and q.perk == "fist") or (k == "guard" and q.perk == "shield") or (k == "ultimate" and q.perk == "bolt") or (m and q.perk == "clover")) then out[#out + 1] = "|cffffd678" .. b[2] .. "|r counts here already." end
    tip(at, name, out)
end
local SPECIAL_ICON = { fang = "i_eye", feather = "i_wing", shell = "i_shell" }




local function panelBox(r, x, w)
    local f = GuildOS.Art.Ornate(r, 28)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", x, -56); f:SetSize(w, 500); f:SetFrameLevel(r:GetFrameLevel() + 1)
    return f
end
function V:Build(panel)
    local r = CreateFrame("Frame", nil, panel); self.r = r
    r:SetSize(DW, DH); r:Hide(); r:SetFrameLevel(panel:GetFrameLevel() + 4); r:EnableMouse(true)
    local paw = icon(r, "i_paw", 38); paw:SetPoint("TOPLEFT", 2, -4)
    local ti = txt(r, 34, GOLD, "LEFT", true); ti:SetPoint("LEFT", paw, "RIGHT", 10, 0); ti:SetText("My Pets")

    -- the four big doors, from the right
    local side
    for _, q in ipairs({ { "adv", "Pet Adventures", 160, function() if GuildOS.PetAdventures then GuildOS.PetAdventures:Open() end end }, { "arena", "Pet Arena", 126, function() if GuildOS.PetArena then GuildOS.PetArena:Open() end end },
        { "boss", "Guild Boss", 130, function() if GuildOS.PetArena then GuildOS.PetArena:Open("boss") end end }, { "quests", "Quests", 96, function() if GuildOS.PetAdventures then GuildOS.PetAdventures:Open("quests") end end }, { "items", "Items", 84, function() if GuildOS.PetItems then GuildOS.PetItems:Open() end end } }) do
        local b = GuildOS.MarksPanel.mkBtn(r, q[2], q[3], 38, "gold", 15); r[q[1]] = b
        if side then b:SetPoint("RIGHT", side, "LEFT", -5, 0) else b:SetPoint("TOPRIGHT", 0, -7) end; b:SetScript("OnClick", q[4]); side = b
    end

    local c = panelBox(r, 0, 376); r.col = c
    local cp = icon(c, "i_paw", 20); cp:SetPoint("TOPLEFT", 23, -24)
    local ct = txt(c, 21, GOLD, "LEFT", true); ct:SetPoint("LEFT", cp, "RIGHT", 7, 0); ct:SetText("Collection")
    r.found = txt(c, 15, IVORY); r.found:SetPoint("TOPLEFT", 22, -54)
    r.foundBar = barOf(c, "ui_st_frame", "ui_st_fill", 333, 14, 4); r.foundBar:SetPoint("TOPLEFT", 21, -75)
    -- the order and which ones: each click goes on to the next
    local function small(w, x, go) local b = GuildOS.MarksPanel.mkBtn(c, "", w, 22, "dark", 11); b:SetPoint("TOPRIGHT", x, -50); b:SetScript("OnClick", function() go(P:DB()); V.page = 1; V:Paint() end); return b end
    local function step(list, cur) for i, k in ipairs(list) do if k[1] == cur then return list[i % #list + 1][1] end end return list[1][1] end
    r.flt = small(84, -20, function(d) d.flt = step(V.FILTER, d.flt or "all") end)
    r.srt = small(96, -108, function(d) d.sort = step(V.SORT, d.sort or "guide") end)
    -- the rest of a pet's life
    local last
    for _, q in ipairs({ { "Home", function() GuildOS.PetHome:Open() end }, { "Diary", function() GuildOS.PetBook:Open("diary") end }, { "Compare", function() GuildOS.PetCompare:Open() end }, { "Guide", function() GuildOS.PetBook:Open("guide") end } }) do
        local b = GuildOS.MarksPanel.mkBtn(r, q[1], 84, 32, "dark", 13); b:SetPoint("TOPLEFT", last and last.x or 206, -10); b.x = nil
        b:SetScript("OnClick", q[2]); last = { x = (last and last.x or 206) + 87 }
    end
    r.pg = txt(c, 14, SOFT, "CENTER"); r.pg:SetPoint("TOPRIGHT", -46, -28); r.pg:SetWidth(44)
    local function arrow(x, flip, d)
        local b = CreateFrame("Button", nil, c); b:SetSize(24, 24); b:SetPoint("TOPRIGHT", x, -24)
        local t = icon(b, "arrow", 22); t:SetPoint("CENTER")
        if flip then local a = ART.items.ui_arrow; t:SetTexCoord((a[2] + a[4]) / 512, a[2] / 512, a[3] / 512, (a[3] + a[5]) / 512) end
        b:SetScript("OnClick", function() V.page = max(1, min(V.pages, V.page + d)); V:Paint() end)
        return b
    end
    r.prev, r.next = arrow(-90, true, -1), arrow(-22, false, 1)
    r.cells = {}
    for i = 1, PER do
        local b = CreateFrame("Button", nil, c); r.cells[i] = b
        b:SetSize(100, 108); b:SetPoint("TOPLEFT", 21 + ((i - 1) % 3) * 117, -114 - floor((i - 1) / 3) * 128)
        b.back = b:CreateTexture(nil, "BACKGROUND"); b.back:SetPoint("TOPLEFT", 4, -4); b.back:SetPoint("BOTTOMRIGHT", -4, 4); b.back:SetColorTexture(0.05, 0.10, 0.17, 1)
        b.glow = b:CreateTexture(nil, "BACKGROUND", nil, -1); b.glow:SetPoint("TOPLEFT", -26, 26); b.glow:SetPoint("BOTTOMRIGHT", 26, -26); b.glow:SetTexture(MEDIA .. "bits"); b.glow:SetTexCoord(0.252, 0.498, 0.504, 0.996); b.glow:SetBlendMode("ADD")
        b.face = b:CreateTexture(nil, "ARTWORK"); b.face:SetPoint("BOTTOM", 0, 6)
        b.strip = b:CreateTexture(nil, "ARTWORK", nil, 1); b.strip:SetPoint("BOTTOMLEFT", 5, 5); b.strip:SetPoint("BOTTOMRIGHT", -5, 5); b.strip:SetHeight(22); b.strip:SetColorTexture(0.03, 0.05, 0.09, 0.78)
        b.frame = b:CreateTexture(nil, "OVERLAY"); b.frame:SetPoint("CENTER")
        b.lv = txt(b, 14, IVORY, "CENTER"); b.lv:SetPoint("BOTTOM", 0, 9)
        b.lock = icon(b, "i_lock", 22, "OVERLAY"); b.lock:SetPoint("BOTTOMRIGHT", -8, 8)
        b.rib = b:CreateTexture(nil, "OVERLAY", nil, 2); b.rib:SetColorTexture(0.90, 0.72, 0.34, 1); b.rib:SetSize(64, 15); b.rib:SetPoint("CENTER", b, "BOTTOM", 0, -1)
        b.sel = txt(b, 10, { 0.14, 0.09, 0.03 }, "CENTER"); b.sel:SetPoint("CENTER", b.rib); b.sel:SetDrawLayer("OVERLAY", 4); b.sel:SetText("SELECTED"); b.sel:SetShadowOffset(0, 0)
        b:SetScript("OnClick", function() if b.id and P:Own(b.id) and IsShiftKeyDown and IsShiftKeyDown() then GuildOS.PetLife:Link(b.id) elseif b.id and P:Own(b.id) then V.sel = b.id; V.naming = nil; V:Paint() end end)
        b:SetScript("OnEnter", function()
            if not (b.id and GameTooltip) then return end
            local own, ty = P:Own(b.id), P.SPECIES[b.id][1]
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT"); GameTooltip:SetText(own and P:Called(b.id) or P.NameOf(b.id, 1), 1, 0.84, 0.47)
            GameTooltip:AddLine(P.TYPE_NAME[ty] .. ", strong against " .. P.TYPE_NAME[P.BEATS[ty]], 1, 1, 1)
            if not own then GameTooltip:AddLine(V.How(b.id), 0.7, 0.9, 0.7, true) elseif own.f then GameTooltip:AddLine("Founder's pet", 1, 0.84, 0.47) end
            if own then GameTooltip:AddLine("Shift-click to show it in chat.", 0.6, 0.6, 0.6) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end

    local m = panelBox(r, 396, 503); r.mid = m
    r.stage = m:CreateTexture(nil, "ARTWORK", nil, -3); r.stage:SetPoint("TOPLEFT", 5, -5); r.stage:SetSize(493, 325)
    r.shadow = m:CreateTexture(nil, "ARTWORK", nil, -2); r.shadow:SetSize(210, 40); r.shadow:SetPoint("CENTER", m, "TOPLEFT", 252, -297)
    r.pet = m:CreateTexture(nil, "ARTWORK", nil, 1)
    r.veil = m:CreateTexture(nil, "ARTWORK", nil, -1); r.veil:SetPoint("TOPLEFT", 5, -5); r.veil:SetPoint("TOPRIGHT", -5, -5); r.veil:SetHeight(80); r.veil:SetColorTexture(0.03, 0.05, 0.10, 0.45)
    r.name = txt(m, 30, GOLD, "CENTER", true); r.name:SetPoint("TOP", 0, -16)
    r.pen = CreateFrame("Button", nil, m); r.pen:SetSize(24, 24); r.pen:SetPoint("LEFT", r.name, "RIGHT", 8, 0); local pt = icon(r.pen, "i_pencil", 20); pt:SetPoint("CENTER"); r.pen:SetScript("OnClick", function() V:Rename() end)
    r.kind = txt(m, 16, CREAM, "CENTER"); r.kind:SetPoint("TOP", 0, -54); r.kind:SetWidth(440)
    r.xp = barOf(m, "ui_xp_frame", "ui_xp_fill", 356, 24, 13); r.xp:SetPoint("TOP", 0, -318); r.xp:SetFrameLevel(m:GetFrameLevel() + 3)
    r.xpT = txt(r.xp, 14, IVORY, "CENTER"); r.xpT:SetPoint("CENTER", 0, 0)
    local et = txt(m, 20, GOLD, "CENTER", true); et:SetPoint("TOP", 0, -356); et:SetText("Evolution Path")
    r.stars = {}
    for i = 1, P.STARS do local t = m:CreateTexture(nil, "OVERLAY"); Item(t, "auras_star", 24); t:SetPoint("CENTER", m, "TOP", (i - 3) * 27, -86); t:Hide(); r.stars[i] = t end
    r.evo = {}
    for i = 1, 3 do
        local e = CreateFrame("Frame", nil, m); r.evo[i] = e; e:SetSize(76, 76)
        e.back = e:CreateTexture(nil, "BACKGROUND"); e.back:SetPoint("CENTER"); e.back:SetSize(62, 62); e.back:SetColorTexture(0.05, 0.10, 0.17, 1)
        e.face = e:CreateTexture(nil, "ARTWORK"); e.face:SetPoint("CENTER")
        if e.CreateMaskTexture then
            local mk = e:CreateMaskTexture(); mk:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); mk:SetPoint("CENTER"); mk:SetSize(64, 64)
            if e.face.AddMaskTexture then e.face:AddMaskTexture(mk); e.back:AddMaskTexture(mk); e.round = true end
        end
        e.ring = e:CreateTexture(nil, "OVERLAY"); e.ring:SetPoint("CENTER")
        e.lock = icon(e, "i_lock", 22, "OVERLAY"); e.lock:SetDrawLayer("OVERLAY", 2); e.lock:SetPoint("BOTTOMRIGHT", 4, 2)
        e.t = txt(e, 14, IVORY, "CENTER"); e.t:SetPoint("TOP", e, "BOTTOM", 0, -4); e.t:SetWidth(120)
        if i > 1 then e.arr = icon(m, "arrow", 42); e.arr:SetPoint("RIGHT", e, "LEFT", -11, 0) end
        e:EnableMouse(true)
        e:SetScript("OnEnter", function() if e.tip and GameTooltip then GameTooltip:SetOwner(e, "ANCHOR_TOP"); GameTooltip:SetText(e.tip, 1, 0.84, 0.47); GameTooltip:Show() end end)
        e:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end

    local s = panelBox(r, 918, 378); r.side = s
    local st = txt(s, 21, GOLD, "LEFT", true); st:SetPoint("TOPLEFT", 22, -22); st:SetText("Stats")
    r.stat = {}
    for i, n in ipairs({ "Health", "Power", "Defense", "Speed" }) do
        local l = txt(s, 14, IVORY); l:SetPoint("TOPLEFT", 22, -54 - (i - 1) * 40); l:SetText(n)
        local v = txt(s, 14, SOFT, "RIGHT"); v:SetPoint("TOPRIGHT", -22, -54 - (i - 1) * 40)
        local b = barOf(s, "ui_st_frame", "ui_st_fill", 334, 14, 4); b:SetPoint("TOPLEFT", 21, -73 - (i - 1) * 40); b.v = v; r.stat[i] = b
        local h = CreateFrame("Frame", nil, s); h:SetSize(338, 37); h:SetPoint("TOPLEFT", 19, -52 - (i - 1) * 40); h:EnableMouse(true); b.hover = h
        h:SetScript("OnEnter", function() l:SetTextColor(GOLD[1], GOLD[2], GOLD[3]); V:StatTip(h, i) end)
        h:SetScript("OnLeave", function() l:SetTextColor(IVORY[1], IVORY[2], IVORY[3]); if GameTooltip then GameTooltip:Hide() end end)
    end
    r.rec = txt(s, 14, SOFT); r.rec:SetPoint("TOPLEFT", 22, -219)
    local mt = txt(s, 21, GOLD, "LEFT", true); mt:SetPoint("TOPLEFT", 22, -249); mt:SetText("Moves")
    local hv = txt(s, 12, SOFT, "RIGHT"); hv:SetPoint("TOPRIGHT", -22, -254); hv:SetText("Point at one for more")
    r.mv = {}
    for i, d in ipairs({ { "i_claws", "Strike", "strike" }, { "i_heavy", "Heavy", "heavy" }, { "i_shield", "Guard", "guard" }, { "i_eye", "", "special" }, { "i_swords", "", "ultimate" } }) do
        local o = CreateFrame("Frame", nil, s); o:SetSize(334, 40); o:SetPoint("TOPLEFT", 21, -279 - (i - 1) * 43); r.mv[i] = o; o:EnableMouse(true)
        o.sq = o:CreateTexture(nil, "BACKGROUND"); o.sq:SetSize(38, 38); o.sq:SetPoint("LEFT"); o.sq:SetColorTexture(0.05, 0.10, 0.17, 1)
        o.fr = o:CreateTexture(nil, "OVERLAY"); Item(o.fr, "ui_sq_plain", 40); o.fr:SetPoint("CENTER", o.sq)
        o.ic = icon(o, d[1], 26); o.ic:SetPoint("CENTER", o.sq)
        o.n = txt(o, 16, IVORY, "LEFT", true); o.n:SetPoint("TOPLEFT", 47, -1); o.n:SetText(d[2])
        o.d = txt(o, 13, SOFT); o.d:SetPoint("TOPLEFT", 47, -21); o.d:SetWidth(288); o.d:SetWordWrap(false)
        o:SetScript("OnEnter", function() o.n:SetTextColor(GOLD[1], GOLD[2], GOLD[3]); V:MoveTip(o, d[3]) end)
        o:SetScript("OnLeave", function() o.n:SetTextColor(IVORY[1], IVORY[2], IVORY[3]); if GameTooltip then GameTooltip:Hide() end end)
    end

    -- friendship: five hearts on the stage, and what is left to the next one
    local h = CreateFrame("Frame", nil, m); r.bond = h; h:SetSize(140, 62); h:SetPoint("TOPLEFT", 14, -248); h:SetFrameLevel(m:GetFrameLevel() + 4); h:EnableMouse(true)
    local hb = h:CreateTexture(nil, "BACKGROUND"); hb:SetAllPoints(); hb:SetColorTexture(0.03, 0.05, 0.10, 0.72)
    h.hearts = {}
    for i = 1, 5 do local t = icon(h, "i_heart", 20); t:SetPoint("TOPLEFT", 10 + (i - 1) * 25, -4); h.hearts[i] = t end
    h.t = txt(h, 13, CREAM); h.t:SetPoint("TOPLEFT", 10, -26)
    h.glad = txt(h, 12, { 0.62, 0.92, 0.62 }); h.glad:SetPoint("BOTTOMLEFT", 10, 5); h.glad:SetText("Happy: +10% XP")
    h:SetScript("OnEnter", function()
        local own = P:Own(V.sel or "")
        if not (own and GameTooltip) then return end
        local n, k, nm = P.BondOf(own.b)
        GameTooltip:SetOwner(h, "ANCHOR_TOP"); GameTooltip:SetText("Friendship: " .. nm, 1, 0.84, 0.47)
        GameTooltip:AddLine(n >= 5 and "You two are inseparable." or (floor(k * 100) .. "% of the way to the next heart."), 1, 1, 1)
        GameTooltip:AddLine("Feed it, or click it once a day. It never goes down.", 0.75, 0.78, 0.85, true)
        if P:Happy(V.sel) then GameTooltip:AddLine("Happy: learns 10% faster for a day after a treat.", 0.6, 0.92, 0.6, true) end
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    -- its trait, and what sets it apart from the next of its kind
    local tb = CreateFrame("Frame", nil, m); r.trait = tb; tb:SetSize(140, 28); tb:SetPoint("BOTTOMLEFT", h, "TOPLEFT", 0, 4); tb:SetFrameLevel(m:GetFrameLevel() + 4); tb:EnableMouse(true)
    local tbb = tb:CreateTexture(nil, "BACKGROUND"); tbb:SetAllPoints(); tbb:SetColorTexture(0.03, 0.05, 0.10, 0.72)
    tb.t = txt(tb, 14, GOLD, "LEFT", true); tb.t:SetPoint("LEFT", 10, 0)
    tb:SetScript("OnEnter", function()
        local own = P:Own(V.sel or "")
        local tr = own and P.TRAIT_BY[own.q or ""]
        if not (tr and GameTooltip) then return end
        GameTooltip:SetOwner(tb, "ANCHOR_TOP"); GameTooltip:SetText("Trait: " .. tr[2], 1, 0.84, 0.47)
        GameTooltip:AddLine(tr[3], 1, 1, 1, true); GameTooltip:AddLine(P:Called(V.sel) .. " " .. tr[4] .. ".", 0.75, 0.78, 0.85, true)
        if GuildOS.PetNest then GameTooltip:AddLine("Stats: " .. GuildOS.PetNest.Genes(own), 0.6, 0.92, 0.6, true) end
        GameTooltip:Show()
    end)
    tb:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    -- click the pet to pet it
    r.hit = CreateFrame("Button", nil, m); r.hit:SetSize(230, 190); r.hit:SetPoint("BOTTOM", m, "TOPLEFT", 252, -296); r.hit:SetFrameLevel(m:GetFrameLevel() + 2)
    r.hit:SetScript("OnClick", function() V:Stroke() end)
    r.float = txt(h, 17, GOLD, "CENTER", true); r.float:SetPoint("CENTER", m, "TOPLEFT", 252, -90); r.float:SetWidth(440); r.float:Hide()
    r.feed = GuildOS.MarksPanel.mkBtn(m, "Feed", 120, 32, "gold", 14); r.feed:SetPoint("TOPRIGHT", -18, -274); r.feed:SetFrameLevel(m:GetFrameLevel() + 4)
    r.feed:SetScript("OnClick", function() r.tray:SetShown(not r.tray:IsShown()); V:PaintTray() end)
    self:Tray(m)
    r.dress = GuildOS.MarksPanel.mkBtn(m, "Dress Up", 120, 32, "gold", 14); r.dress:SetPoint("BOTTOM", r.feed, "TOP", 0, 6); r.dress:SetFrameLevel(m:GetFrameLevel() + 4)
    r.dress:SetScript("OnClick", function() if GuildOS.PetWardrobe then GuildOS.PetWardrobe:Open() end end)
    r.free = GuildOS.MarksPanel.mkBtn(m, "Set Free", 120, 26, "dark", 12); r.free:SetPoint("BOTTOM", r.dress, "TOP", 0, 6); r.free:SetFrameLevel(m:GetFrameLevel() + 4)
    r.free:SetScript("OnClick", function()
        local E, id = GuildOS.PetEggs, V.sel
        local ok, why = E:MaySetFree(id)
        if not ok then say(why); return end
        if V.freeing ~= id then V.freeing = id; V:Paint(); return end
        V.freeing, V.sel = nil, nil; E:SetFree(id); V:Paint()
    end)
    r.puff = m:CreateTexture(nil, "OVERLAY"); r.puff:SetBlendMode("ADD"); r.puff:Hide()
    r.egg = GuildOS.MarksPanel.mkBtn(r, "Eggs", 126, 40, "gold", 16); r.egg:SetPoint("TOPLEFT", 160, -568); r.egg:SetScript("OnClick", function() if GuildOS.PetNest then GuildOS.PetNest:Open() end end)
    r.b0 = GuildOS.MarksPanel.mkBtn(r, "Pet Crates", 140, 40, "gold", 16); r.b0:SetPoint("TOPLEFT", 12, -568); r.b0:SetScript("OnClick", function() if GuildOS.PetCrate then GuildOS.PetCrate:Open() end end)
    r.b1 = button(r, "Practice Battle", 166, function() B:Practice() end); r.b1:SetPoint("TOPLEFT", 301, -572)
    r.b2 = button(r, "", 166, function() local d = P:DB(); d.pal = d.pal ~= V.sel and V.sel or nil; V:Paint(); GuildOS.PetPal:Refresh(); if d.pal then GuildOS.PetPal:Greet() end end); r.b2:SetPoint("LEFT", r.b1, "RIGHT", 10, 0)
    r.b3 = button(r, "", 166, function() V:Show_(V.sel) end); r.b3:SetPoint("LEFT", r.b2, "RIGHT", 10, 0)
    r.b4 = button(r, "Rename", 166, function() V:Rename() end); r.b4:SetPoint("LEFT", r.b3, "RIGHT", 10, 0)
    r.b5 = GuildOS.MarksPanel.mkBtn(r, "Moves & Perk", 230, 40, "gold", 16); r.b5:SetPoint("TOPLEFT", 1036, -568); r.b5:SetScript("OnClick", function() if GuildOS.PetSkills then GuildOS.PetSkills:Open() end end)
    r:SetScript("OnUpdate", function(_, el) V:Tick(el) end)
    r:SetScript("OnHide", function() V:Release() end)
    r:SetScript("OnShow", function() V:Load() end)
end




-- The treats, over the evolution path while you feed.
function V:Tray(m)
    local r = self.r
    local y = CreateFrame("Frame", nil, m); r.tray = y
    y:SetSize(471, 146); y:SetPoint("TOP", 0, -346); y:SetFrameLevel(m:GetFrameLevel() + 8); y:EnableMouse(true); y:Hide()
    local e = y:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = y:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.05, 0.08, 0.15, 1)
    y.t = txt(y, 18, GOLD, "CENTER", true); y.t:SetPoint("TOP", 0, -8); y.t:SetWidth(440)
    y.s = txt(y, 13, SOFT, "CENTER"); y.s:SetPoint("BOTTOM", 0, 7); y.s:SetWidth(450)
    y.cells = {}
    for i, k in ipairs(P.TREATS) do
        local c = CreateFrame("Button", nil, y); y.cells[i] = c; c.k = k
        c:SetSize(68, 80); c:SetPoint("TOPLEFT", 14 + (i - 1) * 75, -35)
        c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.bg:SetAllPoints(); c.bg:SetColorTexture(0.10, 0.14, 0.23, 1)
        c.ic = c:CreateTexture(nil, "ARTWORK"); Item(c.ic, "treats_" .. k, 46); c.ic:SetPoint("CENTER", 0, 9)
        c.n = txt(c, 14, IVORY, "CENTER"); c.n:SetPoint("BOTTOM", 0, 3)
        c.fav = icon(c, "i_heart", 18, "OVERLAY"); c.fav:SetPoint("TOPRIGHT", -2, -2)
        c:SetScript("OnEnter", function()
            c.bg:SetColorTexture(0.18, 0.24, 0.38, 1)
            if not GameTooltip then return end
            local fav = P.FAV[V.sel or ""] == k
            GameTooltip:SetOwner(c, "ANCHOR_TOP"); GameTooltip:SetText(P.TREAT_NAME[k], 1, 0.84, 0.47)
            GameTooltip:AddLine(fav and "Its favorite! Twice the friendship." or "Friendship, and it is happy for a day.", 1, 1, 1); GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() c.bg:SetColorTexture(0.10, 0.14, 0.23, 1); if GameTooltip then GameTooltip:Hide() end end)
        c:SetScript("OnClick", function() V:Feed(k) end)
    end
end
function V:PaintTray()
    local y, id = self.r.tray, self.sel
    if not (y:IsShown() and id and P:Own(id)) then y:Hide(); return end
    local have, n = P:Treats()
    local full = P:Full(id)
    y.t:SetText(full and (P:Called(id) .. " is full for today") or "What would " .. P:Called(id) .. " like?")
    y.s:SetText(full and "Its friendship and good mood stay. More tomorrow!" or n == 0 and "No treats yet. They come in Pet Crates, from your first win of the day, and from petting a pet each day." or "The heart marks its favorite.")
    for _, c in ipairs(y.cells) do
        local ok = have[c.k] > 0 and not full
        c.n:SetText(have[c.k]); c.ic:SetDesaturated(not ok); c.ic:SetAlpha(ok and 1 or 0.4); c.fav:SetShown(P.FAV[id] == c.k)
    end
end
function V:Say(text) local f = self.r.float; f:SetText(text); f:SetAlpha(1); f:Show(); self.fl = 0 end
local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, MEDIA .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end
local function bondUp(id, before) local n, _, nm = P.BondOf(P:Own(id).b); return n > before and nm or nil end
function V:Feed(k)
    local id = self.sel
    if not (id and P:Own(id)) then return end
    local before = P.BondOf(P:Own(id).b)
    local n, fav = P:Feed(id, k)
    if not n then self:Say(fav); return end
    local up = bondUp(id, before)
    self:Say(up and ("A new heart! " .. up) or fav and "Its favorite!  +" .. n .. " friendship" or "Yum!  +" .. n .. " friendship")
    self.glad = self.t or 0
    sound(up and "level" or "v_" .. (B.VOICE[id] or "cat") .. "_a")
    self:Paint()
end
function V:Stroke()
    local id = self.sel
    if not (id and P:Own(id)) then return end
    if self.glad and (self.t or 0) - self.glad < 1 then return end
    local before = P.BondOf(P:Own(id).b)
    local n, treat = P:Stroke(id)
    local up = n > 0 and bondUp(id, before)
    self.glad = self.t or 0
    sound(up and "level" or "v_" .. (B.VOICE[id] or "cat") .. "_a")
    if n > 0 then self:Say(up and ("A new heart! " .. up) or treat and ("+" .. n .. " friendship, and it found a " .. P.TREAT_NAME[treat]:lower() .. "!") or "+" .. n .. " friendship"); self:Paint() end
end

P.SHOW_MAX = 4
function V:Show_(id)
    local d = P:DB()
    local l = P:Shown()
    for i, k in ipairs(l) do if k == id then table.remove(l, i); d.show = l; self:Paint(); GuildOS.PetNews:Changed(); return end end
    if #l >= P.SHOW_MAX then say("Your showcase holds " .. P.SHOW_MAX .. " pets. Take one out first."); return end
    l[#l + 1] = id; d.show = l
    self:Paint(); GuildOS.PetNews:Changed()
end
local function inShow(id) for _, k in ipairs(P:Shown()) do if k == id then return true end end return false end

function V:Rename()
    local r, o = self.r, P:Own(self.sel or "")
    if not o then return end
    local e = r.edit
    if not e then
        e = CreateFrame("EditBox", nil, r.mid); r.edit = e
        e:SetSize(280, 36); e:SetPoint("TOP", 0, -14); e:SetAutoFocus(false); e:SetMaxLetters(16); e:SetFrameLevel(r.mid:GetFrameLevel() + 6); e:SetJustifyH("CENTER")
        local f1, _, f3 = r.name:GetFont(); e:SetFont(f1, 24, f3 or ""); e:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        local g = e:CreateTexture(nil, "BACKGROUND"); g:SetAllPoints(); g:SetColorTexture(0.03, 0.05, 0.09, 0.95)
        local u = e:CreateTexture(nil, "BORDER"); u:SetPoint("BOTTOMLEFT"); u:SetPoint("BOTTOMRIGHT"); u:SetHeight(1); u:SetColorTexture(0.80, 0.62, 0.28, 1)
        e:SetScript("OnEscapePressed", function() e:Hide(); V:Paint() end)
        e:SetScript("OnEditFocusLost", function() e:Hide(); V:Paint() end)
        e:SetScript("OnEnterPressed", function()
            local own, t = P:Own(V.sel or ""), e:GetText() or ""
            if own then
                if t:match("^%s*$") then own.n = nil
                else
                    local n = P.CleanName(t)
                    if not n then say("Use letters, spaces, hyphens and apostrophes for a pet's name."); return end
                    own.n = n ~= P.NameOf(V.sel, P:Level(V.sel)) and n or nil
                end
            end
            e:Hide(); V:Paint(); GuildOS.PetNews:Changed()
        end)
    end
    e:SetText(o.n or ""); e:Show(); r.name:Hide(); r.pen:Hide(); e:SetFocus()
end




local TOP = { 125, 27, 14.5, 20 }
V.FILTER = { { "all", "All" }, { "own", "Mine" }, { "miss", "Missing" }, { "fang", "Fang" }, { "feather", "Feather" }, { "shell", "Shell" } }
V.SORT = { { "guide", "By kind" }, { "level", "By level" }, { "name", "By name" }, { "bond", "By friendship" } }
local function nameOf(list, k) for _, e in ipairs(list) do if e[1] == k then return e[2] end end return list[1][2] end
-- The collection as it is wanted; what is found always comes first, except in the usual order.
function V.Sorted(all)
    local d, out = P:DB(), {}
    local flt, srt = d.flt or "all", d.sort or "guide"
    for i, id in ipairs(all) do
        local own = d.own[id] ~= nil
        if flt == "all" or (flt == "own" and own) or (flt == "miss" and not own) or P.SPECIES[id][1] == flt then out[#out + 1] = { id = id, i = i, own = own } end
    end
    if srt ~= "guide" then
        for _, e in ipairs(out) do e.k = not e.own and 0 or srt == "level" and P:Level(e.id) + P:Stars(e.id) / 10 or srt == "bond" and (d.own[e.id].b or 0) or 0; e.n = e.own and P:Called(e.id):lower() or "~" end
        table.sort(out, function(a, b)
            if a.own ~= b.own then return a.own end
            if srt == "name" then if a.n ~= b.n then return a.n < b.n end elseif a.k ~= b.k then return a.k > b.k end
            return a.i < b.i
        end)
    end
    for i, e in ipairs(out) do out[i] = e.id end
    return out
end
-- The Founder's medal on the stage of the pet that is picked.
function V:Founder(on)
    local r = self.r
    if not r.fm then
        if not on then return end
        local m = CreateFrame("Frame", nil, r.mid); r.fm = m; m:SetSize(54, 66); m:SetPoint("TOPLEFT", 18, -76); m:SetFrameLevel(r.mid:GetFrameLevel() + 6); m:EnableMouse(true)
        m.t = m:CreateTexture(nil, "OVERLAY"); m.t:SetPoint("CENTER"); Item(m.t, "ui_founder", 66)
        m:SetScript("OnEnter", function() if GameTooltip then GameTooltip:SetOwner(m, "ANCHOR_RIGHT"); GameTooltip:SetText("Founder's pet", 1, 0.84, 0.47); GameTooltip:AddLine("For Outlaws who had this mascot before Outlaw Pets arrived. Gold scarf, own frame and this medal. It cannot be bought any more.", 1, 1, 1, true); GameTooltip:Show() end end)
        m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    r.fm:SetShown(on and true or false)
end
-- The Matriarch calls the guild to battle her phoenix (UI/PetNews.lua).
function V:Trial(on)
    local r = self.r
    if not r.tb then
        if not on then return end
        local b = GuildOS.MarksPanel.mkBtn(r.mid, "Open My Trial", 134, 32, "gold", 14); r.tb = b
        b:SetPoint("TOPLEFT", 14, -88); b:SetFrameLevel(r.mid:GetFrameLevel() + 6)
        b:SetScript("OnClick", function() GuildOS.PetNews:OpenTrial(); V:Paint() end)
        b:HookScript("OnEnter", function() if GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_RIGHT"); GameTooltip:SetText("The Matriarch's Trial", 1, 0.84, 0.47); GameTooltip:AddLine("Calls the guild to battle your phoenix. Whoever beats it one on one gets a trophy and the title the Worthy. Once an hour.", 1, 1, 1, true); GameTooltip:Show() end end)
        b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    r.tb:SetShown(on and true or false)
end
-- The badge of the Matriarch's Trial, for whoever beat her, and for herself.
function V:Badge(on)
    local r = self.r
    if not r.tbd then
        if not on then return end
        local m = CreateFrame("Frame", nil, r.mid); r.tbd = m; m:SetSize(62, 62); m:SetPoint("TOPRIGHT", -18, -76); m:SetFrameLevel(r.mid:GetFrameLevel() + 6); m:EnableMouse(true)
        m.t = m:CreateTexture(nil, "OVERLAY"); m.t:SetPoint("CENTER"); Item(m.t, "ui_trial", 62)
        m:SetScript("OnEnter", function() if GameTooltip then GameTooltip:SetOwner(m, "ANCHOR_LEFT"); GameTooltip:SetText("The Matriarch's Trial", 1, 0.84, 0.47); GameTooltip:AddLine(P.IsMatriarch() and "Whoever beats your phoenix one on one gets this badge." or "You beat the Matriarch's phoenix. Call your pets the Worthy (Pet Adventures, Achievements) and it shows in battles too.", 1, 1, 1, true); GameTooltip:Show() end end)
        m:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    r.tbd:SetShown(on and true or false)
end
function V:Paint()
    local r = self.r
    if not (r and r:IsShown()) then return end
    P:Sync()
    local d, n, all = P:DB(), 0, P:Listed()
    n = P:Kinds(); local kinds, had = 0, {}; for _, id in ipairs(all) do local b = P.Base(id); if not had[b] then had[b] = true; kinds = kinds + 1 end end
    if not (self.sel and d.own[self.sel]) then self.sel = d.pal and d.own[d.pal] and d.pal or nil; for _, id in ipairs(all) do if not self.sel and d.own[id] then self.sel = id end end end
    r.found:SetText(n .. " of " .. kinds .. " kinds"); r.foundBar:Set(n / kinds)
    all = V.Sorted(all)
    r.flt.label:SetText(nameOf(V.FILTER, d.flt or "all")); r.srt.label:SetText(nameOf(V.SORT, d.sort or "guide"))
    self.pages = max(1, math.ceil(#all / PER)); self.page = max(1, min(self.pages, self.page or 1))
    r.pg:SetText(self.page .. " / " .. self.pages); r.pg:SetShown(self.pages > 1); r.prev:SetShown(self.pages > 1); r.next:SetShown(self.pages > 1); r.prev:SetAlpha(self.page > 1 and 1 or 0.35); r.next:SetAlpha(self.page < self.pages and 1 or 0.35)
    for i, b in ipairs(r.cells) do
        local id = all[(self.page - 1) * PER + i]
        b.id = id; b:SetShown(id ~= nil)
        if id then
            local own, sel, lg = d.own[id], id == self.sel, P.Grand(id)
            local lv = P:Level(id)
            V.Face(b.face, B.Sheet(id, lv, own and own.f), 92)
            if own then b.face:SetVertexColor(1, 1, 1); b.face:SetAlpha(1) else b.face:SetVertexColor(0, 0, 0); b.face:SetAlpha(0.55) end
            Item(b.frame, own and (sel and "ui_sq_gold" or lg and "ui_sq_legend" or "ui_sq_plain") or "ui_sq_lock", 108); b.frame:SetSize(102, 110)
            local fr = own and P:Outfit(id); fr = fr and fr.r or own and own.f and "founder" or own and id == "phoenix" and "phoenix"
            if not b.badge then b.badge = b:CreateTexture(nil, "OVERLAY", nil, 5); b.badge:SetPoint("TOPLEFT", -3, 5) end
            Item(b.badge, own and own.f and "ui_founder" or nil, 34)
            if not b.mast then b.mast = b:CreateTexture(nil, "OVERLAY", nil, 5); b.mast:SetPoint("TOPRIGHT", 2, 4) end
            local ms = own and P.MASTERY[P:Mastery(id)]; Item(b.mast, ms and ms[3] or nil, 32)
            if fr then Item(b.frame, "frames_" .. fr, fr == "phoenix" and 140 or fr == "founder" and 116 or 112) end
            b.frame:SetAlpha(own and 1 or 0.6)
            b.back:SetColorTexture(lg and own and 0.16 or 0.05, 0.10, lg and own and 0.14 or 0.17, 1)
            b.glow:SetShown(own and (sel or lg) or false); b.glow:SetVertexColor(1, sel and 0.80 or 0.45, sel and 0.36 or 0.10); b.glow:SetAlpha(sel and 1 or 0.7)
            b.strip:SetShown(own ~= nil); b.lv:SetText(own and ("Lvl " .. lv) or ""); b.lock:SetShown(own == nil); b.rib:SetShown(sel); b.sel:SetShown(sel)
        end
    end
    local id = self.sel
    local own = id and d.own[id]
    for _, o in ipairs({ r.pet, r.shadow, r.xp, r.pen, r.b2, r.b3, r.b4, r.bond, r.hit, r.feed, r.dress, r.b5, r.trait }) do o:SetShown(own ~= nil) end
    if self.freeing ~= id then self.freeing = nil end
    r.free:SetShown(own ~= nil and P.Base(id) ~= id); r.free.label:SetText(self.freeing and "Really? Click again" or "Set Free")
    local tr = own and P.TRAIT_BY[own.q or ""]; r.trait.t:SetText(tr and tr[2] or "")
    local nest = GuildOS.PetEggs and GuildOS.PetEggs:DB().list or {}
    r.egg.label:SetText(nest[1] and GuildOS.PetEggs:Ready(nest[1]) and "Hatch!" or #nest > 0 and "Eggs (" .. #nest .. ")" or "Eggs")
    if not own then r.tray:Hide() end
    local Sk = GuildOS.PetSkills
    if Sk and Sk.f and Sk.f:IsShown() then if own then Sk:Paint() else Sk:Hide() end end
    local Wd = GuildOS.PetWardrobe
    if Wd then Wd:Dress(); Wd:Paint() end
    if GuildOS.PetTrail then GuildOS.PetTrail:Star(r) end
    if not own then V:Founder(false); V:Trial(false); V:Badge(false) end
    if not own then r.name:SetText("No pet yet"); r.name:Show(); r.kind:SetText("Your first one is free."); for _, e in ipairs(r.evo) do e:Hide(); if e.arr then e.arr:Hide() end end return end
    local lv, into, need = P.LevelOf(own.x)
    local sp, key = P.SPECIES[id], B.Sheet(id, lv, own.f)
    V:Founder(own.f); V:Trial(id == "phoenix" and P.IsMatriarch())
    local So = GuildOS.PetSolo and GuildOS.PetSolo:DB()
    V:Badge(id == "phoenix" or So and So.ach.trial)
    if self.key ~= key then self.key = key; r.pet:SetTexture(MEDIA .. "pet_" .. key) end
    r.name:SetText(P:Called(id)); r.name:SetShown(not (r.edit and r.edit:IsShown())); r.pen:SetShown(r.name:IsShown())
    r.kind:SetText((own.f and "Founder's " or "") .. P.NameOf(id, lv) .. ", Level " .. lv .. ", " .. P.TYPE_NAME[sp[1]] .. (P:Behind(id) and "|cff9fe09f  +25% XP|r" or ""))
    r.xp:Set(need > 0 and into / need or 1); r.xpT:SetText(need > 0 and (into .. " / " .. need .. " XP") or P:Stars(id) >= P.STARS and "Five stars!" or ("Star " .. (P:Stars(id) + 1) .. ": " .. ((own.sx or 0) % P.STAR_XP) .. " / " .. P.STAR_XP))
    if need == 0 then r.xp:Set(P:Stars(id) >= P.STARS and 1 or ((own.sx or 0) % P.STAR_XP) / P.STAR_XP) end
    for i, t in ipairs(r.stars) do t:SetShown(P:Stars(id) >= i) end
    local forms, at = #sp[2], P.Stage(id, lv)
    local when = forms == 2 and { 1, P.EVOLVE[2] } or { 1, P.EVOLVE[1], P.EVOLVE[2] }
    for i, e in ipairs(r.evo) do
        e:SetShown(i <= forms); if e.arr then e.arr:SetShown(i <= forms) end
        if i <= forms then
            e:ClearAllPoints(); e:SetPoint("CENTER", r.mid, "TOPLEFT", 252 + (i - (forms + 1) / 2) * 141, -426)
            local got = i <= at
            V.Face(e.face, P.Base(id) .. i .. (B.Sheet(id, lv, own.f):match("f$") or ""), e.round and 64 or 48); e.face:SetVertexColor(got and 1 or 0.22, got and 1 or 0.24, got and 1 or 0.30)
            Item(e.ring, i == at and "ui_ci_gold" or got and "ui_ci_plain" or "ui_ci_lock", i == at and 80 or 76)
            e.lock:SetShown(not got); e.t:SetText("Level " .. when[i]); e.tip = got and sp[2][i] or (sp[2][i] .. " at level " .. when[i])
            local c = got and IVORY or SOFT; e.t:SetTextColor(c[1], c[2], c[3])
        end
    end
    do
        local bn, _, nm = P.BondOf(own.b)
        for i, t in ipairs(r.bond.hearts) do t:SetDesaturated(i > bn); t:SetAlpha(i > bn and 0.35 or 1) end
        r.bond.t:SetText(nm); r.bond.glad:SetShown(P:Happy(id))
        local _, tn = P:Treats()
        r.feed.label:SetText("Feed (" .. tn .. ")")
        self:PaintTray()
    end
    local q = P.Facts(id, lv, P:Fit(id))
    for i, v in ipairs({ q.hp, q.pow, q.grd, q.spd }) do r.stat[i]:Set(v / TOP[i]); r.stat[i].v:SetText(floor(v + 0.5)) end
    local nextM = P.MASTERY[P:Mastery(id) + 1]
    r.rec:SetText((own.w or 0) .. " wins, " .. (own.l or 0) .. " losses" .. (nextM and ".  " .. nextM[2] .. " badge at " .. nextM[1] .. " wins" or ".  Gold Mastery!"))
    for i, k in ipairs(MOVE_KEYS) do r.mv[i].d:SetText(V.MoveLine(q, k)) end
    r.mv[5].n:SetText(P.UltOf(id))
    r.mv[4].n:SetText(P.SpecialOf(id, P:Fit(id).alt)); Item(r.mv[4].ic, "ui_" .. SPECIAL_ICON[sp[1]], 26)
    r.b2.label:SetText(d.pal == id and "Send Home" or "Set as Companion"); r.b3.label:SetText(inShow(id) and "Remove from Showcase" or "Add to Showcase")
end
function V:Tick(el)
    self.t = (self.t or 0) + el; self.acc = (self.acc or 0) + el
    if self.acc < 0.05 or not self.key then return end
    self.acc = 0
    local r, t = self.r, self.t
    -- gold feathers circle the phoenix
    local halo = self.key:match("^phoenix") and not self.anim
    if halo and not r.halo then r.halo = r.mid:CreateTexture(nil, "ARTWORK", nil, 0) end
    if r.halo then
        r.halo:SetShown(halo and true or false)
        if halo then
            if not r.halo.on then r.halo.on = true; r.halo:SetTexture(MEDIA .. "fx_aura"); r.halo:SetAlpha(0.8) end
            B.PutFx(r.halo, r.mid, "aura", floor(t / 0.12) % 12 + 1, 252, 178, 330, false)
        elseif r.halo.on then r.halo.on = nil; r.halo:SetTexture(nil) end
    end
    local over = r.mid.IsMouseOver and r.mid:IsMouseOver() and r.pet.IsMouseOver and r.pet:IsMouseOver()
    local g = self.glad and t - self.glad
    local joy = g and g >= 0 and g < 1.4
    -- trying on an entrance or a victory pose: it plays over and over
    local big = r.pet.outfit and r.pet.outfit.h and 232 or 268       -- room for the hat under the name
    local A, D = self.anim, GuildOS.PetDress
    if A and D then
        A.t = A.t + 0.05
        local dx, up, turn, pic, solid, fx
        if A.k == "e" then
            if A.t > 2.4 then A.t = 0 end
            dx, up, turn, pic, solid, fx = D.Entrance(A.id, A.t)
        else dx, up, turn, pic, solid = D.Victory(A.id, A.t) end
        r.puff:SetShown(fx ~= nil)
        if fx then
            if r.puff.name ~= fx then r.puff.name = fx; r.puff:SetTexture(MEDIA .. "fx_" .. fx); r.puff:SetBlendMode(ART.solid[fx] and "BLEND" or "ADD") end
            B.PutFx(r.puff, r.mid, fx, D.Pic(fx, A.t), 252, 176, 300, false)
        end
        r.pet:SetAlpha(solid or 1)
        B.Put(r.pet, r.mid, self.key, pic or 1, 252 + max(-150, dx or 0) * 0.9, 296 - min(150, up or 0), big, turn or false)
    else
        r.pet:SetAlpha(1); r.puff:Hide()
        B.Put(r.pet, r.mid, self.key, (over or joy) and 3 or t % 3.6 < 0.14 and 2 or 1, 252, 296 - (joy and 14 * math.abs(sin(g * 8)) or 0), big + 3 * sin(t * 2.6), false)
    end
    if self.fl then
        self.fl = self.fl + 0.05
        r.float:SetAlpha(max(0, min(1, (2.6 - self.fl) * 2)))
        if self.fl > 2.6 then self.fl = nil; r.float:Hide() end
    end
end
function V:Release()
    local r = self.r
    r.stage:SetTexture(nil); r.pet:SetTexture(nil); self.key = nil
    for _, b in ipairs(r.cells) do b.face:SetTexture(nil) end
    for _, e in ipairs(r.evo) do e.face:SetTexture(nil) end
    if r.edit then r.edit:Hide() end
    r.tray:Hide(); r.float:Hide(); self.fl, self.glad = nil, nil
    r.puff:SetTexture(nil); r.puff.name = nil; r.puff:Hide()
    if GuildOS.PetWardrobe then GuildOS.PetWardrobe:Hide() end
    if GuildOS.PetSkills then GuildOS.PetSkills:Hide() end
end




function V:IsOpen() return self.r and self.r:IsShown() or false end
function V:Open(panel)
    if not self.r then self:Build(panel) end
    self.panel = panel
    local r, W, H = self.r, (panel:GetWidth() or 0) - 24, (panel:GetHeight() or 0) - 20
    if W < 100 or H < 100 then W, H = DW, DH end
    r:SetScale(min(W / DW, H / DH)); r:ClearAllPoints(); r:SetPoint("CENTER", panel, "CENTER", 0, 0)
    r:Show(); self:Load()
end
-- Its own tab (3.00.44), next to My Toon. Without a pet: the way to the free first one.
function V:BuildTab(panel)
    local n = CreateFrame("Frame", nil, panel); n:SetSize(520, 190); n:SetPoint("CENTER"); n:Hide()
    local pic = icon(n, "i_paw", 70); pic:SetPoint("TOP")
    local t = txt(n, 24, GOLD, "CENTER", true); t:SetPoint("TOP", 0, -84); t:SetText("Your first pet is free")
    local go = GuildOS.MarksPanel.mkBtn(n, "Meet the pets", 190, 42, "gold", 16); go:SetPoint("TOP", 0, -126)
    local function show()
        local St = GuildOS.PetStarter
        local none = St and St:Needs() or false
        n:SetShown(none)
        if none then if self.r then self.r:Hide() end else self:Open(panel) end
    end
    go:SetScript("OnClick", function() GuildOS:SafeCall(function() GuildOS.PetStarter:Open(function() if panel:IsShown() then show() end end) end) end)
    panel:HookScript("OnShow", function() GuildOS:SafeCall(show) end)
    panel:HookScript("OnHide", function() GuildOS:SafeCall(function() V:Hide() end) end)
    panel:HookScript("OnSizeChanged", function() if V:IsOpen() then GuildOS:SafeCall(V.Open, V, panel) end end)
    if panel:IsShown() then GuildOS:SafeCall(show) end
end
function V:Load()
    local r = self.r
    r.stage:SetTexture(MEDIA .. "pg_stage"); r.shadow:SetTexture(MEDIA .. "bits"); r.shadow:SetTexCoord(0.502, 0.748, 0.504, 0.996)
    self:Paint()
end
function V:Hide()
    if not self.r or not self.r:IsShown() then return end
    self.r:Hide(); self:Release()
end

function V:Go()
    GuildOS.UI:OpenWindow("pets")
end




function V:Strip(card, T, btn, gold, soft)
    local s = card(nil); s:SetHeight(92); self.strip = s
    local ic = icon(s, "i_paw", 28); ic:SetPoint("TOPLEFT", 18, -14)
    local t = T(s, 24, { 0.96, 0.92, 0.82 }, "serifBold"); t:SetPoint("LEFT", ic, "RIGHT", 8, 0); t:SetText("Pet Showcase")
    s.hint = T(s, 14, soft); s.hint:SetPoint("TOPLEFT", 20, -52)
    s.pal = CreateFrame("Button", nil, s); s.pal:SetSize(150, 132); s.pal:SetFrameLevel(s:GetFrameLevel() + 6)
    s.base = icon(s.pal, "platform", 150, "BACKGROUND"); s.base:SetPoint("BOTTOM", 0, 4)
    s.tex = s.pal:CreateTexture(nil, "ARTWORK")
    s.name = T(s, 21, gold, "serifBold"); s.kind = T(s, 14, soft); s.rec = T(s, 13, soft)
    s.bar = barOf(s, "ui_st_frame", "ui_st_fill", 190, 12, 4)
    s.cells = {}
    for i = 1, P.SHOW_MAX - 1 do
        local b = CreateFrame("Button", nil, s); s.cells[i] = b; b:SetSize(64, 66)
        b.back = b:CreateTexture(nil, "BACKGROUND"); b.back:SetPoint("TOPLEFT", 3, -3); b.back:SetPoint("BOTTOMRIGHT", -3, 3); b.back:SetColorTexture(0.05, 0.10, 0.17, 1)
        b.face = b:CreateTexture(nil, "ARTWORK"); b.face:SetPoint("BOTTOM", 0, 4)
        b.dark = b:CreateTexture(nil, "ARTWORK", nil, 1); b.dark:SetPoint("BOTTOMLEFT", 3, 3); b.dark:SetPoint("BOTTOMRIGHT", -3, 3); b.dark:SetHeight(15); b.dark:SetColorTexture(0.03, 0.05, 0.09, 0.78)
        b.frame = b:CreateTexture(nil, "OVERLAY"); b.frame:SetPoint("CENTER")
        b.lv = T(b, 11, { 0.95, 0.94, 0.90 }, nil, "CENTER"); b.lv:SetPoint("BOTTOM", 0, 5)
        b:SetScript("OnClick", function()
            local l = P:DB().show
            for k, id in ipairs(l or {}) do if id == b.id then table.remove(l, k); table.insert(l, 1, id); break end end
            V:PaintStrip(); GuildOS.PetNews:Changed()
        end)
        b:SetScript("OnEnter", function() if b.id and GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:SetText(P:Called(b.id), 1, 0.84, 0.47); GameTooltip:AddLine("Click to put it in front.", 1, 1, 1); GameTooltip:Show() end end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    s.b1 = btn(s, 140, 30, "ld_btn_gold", "My Pets", 15); s.b1:SetScript("OnClick", function() V:Go() end)
    s.b2 = btn(s, 140, 30, "ld_btn_gold", "Battle", 15); s.b2:SetScript("OnClick", function() B:AskWho() end)
    s.pal:SetScript("OnClick", function() V.wave = V.st; if IsShiftKeyDown and IsShiftKeyDown() then V:Go() end end)
    s:SetScript("OnUpdate", function(_, el) V:StripTick(el) end)
    s:SetScript("OnHide", function() s.tex:SetTexture(nil); s.key = nil; for _, b in ipairs(s.cells) do b.face:SetTexture(nil) end end)
    s:SetScript("OnShow", function() V:PaintStrip() end)
    return s
end

function V:LayStrip(w)
    local s = self.strip
    s.b1:ClearAllPoints(); s.b1:SetPoint("TOPRIGHT", -18, -13); s.b2:ClearAllPoints(); s.b2:SetPoint("BOTTOMRIGHT", -18, 13)
    s.pal:ClearAllPoints(); s.pal:SetPoint("BOTTOMLEFT", 204, 0)
    s.name:ClearAllPoints(); s.name:SetPoint("TOPLEFT", 360, -12); s.kind:ClearAllPoints(); s.kind:SetPoint("TOPLEFT", 360, -36)
    s.bar:ClearAllPoints(); s.bar:SetPoint("TOPLEFT", 360, -56); s.rec:ClearAllPoints(); s.rec:SetPoint("TOPLEFT", 360, -70)
    s.fit = max(0, min(#s.cells, floor((w - 172 - 552) / 70)))
    for i, b in ipairs(s.cells) do b:ClearAllPoints(); b:SetPoint("RIGHT", s, "RIGHT", -172 - (s.fit - i) * 70, 0) end
end
function V:PaintStrip()
    local s, d = self.strip, P:DB()
    if not (s and d and s:IsShown()) then return end
    P:Sync()
    local l = {}
    for _, id in ipairs(P:Shown()) do if d.own[id] then l[#l + 1] = id end end
    local id = l[1] or (d.pal and d.own[d.pal] and d.pal) or nil
    if not id then for _, k in ipairs(P.ORDER) do if d.own[k] then id = k break end end end
    s.pal:SetShown(id ~= nil); s.bar:SetShown(id ~= nil)
    s.hint:SetText(not id and "Your first pet is free. Click My Pets!" or #l == 0 and "Add pets from My Pets" or #l .. " of " .. P.SHOW_MAX .. " shown")
    for i, b in ipairs(s.cells) do
        local k = l[i + 1]
        b.id = k; b:SetShown(k ~= nil and i <= (s.fit or 0))
        if k then local lv = P:Level(k); V.Face(b.face, B.Sheet(k, lv, P:Founder(k)), 56); Item(b.frame, k == "phoenix" and "frames_phoenix" or P:Founder(k) and "frames_founder" or P.Grand(k) and "ui_sq_legend" or "ui_sq_plain", 68); b.lv:SetText("Lvl " .. lv) end
    end
    if not id then s.name:SetText(""); s.kind:SetText(""); s.rec:SetText(""); s.key = nil; s.tex:SetTexture(nil); return end
    local o = d.own[id]
    local lv, into, need = P.LevelOf(o.x)
    s.tex.outfit = P:Outfit(id); s.key = B.Sheet(id, lv, o.f); s.tex:SetTexture(MEDIA .. "pet_" .. s.key)
    s.name:SetText(P:Called(id)); s.kind:SetText(P.NameOf(id, lv) .. ", Level " .. lv); s.bar:Set(need > 0 and into / need or 1); s.rec:SetText((o.w or 0) .. " wins, " .. (o.l or 0) .. " losses")
end
function V:StripTick(el)
    self.st = (self.st or 0) + el; self.sa = (self.sa or 0) + el
    local s = self.strip
    if self.sa < 0.05 or not s.key then return end
    self.sa = 0
    local glad = s.pal:IsMouseOver() or (self.wave and self.st - self.wave < 1.2)
    B.Put(s.tex, s.pal, s.key, glad and 3 or self.st % 3.3 < 0.14 and 2 or 1, 75, 112, 118 + 1.4 * sin(self.st * 2.6), false)
end
