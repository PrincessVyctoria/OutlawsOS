-- UI/PetSkills.lua: the choices behind a pet battle. On My Pets: which of its two specials a pet uses, and its perk. In the
-- battle window: the charge of the Ultimate, burn, dizzy and chill, what a move can do, the warning when the other pet's special is
-- ready, giving up and the do-not-disturb switch. The rules themselves are in Modules/Pets.lua.
local GuildOS = _G.GuildOS
local P, B, V = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage
if not (P and B and P.RULES) then return end
local K = {}
GuildOS.PetSkills = K

local IVORY, GOLD, SOFT, RED = { 0.93, 0.90, 0.83 }, { 1.00, 0.84, 0.47 }, { 0.70, 0.68, 0.62 }, { 0.95, 0.55, 0.45 }
local floor, max, min = math.floor, math.max, math.min
local function settings() return GuildOS.db and GuildOS.db.settings or {} end
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function button(p, text, w, h, style, size) return GuildOS.MarksPanel.mkBtn(p, text, w, h, style or "dark", size or 12) end
local function say(t) if GuildOS.Print then GuildOS:Print(t) end end
local function clock() return GetTime and GetTime() or 0 end

----------------------------------------------------------------------
-- In battle
----------------------------------------------------------------------
-- "Hits for 12 to 18. 25% chance to miss."
function B:RangeText(move)
    local s = self.s
    if not (s and s.b and s.phase == "fight") then return "" end
    local c = P.Combo(s.b[s.me], move)
    local lo, hi, miss = P.Range(s.b, s.me, move)
    if not lo then return "" end
    return "\n|cffffd678Hits for " .. lo .. " to " .. hi .. (miss > 0 and (", " .. floor(miss * 100 + 0.5) .. "% chance to miss") or "") .. ".|r" .. (c and ("\n|cffbfefff" .. c[1] .. " combo! " .. c[5] .. "|r") or "")
end

