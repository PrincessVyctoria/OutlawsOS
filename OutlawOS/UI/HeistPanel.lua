----------------------------------------------------------------------
-- OutlawOS - the Great Heist's page (Jan 4 to 18, 2027): The Vault, My Jobs, Crews, The Big Score, Loot. The rules are in
-- Modules/Heist.lua, the mini-games and the pictures in UI/HeistGames.lua. 1344 x 756, the painted pages' own size, scaled to the window like the others.
----------------------------------------------------------------------
local GuildOS = _G.GuildOS
local KU, H, G = GuildOS.FestKitUI, GuildOS.Heist, GuildOS.HeistGames
if not (KU and H and G) then return end
local Panel = {}
GuildOS.HeistPanel = Panel

local txt, at, fill, edge = KU.txt, KU.at, KU.fill, KU.edge
local CREAM, GOLD, DIM, GREEN = KU.CREAM, KU.GOLD, KU.DIM, KU.GREEN
local ICE, RED = { 0.62, 0.85, 1 }, { 1, 0.5, 0.4 }
local floor, max, min, sin, random = math.floor, math.max, math.min, math.sin, math.random
local W_, H_, AW, AH = 1344, 756, 1288, 566
local TAN, INK, NAR, UI_ = G.TAN, { 0.20, 0.13, 0.05 }, G.Narrow, G.UI
local function button(p, text, w, h, go, style, size) local b = GuildOS.MarksPanel.mkBtn(p, text, w, h, style or "gold", size or 15); b:SetScript("OnClick", go); return b end
local function color(f, c) f:SetTextColor(c[1], c[2], c[3]) end
local function box(p, x, y, w, h, a)
    local f = CreateFrame("Frame", nil, p); f:SetSize(w, h); at(f, p, x, y); edge(f, 0.55, 0.43, 0.27, 1)
    local b = fill(f, 0.045, 0.075, 0.125, a or 0.94, "BORDER", 1); b:SetAllPoints()
    return f
end
-- A bar: bar:Set(0 to 1, how it is to look). It slides there.
local function meter(p, x, y, w, h)
    local f = CreateFrame("Frame", nil, p); f:SetSize(w, h); at(f, p, x, y); edge(f, 0.62, 0.48, 0.26, 1)
    local b = fill(f, 0.03, 0.045, 0.09, 1, "BORDER", 1); b:SetAllPoints()
    f.t = fill(f, 0.98, 0.78, 0.30, 1, "ARTWORK", 1); f.t:SetPoint("TOPLEFT"); f.t:SetHeight(h)
    f.hi = fill(f, 1, 1, 1, 0.22, "ARTWORK", 2); f.hi:SetPoint("TOPLEFT", f.t, "TOPLEFT", 0, -1); f.hi:SetPoint("TOPRIGHT", f.t, "TOPRIGHT", 0, -1); f.hi:SetHeight(max(1, h * 0.3))
    f.tip = KU.glow(f, h * 3.2, 1, 0.85, 0.5, 0.8, "ARTWORK", 3); f.tip:SetPoint("CENTER", f.t, "RIGHT")
    f.now, f.to = 0, 0
    local function put(u) f.t:SetWidth(max(1, w * u)); f.t:SetAlpha(u > 0.002 and 1 or 0); f.hi:SetAlpha(u > 0.002 and 1 or 0) end
    function f:Set(u, c) self.to = max(0, min(1, u)); if c then self.t:SetVertexColor(c[1], c[2], c[3]) end if not self.set then self.set = true; self.now = self.to end put(self.now) end
    G.Live(f, function(t, el) f.now = f.now + (f.to - f.now) * min(1, el * 4); put(f.now); f.tip:SetAlpha(f.now > 0.01 and f.now < 0.995 and 0.55 + 0.25 * sin(t * 4) or 0) end)
    return f
