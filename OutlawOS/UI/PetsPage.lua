-- UI/PetsPage.lua: My Toon > My Pets. Everybody's pets: the collection, the one that is picked on its stage, what it grows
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
    tex:SetTexCoord((l + 0.5) / 1024, (l + z - 0.5) / 1024, (a[2] + 0.5) / 512, (a[2] + z - 0.5) / 512)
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
    starter = "In the Shop for 200 Marks.", rare = "Found in crates.", legendary = "A rare find in crates.",
    festival = "Comes with its holiday.", raid = "Earned by raiding with the guild.", recruit = "Earned by bringing new members to the guild.",
}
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
    local back = GuildOS.MarksPanel.mkBtn(r, "Back to My Toon", 170, 32, "dark", 14); back:SetPoint("TOPRIGHT", 0, -10); back:SetScript("OnClick", function() V:Hide() end)

    local c = panelBox(r, 0, 376); r.col = c
    local cp = icon(c, "i_paw", 20); cp:SetPoint("TOPLEFT", 23, -24)
    local ct = txt(c, 21, GOLD, "LEFT", true); ct:SetPoint("LEFT", cp, "RIGHT", 7, 0); ct:SetText("Collection")
    r.found = txt(c, 15, IVORY); r.found:SetPoint("TOPLEFT", 22, -54)
    r.foundBar = barOf(c, "ui_st_frame", "ui_st_fill", 333, 14, 4); r.foundBar:SetPoint("TOPLEFT", 21, -75)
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
        b:SetScript("OnClick", function() if b.id and P:Own(b.id) then V.sel = b.id; V.naming = nil; V:Paint() end end)
        b:SetScript("OnEnter", function()
            if not (b.id and GameTooltip) then return end
            local own, ty = P:Own(b.id), P.SPECIES[b.id][1]
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT"); GameTooltip:SetText(own and P:Called(b.id) or P.NameOf(b.id, 1), 1, 0.84, 0.47)
            GameTooltip:AddLine(P.TYPE_NAME[ty] .. ", strong against " .. P.TYPE_NAME[P.BEATS[ty]], 1, 1, 1)
            if not own then GameTooltip:AddLine(HOW[P.SPECIES[b.id][7]] or "", 0.7, 0.9, 0.7, true) elseif own.f then GameTooltip:AddLine("Founder's pet", 1, 0.84, 0.47) end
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
    end
    r.rec = txt(s, 14, SOFT); r.rec:SetPoint("TOPLEFT", 22, -219)
    local mt = txt(s, 21, GOLD, "LEFT", true); mt:SetPoint("TOPLEFT", 22, -259); mt:SetText("Moves")
    r.mv = {}
    for i, d in ipairs({ { "i_claws", "Strike", "A quick, steady hit" }, { "i_heavy", "Heavy", "Hits hard, can miss" }, { "i_shield", "Guard", "Blocks half the damage" }, { "i_eye", "", "Special, ready every 3 turns" } }) do
        local o = CreateFrame("Frame", nil, s); o:SetSize(334, 40); o:SetPoint("TOPLEFT", 21, -293 - (i - 1) * 49); r.mv[i] = o
        o.sq = o:CreateTexture(nil, "BACKGROUND"); o.sq:SetSize(38, 38); o.sq:SetPoint("LEFT"); o.sq:SetColorTexture(0.05, 0.10, 0.17, 1)
        o.fr = o:CreateTexture(nil, "OVERLAY"); Item(o.fr, "ui_sq_plain", 40); o.fr:SetPoint("CENTER", o.sq)
        o.ic = icon(o, d[1], 26); o.ic:SetPoint("CENTER", o.sq)
        o.n = txt(o, 16, IVORY, "LEFT", true); o.n:SetPoint("TOPLEFT", 47, -1); o.n:SetText(d[2])
        o.d = txt(o, 13, SOFT); o.d:SetPoint("TOPLEFT", 47, -21); o.d:SetText(d[3])
    end

    r.b1 = button(r, "Practice Battle", 166, function() B:Practice() end); r.b1:SetPoint("TOPLEFT", 301, -572)
    r.b2 = button(r, "", 166, function() local d = P:DB(); d.pal = d.pal ~= V.sel and V.sel or nil; V:Paint(); GuildOS.PetPal:Refresh(); if d.pal then GuildOS.PetPal:Greet() end end); r.b2:SetPoint("LEFT", r.b1, "RIGHT", 10, 0)
    r.b3 = button(r, "", 166, function() V:Show_(V.sel) end); r.b3:SetPoint("LEFT", r.b2, "RIGHT", 10, 0)
    r.b4 = button(r, "Rename", 166, function() V:Rename() end); r.b4:SetPoint("LEFT", r.b3, "RIGHT", 10, 0)
    r:SetScript("OnUpdate", function(_, el) V:Tick(el) end)
    r:SetScript("OnHide", function() V:Release() end)
    r:SetScript("OnShow", function() V:Load() end)
end




P.SHOW_MAX = 4
function V:Show_(id)
    local d = P:DB()
    local l = type(d.show) == "table" and d.show or {}
    for i, k in ipairs(l) do if k == id then table.remove(l, i); d.show = l; self:Paint(); GuildOS.PetNews:Changed(); return end end
    if #l >= P.SHOW_MAX then say("Your showcase holds " .. P.SHOW_MAX .. " pets. Take one out first."); return end
    l[#l + 1] = id; d.show = l
    self:Paint(); GuildOS.PetNews:Changed()
end
local function inShow(id) for _, k in ipairs(P:DB().show or {}) do if k == id then return true end end return false end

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
function V:Paint()
    local r = self.r
    if not (r and r:IsShown()) then return end
    P:Sync()
    local d, n, all = P:DB(), 0, P:Listed()
    for _, id in ipairs(all) do if d.own[id] then n = n + 1 end end
    if not (self.sel and d.own[self.sel]) then self.sel = d.pal and d.own[d.pal] and d.pal or nil; for _, id in ipairs(all) do if not self.sel and d.own[id] then self.sel = id end end end
    self.pages = math.ceil(#all / PER); self.page = max(1, min(self.pages, self.page or 1))
    r.found:SetText(n .. " of " .. #all .. " found"); r.foundBar:Set(n / #all)
    r.pg:SetText(self.page .. " / " .. self.pages); r.pg:SetShown(self.pages > 1); r.prev:SetShown(self.pages > 1); r.next:SetShown(self.pages > 1); r.prev:SetAlpha(self.page > 1 and 1 or 0.35); r.next:SetAlpha(self.page < self.pages and 1 or 0.35)
    for i, b in ipairs(r.cells) do
        local id = all[(self.page - 1) * PER + i]
        b.id = id; b:SetShown(id ~= nil)
        if id then
            local own, sel, lg = d.own[id], id == self.sel, P.SPECIES[id][7] == "legendary"
            local lv = P:Level(id)
            V.Face(b.face, B.Sheet(id, lv), 92)
            if own then b.face:SetVertexColor(1, 1, 1); b.face:SetAlpha(1) else b.face:SetVertexColor(0, 0, 0); b.face:SetAlpha(0.55) end
            Item(b.frame, own and (sel and "ui_sq_gold" or lg and "ui_sq_legend" or "ui_sq_plain") or "ui_sq_lock", 108); b.frame:SetSize(102, 110)
            b.frame:SetAlpha(own and 1 or 0.6)
            b.back:SetColorTexture(lg and own and 0.16 or 0.05, 0.10, lg and own and 0.14 or 0.17, 1)
            b.glow:SetShown(own and (sel or lg) or false); b.glow:SetVertexColor(1, sel and 0.80 or 0.45, sel and 0.36 or 0.10); b.glow:SetAlpha(sel and 1 or 0.7)
            b.strip:SetShown(own ~= nil); b.lv:SetText(own and ("Lvl " .. lv) or ""); b.lock:SetShown(own == nil); b.rib:SetShown(sel); b.sel:SetShown(sel)
        end
    end
    local id = self.sel
    local own = id and d.own[id]
    for _, o in ipairs({ r.pet, r.shadow, r.xp, r.pen, r.b2, r.b3, r.b4 }) do o:SetShown(own ~= nil) end
    if not own then r.name:SetText("No pet yet"); r.name:Show(); r.kind:SetText("Your first one is free."); for _, e in ipairs(r.evo) do e:Hide(); if e.arr then e.arr:Hide() end end return end
    local lv, into, need = P.LevelOf(own.x)
    local sp, key = P.SPECIES[id], B.Sheet(id, lv)
    if self.key ~= key then self.key = key; r.pet:SetTexture(MEDIA .. "pet_" .. key) end
    r.name:SetText(P:Called(id)); r.name:SetShown(not (r.edit and r.edit:IsShown())); r.pen:SetShown(r.name:IsShown())
    r.kind:SetText((own.f and "Founder's " or "") .. P.NameOf(id, lv) .. ", Level " .. lv .. ", " .. P.TYPE_NAME[sp[1]])
    r.xp:Set(need > 0 and into / need or 1); r.xpT:SetText(need > 0 and (into .. " / " .. need .. " XP") or "Highest level")
    local forms, at = #sp[2], P.Stage(id, lv)
    local when = forms == 2 and { 1, P.EVOLVE[2] } or { 1, P.EVOLVE[1], P.EVOLVE[2] }
    for i, e in ipairs(r.evo) do
        e:SetShown(i <= forms); if e.arr then e.arr:SetShown(i <= forms) end
        if i <= forms then
            e:ClearAllPoints(); e:SetPoint("CENTER", r.mid, "TOPLEFT", 252 + (i - (forms + 1) / 2) * 141, -426)
            local got = i <= at
            V.Face(e.face, id .. i, e.round and 64 or 48); e.face:SetVertexColor(got and 1 or 0.22, got and 1 or 0.24, got and 1 or 0.30)
            Item(e.ring, i == at and "ui_ci_gold" or got and "ui_ci_plain" or "ui_ci_lock", i == at and 80 or 76)
            e.lock:SetShown(not got); e.t:SetText("Level " .. when[i]); e.tip = got and sp[2][i] or (sp[2][i] .. " at level " .. when[i])
            local c = got and IVORY or SOFT; e.t:SetTextColor(c[1], c[2], c[3])
        end
    end
    local q = P.Stats(id, lv)
    for i, v in ipairs({ q.hp, q.pow, q.grd, q.spd }) do r.stat[i]:Set(v / TOP[i]); r.stat[i].v:SetText(floor(v + 0.5)) end
    r.rec:SetText((own.w or 0) .. " wins, " .. (own.l or 0) .. " losses")
    r.mv[4].n:SetText(P.SPECIAL[id]); Item(r.mv[4].ic, "ui_" .. SPECIAL_ICON[sp[1]], 26)
    r.b2.label:SetText(d.pal == id and "Send Home" or "Set as Companion"); r.b3.label:SetText(inShow(id) and "Remove from Showcase" or "Add to Showcase")
end
function V:Tick(el)
    self.t = (self.t or 0) + el; self.acc = (self.acc or 0) + el
    if self.acc < 0.05 or not self.key then return end
    self.acc = 0
    local r, t = self.r, self.t
    local over = r.mid.IsMouseOver and r.mid:IsMouseOver() and r.pet.IsMouseOver and r.pet:IsMouseOver()
    B.Put(r.pet, r.mid, self.key, over and 3 or t % 3.6 < 0.14 and 2 or 1, 252, 296, 268 + 3 * sin(t * 2.6), false)
end
function V:Release()
    local r = self.r
    r.stage:SetTexture(nil); r.pet:SetTexture(nil); self.key = nil
    for _, b in ipairs(r.cells) do b.face:SetTexture(nil) end
    for _, e in ipairs(r.evo) do e.face:SetTexture(nil) end
    if r.edit then r.edit:Hide() end
end




function V:IsOpen() return self.r and self.r:IsShown() or false end
function V:Open(panel, L2)
    if GuildOS.PetStarter and GuildOS.PetStarter:Open(function() V:Open(panel, L2) end) then return end
    if not self.r then self:Build(panel) end
    self.L2, self.panel = L2, panel
    local r, W, H = self.r, (panel:GetWidth() or 0) - 24, (panel:GetHeight() or 0) - 20
    if W < 100 or H < 100 then W, H = DW, DH end
    local k = min(W / DW, H / DH)
    r:SetScale(k); r:ClearAllPoints(); r:SetPoint("CENTER", panel, "CENTER", 0, 0)
    for _, c in ipairs({ L2.hero, L2.ready, L2.stand, L2.weekC, L2.guildC }) do c:Hide() end
    if L2.keep then L2.keep:Hide() end
    if self.strip then self.strip:Hide() end
    r:Show(); self:Load()
end
function V:Load()
    local r = self.r
    r.stage:SetTexture(MEDIA .. "pg_stage"); r.shadow:SetTexture(MEDIA .. "bits"); r.shadow:SetTexCoord(0.502, 0.748, 0.504, 0.996)
    self:Paint()
end
function V:Hide()
    if not self:IsOpen() then return end
    self.r:Hide(); self:Release()
    local L2 = self.L2
    for _, c in ipairs({ L2.hero, L2.ready, L2.stand, L2.weekC, L2.guildC }) do c:Show() end
    if GuildOS.MySpecs and GuildOS.MySpecs.ArtPaint then pcall(GuildOS.MySpecs.ArtPaint) end
end

function V:Go()
    GuildOS.UI:OpenWindow("mychar")
    if self.open and not self:IsOpen() then self.open() end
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
    s.b1 = btn(s, 140, 30, "ld_btn_gold", "My Pets", 15); s.b1:SetScript("OnClick", function() if V.open then V.open() end end)
    s.b2 = btn(s, 140, 30, "ld_btn_gold", "Battle", 15); s.b2:SetScript("OnClick", function() B:Practice() end)
    s.pal:SetScript("OnClick", function() V.wave = V.st; if V.open and IsShiftKeyDown and IsShiftKeyDown() then V.open() end end)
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
    for _, id in ipairs(type(d.show) == "table" and d.show or {}) do if d.own[id] then l[#l + 1] = id end end
    local id = l[1] or (d.pal and d.own[d.pal] and d.pal) or nil
    if not id then for _, k in ipairs(P.ORDER) do if d.own[k] then id = k break end end end
    s.pal:SetShown(id ~= nil); s.bar:SetShown(id ~= nil)
    s.hint:SetText(not id and "Your first pet is free. Click My Pets!" or #l == 0 and "Add pets from My Pets" or #l .. " of " .. P.SHOW_MAX .. " shown")
    for i, b in ipairs(s.cells) do
        local k = l[i + 1]
        b.id = k; b:SetShown(k ~= nil and i <= (s.fit or 0))
        if k then local lv = P:Level(k); V.Face(b.face, B.Sheet(k, lv), 56); Item(b.frame, P.SPECIES[k][7] == "legendary" and "ui_sq_legend" or "ui_sq_plain", 68); b.lv:SetText("Lvl " .. lv) end
    end
    if not id then s.name:SetText(""); s.kind:SetText(""); s.rec:SetText(""); s.key = nil; s.tex:SetTexture(nil); return end
    local o = d.own[id]
    local lv, into, need = P.LevelOf(o.x)
    s.key = B.Sheet(id, lv); s.tex:SetTexture(MEDIA .. "pet_" .. s.key)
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