local STATE, STATE_TIP = {}, {}
for i, k in ipairs(P.STATES) do STATE[i], STATE_TIP[k[1]] = k[1], { k[2], k[3] } end
local function hud(f)
    for w, o in pairs(f.side) do
        local right, p = w == "R", o.plate
        local bg = p:CreateTexture(nil, "ARTWORK"); bg:SetSize(280, 7); bg:SetPoint("TOP", p, "BOTTOM", 0, 0); bg:SetColorTexture(0.05, 0.08, 0.15, 0.94)
        p.ch = p:CreateTexture(nil, "ARTWORK", nil, 1); p.ch:SetHeight(5); p.ch:SetPoint(right and "RIGHT" or "LEFT", bg, right and -1 or 1, 0); p.ch:Hide()
        p.mark:ClearAllPoints(); p.mark:SetPoint(right and "TOPRIGHT" or "TOPLEFT", p, right and "BOTTOMRIGHT" or "BOTTOMLEFT", right and -4 or 4, -12)
        p.st = {}
        for i, k in ipairs(STATE) do
            local b = CreateFrame("Frame", nil, p); p.st[k] = b
            b:SetSize(30, 30); b:EnableMouse(true); b:Hide(); b.i = i
            b.tex = b:CreateTexture(nil, "OVERLAY"); b.tex:SetPoint("CENTER")
            b.n = txt(b, 13, IVORY); b.n:SetPoint("BOTTOMRIGHT", 3, -3)
            b:SetScript("OnEnter", function() if GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); GameTooltip:SetText(STATE_TIP[k][1], 1, 0.84, 0.47); GameTooltip:AddLine(STATE_TIP[k][2], 1, 1, 1, true); GameTooltip:AddLine("The number is how many turns are left.", 0.7, 0.7, 0.65); GameTooltip:Show() end end)
            b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        end
        p.perk = CreateFrame("Frame", nil, p); p.perk:SetSize(24, 24); p.perk:SetPoint(right and "TOPLEFT" or "TOPRIGHT", right and 8 or -8, -5); p.perk:EnableMouse(true); p.perk:Hide()
        p.perk.tex = p.perk:CreateTexture(nil, "OVERLAY"); p.perk.tex:SetPoint("CENTER")
        p.perk:SetScript("OnEnter", function() local k = P.PERK_BY[p.perk.k or ""]; if k and GameTooltip then GameTooltip:SetOwner(p.perk, "ANCHOR_BOTTOM"); GameTooltip:SetText(k[2], 1, 0.84, 0.47); GameTooltip:AddLine(k[3], 1, 1, 1); GameTooltip:Show() end end)
        p.perk:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    f.hint = txt(f.hud, 15, RED, "RIGHT"); f.hint:SetPoint("TOPRIGHT", f.side.R.plate, "BOTTOMRIGHT", -4, -46); f.hint:SetWidth(270); f.hint:Hide()
    for _, m in ipairs(P.MOVES) do
        local b = f.moves[m]
        b.combo = b:CreateTexture(nil, "OVERLAY"); b.combo:SetPoint("CENTER", b, "TOPRIGHT", -12, -4); b.combo:Hide()
    end
    f.give = button(f.hud, "Give up", 80, 24); f.give:SetPoint("LEFT", f.bLog, "RIGHT", 6, 0)
    f.give:SetScript("OnClick", function() B:GiveUp() end)
    f.dnd = CreateFrame("Button", nil, f.hud); f.dnd:SetSize(28, 28); f.dnd:SetPoint("RIGHT", f.mute, "LEFT", -8, 0)
    f.dnd.tex = f.dnd:CreateTexture(nil, "ARTWORK"); f.dnd.tex:SetPoint("CENTER"); B.Item(f.dnd.tex, "status_dnd", 28)
    local function tip()
        local off = settings().petNoInvites
        f.dnd.tex:SetDesaturated(not off); f.dnd.tex:SetAlpha(off and 1 or 0.55)
        if f.dnd.over and GameTooltip then GameTooltip:SetOwner(f.dnd, "ANCHOR_TOP"); GameTooltip:SetText(off and "Do not disturb: on" or "Do not disturb: off", 1, 0.84, 0.47); GameTooltip:AddLine(off and "Nobody can invite you to a pet battle. Click to allow it again." or "Click to stop getting pet battle invites.", 1, 1, 1, true); GameTooltip:Show() end
    end
    f.dnd.Look = tip
    f.dnd:SetScript("OnClick", function() local st = settings(); st.petNoInvites = not st.petNoInvites or nil; tip() end)
    f.dnd:SetScript("OnEnter", function() f.dnd.over = true; tip() end)
    f.dnd:SetScript("OnLeave", function() f.dnd.over = nil; if GameTooltip then GameTooltip:Hide() end end)
    -- the rest of the team, under the health bars: click one of yours to swap
    for w, o in pairs(f.side) do
        o.bench = {}
        for i = 1, 3 do
            local b = CreateFrame("Button", nil, f.hud); o.bench[i] = b
            b:SetSize(40, 46); b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetSize(40, 40); b.edge:SetPoint("TOP")
            b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.bg:SetPoint("TOPLEFT", 1, -1); b.bg:SetSize(38, 38); b.bg:SetColorTexture(0.05, 0.08, 0.15, 1)
            b.face = b:CreateTexture(nil, "ARTWORK"); b.face:SetPoint("BOTTOM", b.bg, "BOTTOM", 0, 1)
            b.hp = b:CreateTexture(nil, "ARTWORK"); b.hp:SetPoint("BOTTOMLEFT"); b.hp:SetHeight(4)
            b:SetScript("OnClick", function() if w == "L" then B:Choose("to" .. i) end end)
            b:SetScript("OnEnter", function()
                local s = B.s
                local d = s and (w == "L" and s.mineT or s.hisT)
                if d and d[i] and GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); GameTooltip:SetText(d[i].name, 1, 0.84, 0.47); GameTooltip:AddLine(P.TYPE_NAME[P.SPECIES[d[i].id][1]] .. ", level " .. d[i].lv, 1, 1, 1); if b.can then GameTooltip:AddLine("Click to swap. It takes your turn.", 0.6, 0.9, 0.6) end GameTooltip:Show() end
            end)
            b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
            b:Hide()
        end
    end
    -- one item a battle
    f.item = button(f, "Item", 92, 26, "dark", 13); f.item.pad = 30; f.item.Look(); local bag = f.item:CreateTexture(nil, "OVERLAY"); bag:SetPoint("CENTER", f.item, "LEFT", 22, 1); B.Item(bag, "bag_satchel", 24); f.item:SetPoint("BOTTOMLEFT", 16, 72)
    f.item:SetScript("OnClick", function() f.bag = not f.bag; B:PaintHud() end)
    f.goods = {}
    for i, k in ipairs(P.ITEMS) do
        local b = button(f.hud, k[2], 152, 36, "gold", 13); f.goods[i] = b; b.pad = 38; b.Look()
        b.pic = b:CreateTexture(nil, "OVERLAY"); b.pic:SetPoint("CENTER", b, "LEFT", 24, 0); B.Item(b.pic, "bag_" .. k[1], 30); b:SetFrameLevel(f.hud:GetFrameLevel() + 8); b.key = k[1]
        b:SetScript("OnClick", function() f.bag = nil; B:Choose(k[1]); B:PaintHud() end)
        b:SetScript("OnEnter", function() b.over = true; b.Look(); if GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:SetText(k[2], 1, 0.84, 0.47); GameTooltip:AddLine(k[3] .. " Takes your turn.", 1, 1, 1, true); if k.price then GameTooltip:AddLine("In your bag: " .. P:Stock(k[1]), 0.62, 0.92, 0.62) end; GameTooltip:Show() end end)
    end
    f.more = button(f.hud, "Buy items", 152, 36, "dark", 13); f.more:SetFrameLevel(f.hud:GetFrameLevel() + 8)
    f.more.pad = 38; f.more.Look(); local sack = f.more:CreateTexture(nil, "OVERLAY"); sack:SetPoint("CENTER", f.more, "LEFT", 24, 0); B.Item(sack, "bag_satchel", 30)
    f.more:SetScript("OnClick", function() if GuildOS.PetItems then GuildOS.PetItems:Open() end end)
    f.eyes = txt(f.hud, 13, IVORY); f.eyes:SetPoint("TOP", 0, -48)
    f.hudDone = true