end
local function pic(p, key, size, layer, sub) local t = p:CreateTexture(nil, layer or "ARTWORK", nil, sub or 1); G.Fit(t, key, size); return t end
local function classed(k) local _, c = H:NameOf(k); return "|cff" .. KU.classHex(c) .. H:Called(k) .. "|r" end
local function thousands(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
local ui

function Panel:Say(t, bad) if ui then ui.msg:SetText(t or ""); color(ui.msg, bad and RED or GREEN); ui.msgAt = GetTime and GetTime() or 0; ui.toast:SetShown((t or "") ~= ""); ui.toast:SetWidth(min(900, 60 + 8 * #(t or ""))) end end
local function did(ok, t) Panel:Say(t, not ok); Panel:Refresh() return ok end

-- A button that is painted on the page already, or one of the cut out ones (key): it lights up under the mouse.
local function spot(p, x, y, w, h, go, key, text, size)
    local b = CreateFrame("Button", nil, p); b:SetSize(w, h); at(b, p, x, y)
    if key then b.t = b:CreateTexture(nil, "ARTWORK", nil, 1); b.t:SetAllPoints(); G.Pic(b.t, key) end
    b.hl = KU.glow(b, 10, 1, 0.82, 0.4, 0.34, "HIGHLIGHT"); b.hl:SetPoint("TOPLEFT", -w * 0.12, h * 0.25); b.hl:SetPoint("BOTTOMRIGHT", w * 0.12, -h * 0.25)
    if text then
        b.label = txt(b, size or 18, "serifBold", INK, "CENTER", true); b.label:SetPoint("CENTER", 0, 1); b.label:SetText(text)
        b:SetScript("OnMouseDown", function() b.label:SetPoint("CENTER", 0, -1) end); b:SetScript("OnMouseUp", function() b.label:SetPoint("CENTER", 0, 1) end)
    end
    b:SetScript("OnClick", go)
    function b:On(on) self.on = on; if on then self:Enable() else self:Disable() end if self.t then self.t:SetDesaturated(not on); self.t:SetAlpha(on and 1 or 0.6) end if self.label then self.label:SetAlpha(on and 1 or 0.7) end end
    return b
end
local function tip(f, go)
    f:SetScript("OnEnter", function() local a, b, c = go(); if not a then return end GameTooltip:SetOwner(f, "ANCHOR_RIGHT"); GameTooltip:ClearLines(); GameTooltip:AddLine(a, 1, 0.82, 0.36); if b then GameTooltip:AddLine(b, 1, 1, 1, true) end if c then GameTooltip:AddLine(c, 0.62, 0.85, 1, true) end GameTooltip:Show() end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function up(t) return (t or ""):upper() end
local FACE = { 1, 3, 4, 2 }      -- whose picture goes with which role: the elf, the hooded one, the fighter, the dwarf
local ICO = { "i_lock", "i_look", "i_muscle", "i_drive" }
local SPAN = H.dates:gsub(" to ", " - ")

----------------------------------------------------------------------
-- The Vault
----------------------------------------------------------------------
local VIEW = {}
local SX, SY = 233, 176      -- where the corridor is on the page
local ARCH = { 85, 218, 366, 512, 659, 793 }      -- the middle of its six arches
local DOTS = { 317, 460, 603, 745, 887, 1029 }
-- A name on one line, a little smaller when it is long
local function snug(fs, size, wide)
    local file, _, flags = fs:GetFont()
    if not file then return end
    fs:SetFont(file, size, flags or "")
    local w = fs:GetStringWidth() or 0
    if w > wide then fs:SetFont(file, max(10, floor(size * wide / w * 10) / 10), flags or "") end
end
VIEW.vault = { label = "The Vault", page = "vault", head = "left", build = function(v)
    for _, q in ipairs({ { 279, 372, 190 }, { 367, 405, 110 }, { 517, 405, 110 }, { 672, 405, 110 }, { 826, 405, 110 }, { 976, 405, 110 }, { 1066, 372, 190 } }) do G.Torch(v, q[1], q[2], q[3]) end
    v.cards = {}
    for i, D in ipairs(H.DOORS) do
        local c = CreateFrame("Button", nil, v); c:SetSize(128, 184); at(c, v, SX + ARCH[i] - 64, 336); v.cards[i] = c
        c.glow = KU.glow(c, 280, 1, 0.72, 0.28, 0.6, "ARTWORK", 0); c.glow:SetPoint("CENTER", 0, -4)
        c.hl = KU.glow(c, 220, 0.55, 0.8, 1, 0.22, "HIGHLIGHT"); c.hl:SetPoint("CENTER", 0, -4)
        c.r = G.Reel(c, i == 6 and 190 or 204, "ARTWORK", 2); c.name_, c.last = "door" .. i, #G.REEL["door" .. i] - 4      -- its last picture, wide open (3.14.03: it read another number, and door 2 went shut again)
        c.foot = i == 6 and -15 or -11
        c.r:Set(c.name_, 1); c.r:Point("BOTTOM", 0, c.foot)
        c.flash = KU.glow(c, 330, 1, 0.9, 0.6, 1, "OVERLAY", 4); c.flash:SetPoint("CENTER", 0, -4); c.flash:SetAlpha(0)
        c:SetScript("OnClick", function() if c.isOpen and Panel.Open then Panel:Open("room", i) else Panel:Show("score") end end)
        tip(c, function() return "Door " .. i .. ": " .. D.name, "For everybody on the job: " .. D.gift .. ".", c.why end)
        G.Live(c, function(t, el)
            if c.u then      -- it opens: it shakes, the light comes through, and it swings
                c.u = c.u + el
                local u = c.u
                if u < 0 then return end
                local long = (c.last - 1) / 8
                if not c.s1 then c.s1 = true; G.Sound("heavy") end
                if u > long * 0.8 and not c.s2 then c.s2 = true; G.Sound("win"); v.coins:Go(v, SX + ARCH[i], 520) end
                c.r:Set(c.name_, 1 + u * 8)
                local sh = u < 0.5 and 4 or 0
                c.r:Point("BOTTOM", sh * sin(t * 61), c.foot + sh * 0.4 * sin(t * 47))
                c.glow:SetAlpha(min(1, u / long)); c.flash:SetAlpha(u < long and 0.6 * (u / long) ^ 3 or max(0, 0.6 - (u - long)))
                if u > long + 0.7 then c.u = nil end
            elseif c.isOpen then c.glow:SetAlpha(0.62 + 0.10 * sin(t * 1.7 + i) + 0.05 * sin(t * 7.3 + i * 2))
            elseif c.isNow then c.glow:SetAlpha(0.24 + 0.14 * sin(t * 2.4)) end
        end)
    end
    local top = CreateFrame("Frame", nil, v); top:SetAllPoints(); top:SetFrameLevel(v:GetFrameLevel() + 6); v.top = top
    G.Snow(top, SX, SY, 878, 478, 44); v.coins = G.Fountain(top, 260)
    -- under the doors: open, or how far along it is; then what is behind each
    v.open = {}
    for i = 1, 6 do local o = CreateFrame("Frame", nil, top); o:SetSize(83, 30); o:SetPoint("TOP", top, "TOPLEFT", DOTS[i], -520); local t = o:CreateTexture(nil, "ARTWORK"); t:SetAllPoints(); G.Pic(t, "open")
        local k = UI_(o, "tick", 8, 6, "ARTWORK", 2); k:SetSize(19, 16); local l = NAR(o, 16, { 0.75, 0.95, 0.70 }); at(l, o, 30, 7); l:SetText("OPEN"); v.open[i] = o end
    v.now = CreateFrame("Frame", nil, top); v.now:SetSize(190, 48)
    local nb = KU.glow(v.now, 10, 0, 0, 0, 0.9, "BACKGROUND", 1); nb:SetBlendMode("BLEND"); nb:SetPoint("TOPLEFT", -40, 22); nb:SetPoint("BOTTOMRIGHT", 40, -22)
    v.now.n = NAR(v.now, 17, CREAM, "CENTER"); v.now.n:SetWidth(190); at(v.now.n, v.now, 0, 0)
    v.now.fill = v.now:CreateTexture(nil, "ARTWORK", nil, 2); G.Pic(v.now.fill, "barfill"); v.now.fill:SetHeight(10); at(v.now.fill, v.now, 33, 23); v.now.bar = UI_(v.now, "barw", 27, 19, "ARTWORK", 1)
    v.now.t = NAR(v.now, 16, CREAM, "CENTER"); v.now.t:SetWidth(190); at(v.now.t, v.now, 0, 38)
    v.dot = {}
    for i, D in ipairs(H.DOORS) do
        local d = CreateFrame("Frame", nil, top); d:SetSize(80, 82); at(d, top, DOTS[i] - 40, 557); d:EnableMouse(true); d:SetFrameLevel(top:GetFrameLevel() + 2); v.dot[i] = d
        d.g = KU.glow(d, 150, 1, 0.75, 0.3, 0.6, "BACKGROUND", 1); d.g:SetPoint("CENTER")
        d.m = UI_(d, "med" .. i, 0, 0); d.lock = UI_(d, "padlock", 30, 0, "OVERLAY", 2)
        if i < 6 then
            d.l0 = fill(top, 0.24, 0.29, 0.38, 1, "ARTWORK", 1); d.l0:SetSize(72, 4); at(d.l0, top, DOTS[i] + 35, 597)
            d.l1 = fill(top, 1, 0.80, 0.36, 1, "ARTWORK", 2); d.l1:SetSize(72, 4); at(d.l1, top, DOTS[i] + 35, 597)
        end
        tip(d, function() return D.gift, "Behind door " .. i .. ", " .. D.name .. ".", d.got and "You have it." or v.cards[i].isOpen and "Collect it under The Big Score." or nil end)
        G.Live(d, function(t) if d.ready then d.g:SetAlpha(0.6 + 0.3 * sin(t * 3)) end end)
    end
    -- left: me
    v.role = {}; for i, k in ipairs({ "look", "muscle", "drive" }) do v.role[i + 1] = UI_(v, "role_" .. k, 96, 211) end
    v.name = txt(v, 22, "serifBold", TAN, "CENTER"); v.name:SetPoint("CENTER", v, "TOPLEFT", 133, -299)
    v.rg = KU.glow(v, 130, 0.6, 0.5, 1, 0.3, "ARTWORK", 3); v.rg:SetPoint("CENTER", v, "TOPLEFT", 134, -249); G.Live(v, function(t) v.rg:SetAlpha(0.16 + 0.12 * sin(t * 1.7)) end)
    v.rows = {}
    for i = 1, 3 do
        local b = CreateFrame("Button", nil, v); b:SetSize(184, 78); at(b, v, 44, 383 + (i - 1) * 83); v.rows[i] = b
        local hl = fill(b, 0.5, 0.7, 1, 0.10, "HIGHLIGHT"); hl:SetAllPoints()
        b.on, b.off = UI_(b, "chkon", 6, 3), UI_(b, "chkoff", 6, 3)
        b.t = NAR(b, 16, CREAM); b.t:SetWidth(148); b.t:SetWordWrap(true); at(b.t, b, 32, 6)
        b.n = NAR(b, 15, DIM); b.a, b.b = UI_(b, "coins", 31, 42), UI_(b, "tool", 65, 42)
        b:SetScript("OnClick", function() Panel:Show("jobs"); if i == 1 then Panel:PlayGame() end end)
        tip(b, function() return b.t:GetText(), "Worth " .. H.JOB_PTS .. " for the next door. It ticks itself.", i == 1 and "Click to play." or nil end)
    end
    v.help = NAR(v, 17, CREAM, "CENTER"); v.help:SetWidth(166); v.help:SetWordWrap(true); v.help:SetSpacing(4); at(v.help, v, 50, 394)
    spot(v, 50, 196, 166, 142, function() Panel:Show("jobs") end)
    -- right: my crew
    v.who = {}
    for i, y in ipairs({ 220, 325, 431, 537 }) do
        local w = CreateFrame("Button", nil, v); w:SetSize(172, 102); at(w, v, 1128, y); v.who[i] = w
        w.p = UI_(w, "who1", 0, 0); w.i = UI_(w, "i_lock", 129, 1, "ARTWORK", 2); w.i:SetSize(36, 36)
        local band = fill(w, 0.03, 0.05, 0.09, 0.86, "ARTWORK", 3); band:SetSize(152, 21); at(band, w, 6, 76)
        w.n = NAR(w, 16, CREAM, "CENTER"); w.n:SetWordWrap(false); w.n:SetPoint("CENTER", w, "TOPLEFT", 82, -87)
        w.r = NAR(w, 13, CREAM, "RIGHT", "OUTLINE"); w.r:SetPoint("TOPRIGHT", w, "TOPLEFT", 161, -40)
        w.ok = UI_(w, "tick", 8, 6, "OVERLAY", 2); w.g = KU.glow(w, 200, 0.4, 1, 0.5, 0.3, "BACKGROUND", 1); w.g:SetPoint("CENTER", -4, 0)
        local hl = KU.glow(w, 190, 1, 0.9, 0.6, 0.22, "HIGHLIGHT"); hl:SetPoint("CENTER", -4, 0)
        w:SetScript("OnClick", function() Panel:Show("crews") end); tip(w, function() return w.tip1, w.tip2 end)
        G.Live(w, function(t) w.g:SetAlpha(w.ready and 0.25 + 0.15 * sin(t * 2.5 + i) or 0) end)
    end
end, refresh = function(v)
    local day, t = H:Day(), H:Now()
    local sum, cur = H:Total(1, H.FINALE_DAY), H:DoorNow()
    local data = H:Data(); data.seen = data.seen or {}
    local wait = 0.4
    v.now:Hide()
    for i, c in ipairs(v.cards) do
        local D, open, part = H.DOORS[i], H:DoorOpen(i), 0
        c.isOpen, c.isNow = open, not open and i == cur
        if open and not data.seen[i] then data.seen[i] = true; c.u, c.s1, c.s2 = -wait, nil, nil; wait = wait + 0.9; c.r:Set(c.name_, 1) end
        if not c.u then c.r:Set(c.name_, open and c.last or 1) end
        local dim = open and 1 or c.isNow and 1 or 0.70
        c.r:Color(dim, dim, min(1, dim * 1.12)); if not open and not c.isNow then c.glow:SetAlpha(0) end
        v.open[i]:SetShown(open); c.why = open and "It's open. Click to look inside." or nil
        if open then part = 1
        elseif i == 6 then
            c.why = "The Big Score: " .. KU.serverDay(H, H.FINALE_DAY) .. ", " .. GuildOS:BothTimes(H.FINALE_AT)
            if c.isNow then v.now:Show(); v.now.n:SetText("The Big Score"); v.now.bar:Hide(); v.now.fill:Hide(); v.now.t:SetText(t < H.FINALE_AT and "in " .. KU.countdown(H.FINALE_AT - t) or "Happening now!") end
        elseif c.isNow then
            local from = i > 1 and H.DOORS[i - 1].goal or 0
            local have, need = max(0, min(sum, D.goal) - from), D.goal - from
            part = have / need
            v.now:Show(); v.now.bar:Show(); v.now.fill:SetShown(part > 0.01); v.now.n:SetText(D.name); v.now.fill:SetWidth(max(1, 122 * part)); v.now.t:SetText(thousands(have) .. " / " .. thousands(need))
            c.why = (day or 0) < D.from and "Opens on " .. KU.serverDay(H, D.from) .. " at the earliest." or "Blown open on " .. KU.serverDay(H, D.by) .. ", whatever happens."
        else c.why = "Shut tight." end
        if c.isNow then v.now:ClearAllPoints(); v.now:SetPoint("TOP", v.top, "TOPLEFT", DOTS[i], -508) end
        local d = v.dot[i]
        d.got = H:Got(i); d.ready = open and not d.got and H:MayCollect(i) and true or false
        d.m:SetDesaturated(not open and not c.isNow); local k = open and 1 or c.isNow and 1 or 0.72; d.m:SetVertexColor(k, k, min(1, k * 1.15)); d.lock:SetShown(not open and not c.isNow)
        if not d.ready then d.g:SetAlpha(c.isNow and 0.75 or open and 0.25 or 0) end
        if d.l1 then d.l1:SetWidth(max(1, 72 * (open and H:DoorOpen(i + 1) and 1 or open and i + 1 == cur and 1 or part * 0.9))); d.l1:SetShown(open or part > 0.02) end
    end
    local p = H:Mine()
    local js = p.r and H:Jobs() or {}
    for i, q in pairs(v.role) do q:SetShown(p.r == i) end
    v.name:SetText(p.r and H.ROLES[p.r].name or "Pick a role"); KU.font(v.name, p.r == 4 and 18 or 22, "serifBold")
    v.help:SetText(#js > 0 and "" or not p.r and "Pick a role and you're in. Each has its own three small jobs a day.\n\nThey tick themselves while you play." or H:Closed() and "The heist is over. Thank you!\n\nCollect your loot until Jan 25." or "The jobs start Jan 4.")
    for i, b in ipairs(v.rows) do
        local j = js[i]; b:SetShown(j ~= nil)
        if j then
            b.on:SetShown(j[5]); b.off:SetShown(not j[5]); b.t:SetText(j[3]); b.n:SetText(j[4] .. "/" .. j[2]); b.n:ClearAllPoints()
            if (b.t:GetStringHeight() or 0) > 24 then at(b.n, b, 106, 51) else at(b.n, b, 32, 24) end
        end
    end
    local c = H:MyCrew()
    for i, w in ipairs(v.who) do
        local k2 = c and c.who[i]
        local q = k2 and H:Data().p[k2]
        local ro = q and q.r
        G.Pic(w.p, "who" .. (ro and FACE[ro] or i)); w.p:SetDesaturated(not k2); w.p:SetVertexColor(k2 and 1 or 0.45, k2 and 1 or 0.48, k2 and 1 or 0.58)
        w.i:SetShown(ro ~= nil and ro ~= 3); if ro then G.Pic(w.i, ICO[ro]) end
        w.n:SetText(k2 and H:Called(k2) or "Open spot"); color(w.n, k2 and CREAM or { 0.66, 0.72, 0.82 }); snug(w.n, 16, 144); w.r:SetText(ro and ({ "Lockpick", "Lookout", "Muscle", "Driver" })[ro] or "")
        w.ready = k2 and day and H.JobCount(q.d[day]) > 0 or false; w.ok:SetShown(w.ready)
        w.tip1 = k2 and H:Called(k2) or c and c.name or "No crew yet"; w.tip2 = k2 and (ro and H.ROLES[ro].name .. ". " or "") .. (w.ready and "Ready today." or day and "No job yet today." or "") or "Click to see the crews."
    end
end }

----------------------------------------------------------------------
-- My Jobs: the four roles, then today's three and the mini-game
----------------------------------------------------------------------
VIEW.jobs = { label = "My Jobs", page = "plain", head = "jobs", build = function(v)
    v.pick = CreateFrame("Frame", nil, v); v.pick:SetAllPoints(); v.pick:SetFrameLevel(v:GetFrameLevel() + 20); v.pick:EnableMouse(true); G.Page(v.pick, "role")
    G.Snow(v.pick, 0, 0, W_, H_, 60); G.Torch(v.pick, 376, 326, 120); G.Torch(v.pick, 672, 326, 120); G.Torch(v.pick, 966, 326, 120)
    for i, x in ipairs({ 92, 390, 688, 985 }) do
        local c = CreateFrame("Button", nil, v.pick); c:SetSize(269, 474); at(c, v.pick, x, 229)
        c.lit = UI_(c, "lit", -24, -24, "ARTWORK", 2); c.lit:SetBlendMode("ADD"); c.lit:SetAlpha(0)
        c.sh = KU.glow(c, 300, 1, 0.9, 0.5, 0.5, "ARTWORK", 3); c.sh:SetPoint("CENTER", c, "TOP", 0, -137); c.sh:SetAlpha(0)
        c.mine = NAR(c, 19, { 0.72, 1, 0.66 }, "CENTER", "OUTLINE"); c.mine:SetWidth(200); at(c.mine, c, 34, 14)
        c:SetScript("OnEnter", function() c.over = true; G.Sound("turn") end); c:SetScript("OnLeave", function() c.over = nil end)
        G.Live(c, function(t, el) c.u = max(0, min(1, (c.u or 0) + (c.over and el or -el) * 5)); c.lit:SetAlpha(c.u * (0.92 + 0.08 * sin(t * 5))); c.sh:SetAlpha(c.u * (0.14 + 0.08 * sin(t * 3))) end)
        c:SetScript("OnClick", function()
            local ok, why = H:SetRole(i)
            if ok then v.change = nil; KU.Burst(ui, GOLD, x + 134, 366) end
            did(ok, ok and "Welcome to the job, " .. H.ROLES[i].name .. "!" or why)
        end)
        v.pick[i] = c
    end
    spot(v.pick, 992, 92, 236, 38, function() Panel:Open("quiz") end, "big", "NOT SURE? ASK ME", 16)
    spot(v.pick, 1248, 88, 46, 46, function() if H:Mine().r then v.change = nil; Panel:Refresh() else Panel:Show("vault") end end)
    -- the day
    local d = CreateFrame("Frame", nil, v); d:SetAllPoints(); v.day = d
    d.g = KU.glow(d, 360, 0.5, 0.7, 1, 0.3, "ARTWORK", 0); d.g:SetPoint("CENTER", d, "TOPLEFT", 220, -330)
    d.pic = pic(d, "lock", 220); d.pic:SetPoint("CENTER", d, "TOPLEFT", 220, -330)
    d.h = txt(d, 32, "serifBold", TAN, "CENTER"); d.h:SetWidth(300); at(d.h, d, 70, 456); d.s = NAR(d, 18, DIM, "CENTER"); d.s:SetWidth(280); d.s:SetWordWrap(true); d.s:SetSpacing(3); at(d.s, d, 80, 500)
    d.ch = spot(d, 134, 590, 172, 34, function() v.change = true; Panel:Refresh() end, "big", "CHANGE ROLE", 15)
    d.hh = txt(d, 24, "serifBold", TAN, "CENTER"); d.hh:SetWidth(540); at(d.hh, d, 390, 196); d.hh:SetText("DAILY JOBS")
    v.rows = {}
    for i = 1, 3 do
        local r = CreateFrame("Frame", nil, d); r:SetSize(540, 84); at(r, d, 390, 244 + (i - 1) * 96); v.rows[i] = r
        local b = r:CreateTexture(nil, "ARTWORK", nil, 1); b:SetAllPoints(); G.Pic(b, "crewrow")
        r.on, r.off = UI_(r, "tick", 22, 24, "ARTWORK", 2), UI_(r, "chkoff", 30, 30, "ARTWORK", 2)
        r.t = txt(r, 21, "serif", CREAM); r.t:SetWidth(330); r.t:SetWordWrap(true); at(r.t, r, 78, 16); r.n = NAR(r, 17, TAN); at(r.n, r, 78, 48)
        r.c = UI_(r, "coins", 440, 26, "ARTWORK", 2); r.p = NAR(r, 19, GOLD); at(r.p, r, 478, 33); r.p:SetText("+" .. H.JOB_PTS)
        if i > 1 then r.t:SetWidth(282); r.sw = spot(r, 364, 27, 66, 30, function() did(H:Swap(i)) end, "join", "SWAP", 14); tip(r.sw, function() return "Swap this job", "Get another one instead. Once a day." end) end
        r.fl = KU.glow(r, 10, 0.5, 1, 0.5, 0.18, "ARTWORK", 3); r.fl:SetPoint("TOPLEFT", -10, 10); r.fl:SetPoint("BOTTOMRIGHT", 10, -10); r.fl:SetAlpha(0)
    end
    v.play = spot(v.rows[1], 420, 22, 104, 42, function() Panel:PlayGame() end, "join", "PLAY", 20)
    d.x = NAR(d, 18, CREAM, "CENTER"); d.x:SetWidth(520); d.x:SetWordWrap(true); d.x:SetSpacing(4); at(d.x, d, 400, 548)
    d.cal = txt(d, 24, "serifBold", TAN, "CENTER"); d.cal:SetWidth(280); at(d.cal, d, 994, 196); d.cal:SetText("FIFTEEN DAYS")
    v.cells = {}
    for i = 1, H.DAYS do
        local c = CreateFrame("Frame", nil, d); c:SetSize(50, 50); at(c, d, 1003 + ((i - 1) % 5) * 53, 244 + floor((i - 1) / 5) * 56); v.cells[i] = c; edge(c, 0.45, 0.37, 0.25, 1, 1)
        c.b = fill(c, 0.07, 0.11, 0.18, 1, "BORDER", 1); c.b:SetAllPoints(); c.n = NAR(c, 17, DIM, "CENTER"); c.n:SetPoint("CENTER"); c.n:SetText(i); c.k = UI_(c, "tick", 5, 8, "OVERLAY", 2)
    end
    v.gift = {}
    for i, g in ipairs(H.DAY_GIFTS) do
        local r = CreateFrame("Frame", nil, d); r:SetSize(270, 62); at(r, d, 1000, 426 + (i - 1) * 70); v.gift[i] = r
        r.p = pic(r, ({ "key", "title", "penguin" })[i], 52); r.p:SetPoint("CENTER", r, "TOPLEFT", 28, -30)
        r.t = txt(r, 18, "serifBold", CREAM); at(r.t, r, 64, 6); r.t:SetText("Jobs on " .. g[1] .. " days"); r.g = NAR(r, 15, TAN); r.g:SetWidth(204); r.g:SetWordWrap(true); at(r.g, r, 64, 28); r.g:SetText(g[2]); r.need = g[1]
    end
    G.Live(d, function(t) d.g:SetAlpha(0.28 + 0.12 * sin(t * 1.6)) end)
    -- the game itself takes the whole page; it is made when it is first played
    function v.Game()
        if v.g then return v.g end
        v.g = G.New(v, true); at(v.g, v, 0, 0); v.g:SetFrameLevel(v:GetFrameLevel() + 30); v.g:Hide()
        v.g.onBack = function() v.g:Hide(); Panel:Refresh() end
        return v.g
    end
end, refresh = function(v)
    local p, day = H:Mine(), H:Day()
    local pick = not p.r or v.change
    v.pick:SetShown(pick); v.day:SetShown(not pick)
    for i = 1, 4 do v.pick[i].mine:SetText(p.r == i and "This is you" or "") end
    if pick then if v.g then v.g:Hide() end return end
    local R, d = H.ROLES[p.r], v.day
    G.Fit(d.pic, R.id, 220); d.h:SetText(R.name)
    d.s:SetText((day and "Day " .. day .. " of " .. H.DAYS .. ". " or H:Closed() and "The heist is over. " or "Starts Jan 4. ") .. "You did jobs on " .. H:DaysDone() .. (H:DaysDone() == 1 and " day." or " days."))
    local js = H:Jobs()
    for i, r in ipairs(v.rows) do
        local j = js[i]; r:SetShown(j ~= nil)
        if j then
            r.on:SetShown(j[5]); r.off:SetShown(not j[5]); r.t:SetText(j[3]); r.n:SetText(j[5] and "|cff80e680Done|r" or i == 1 and "As many tries as you need" or j[4] .. " / " .. j[2]); r.fl:SetAlpha(j[5] and 0.16 or 0)
            r.c:SetShown(i > 1); r.p:SetShown(i > 1); r.p:SetText("+" .. H:JobPts(i, day) * H:Boost(H:Key(), day or 1, true)); if r.sw then r.sw:SetShown(H:MaySwap(i)) end
            if i == 1 and day == H.GOLD_DAY then r.n:SetText(j[5] and "|cff80e680Done|r, and it paid triple" or "|cffffd25cThe golden job! Worth triple, today only.|r"); r.fl:SetVertexColor(1, 0.8, 0.3); r.fl:SetAlpha(0.3) elseif i == 1 then r.fl:SetVertexColor(0.5, 1, 0.5) end
        end
    end
    v.play.label:SetText(js[1] and js[1][5] and "AGAIN" or "PLAY")
    local x = floor((day and p.d[day] or 0) / 8)
    d.x:SetText(day and "Everything ticks itself: just play.\nOther things today: |cffffd25c" .. x .. " of " .. H.EXTRA_MAX .. "|r points. " .. H.EXTRA_NAME[H:Tip()] .. " count double." .. (H:Boost(H:Key(), day, true) > 1 and "\n|cff80e680Late start: everything you do counts double today!|r" or "") or "")
    d.ch:SetShown(H:Open() and H:DaysDone() < 3)
    for i, c in ipairs(v.cells) do
        local n = H.JobCount(p.d[i]); local now = i == day
        c.k:SetShown(n > 0); c.n:SetAlpha(n > 0 and 0.25 or 1); c.b:SetVertexColor(now and 0.20 or n > 0 and 0.06 or 0.07, now and 0.30 or n > 0 and 0.17 or 0.11, now and 0.46 or n > 0 and 0.13 or 0.18)
    end
    for _, r in ipairs(v.gift) do local ok = H:DaysDone() >= r.need; r.p:SetDesaturated(not ok); r.p:SetAlpha(ok and 1 or 0.6); color(r.t, ok and GREEN or CREAM) end
    if v.g and v.role ~= p.r then
        v.role = p.r
        v.g:Play(p.r, R.game, function(won, last) if won then if not (H:Jobs()[1] or {})[5] then H:Note("game") end local w = H.Won and H:Won(p.r, last); if w then Panel:Say(H:ScoreText(p.r, H:Score(p.r, last)) .. (w == "best" and ": the best in the guild today!" or ": your best today.")) end Panel:Refresh() end v.g.note:SetText((H:Jobs()[1] or {})[5] and "Done for today. Play on for fun." or "As many tries as you need. It counts once a day.") end, "Again!")
        v.g.note:SetText(js[1] and js[1][5] and "Done for today. Play on for fun." or "As many tries as you need. It counts once a day.")
    end
end }
function Panel:PlayGame() local v = ui.views.jobs; if H:Mine().r and H:Day() then v.change = nil; v.Game(); self:Refresh(); v.g:Show(); self:Head() end end

----------------------------------------------------------------------
-- Crews
----------------------------------------------------------------------
-- A crew's crest: a shield in its color, the sign on it, the rim. c:Set(crew).
local function crestOn(p, x, y, size, sub)
    local c = { sh = p:CreateTexture(nil, "ARTWORK", nil, sub or 2), em = p:CreateTexture(nil, "ARTWORK", nil, (sub or 2) + 1), rim = p:CreateTexture(nil, "ARTWORK", nil, (sub or 2) + 2) }
    for _, t in pairs(c) do t:SetPoint("CENTER", p, "TOPLEFT", x + size / 2, -(y + size / 2)) end
    function c:Look(em, co)
        local k = H.CREST_COLORS[co]
        G.Fit(self.sh, "shield", size); self.sh:SetVertexColor(min(1, k[1] * 1.5), min(1, k[2] * 1.5), min(1, k[3] * 1.5)); G.Fit(self.em, "em" .. em, size * 0.52); G.Fit(self.rim, "rim", size)
    end
    function c:Set(id) self:Look(H:Crest(id)) end
    return c
end
VIEW.crews = { label = "Crews", page = "crews", tabs = "small", build = function(v)
    G.Snow(v, 0, 0, W_, H_, 46); G.Torch(v, 112, 335, 170); G.Torch(v, 1252, 330, 150)
    v.nm = txt(v, 27, "serifBold", TAN, "CENTER"); v.nm:SetWidth(262); v.nm:SetPoint("CENTER", v, "TOPLEFT", 288, -69)
    v.dt = NAR(v, 17, TAN, "CENTER"); v.dt:SetPoint("CENTER", v, "TOPLEFT", 672, -97)
    v.yc = txt(v, 22, "serifBold", TAN, "CENTER"); v.yc:SetWidth(430); v.yc:SetPoint("CENTER", v, "TOPLEFT", 404, -247)
    v.hide = spot(v, 1026, 50, 150, 38, function() if H:MyCrew() then Panel:Open("hideout") end end, "big", "HIDEOUT", 18)
    v.slot = {}
    for i, y in ipairs({ 280, 350, 420, 490 }) do
        local s = CreateFrame("Frame", nil, v); s:SetSize(418, 66); at(s, v, 194, y); v.slot[i] = s
        s.b = UI_(s, "rowon", 0, 0); s.f = UI_(s, "face1", 0, 0, "ARTWORK", 2); s.g = KU.glow(s, 110, 0.5, 1, 0.5, 0.4, "ARTWORK", 3); s.g:SetPoint("CENTER", s, "TOPLEFT", 33, -33)
        s.n = txt(s, 20, "serif", CREAM); s.n:SetWidth(230); at(s.n, s, 74, 10); s.i = UI_(s, "i_lock", 72, 34, "ARTWORK", 2); s.i:SetSize(22, 22); s.r = NAR(s, 16, DIM); at(s.r, s, 98, 37)
        s.d = NAR(s, 18, GREEN, "RIGHT"); s.d:SetPoint("TOPRIGHT", s, "TOPLEFT", 354, -24); s.k, s.k0 = UI_(s, "tick", 360, 16, "ARTWORK", 2), UI_(s, "tickoff", 360, 16, "ARTWORK", 2)
        G.Live(s, function(t) s.g:SetAlpha(s.on and 0.22 + 0.14 * sin(t * 2.5 + i) or 0) end)
    end
    v.bt = NAR(v, 17, CREAM, "CENTER"); v.bt:SetWidth(360); v.bt:SetPoint("CENTER", v, "TOPLEFT", 404, -573)
    v.bar = v:CreateTexture(nil, "ARTWORK", nil, 2); G.Pic(v.bar, "goldbar"); v.bar:SetHeight(20); at(v.bar, v, 235, 587)
    v.chest = KU.glow(v, 110, 1, 0.75, 0.3, 0.6, "ARTWORK", 3); v.chest:SetPoint("CENTER", v, "TOPLEFT", 568, -595)
    G.Live(v, function(t, el) v.bw = (v.bw or 0) + ((v.bto or 0) - (v.bw or 0)) * min(1, el * 4); v.bar:SetWidth(max(1, 312 * v.bw)); v.bar:SetAlpha(v.bw > 0.005 and 1 or 0); v.chest:SetAlpha(v.bw > 0.98 and 0.6 + 0.3 * sin(t * 4) or 0.15) end)
    -- the others
    local r = CreateFrame("Frame", nil, v); r:SetSize(500, 420); at(r, v, 700, 200); r:EnableMouseWheel(true); v.r = r
    r:SetScript("OnMouseWheel", function(_, d) v.off = max(0, min(max(0, (v.n or 0) - 5), (v.off or 0) - d)); Panel:Refresh() end)
    r.rows = {}
    for i, y in ipairs({ 205, 289, 372, 456, 540 }) do
        local w = CreateFrame("Frame", nil, r); w:SetSize(476, 74); at(w, r, 8, y - 200); r.rows[i] = w
        UI_(w, "crewrow", 0, 0); w.c = crestOn(w, 12, 10, 54); w.n = txt(w, 20, "serif", CREAM); w.n:SetWidth(290); at(w.n, w, 73, 11)
        UI_(w, "people", 73, 42, "ARTWORK", 2); w.q = NAR(w, 18, CREAM); at(w.q, w, 99, 42)
        w.who = {}
        for j = 1, 4 do
            local s = CreateFrame("Frame", nil, w); s:SetSize(29, 29); at(s, w, 137 + (j - 1) * 33, 36); s:EnableMouse(true); w.who[j] = s; s.p = UI_(s, "i_none", 0, 0, "ARTWORK", 2)
            tip(s, function() return s.tip end)
        end
        w.ps = NAR(w, 15, DIM, "RIGHT"); w.ps:SetPoint("TOPRIGHT", w, "TOPLEFT", 366, -44)
        w.go = spot(w, 374, 19, 86, 36, function() if w.id then did(H:Join(w.id)) end end, "join", "JOIN", 18)
    end
    r.sb = fill(r, 0.25, 0.30, 0.38, 1, "ARTWORK", 1); r.sb:SetSize(5, 408); at(r.sb, r, 494, 6); r.th = fill(r, 0.50, 0.55, 0.62, 1, "ARTWORK", 2); r.th:SetWidth(5)
    v.none = NAR(v, 20, DIM, "CENTER"); v.none:SetWidth(440); at(v.none, v, 732, 390); v.none:SetText("No crews yet. Start the first one!")
    v.b1 = spot(v, 452, 664, 216, 42, function() if v.b1.go then v.b1.go() end end, nil, "FIND ME A CREW", 20); v.b2 = spot(v, 680, 664, 216, 42, function() if v.b2.go then v.b2.go() end end, nil, "START A CREW", 20)
    spot(v, 1233, 32, 46, 46, function() Panel:Show("vault") end)
    -- a name for it, or somebody to ask
    local o = box(v, 432, 250, 480, 220, 0.98); v.ask = o; o:SetFrameLevel(v:GetFrameLevel() + 30); o:EnableMouse(true); o:Hide()
    o.h = txt(o, 26, "serifBold", TAN, "CENTER"); o.h:SetWidth(440); at(o.h, o, 20, 20); o.s = NAR(o, 16, DIM, "CENTER"); o.s:SetWidth(440); at(o.s, o, 20, 56)
    o.name = GuildOS.UI:CreateInput(o, 360, 32, { max = 24, placeholder = "A name for your crew (optional)" }); at(o.name, o, 60, 88)
    o.who = GuildOS.UI:CreateInput(o, 360, 32, { max = 48, placeholder = "A guildmate's name" }); at(o.who, o, 60, 88)
    if GuildOS.Festivals and GuildOS.Festivals.AttachNameSuggest then pcall(GuildOS.Festivals.AttachNameSuggest, o.who, {}) end
    o.p = CreateFrame("Button", nil, o); o.p:SetSize(300, 26); at(o.p, o, 60, 130); o.p0, o.p1 = UI_(o.p, "chkoff", 0, 1), UI_(o.p, "chkon", 0, 1, "ARTWORK", 2); local pl = NAR(o.p, 17, CREAM); at(pl, o.p, 30, 4); pl:SetText("Invite only"); o.p1:Hide()
    o.p:SetScript("OnClick", function() o.priv = not o.priv; o.p1:SetShown(o.priv) end)
    spot(o, 60, 164, 200, 40, function()
        local ok, t
        if o.inv then ok, t = H:Invite(o.who:GetText()); if ok then o.who:SetText("") end else ok, t = H:Start(o.name:GetText(), o.priv); if ok then o.name:SetText("") end end
        if ok then o:Hide() end did(ok, t)
    end, "big", "GO", 20)
    spot(o, 280, 166, 140, 36, function() o:Hide() end, "join", "CANCEL", 17)
    function v:Ask(inv) o.inv = inv; o.h:SetText(inv and "INVITE A GUILDMATE" or "START A CREW"); o.s:SetText(inv and "They can join from their Crews page." or "Up to four people. Anybody can join, unless it's invite only."); o.name:SetShown(not inv); o.who:SetShown(inv); o.p:SetShown(not inv); o:Show() end
end, refresh = function(v)
    local c, p, day, open = H:MyCrew(), H:Mine(), H:Day(), H:Open()
    local lead = c and c.id == H:Key()
    v.nm:SetText(c and up(c.name) or "ON YOUR OWN"); v.dt:SetText(SPAN .. (day and "  •  Day " .. day or "")); v.yc:SetText(c and "YOUR CREW: " .. up(c.name) or "NO CREW YET")
    KU.font(v.yc, c and #c.name > 18 and 18 or 22, "serifBold"); KU.font(v.nm, c and #c.name > 15 and 21 or 27, "serifBold")
    local ready = 0
    for i, s in ipairs(v.slot) do
        local k = c and c.who[i]
        local q = k and H:Data().p[k]
        local on = q and day and H.JobCount(q.d[day]) > 0 or false
        s.on = on; ready = ready + (on and 1 or 0)
        G.Pic(s.b, on and "rowon" or "rowoff"); G.Pic(s.f, "face" .. (q and q.r and FACE[q.r] or i)); s.f:SetDesaturated(not k); s.f:SetVertexColor(k and 1 or 0.4, k and 1 or 0.43, k and 1 or 0.5)
        s.n:SetText(k and classed(k) or "|cff7f8aa0Open spot|r"); s.r:SetText(q and q.r and H.ROLES[q.r].name or ""); s.i:SetShown(q and q.r and true or false); if q and q.r then G.Pic(s.i, ICO[q.r]) end
        s.d:SetText(on and "Ready" or ""); s.k:SetShown(on); s.k0:SetShown(k ~= nil and not on)
    end
    local need = c and max(H.CREW_MIN, #c.who) or 3
    v.hide:SetShown(c ~= nil)
    v.bto = c and day and ready / need or 0
    v.bt:SetText(c and day and "Crew bonus " .. ready .. " / " .. need .. (ready >= need and ": +" .. H.CREW_PTS .. " each!" or "") .. (H:FullCrew(c) and "  |cffffd25cAll four roles: +" .. H.FULL_PTS .. "|r" or "") or c and "Crew score " .. H:CrewPoints(c) or "Three or more, a job each that day: bonus for all")
    local b1, b2 = v.b1, v.b2
    if c then
        b1.label:SetText(lead and c.private and "INVITE" or "SCORE: " .. H:CrewPoints(c)); b1.go = lead and c.private and function() v:Ask(true) end or function() Panel:Show("score") end; b1:On(true)
        b2.label:SetText("LEAVE THE CREW"); b2.go = function() did(H:Leave()) end; b2:On(open)
    else
        b1.label:SetText(p.r and "FIND ME A CREW" or "PICK A ROLE"); b1.go = p.r and function() did(H:Match()) end or function() Panel:Show("jobs") end; b1:On(open or not p.r)
        b2.label:SetText("START A CREW"); b2.go = function() v:Ask(false) end; b2:On(open and p.r ~= nil)
    end
    local list = H:Crews()
    for _, x in ipairs(list) do x.pts = H:CrewPoints(x); x.ok = not c and p.r and H:MayJoin(x) or false end
    table.sort(list, function(a, b) if a.ok ~= b.ok then return a.ok end if a.pts ~= b.pts then return a.pts > b.pts end return a.id < b.id end)
    v.n = #list; v.off = max(0, min(v.off or 0, #list - 5)); v.none:SetShown(#list == 0)
    v.r.sb:SetShown(#list > 5); v.r.th:SetShown(#list > 5); if #list > 5 then v.r.th:SetHeight(408 * 5 / #list); v.r.th:ClearAllPoints(); at(v.r.th, v.r, 494, 6 + 408 * v.off / #list) end
    for i, w in ipairs(v.r.rows) do
        local x = list[v.off + i]; w:SetShown(x ~= nil); w.id = x and x.id
        if x then
            w.n:SetText(x.name .. (x.private and " |cff9aa6bc(invite only)|r" or "")); w.c:Set(x.id); w.q:SetText(#x.who .. "/4"); w.ps:SetText(thousands(x.pts) .. " pts")
            for j, s in ipairs(w.who) do local k = x.who[j]; local q = k and H:Data().p[k]; G.Pic(s.p, q and q.r and ICO[q.r] or "i_none"); s.tip = k and H:Called(k) .. (q.r and ", " .. H.ROLES[q.r].name or "") or nil end
            w.go:SetShown(not c and open); w.go:On(x.ok and true or false)
        end
    end
end }

----------------------------------------------------------------------
-- The Big Score
----------------------------------------------------------------------
local EACH = 6      -- seconds between two attacks on the Warden
local FIN
FIN = { build = function(v)
    v.back = v:CreateTexture(nil, "BACKGROUND", nil, 1); v.back:SetAllPoints(); G.Scene(v.back, "corridor", AW, AH, 0.5, 0.56); v.back:SetVertexColor(0.55, 0.60, 0.72)
    v.alarm = fill(v, 1, 0.12, 0.05, 1, "BACKGROUND", 2); v.alarm:SetAllPoints(); v.alarm:SetAlpha(0); G.Snow(v, 0, 0, AW, AH, 40)
    local over = CreateFrame("Frame", nil, v); over:SetAllPoints(); over:SetFrameLevel(v:GetFrameLevel() + 9)      -- above whatever the evening shows
    v.h = txt(over, 34, "serifBold", GOLD, "CENTER"); v.h:SetWidth(1240); at(v.h, v, 24, 18)
    v.s = txt(over, 18, "serif", CREAM, "CENTER"); v.s:SetWidth(1100); v.s:SetWordWrap(true); v.s:SetSpacing(3); at(v.s, v, 94, 64)
    -- before
    v.wait = CreateFrame("Frame", nil, v); v.wait:SetAllPoints()
    v.wait.pic = G.Reel(v.wait, 330); v.wait.pic:Set("door6", 1); v.wait.g = KU.glow(v.wait, 460, 0.5, 0.8, 1, 0.5, "ARTWORK", 0); v.wait.g:SetPoint("CENTER", v, "TOP", 0, -232)
    v.wait.t = txt(v.wait, 17, "serif", CREAM, "CENTER"); v.wait.t:SetWidth(860); v.wait.t:SetWordWrap(true); v.wait.t:SetSpacing(4); at(v.wait.t, v.wait, 214, 384)
    v.wait.go = button(v.wait, "I'm here!", 220, 50, function() local ok, why = H:Go(); did(ok, ok and "You're on the list. Stay close!" or why) end, "gold", 19); v.wait.go:SetPoint("BOTTOM", 0, 22)
    -- the four locks
    v.locks = CreateFrame("Frame", nil, v); v.locks:SetAllPoints(); v.locks.rows = {}
    for i, R in ipairs(H.ROLES) do
        local r = box(v.locks, 20, 120 + (i - 1) * 104, 570, 92, 0.85); v.locks.rows[i] = r
        local p = pic(r, R.id, 64); at(p, r, 14, 14); r.dial = G.Reel(r, 78, "ARTWORK", 2); r.dial:Point("RIGHT", r, "RIGHT", -6, 0)
        local n = txt(r, 19, "serifBold", GOLD); at(n, r, 94, 12); n:SetText(R.name)
        r.t = txt(r, 15, "serif", CREAM, "RIGHT"); r.t:SetWidth(240); r.t:SetPoint("TOPRIGHT", -96, -14)
        r.bar = meter(r, 94, 50, 380, 18)
    end
    v.g = G.New(v.locks); v.g:SetScale(0.5); v.g:SetPoint("TOPLEFT", v.locks, "TOPLEFT", 610 / 0.5, -118 / 0.5); v.g.x:Hide()
    -- the Warden
    v.war = CreateFrame("Frame", nil, v); v.war:SetAllPoints()
    v.war.g = KU.glow(v.war, 460, 0.5, 0.8, 1, 0.5, "ARTWORK", 0); v.war.pic = G.Reel(v.war, 380, "ARTWORK", 2); v.war.pic:Set("warden", 1); v.war.g:SetPoint("CENTER", v, "TOPLEFT", 860, -330)
    v.war.n = txt(v.war, 20, "serifBold", ICE, "CENTER"); v.war.n:SetWidth(700); at(v.war.n, v.war, 294, 108); v.war.n:SetText("Warden Hoarfrost")
    v.war.bar = meter(v.war, 294, 136, 700, 22)
    v.war.hp = txt(v.war.bar, 14, "serifBold", CREAM, "CENTER"); v.war.hp:SetWidth(700); at(v.war.hp, v.war.bar, 0, 3)
    v.war.area = CreateFrame("Frame", nil, v.war); v.war.area:SetSize(460, 330); at(v.war.area, v.war, 190, 190); v.war.area:SetFrameLevel(v.war:GetFrameLevel() + 3)
    v.war.pet = v.war.area:CreateTexture(nil, "ARTWORK", nil, 3)
    v.war.num = txt(v.war, 34, "serifBold", GOLD, "CENTER"); v.war.num:SetWidth(300); v.war.num:Hide()
    v.war.go = button(v.war, "Attack!", 230, 52, function() Panel:Attack() end, "gold", 20); v.war.go:SetPoint("BOTTOM", 0, 16)
    -- the vault
    v.open = CreateFrame("Frame", nil, v); v.open:SetAllPoints()
    v.open.g = KU.glow(v.open, 620, 1, 0.8, 0.35, 0.8, "ARTWORK", 0); v.open.in_ = v.open:CreateTexture(nil, "BACKGROUND", nil, 3); v.open.in_:SetAllPoints(); G.Scene(v.open.in_, "vault", AW, AH, 0.5, 0.45); v.open.in_:SetAlpha(0)
    v.open.pic = G.Reel(v.open, 380, "ARTWORK", 2); v.open.pic:Point("CENTER", v, "TOP", 0, -262); v.open.g:SetPoint("CENTER", v, "TOP", 0, -262)
    v.open.foun = CreateFrame("Frame", nil, v.open); v.open.foun:SetAllPoints(); v.open.foun = G.Fountain(v.open.foun, 560)
    v.open.warden = G.Reel(v.open, 250, "ARTWORK", 5); v.open.warden:Point("CENTER", v, "TOPLEFT", 960, -330)
    v.open.flash = KU.glow(v.open, 900, 1, 0.9, 0.6, 1, "OVERLAY", 3); v.open.flash:SetPoint("CENTER", v, "TOP", 0, -262); v.open.flash:SetAlpha(0)
    v.open.coins = {}
    for i = 1, 40 do local c = pic(v.open, i % 4 == 0 and "gold" or "gift1", random(18, 34), "ARTWORK", 1); v.open.coins[i] = { t = c, x = random(20, AW - 50), y = -random(0, 560), v = 120 + random() * 160 } end
    local shade = fill(v.open, 0.02, 0.03, 0.08, 0.6, "ARTWORK", 7); shade:SetPoint("BOTTOMLEFT"); shade:SetPoint("BOTTOMRIGHT"); shade:SetHeight(158); v.open.shade = shade; v.open.t = txt(v.open, 18, "serif", CREAM, "CENTER"); v.open.t:SetWidth(900); v.open.t:SetWordWrap(true); at(v.open.t, v.open, 194, 420)
    v.open.go = button(v.open, "Collect the big loot", 260, 50, function() local ok, t = H:Collect(6); if ok then KU.Burst(ui, GOLD); v.open.foun:Go(v, AW / 2, 470); G.Sound("win") end did(ok, t) end, "gold", 19); v.open.go:SetPoint("BOTTOM", 0, 22)
end, refresh = function(v)
    local ph, left = H:Phase()
    local st = H:FinState()
    local me_ = H:Data().fin[H:Key()]
    v.wait:SetShown(ph == "wait" or ph == "muster" or ph == "lights"); v.locks:SetShown(ph == "locks"); v.war:SetShown(ph == "warden"); v.open:SetShown(ph == "vault" or ph == "done")
    local people = st.n .. (st.n == 1 and " Outlaw" or " Outlaws") .. " on the job"
    v.left = left
    if ph == "wait" or ph == "muster" or ph == "lights" then
        v.h:SetText(ph == "wait" and "The Big Score" or ph == "muster" and "Gather round" or "Lights out")
        v.s:SetText(ph == "lights" and "Nobody breathe. " .. people .. "." or "Saturday, " .. GuildOS:BothTimes(H.FINALE_AT) .. (ph == "muster" and ". " .. people .. "." or "."))
        v.wait.t:SetText(ph == "wait" and "Ten minutes, live, with everybody who is on: four locks, one for each role, then Warden Hoarfrost himself, then the Frozen Vault. Be online and have this page open. Can't make it? The loot waits for you until Jan 25." or "Have this page open. First come the four locks: everybody plays their role's mini-game at the same time. Then the alarm goes off...")
        v.wait.go:SetShown(ph ~= "wait" and not me_)
    elseif ph == "locks" then
        v.h:SetText("Four locks"); v.s:SetText("Play as often as you can: every win turns your role's lock. " .. people .. ".")
        for i, r in ipairs(v.locks.rows) do
            local g, n = st.goal[i], st.lock[i]
            r.dial:Set("dial", (g == 0 or n >= g) and 12 or 1 + 8 * n / g)
            r.bar:Set(g == 0 and 1 or n / g, (g == 0 or n >= g) and GREEN or GOLD)
            r.t:SetText(g == 0 and "Nobody here: we brought a spare key" or n >= g and "|cff80e680Open!|r " .. n .. " / " .. g or n .. " / " .. g)
        end
        local r = H:Mine().r
        v.g:SetShown(r ~= nil)
        if r and v.role ~= r then v.role = r; v.g:Play(r, H.ROLES[r].game, function(won) if won then H:Go("l"); KU.Burst(ui, GREEN, 976, 420); Panel:Refresh() end end, "Another one!") end
        if r and not me_ then H:Go() end
    elseif ph == "warden" then
        v.g:Stop(); v.h:SetText("The alarm!"); v.s:SetText("Send your pets in! " .. people .. ".")
        local hp = max(0, st.hp - st.dmg)
        v.war.bar:Set(hp / st.hp, { 0.45, 0.78, 1 }); v.war.hp:SetText(hp > 0 and thousands(hp) .. " / " .. thousands(st.hp) or "Down! Keep him busy.")
        v.war.go:SetShown(H:Mine().r ~= nil)
        v.war.low = hp <= 0 and 2 or hp < st.hp * 0.35 and 1 or 0
    else
        v.h:SetText(ph == "vault" and "The vault is open!" or "We did it"); v.s:SetText(H:GradeText(st.grade) .. " " .. people .. ".")
        v.open.t:SetText(H:Got(6) and "The big loot is yours. Now we have to get away with it: cool the Heat down until Jan 18." or H:DaysDone() > 0 and "For everybody on the job: " .. H.DOORS[6].gift .. "." or "Do at least one job before Jan 18 ends, and this is yours too: " .. H.DOORS[6].gift .. ".")
        v.open.go:SetShown(not H:Got(6)); v.open.go:SetEnabled(H:MayCollect(6))
    end
end, tick = function(v, el)
    local ph, left = H:Phase()
    if ph ~= v.ph then v.ph = ph; if ph == "warden" then G.Sound("start") elseif ph == "vault" then G.Sound("win"); KU.Burst(ui, GOLD) end Panel:Refresh() end
    v.acc = (v.acc or 0) + el
    if v.acc > 1 then v.acc = 0; if H:Live() then FIN.refresh(v) end
        if ph == "wait" or ph == "done" then Panel:Clock() else ui.clockl:SetText("Next in"); ui.clock:SetText(string.format("%d:%02d", floor(left / 60), floor(left % 60))) end
    end
    if v.war:IsShown() then
        local w = v.war
        w.cd = max(0, (w.cd or 0) - el)
        w.go:SetEnabled(w.cd <= 0); w.go.label:SetText(w.cd > 0 and "Ready in " .. math.ceil(w.cd) or "Attack!")
        w.t = (w.t or 0) + el
        local B, P = GuildOS.PetBattle, GuildOS.Pets
        local d = P and P:DB()
        local id = d and (d.pal and d.own[d.pal] and d.pal or next(d.own))
        if B and id then
            local k = B.Sheet(id, P:Level(id), P:Founder(id))
            if w.key ~= k then w.key = k; w.pet:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\Pets\\pet_" .. k); w.pet.outfit = P:Outfit(id) end
            local hit = w.hit and w.t - w.hit
            B.Put(w.pet, w.area, k, hit and hit < 0.5 and 3 or w.t % 3.1 < 0.14 and 2 or 1, 200 + (hit and hit < 0.5 and 170 * sin(hit / 0.5 * 3.14) or 0), 300, 240, false)
        end
        -- the Warden: shakes his keys, points, staggers when he is hit, and sits down when he has had enough
        local u = w.hit and w.t - w.hit
        local hit = u and u > 0.2 and u < 1
        local pose
        if w.low == 2 then w.fall = (w.fall or 0) + el; pose = w.fall < 0.35 and 13 or w.fall < 0.7 and 14 or 15 + floor(w.fall * 2) % 2
        elseif hit then pose = 9 + min(3, floor((u - 0.2) * 5))
        else local q = w.t % (w.low == 1 and 3 or 5); pose = q < 0.8 and 5 + min(3, floor(q * 5)) or w.low == 1 and 12 or 1 + floor(w.t * 3) % 4 end
        w.pic:Set("warden", pose, true)
        w.pic:Point("CENTER", v, "TOPLEFT", 860 + (hit and 26 * sin((u - 0.2) / 0.8 * 3.14) or 0) + (hit and u < 0.45 and random(-6, 6) or 0), -336)
        v.alarm:SetAlpha(w.low == 2 and 0 or 0.10 + 0.08 * sin(w.t * 5))
        if w.num:IsShown() then local u = w.t - w.hit; if u > 1.3 then w.num:Hide() else w.num:ClearAllPoints(); w.num:SetPoint("CENTER", v, "TOPLEFT", 860, -(230 - 50 * u)); w.num:SetAlpha(min(1, (1.3 - u) * 2)) end end
    else v.alarm:SetAlpha(ph == "lights" and 0.05 or 0) end
    if v.wait:IsShown() then
        local w = v.wait; w.u = (w.u or 0) + el; w.g:SetAlpha(0.42 + 0.14 * sin(w.u * 1.8)); w.pic:Point("CENTER", v, "TOP", ph == "lights" and random(-2, 2) or 0, -232); w.pic:Set("door6", ph == "lights" and 2 + w.u % 1 or 1)
    end
    v.back:SetAlpha(ph == "lights" and 0.25 or 1)
    if v.open:IsShown() then
        local o = v.open; o.u = ph == "vault" and (o.u or 0) + el or 9
        local u = o.u      -- the door turns and opens, then we go in
        o.pic:Set("door6", 1 + u * 7)
        local k = max(0, min(1, u - 2.7))
        o.pic:Alpha(1 - k); o.pic:Size(380 + 260 * k); o.in_:SetAlpha(k); o.g:SetAlpha((1 - k) * min(1, u / 2) * 0.8)
        o.flash:SetAlpha(u < 2 and 0.5 * (u / 2) ^ 3 or max(0, 0.9 - math.abs(u - 2.9)))
        if u > 1.9 and u < 9 and not o.went then o.went = true; o.foun:Go(v, AW / 2, 470) end
        o.sp = (o.sp or 0) + el; if o.heart then o.heart:Live(o.sp, k) end
        o.warden:Alpha(k); o.warden:Set("warden", 15 + floor(o.sp * 2) % 2, true)
    else v.open.u, v.open.went = nil, nil end
    if v.open:IsShown() and ph == "vault" then
        for _, c in ipairs(v.open.coins) do c.y = c.y + c.v * el; if c.y > AH - 20 then c.y = -40; c.x = random(20, AW - 50) end c.t:ClearAllPoints(); at(c.t, v.open, c.x, max(0, c.y)); c.t:SetAlpha(c.y < 0 and 0 or 1) end
    end
end }
function Panel:Attack()
    local v = ui and ui.fin
    local w = v and v.war
    if not w or (w.cd or 0) > 0 then return end
    local n = H:PetHit()
    if not H:Go("w", n) then return end
    w.cd, w.hit = EACH, w.t or 0; w.num:SetText("-" .. n); w.num:Show(); G.Sound("strike")
    self:Refresh()
end

----------------------------------------------------------------------
-- The Big Score: what is behind the doors, the way out with it, the best crews. On the night itself the live part takes over.
----------------------------------------------------------------------
local WAY = { { 0, 382, 384, 1 }, { 0.30, 486, 376, 0.72 }, { 0.48, 548, 342, 0.56 }, { 0.62, 520, 314, 0.46 }, { 0.75, 590, 296, 0.38 }, { 1, 716, 290, 0.30 } }      -- the dotted road, and how small the sled gets on it
local function way(u) for i = 2, #WAY do local a, b = WAY[i - 1], WAY[i]; if u <= b[1] then local k = (u - a[1]) / (b[1] - a[1]); return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, a[4] + (b[4] - a[4]) * k end end local b = WAY[#WAY]; return b[2], b[3], b[4] end
local GIFT = { "25 Marks", "Pet Treats", "Frozen Room", "Pet Crate", "Heist Mask", "The Big Loot" }
-- One present on a card: c:Set(got, ready).
local function present(v, x, y, id, key, name, more, num, scale)
    scale = scale or 1
    local c = CreateFrame("Button", nil, v); c:SetSize(136, 172); c:SetScale(scale); c:SetPoint("TOPLEFT", v, "TOPLEFT", x / scale, -y / scale)
    c.g = KU.glow(c, 250, 1, 0.75, 0.3, 0.5, "BACKGROUND", 1); c.g:SetPoint("CENTER", 0, -4); c.g:SetAlpha(0)
    c.b = UI_(c, "card_not", 0, 0)
    c.p = c:CreateTexture(nil, "ARTWORK", nil, 3); if key:find("^loot%d") then G.Pic(c.p, key); c.p:SetSize(120, 86) else G.Fit(c.p, key, 84) end
    c.sack = G.Reel(c, 120, "OVERLAY", 2); c.sack:Point("CENTER", c, "TOPLEFT", 68, -94); c.sack:Shown(false)
    c.num = NAR(c, 17, CREAM, "CENTER"); c.num:SetPoint("CENTER", c, "TOPLEFT", 68, -17); c.k = UI_(c, "tick", 58, 9, "ARTWORK", 3); c.k:SetSize(20, 17)
    c.n = NAR(c, 17, CREAM, "CENTER"); c.n:SetWidth(128); c.n:SetPoint("CENTER", c, "TOPLEFT", 68, -40); c.n:SetText(name)
    c.st = NAR(c, 16, GREEN, "CENTER"); c.st:SetWidth(120); c.st:SetPoint("CENTER", c, "TOPLEFT", 68, -155)
    local hl = KU.glow(c, 190, 0.7, 0.85, 1, 0.20, "HIGHLIGHT"); hl:SetPoint("CENTER")
    tip(c, function() return name, more, c.why end)
    c:SetScript("OnClick", function()
        if c.got then return end
        local ok, t = H:Collect(id)
        if ok then
            c.sack:Shown(true); c.p:Hide(); c.sack:Play("sack", { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 11, 12, 12, 12 }, 10, nil, function() c.sack:Shown(false); c.p:Show() end)
            KU.Burst(ui, GOLD, x + 68 * scale, y + 90 * scale); G.Sound("win")
        end
        did(ok, t)
    end)
    G.Live(c, function(t) c.g:SetAlpha(c.ready and 0.34 + 0.20 * sin(t * 3 + x) or 0); c.p:ClearAllPoints(); c.p:SetPoint("CENTER", c, "TOPLEFT", 68, -(95 + (c.ready and 3 * sin(t * 3 + x) or 0))) end)
    function c:Look()
        local got, ok, why = H:Got(id), H:MayCollect(id)
        self.got, self.ready, self.why = got, ok and not got or false, not got and not ok and why or nil
        G.Pic(self.b, got and "card_got" or ok and "card_can" or "card_not"); self.k:SetShown(got); self.num:SetText(got and "" or num or ""); self.p:SetDesaturated(not got and not ok); self.p:SetAlpha((got or ok) and 1 or 0.75)
        self.st:SetText(got and "COLLECTED" or ok and "COLLECT" or "NOT YET"); color(self.st, got and { 0.55, 0.88, 0.52 } or ok and INK or DIM); self.st:SetShadowOffset(ok and not got and 0 or 1, ok and not got and 0 or -1)
    end
    return c
end
VIEW.score = { label = "The Big Score", page = "loot", head = "mid", build = function(v)
    local r = CreateFrame("Frame", nil, v); r:SetAllPoints(); v.road = r
    G.Snow(r, 58, 176, 900, 284, 60)
    v.puff = {}; for i = 1, 8 do v.puff[i] = { t = KU.glow(r, 26, 0.95, 0.98, 1, 0.8, "ARTWORK", 2), u = i / 8 } end
    v.sg = KU.glow(r, 190, 1, 0.8, 0.35, 0.5, "ARTWORK", 1); v.sled = UI_(r, "sled2", 312, 326, "ARTWORK", 3); v.u = 0
    v.ptr = CreateFrame("Frame", nil, r); v.ptr:SetSize(142, 56); UI_(v.ptr, "pointer", 0, 0, "ARTWORK", 4); v.ptr:SetFrameLevel(r:GetFrameLevel() + 3)
    local l = NAR(v.ptr, 14, CREAM); at(l, v.ptr, 50, 10); l:SetText("Current Heat:"); v.ht = NAR(v.ptr, 17, TAN); at(v.ht, v.ptr, 50, 28)
    v.bulb = KU.glow(r, 90, 0.3, 0.6, 1, 0.5, "ARTWORK", 2); v.bulb:SetPoint("CENTER", r, "TOPLEFT", 125, -408); v.py = 300
    G.Live(r, function(t, el)
        v.u = v.u + ((v.to or 0) - v.u) * min(1, el * 0.9)
        local x, y, k = way(v.u); y = y + (v.going and 1.5 * sin(t * 9) or 0)
        v.sled:SetSize(140 * k, 114 * k); v.sled:ClearAllPoints(); v.sled:SetPoint("CENTER", r, "TOPLEFT", x, -y); v.sg:SetSize(190 * k, 190 * k); v.sg:ClearAllPoints(); v.sg:SetPoint("CENTER", r, "TOPLEFT", x, -(y - 24 * k)); v.sg:SetAlpha(0.35 + 0.15 * sin(t * 3))
        for _, o in ipairs(v.puff) do o.u = (o.u + el * 1.4) % 1; o.t:ClearAllPoints(); o.t:SetPoint("CENTER", r, "TOPLEFT", x - (40 + 50 * o.u) * k, -(y + (46 - 12 * o.u) * k)); o.t:SetAlpha(v.going and (1 - o.u) * 0.7 or 0) end
        v.py = v.py + ((v.pto or 360) - v.py) * min(1, el * 2); v.ptr:ClearAllPoints(); at(v.ptr, r, 124, v.py - 28); v.bulb:SetAlpha(0.35 + 0.2 * sin(t * 2))
    end)
    v.cards = {}
    for i = 1, 6 do v.cards[i] = present(v, 77 + (i - 1) * 146, 472, i, "loot" .. i, GIFT[i], "Behind door " .. i .. ", " .. H.DOORS[i].name .. ": " .. H.DOORS[i].gift .. ".", tostring(i)) end
    v.top = {}
    for i = 1, 5 do
        local r2 = CreateFrame("Frame", nil, v); r2:SetSize(288, 66); at(r2, v, 990, 289 + (i - 1) * 71); v.top[i] = r2; r2:EnableMouse(true)
        UI_(r2, "toprow", 0, 0); if i < 4 then UI_(r2, "medal" .. i, 10, 6, "ARTWORK", 2) else local n = NAR(r2, 20, TAN, "CENTER"); n:SetPoint("CENTER", r2, "TOPLEFT", 30, -33); n:SetText("#" .. i) end
        r2.c = crestOn(r2, 53, 9, 48); r2.n = NAR(r2, 19, CREAM); r2.n:SetWidth(170); at(r2.n, r2, 109, 14); r2.p = NAR(r2, 18, TAN); at(r2.p, r2, 109, 36)
        tip(r2, function() return r2.nm, r2.w end)
    end
    v.none = NAR(v, 18, DIM, "CENTER"); v.none:SetWidth(250); v.none:SetWordWrap(true); v.none:SetSpacing(4); at(v.none, v, 1008, 330); v.none:SetText("Crews of three or more show up here. The best one gets a medal.")
    -- the night itself
    local f = box(v, 50, 168, 1244, 490, 1); v.night = f; f:SetFrameLevel(v:GetFrameLevel() + 20); f:EnableMouse(true)
    local z = CreateFrame("Frame", nil, f); z:SetSize(AW, AH); z:SetScale(min(1244 / AW, 490 / AH)); z:SetPoint("CENTER"); v.Night = function()
        if ui.fin then return end
        ui.fin = z; FIN.build(z)
    for _, q in ipairs({ { z.back, "corridor", 0.56 }, { z.alarm }, { z.open.in_, "vault", 0.45 } }) do q[1]:SetAllPoints(f); if q[2] then G.Scene(q[1], q[2], 1244, 490, 0.5, q[3]) end end
        local big = 1 / z:GetScale(); z.open.heart = G.Heart(z.open, 172 * big, z.open.in_, 1 * big, -8 * big)      -- where the picture has its place for it
        local sh = z.open.shade; sh:ClearAllPoints(); sh:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 2, 2); sh:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    end
end, refresh = function(v)
    local live = H:Live() or H:Phase() == "wait" and H.FINALE_AT - H:Now() < 1800
    v.night:SetShown(live)
    if live then v.Night(); FIN.refresh(ui.fin) return end
    local away = H:Now() >= H.FINALE_AT + H.OPEN_SEC
    local heat = H:Heat()
    v.ht:SetText(away and (heat >= 67 and "High " or heat >= 34 and "Medium " or "Low ") .. heat .. "%" or "None yet"); v.pto = away and 372 - 128 * heat / 100 or 372
    v.going = away and not H:Closed(); v.to = away and 0.12 + 0.88 * (1 - heat / 100) or 0
    for _, c in ipairs(v.cards) do c:Look() end
    local top = H:TopCrews(5); v.none:SetShown(#top == 0)
    for i, r in ipairs(v.top) do
        local c = top[i]; r:SetShown(c ~= nil)
        if c then local w = {}; for j, k in ipairs(c.who) do w[j] = H:Called(k) end r.nm = c.name; r.w = table.concat(w, ", "); r.c:Set(c.id); r.n:SetText(c.name); r.p:SetText(thousands(c.pts) .. " pts") end
    end
end, tick = function(v, el) if v.night:IsShown() and ui.fin then FIN.tick(ui.fin, el) end end }

----------------------------------------------------------------------
-- Loot: what the days of jobs bring, the cut, and the keepsakes
----------------------------------------------------------------------
local KEEP = { "htkey", "htplan", "htlock", "htlook", "htmuscle", "htdrive", "htgem", "htmedal" }
VIEW.loot = { label = "Loot", page = "plain", head = "loot", build = function(v)
    v.cards = {}
    local ic = { "key", "title", "penguin" }
    for i, g in ipairs(H.DAY_GIFTS) do v.cards[i] = present(v, 86 + (i - 1) * 216, 196, "d" .. g[1], ic[i], g[1] .. " days of jobs", g[2] .. ".", tostring(g[1]), 1.45) end
    v.cards[4] = present(v, 86 + 3 * 216, 196, "cut", "loot", "Your cut", "20 to 60 Marks for everybody, after Jan 18. The cooler the Heat, the more.", nil, 1.45)
    v.kh = txt(v, 22, "serifBold", TAN, "CENTER"); v.kh:SetWidth(880); at(v.kh, v, 66, 466)
    v.keep = {}
    for i, id in ipairs(KEEP) do
        local k = CreateFrame("Frame", nil, v); k:SetSize(92, 110); at(k, v, 92 + (i - 1) * 106, 504); k:EnableMouse(true); v.keep[i] = k; k.id = id
        local b = k:CreateTexture(nil, "ARTWORK", nil, 1); b:SetSize(92, 92); at(b, k, 0, 0); G.Pic(b, "i_none"); k.g = KU.glow(k, 130, 1, 0.75, 0.3, 0.35, "ARTWORK", 0); k.g:SetPoint("CENTER", b)
        k.p = pic(k, "ks_" .. id, 66, "ARTWORK", 2); k.p:SetPoint("CENTER", b)
        tip(k, function() local d = GuildOS.Keepsakes and GuildOS.Keepsakes.BY_ID and GuildOS.Keepsakes.BY_ID[id]; return d and d.name or k.nm, d and d.how or k.how end)
    end
    local function part(y, h, t) local a = txt(v, 20, "serifBold", TAN, "CENTER"); a:SetWidth(280); at(a, v, 994, y); a:SetText(h); local b = NAR(v, 17, CREAM, "CENTER"); b:SetWidth(262); b:SetWordWrap(true); b:SetSpacing(4); at(b, v, 1003, y + 30); b:SetText(t) return b end
    part(198, "THE SIX DOORS", "One job is enough: whatever is behind an open door is yours too. Collect it under The Big Score.")
    part(330, "DAYS OF JOBS", "One job on a day counts. Three days, five days and ten days each bring something.")
    v.ct = part(460, "THE CUT", "")
end, refresh = function(v)
    for _, c in ipairs(v.cards) do c:Look() end
    local M, Kp = GuildOS.Marks, GuildOS.Keepsakes
    local ok, own = pcall(function() return Kp:Owned(M.me()) end)
    local n = 0
    for _, k in ipairs(v.keep) do
        local got = ok and own and own[k.id] ~= nil; n = n + (got and 1 or 0)
        k.p:SetDesaturated(not got); k.p:SetAlpha(got and 1 or 0.45); k.g:SetAlpha(got and 0.4 or 0)
    end
    v.kh:SetText("KEEPSAKES  " .. n .. " / " .. #KEEP)
    v.ct:SetText(H:Closed() and "The heist is over. Everybody's cut: |cffffd25c" .. H:Cut() .. " Marks|r. Collect it until Jan 25." or H:Now() >= H.FINALE_AT + H.OPEN_SEC and "Every job cools the Heat down. The cooler, the bigger everybody's cut: 60 Marks at 0%. Right now: |cffffd25c" .. H:Cut() .. " Marks|r." or "Once we have the gold, the Warden comes after us. Jobs on Jan 17 and 18 cool the Heat down. The cooler, the bigger the cut: 20 to 60 Marks.")
end }

Panel.kit = { button = button, box = box, spot = spot, tip = tip, pic = pic, classed = classed, color = color, up = up, did = did, crestOn = crestOn, ICO = ICO, FACE = FACE, W = W_, H = H_ }

----------------------------------------------------------------------
-- The frame
----------------------------------------------------------------------
local ORDER = { "vault", "jobs", "crews", "score", "loot" }
local PHASE = { plan = "Day 1", ["break"] = "Day 8", muster = "Gather", locks = "Locks", warden = "Warden", vault = "Vault", getaway = "Getaway", closed = "After" }
local function short(n) n = max(0, n); local d, h, m = floor(n / 86400), floor(n % 86400 / 3600), floor(n % 3600 / 60); return d > 0 and d .. "d " .. h .. "h" or h > 0 and h .. "h " .. m .. "m" or string.format("%d:%02d", m, floor(n % 60)) end
function Panel:Clock()
    local t, a, b = H:Now(), nil, nil
    if t < H.SHOW_FROM then a, b = "Starts in", short(H.SHOW_FROM - t)
    elseif t < H.FINALE_AT then a, b = "Finale in", short(H.FINALE_AT - t)
    elseif not H:Closed() then a, b = "The cut in", short(H.CLOSE_AT - t)
    else a, b = "Loot until", "Jan 25" end
    ui.clockl:SetText(a); ui.clock:SetText(b)
end
local TX, TS = { 326, 498, 671, 844, 1017 }, { 430, 550, 672, 794, 914 }
local TITLE = { jobs = "My Jobs", loot = "Your Loot" }
function Panel:Build(panel)
    ui = { views = {}, tabs = {}, small = {}, sp = {} }; self.ui = ui
    local c = CreateFrame("Frame", nil, panel); ui.c = c
    c:SetSize(W_, H_); c:SetPoint("CENTER", panel, "CENTER", 0, 0)
    local function fit() local w, h = panel:GetWidth() or 0, panel:GetHeight() or 0; if w > 10 and h > 10 then c:SetScale(min(w / W_, h / H_)) end end
    panel:HookScript("OnSizeChanged", fit); fit()
    if c.SetClipsChildren then c:SetClipsChildren(true) end
    for _, id in ipairs(ORDER) do
        local f = CreateFrame("Frame", nil, c); f:SetAllPoints(); f:SetFrameLevel(c:GetFrameLevel() + 1); f:Hide(); ui.views[id] = f
    end
    -- the top of the page: the date, the watch
    local head = CreateFrame("Frame", nil, c); head:SetAllPoints(); head:SetFrameLevel(c:GetFrameLevel() + 12); ui.head = head
    ui.title = head:CreateFontString(nil, "OVERLAY"); if not pcall(ui.title.SetFont, ui.title, "Interface\\AddOns\\OutlawOS\\Media\\Fonts\\Cinzel-Bold.ttf", 44, "") or not ui.title:GetFont() then KU.font(ui.title, 48, "serifBold") end ui.title:SetTextColor(0.90, 0.76, 0.50); ui.title:SetShadowOffset(2, -2); ui.title:SetShadowColor(0, 0, 0, 0.9); at(ui.title, head, 58, 54)
    ui.sub = NAR(head, 24, TAN, "CENTER")
    ui.clockl = txt(head, 24, "serif", TAN, "CENTER"); ui.clockl:SetPoint("CENTER", head, "TOPLEFT", 1222, -79); ui.clock = txt(head, 31, "serifBold", { 1, 0.82, 0.48 }, "CENTER"); ui.clock:SetPoint("CENTER", head, "TOPLEFT", 1222, -111)
    ui.wg = KU.glow(head, 170, 1, 0.72, 0.3, 0.3, "ARTWORK", 1); ui.wg:SetPoint("CENTER", head, "TOPLEFT", 1127, -100)
    ui.hand = KU.glow(head, 26, 1, 0.9, 0.6, 0.9, "ARTWORK", 2)
    G.Live(head, function(t) ui.wg:SetAlpha(0.24 + 0.12 * sin(t * 2)); ui.hand:ClearAllPoints(); ui.hand:SetPoint("CENTER", head, "TOPLEFT", 1127 + 34 * sin(t), -(102 - 34 * math.cos(t))) end)
    ui.tip = NAR(head, 17, DIM, "CENTER"); ui.tip:SetWidth(460); ui.tip:SetPoint("CENTER", head, "TOPLEFT", 816, -74)
    if self.Tools then self:Tools(head) end
    -- the two rows of tabs, one for each kind of page
    for k, small in ipairs({ false, true }) do
        for i, id in ipairs(ORDER) do
            local b = CreateFrame("Button", nil, c); b:SetSize(small and 116 or 166, small and 34 or 48); b:SetPoint("TOPLEFT", c, "TOPLEFT", (small and TS or TX)[i] - (small and 58 or 83), small and -712 or -660); b:SetFrameLevel(c:GetFrameLevel() + 14)
            b.on = b:CreateTexture(nil, "ARTWORK", nil, 1); G.Pic(b.on, small and "stabon" or "tabon"); b.on:SetSize(small and 120 or 171, small and 40 or 66); b.on:SetPoint("TOPLEFT", c, "TOPLEFT", (small and TS or TX)[i] - (small and 60 or 85), small and -710 or -656)
            b.l = small and NAR(b, 18, TAN, "CENTER") or txt(b, 19, "serifBold", TAN, "CENTER"); b.l:SetPoint("CENTER", c, "TOPLEFT", (small and TS or TX)[i], small and -729 or -684); b.l:SetText(small and VIEW[id].label or up(VIEW[id].label)); if not small and id == "score" then KU.font(b.l, 17, "serifBold") end
            local hl = KU.glow(b, 10, 1, 0.8, 0.4, 0.30, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", -10, 10); hl:SetPoint("BOTTOMRIGHT", 10, -10)
            b:SetScript("OnClick", function() Panel:Show(id) end)
            ui[small and "small" or "tabs"][id] = b
        end
    end
    -- what just happened, the previews
    local bl = CreateFrame("Frame", nil, c); bl:SetAllPoints(); bl:SetFrameLevel(c:GetFrameLevel() + 90)
    ui.toast = box(bl, 0, 0, 400, 38, 0.95); ui.toast:ClearAllPoints(); ui.toast:SetPoint("CENTER", bl, "TOPLEFT", 672, -634); ui.toast:Hide()
    ui.msg = NAR(ui.toast, 19, GREEN, "CENTER"); ui.msg:SetPoint("CENTER")
    ui.pv = {}
    for i, p in ipairs(H.previewOrder) do local b = button(head, PHASE[p], 74, 20, function() H:Preview(p) end, "dark", 11); at(b, head, 500 + (i - 1) * 76, 128); ui.pv[i] = b end
    ui.off = button(bl, "PREVIEW, only you see this. Click to leave", 340, 22, function() H:Preview("off") end, "dark", 12); at(ui.off, bl, 502, 6)
    for i = 1, 26 do local x = bl:CreateTexture(nil, "OVERLAY"); x:SetTexture(KU.GLOW); x:SetBlendMode("ADD"); x:Hide(); ui.sp[i] = { t = x } end
    H:Listen(function() if c:IsVisible() and not ui.soon then ui.soon = true; GuildOS.Compat.After(0.3, function() ui.soon = nil; if c:IsVisible() then Panel:Refresh() end end) end end)
    c:SetScript("OnShow", function() G.Fetch(); Panel:Refresh() end)
    c:SetScript("OnHide", function() G.Drop() end)
    c:SetScript("OnUpdate", function(_, el)
        if ui.burst then pcall(KU.Step, ui, el) end
        if ui.msgAt and ui.toast:IsShown() and (GetTime and GetTime() or 0) - ui.msgAt > 6 then ui.toast:Hide() end
        if ui.view == "score" then local ok, err = pcall(VIEW.score.tick, ui.views.score, el); if not ok and not ui.told then ui.told = true; GuildOS:Print("The Great Heist: " .. tostring(err)) end end
        ui.sec = (ui.sec or 0) + el; if ui.sec > 1 then ui.sec = 0; if ui.view ~= "score" or not H:Live() then self:Clock() end end
    end)
    if C_Timer and C_Timer.NewTicker then GuildOS.Compat.NewTicker(30, function() if c:IsVisible() then pcall(Panel.Refresh, Panel) end end) end
    self:Show(H:Live() and "score" or not H:Mine().r and H:Open() and "jobs" or "vault")
    return c
end
function Panel:Show(id)
    ui.view = id
    local f = ui.views[id]
    if not f.built then
        f.built = true; G.Page(f, VIEW[id].page)
        local ok, err = pcall(VIEW[id].build, f); if not ok then GuildOS:Print("The Great Heist: " .. tostring(err)) end
    end
    for k, f in pairs(ui.views) do f:SetShown(k == id) end
    if self.Close then self:Close(true) end
    if ui.views.jobs.g then ui.views.jobs.g:Hide() end
    self:Refresh()
end
-- What of the page's own furniture shows: a painted page that fills everything (the roles, the crews, a game) has its own.
function Panel:Head()
    local V, id = VIEW[ui.view], ui.view
    local j = ui.views.jobs
    local full = id == "jobs" and (j.pick:IsShown() or j.g ~= nil and j.g:IsShown())
    ui.head:SetShown(V.head ~= nil and not full)
    for k, b in pairs(ui.tabs) do b:SetShown(V.tabs ~= "small" and not full); b.on:SetShown(k == id); color(b.l, k == id and { 1, 0.90, 0.68 } or TAN) end
    for k, b in pairs(ui.small) do b:SetShown(V.tabs == "small"); b.on:SetShown(k == id); color(b.l, k == id and CREAM or TAN) end
    ui.title:SetText(TITLE[id] or ""); ui.sub:ClearAllPoints()
    if V.head == "left" then ui.sub:SetPoint("CENTER", ui.head, "TOPLEFT", 228, -121); ui.sub:SetText(SPAN) elseif V.head == "mid" then ui.sub:SetPoint("CENTER", ui.head, "TOPLEFT", 298, -121); ui.sub:SetText(SPAN .. "  •  Escape & Loot Progress") else ui.sub:SetPoint("LEFT", ui.head, "TOPLEFT", 62, -121); ui.sub:SetText(SPAN) end
    ui.tip:SetText(H:Day() and "Counts double today: |cffffd25c" .. H.EXTRA_NAME[H:Tip()] .. "|r" or "")
end
function Panel:Refresh()
    if not (ui and ui.c) then return end
    local pre = H.demo ~= nil
    for _, b in ipairs(ui.pv) do b:SetShown(H:MayPreview() and not pre) end
    ui.off:SetShown(pre)
    if ui.view ~= "score" or not H:Live() then self:Clock() end
    local over = self.stage and self.stage:IsShown()      -- a side page covers this one: it is painted when that closes
    local ok, err = true, nil
    if not over then ok, err = pcall(VIEW[ui.view].refresh, ui.views[ui.view]) end
    if not ok then GuildOS:Print("The Great Heist: " .. tostring(err)) end
    self:Head()
    if self.Extra then ok, err = pcall(self.Extra, self); if not ok then GuildOS:Print("The Great Heist: " .. tostring(err)) end end
end

----------------------------------------------------------------------
-- A small card at the top of the screen: a door opened, the Big Score is about to start
----------------------------------------------------------------------
function Panel:Card(title, text, view)
    if InCombatLockdown and InCombatLockdown() then self.later = { title, text, view }; return end
    local f = self.card
    if not f then
        f = CreateFrame("Frame", nil, UIParent); self.card = f
        f:SetSize(460, 132); f:SetPoint("TOP", 0, -120); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
        edge(f, 0.80, 0.60, 0.25, 1); local b = fill(f, 0.03, 0.05, 0.11, 0.97, "BACKGROUND", 1); b:SetAllPoints()
        local s = f:CreateTexture(nil, "ARTWORK"); s:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\navicon_heist"); s:SetSize(64, 64); at(s, f, 14, 14)
        f.h = txt(f, 20, "serifBold", GOLD); f.h:SetWidth(360); at(f.h, f, 90, 14)
        f.t = txt(f, 15, "serif", CREAM); f.t:SetWidth(355); f.t:SetWordWrap(true); at(f.t, f, 90, 42)
        f.go = button(f, "Take me there", 150, 32, function() f:Hide(); GuildOS.Festivals:Open("heist"); if ui and f.view then Panel:Show(f.view) end end); f.go:SetPoint("BOTTOMRIGHT", -12, 10)
        f.no = button(f, "Not now", 100, 30, function() f:Hide() end, "dark", 13); f.no:SetPoint("RIGHT", f.go, "LEFT", -8, 0)
    end
    f.h:SetText(title); f.t:SetText(text); f.view = view; f:Show(); self.cardAt = GetTime and GetTime() or 0
    G.Sound("start")
end
H.onDoor = function(i) Panel:Card(H.DOORS[i].name .. " is open!", "Inside for everybody: " .. H.DOORS[i].gift .. ".", "vault") end
-- Every few seconds: the two reminders on the night itself, each once, and what had to wait for the end of a fight.
function H:Remind()
    local me_ = Panel
    if me_.card and me_.card:IsShown() and (GetTime and GetTime() or 0) - (me_.cardAt or 0) > 45 then me_.card:Hide() end
    if me_.later and not (InCombatLockdown and InCombatLockdown()) then local l = me_.later; me_.later = nil; me_:Card(l[1], l[2], l[3]) end
    if self.demo then return end
    local u = self:Now() - self.FINALE_AT
    if u < -600 or u > 420 then return end
    local s = self:Data()
    local k = u < -20 and "soon" or u >= 0 and "live" or nil
    if not k or (s.told and s.told[k]) then return end
    s.told = s.told or {}; s.told[k] = true
    if self.demo == nil and ui and ui.c:IsVisible() and ui.view == "score" then return end
    if k == "soon" then me_:Card("The Big Score in " .. max(1, math.ceil(-u / 60)) .. " minutes", "Four locks, the Warden, the vault. Everybody who is on can join in.", "score")
    else me_:Card("The Big Score is on!", "The lights are out. Get in here!", "score") end
end