end

local function place(p, right)
    local x = p.mark:IsShown() and p.mark.item and 42 or 4
    for _, k in ipairs(STATE) do
        local b = p.st[k]
        if b:IsShown() then b:ClearAllPoints(); b:SetPoint(right and "TOPRIGHT" or "TOPLEFT", p, right and "BOTTOMRIGHT" or "BOTTOMLEFT", right and -x or x, -13); x = x + 35 end
    end
end
-- The state of both pets as the last finished turn left them.
function B:States()
    local f, s = self.f, self.s
    if not (f and s and s.b) then return end
    if not f.hudDone then hud(f) end
    for w, side in pairs({ L = s.me, R = s.me == "a" and "b" or "a" }) do
        local p, d = f.side[w].plate, B.Seen(s, side)
        local k = min(1, d.charge / 100)
        p.ch:SetShown(k > 0); p.ch:SetWidth(max(1, 278 * k))
        if k >= 1 then p.ch:SetColorTexture(1, 0.80, 0.25, 1) else p.ch:SetColorTexture(0.55, 0.45, 0.85, 1) end
        for _, n in ipairs(STATE) do
            local b = p.st[n]
            b:SetShown(d[n] > 0)
            if d[n] > 0 then B.Item(b.tex, "status_" .. n, 30); b.n:SetText(d[n]) end
        end
        p.perk.k = d.perk; p.perk:SetShown(d.perk ~= nil); B.Item(p.perk.tex, d.perk and "perks_" .. d.perk or nil, 24)
        place(p, w == "R")
    end
    self:PaintHud()
end
-- Something just landed: shown at once, not at the end of the turn.
function B:Gets(side, what)
    local f, s = self.f, self.s
    local w = side == s.me and "L" or "R"
    local b = f.side[w].plate.st[what]
    B.Item(b.tex, "status_" .. what, 30); b.n:SetText(s.b[side][what] > 0 and s.b[side][what] or 1); b:Show()
    place(f.side[w].plate, w == "R")
end
function B:PaintHud()
    local f, s = self.f, self.s
    if not (f and s) then return end
    if not f.hudDone then hud(f) end
    local fight = s.phase == "fight" and s.b and not s.evo
    local ready = fight and not s.busy
    f.dnd.Look()
    local free = ready and not s.watch and not s.wait
    local can = free and P.CanUse(s.b, s.me, "snack")
    f.item:SetShown(fight and not s.watch and not s.b.noItems or false); f.item.on = can or false; f.item.Look()
    if not can then f.bag = nil end
    f.bEmo:SetShown(s.b ~= nil and not s.evo and not f.bag)      -- the open bag lies where the emote button is
    -- the bag: the free ones, what was bought, and the way to the shop; five in a row, the next rows above the Item button
    local at = 0
    local function put(b, on)
        b:SetShown(on)
        if on then local row = floor(at / 5); b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 12 + (at % 5) * 156, row == 0 and 38 or 66 + row * 40); at = at + 1 end
    end
    for _, b in ipairs(f.goods) do
        local it = P.ITEM_BY[b.key]
        local n = it.price and P:Stock(b.key) or 1
        put(b, f.bag and can and n > 0 and P.CanUse(s.b, s.me, b.key) or false)
        if b:IsShown() then b.label:SetText(it[2] .. (it.price and " x" .. n or "")) end
    end
    put(f.more, f.bag and can and not s.b.plain or false)
    local n = 0; for _ in pairs(s.eyes or {}) do n = n + 1 end
    f.eyes:SetText(fight and n > 0 and (n == 1 and "1 guildmate is watching" or n .. " guildmates are watching") or "")
    for w, o in pairs(f.side) do
        local side = w == "L" and s.me or (s.me == "a" and "b" or "a")
        local team, specs, at = fight and s.b.team and s.b.team[side], w == "L" and s.mineT or s.hisT, 0
        for i, b in ipairs(o.bench) do
            local d = team and team[i]
            local out = d and i ~= s.vis[side]
            b:SetShown(out or false)
            if out then
                b:ClearAllPoints(); b:SetPoint(w == "L" and "TOPLEFT" or "TOPRIGHT", o.plate, w == "L" and "BOTTOMLEFT" or "BOTTOMRIGHT", (w == "L" and 1 or -1) * (4 + at * 46), -64); at = at + 1
                V.Face(b.face, B.Sheet(specs[i].id, specs[i].lv, specs[i].f), 36)
                local dead = d.hp <= 0
                b.can = w == "L" and free and P.CanUse(s.b, s.me, "to" .. i)
                b.face:SetDesaturated(dead); b:SetAlpha(dead and 0.45 or 1); b.edge:SetColorTexture(b.can and 0.45 or 0.55, b.can and 0.85 or 0.45, b.can and 0.5 or 0.28, 1)
                b.hp:SetShown(not dead); b.hp:SetWidth(max(1, 40 * d.hp / d.max)); b.hp:SetColorTexture(0.38, 0.70, 0.42, 1)
            end
        end
    end
    local text
    if ready and not s.watch and not settings().petNoHint then
        local foe = s.me == "a" and "b" or "a"
        if P.CanUse(s.b, foe, "ultimate") then text = "Their Ultimate is ready!" elseif P.CanUse(s.b, foe, "special") then text = P.SpecialOf(s.his.id, s.his.alt) .. " is ready" end
    end
    f.hint:SetShown(text ~= nil); if text then f.hint:SetText(text) end
    for _, m in ipairs(P.MOVES) do
        local on = ready and not s.wait and P.CanUse(s.b, s.me, m) and P.Combo(s.b[s.me], m) and true or false
        f.moves[m].combo:SetShown(on); B.Item(f.moves[m].combo, on and "status_combo" or nil, 28)
    end
    f.give:SetShown(fight and not s.watch and not (s.mode and (s.mode.limit or s.mode.kind == "daily")) and true or false)
    if fight then
        local sure = s.giving and clock() - s.giving < 5
        f.give.on = s.b.turn > P.GIVE_AT; f.give.label:SetText(sure and "Sure?" or "Give up"); f.give.Look()
        f.give.tipText = nil
    end
    if not s.b then for _, o in pairs(f.side) do for _, n in ipairs(STATE) do o.plate.st[n]:Hide() end end end
end
P.GIVE_AT = 3
function B:GiveUp()
    local s = self.s
    if not (s and s.phase == "fight" and s.b) then return end
    if s.b.turn <= P.GIVE_AT then self.f.status:SetText("You can give up after turn " .. P.GIVE_AT .. "."); return end
    if not (s.giving and clock() - s.giving < 5) then
        s.giving = clock(); self:PaintHud()
        self.f.status:SetText("Give up? They win, and your pet still learns a little.")
        GuildOS.Compat.After(5.1, function() if B.s == s and s.phase == "fight" then B:PaintHud() end end)
        return
    end
    self:Tell("S|" .. s.id)
    s.gave, s.left = true, true
    s.b.over, s.b.winner = true, s.me == "a" and "b" or "a"
    s.q, s.e = {}, nil
    self:Finish()
end

----------------------------------------------------------------------
-- On My Pets
----------------------------------------------------------------------
if not V then return end
local W0 = 344
function K:Build(side)
    local f = CreateFrame("Frame", nil, side); self.f = f
    f:SetAllPoints(); f:SetFrameLevel(side:GetFrameLevel() + 8); f:EnableMouse(true); f:Hide()
    local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetPoint("TOPLEFT", 6, -6); bg:SetPoint("BOTTOMRIGHT", -6, 6); bg:SetColorTexture(0.03, 0.06, 0.11, 1)
    local t = txt(f, 21, GOLD, "LEFT"); t:SetPoint("TOPLEFT", 20, -16); t:SetText("Moves & Perk")
    local function cell(w, h)
        local c = CreateFrame("Button", nil, f); c:SetSize(w, h)
        c.edge = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.edge:SetAllPoints()
        c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.bg:SetPoint("TOPLEFT", 2, -2); c.bg:SetPoint("BOTTOMRIGHT", -2, 2); c.bg:SetColorTexture(0.08, 0.12, 0.20, 1)
        c.n = txt(c, 15, IVORY, "LEFT"); c.t = GuildOS.MarksPanel.txt(c, 12, SOFT, "LEFT")
        c.t:SetWordWrap(true); c.t:SetJustifyV("TOP")
        return c
    end
    local h1 = txt(f, 15, SOFT, "LEFT"); h1:SetPoint("TOPLEFT", 20, -46); h1:SetText("Special move")
    f.sp = {}
    for i = 1, 2 do
        local c = cell(W0, 58); f.sp[i] = c; c:SetPoint("TOPLEFT", 18, -66 - (i - 1) * 62)
        c.n:SetPoint("TOPLEFT", 12, -7); c.n:SetWidth(W0 - 24); c.t:SetPoint("TOPLEFT", 12, -26); c.t:SetWidth(W0 - 24)
        c:SetScript("OnClick", function() K:Pick("sp", i) end)
    end
    local h2 = txt(f, 15, SOFT, "LEFT"); h2:SetPoint("TOPLEFT", 20, -194); h2:SetText("Perk"); f.h2 = h2
    f.pk = {}
    for i, k in ipairs(P.PERKS) do
        local c = cell(168, 54); f.pk[i] = c; c:SetPoint("TOPLEFT", 18 + ((i - 1) % 2) * 176, -214 - floor((i - 1) / 2) * 58)
        c.ic = c:CreateTexture(nil, "ARTWORK"); c.ic:SetPoint("LEFT", 7, 0)
        c.n:SetPoint("TOPLEFT", 48, -5); c.n:SetWidth(116); c.t:SetPoint("TOPLEFT", 48, -22); c.t:SetWidth(116); c.n:SetText(k[2]); c.t:SetText(k[4] or k[3])
        c:SetScript("OnClick", function() K:Pick("pk", k[1]) end)
    end
    f.info = GuildOS.MarksPanel.txt(f, 13, SOFT, "LEFT"); f.info:SetPoint("BOTTOMLEFT", 20, 22); f.info:SetWidth(220); f.info:SetWordWrap(true)
    f.done = button(f, "Done", 100, 34, "dark", 14); f.done:SetPoint("BOTTOMRIGHT", -20, 16); f.done:SetScript("OnClick", function() K:Hide() end)
end
function K:Open()
    local r = V.r
    if not (r and V.sel and P:Own(V.sel)) then return end
    if not self.f then self:Build(r.side) end
    if self.f:IsShown() then self:Hide(); return end
    if GuildOS.PetWardrobe then GuildOS.PetWardrobe:Hide() end
    self.f:Show(); self:Paint()
end
function K:Hide()
    if not (self.f and self.f:IsShown()) then return end
    self.f:Hide()
    for _, c in ipairs(self.f.pk) do B.Item(c.ic, nil) end
end
function K:Pick(what, v)
    local id = V.sel
    local o = id and P:Own(id)
    if not o then return end
    local lv = P:Level(id)
    if what == "sp" then
        if v == 2 and lv < P.ALT_AT then return end
        o.sp = v == 2 and 2 or nil
    else
        if lv < P.PERK_AT then return end
        o.pk = o.pk ~= v and v or nil
    end
    V:Paint()
end
local function mark(c, on, open)
    local e = on and { 0.40, 0.85, 0.45 } or { 0.30, 0.36, 0.48 }
    c.edge:SetColorTexture(e[1], e[2], e[3], 1); c:SetAlpha(open and 1 or 0.45)
end
function K:Paint()
    local f, id = self.f, V.sel
    local o = id and P:Own(id)
    if not (f and f:IsShown() and o) then return end
    local lv, fit = P:Level(id), P:Fit(id)
    for i, c in ipairs(f.sp) do
        local open = i == 1 or lv >= P.ALT_AT
        c.n:SetText(P.SpecialOf(id, i == 2) .. (open and "" or "  (level " .. P.ALT_AT .. ")")); c.t:SetText(P.SpecialTip(id, i == 2))
        mark(c, (i == 2) == (fit.alt or false), open)
    end
    local open = lv >= P.PERK_AT
    f.h2:SetText(open and "Perk" or "Perk (from level " .. P.PERK_AT .. ")")
    for i, k in ipairs(P.PERKS) do B.Item(f.pk[i].ic, "perks_" .. k[1], 34); mark(f.pk[i], fit.perk == k[1], open) end
    f.info:SetText("Free to change between battles.")
end
