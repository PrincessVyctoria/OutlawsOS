-- UI/PetPal.lua: the pet that keeps you company. It stands on the OutlawOS window on every page but the festivals', wherever you drag it.
-- 3.00.41: it wanders. It walks along the tops of the page's panels, hops from one to the next, pokes a button, comes to see
-- what the mouse is doing and visits a guildmate's pet. It only stops where it covers no text and no button, takes no clicks
-- while it moves, and never presses anything. The pet window > Options, or Low-Power Mode, keeps it in its place.
-- Click it to pet it, right-click for My Pets. It dozes off when it is left alone. One picture, and it only moves while the
-- window is open.
local GuildOS = _G.GuildOS
local P, B = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle
if not (P and B) then return end
local C = {}
GuildOS.PetPal = C

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local SIZE, NAP = 104, 120
local sin, max, min = math.sin, math.max, math.min

local function host() return _G.GuildOSWindow end
local function spot() local d = P:DB(); return d and d.spot end
local function place()
    local f, w = C.f, host()
    if C.roam and C.at then return end      -- it is somewhere of its own
    local s, W, H = spot(), w:GetWidth() or 0, w:GetHeight() or 0
    local x, y = s and s.x or 0.94, s and s.y or 0.10
    f:ClearAllPoints(); f:SetPoint("CENTER", w, "BOTTOMLEFT", max(SIZE / 2, min(W - SIZE / 2, x * W)), max(SIZE / 2, min(H - SIZE / 2, y * H)))
end
local function voice()
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.petNoVoice or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, MEDIA .. "v_" .. (B.VOICE[C.id] or "cat") .. "_a.mp3", GuildOS:SoundChannel("Master"))
end
local function build()
    local f = CreateFrame("Button", nil, host()); C.f = f
    f:SetSize(SIZE, SIZE); f:SetFrameLevel((host():GetFrameLevel() or 1) + 60); f:SetMovable(true)
    f.shadow = f:CreateTexture(nil, "BACKGROUND"); f.shadow:SetTexture(MEDIA .. "bits"); f.shadow:SetTexCoord(0.502, 0.748, 0.504, 0.996); f.shadow:SetSize(SIZE * 0.72, SIZE * 0.17); f.shadow:SetPoint("CENTER", f, "BOTTOM", 0, 7)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.say = f:CreateTexture(nil, "OVERLAY"); f.say:SetPoint("BOTTOMLEFT", f, "TOP", 4, -22)
    f.heart = f:CreateTexture(nil, "OVERLAY", nil, 1); f.heart:Hide()
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp"); f:RegisterForDrag("LeftButton")
    f:SetScript("OnClick", function(_, btn)
        C.last = C.t
        if btn == "RightButton" then if GuildOS.PetsPage then GuildOS.PetsPage:Go() end return end
        if not C.happy or C.t - C.happy > 1.4 then
            C.happy = C.t; voice()
            if not C.guest then
                local n, treat = P:Stroke(C.id)
                if treat and GuildOS.Print then GuildOS:Print(P:Called(C.id) .. " found a " .. P.TREAT_NAME[treat]:lower() .. " for being petted! Feed it on My Pets.") end
            end
        end
    end)
    f:SetScript("OnDragStart", function() C.go = nil; f:StartMoving(); C.drag = true; if GameTooltip then GameTooltip:Hide() end end)
    f:SetScript("OnDragStop", function()
        f:StopMovingOrSizing(); C.drag = nil
        local w = host()
        local x, y = f:GetCenter()
        local l, b, W, H = w:GetLeft(), w:GetBottom(), w:GetWidth(), w:GetHeight()
        if x and l and W > 0 and H > 0 then P:DB().spot = { x = (x - l) / W, y = (y - b) / H } end
        if C.roam and x and l then C:Stay(x - l, y - b) else place() end
    end)
    f:SetScript("OnEnter", function() C.last = C.t; if GameTooltip and not C.drag then GameTooltip:SetOwner(f, "ANCHOR_TOP"); GameTooltip:SetText(C.guest and P.NameOf(C.id, 1) or P:Called(C.id), 1, 0.84, 0.47); GameTooltip:AddLine("Click to pet. Drag to move. Right-click for My Pets.", 1, 1, 1); GameTooltip:Show() end end)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f:SetScript("OnShow", function() C.last = C.t; C:Refresh() end)
    f:SetScript("OnUpdate", function(_, el) if not C.Away(f) then C:Tick(el) end end)
end
-- No pets on a festival's pages (3.14.02): they have scenes and games of their own. The frame stays, unseen and out of the mouse's way.
function C.Away(f)
    local w, F = host(), GuildOS.Festivals
    local tab = w and w.activeTab
    local away = tab ~= nil and (tab == "festivals" or F and F.BY_ID and F.BY_ID[tab] ~= nil) or false
    if away ~= (f.away or false) then
        f.away = away; f:SetAlpha(away and 0 or 1)
        if away and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(f) then GameTooltip:Hide() end
        if not away then f:EnableMouse(true) end
    end
    if away and f:IsMouseEnabled() then f:EnableMouse(false) end
    return away
end
C.t, C.last, C.acc = 0, 0, 0
function C:Greet() self.happy, self.last = self.t, self.t; voice() end

-- preview: any pet comes by for 12 seconds. Nothing is saved.
function C:Visit(id)
    self.guest = id
    self.visit = (self.visit or 0) + 1
    local n = self.visit
    self:Refresh(); self:Greet()
    GuildOS.Compat.After(12, function() if C.visit == n then C.guest = nil; C:Refresh() end end)
end

function C:Refresh()
    if self.busy or not host() then return end
    local d = P:DB()
    local id = self.guest or d and d.pal      -- guest: /petpreview, somebody else's pet for a moment
    if not (id and (self.guest or d.own[id])) or P.Off() and not self.guest then
        if self.f then self.f:Hide(); self.f.tex:SetTexture(nil); self.key = nil end
        return
    end
    self.busy = true
    if not self.f then build() end
    self.id = id
    self.f.tex.outfit = not self.guest and P:Outfit(id) or nil
    local key = B.Sheet(id, P:Level(id), not self.guest and P:Founder(id))
    if key ~= self.key then self.key = key; self.f.tex:SetTexture(MEDIA .. "pet_" .. key) end
    self:Mode(); place(); self.f:Show()
    self.busy = nil
end
function C:Tick(el)
    self.t = self.t + el; self.acc = self.acc + el
    if self.acc < (self.go and 0.012 or 0.05) or not self.key then return end
    local el0 = self.acc
    self.acc = 0
    local f, t = self.f, self.t
    local h = self.happy and t - self.happy
    local glad, nap = h and h < 1.4, t - self.last > NAP
    local fr = glad and 3 or (nap or t % 3.9 < 0.15) and 2 or 1
    if t - (self.modeAt or 0) > 1 then self.modeAt = t; if self:MayRoam() ~= (self.roam or false) then self:Refresh() end end
    if self.roam then return self:RoamTick(el0, glad, nap, fr) end
    B.Put(f.tex, f, self.key, fr, SIZE / 2, SIZE - 7 - (glad and 7 * math.abs(sin(h * 8)) or 0), SIZE + 1.5 * sin(t * (nap and 1.2 or 2.6)), self.left)
    B.Item(f.say, nap and "emotes_sleep" or nil, 34)
    f.heart:SetShown(glad or false)
    if glad then B.Item(f.heart, "auras_heart", 20); f.heart:SetPoint("CENTER", f, "TOP", 14 + 5 * sin(h * 6), -20 + h * 24); f.heart:SetAlpha(min(1, (1.4 - h) * 2)) end
end


----------------------------------------------------------------------
-- Wandering
----------------------------------------------------------------------
local WEE, FOOT = 66, 5              -- its size while it wanders, and how far its feet are above the frame's edge
local REST, DROPPED = { 7, 17 }, 90  -- seconds between two walks, and how long it stays where it was put down
local BW, BH = 27, 52                -- half its width and its height, for what it may cover
local random, floor, abs = math.random, math.floor, math.abs
local function settings() return GuildOS.db and GuildOS.db.settings or {} end
function C:MayRoam()
    local st = settings()
    return not (st.petNoWander or st.quietMode or self.guest or (GuildOS.Pace and GuildOS.Pace:Low()))
end
function C:Mode()
    local roam = self:MayRoam()
    if roam == (self.roam or false) then return end
    self.roam, self.at, self.go, self.scan, self.left = roam or nil, nil, nil, nil, nil
    local f, k = self.f, roam and WEE or SIZE
    f:SetSize(k, k); f.shadow:SetSize(k * 0.72, k * 0.17); f:EnableMouse(true); f.shadow:SetAlpha(1)
    self.nextAt = self.t + 2
end
local function stand(x, y)           -- x and y of its feet, from the window's lower left corner
    C.at = { x = x, y = y }
    C.f:ClearAllPoints(); C.f:SetPoint("BOTTOM", host(), "BOTTOMLEFT", x, y - FOOT)
end
-- Put down by hand: there it stays for a while.
function C:Stay(x, y) self.go = nil; stand(x, y - WEE / 2 + FOOT); self.f:EnableMouse(true); self.nextAt = self.t + DROPPED end

-- What is on the page: panels to walk on, buttons and lines of text to keep clear of. A few dozen frames at a time.
local function look()
    local w, out = host(), { led = {}, no = {}, btn = {} }
    local ws, wl, wb = w:GetEffectiveScale(), w:GetLeft(), w:GetBottom()
    out.W, out.H = w:GetWidth(), w:GetHeight()
    local n = 0
    local function rect(o, cl)
        local l, b, rw, rh = o:GetLeft(), o:GetBottom(), o:GetWidth(), o:GetHeight()
        if not (l and b and rw and rh) then return end
        local k = (o.GetEffectiveScale and o:GetEffectiveScale() or cl.s) / ws
        l, b, rw, rh = l * k - wl, b * k - wb, rw * k, rh * k
        return l, b, l + rw, b + rh
    end
    local function walk(f, cl, deep)
        if deep > 9 or n > 2500 or f == C.f or (f.IsForbidden and f:IsForbidden()) or not f:IsShown() then return end
        n = n + 1
        if n % 40 == 0 then coroutine.yield() end
        local l, b, r1, t = rect(f, cl)
        local kind = f:GetObjectType()
        if l then
            local seen = r1 > cl.l and l < cl.r and t > cl.b and b < cl.t
            if f.ledge and seen and r1 - l >= 150 and t - b >= 40 and t <= cl.t + 2 then out.led[#out.led + 1] = { l = max(l, cl.l), r = min(r1, cl.r), y = t } end
            if seen and (kind == "Button" or kind == "CheckButton" or kind == "EditBox" or kind == "Slider") and f:IsMouseEnabled() and (t - b) < 90 then
                out.no[#out.no + 1] = { l, b, r1, t }
                if kind == "Button" and r1 - l >= 64 and t - b >= 16 and t - b <= 52 and t <= cl.t and b >= cl.b and f.LockHighlight then out.btn[#out.btn + 1] = { l = l, r = r1, y = t, f = f } end
            end
            if kind == "ScrollFrame" then cl = { l = max(cl.l, l), r = min(cl.r, r1), b = max(cl.b, b), t = min(cl.t, t), s = cl.s } end
        end
        cl = { l = cl.l, r = cl.r, b = cl.b, t = cl.t, s = f:GetEffectiveScale() }
        for i = 1, select("#", f:GetRegions()) do
            local g = select(i, f:GetRegions())
            if g:GetObjectType() == "FontString" and g:IsShown() and (g:GetText() or "") ~= "" then
                local a, c, d, e = rect(g, cl)
                if a then
                    local tw = (g:GetStringWidth() or 0) * cl.s / ws
                    local j = g:GetJustifyH()
                    if tw > 0 and tw < d - a then if j == "RIGHT" then a = d - tw elseif j == "CENTER" then local m = (a + d) / 2; a, d = m - tw / 2, m + tw / 2 else d = a + tw end end
                    out.no[#out.no + 1] = { a, c, d, e }
                end
            end
        end
        for i = 1, select("#", f:GetChildren()) do walk((select(i, f:GetChildren())), cl, deep + 1) end
    end
    local page = w.tabPanels and w.activeTab and w.tabPanels[w.activeTab]
    if page then walk(page, { l = 8, r = out.W - 8, b = 30, t = out.H - 30, s = page:GetEffectiveScale() }, 1) end
    return out
end
C.Look = look
local function free(o, x, y, but)
    if x - BW < 6 or x + BW > o.W - 6 or y < 8 or y + BH > o.H - 24 then return false end
    for _, q in ipairs(o.no) do
        if q[1] < x + BW - 3 and q[3] > x - BW + 3 and q[2] < y + BH - 6 and q[4] > y + 2 and q ~= but then return false end
    end
    return true
end
-- Every place it could stand: along the top of each panel, and on a few buttons.
function C.Spots(o)
    local out = {}
    for i, g in ipairs(o.led) do
        for x = g.l + BW + 6, g.r - BW - 6, 34 do if free(o, x, g.y) then out[#out + 1] = { x = x, y = g.y, g = i } end end
    end
    for i, g in ipairs(o.btn) do
        local x = (g.l + g.r) / 2
        if free(o, x, g.y) then out[#out + 1] = { x = x, y = g.y, g = -i, btn = g.f } end
    end
    return out
end
local function home()
    local s, W, H = spot(), host():GetWidth(), host():GetHeight()
    return { x = max(BW, min(W - BW, (s and s.x or 0.94) * W)), y = max(10, min(H - WEE, (s and s.y or 0.10) * H - SIZE / 2 + 7)), g = 0 }
end
local function mouse()
    local w = host()
    if not (GetCursorPosition and w:IsMouseOver()) then return end
    local x, y = GetCursorPosition()
    local k = w:GetEffectiveScale()
    return x / k - w:GetLeft(), y / k - w:GetBottom()
end
-- Where to now? Usually somewhere near. Sometimes to a button, the mouse, a visiting pet, or home.
function C.Pick(o, at, mx, my, guest)
    local all, r1 = C.Spots(o), random()
    if guest and r1 < 0.18 then return { x = guest.x, y = guest.y, g = 0, hi = true } end
    if #all == 0 then return home() end
    local function near(x, y, least, test)
        local best, bd
        for _, q in ipairs(all) do
            local d = abs(q.x - x) + abs(q.y - y)
            if d >= least and (not test or test(q)) and (not bd or d < bd) then best, bd = q, d end
        end
        return best, bd
    end
    if mx and r1 < 0.36 then
        local q, d = near(mx, my, 60)
        if q and d < 420 and abs(q.x - at.x) + abs(q.y - at.y) > 40 then q.mouse = true; return q end
    end
    if r1 > 0.94 then return home() end
    if at.g and random() < 0.4 then      -- a stroll along the panel it is on
        local along = {}
        for _, q in ipairs(all) do if q.g == at.g and abs(q.x - at.x) > 60 and abs(q.x - at.x) < 400 then along[#along + 1] = q end end
        if #along > 0 then return along[random(#along)] end
    end
    local want = r1 > 0.74
    local some = {}
    for _, q in ipairs(all) do
        local d = abs(q.x - at.x) + abs(q.y - at.y)
        if d > 50 and ((q.btn ~= nil) == want) then some[#some + 1] = { q, d } end
    end
    if #some == 0 then return all[random(#all)] end
    table.sort(some, function(a, b) return a[2] < b[2] end)
    return some[random(1, max(1, floor(#some * 0.45)))][1]
end
-- On the way: on foot along one panel, else a leap. Birds and dragons glide, and what carries a shell takes its time.
function C.Way(at, to, id)
    local sp = P.SPECIES[id] or P.SPECIES.cat
    local fly, slow = sp[1] == "feather", sp[1] == "shell"
    local dx, dy = to.x - at.x, to.y - at.y
    local d = math.sqrt(dx * dx + dy * dy)
    if abs(dy) < 5 and abs(dx) < 420 and to.g == at.g then return { kind = "walk", dur = max(0.4, abs(dx) / (slow and 52 or 92)) } end
    return { kind = fly and "fly" or "hop", dur = max(0.45, min(2.2, d / (fly and 330 or slow and 460 or 560))) , up = fly and 26 + d * 0.05 or 34 + d * 0.10 }
end
function C:Set(to)
    if not to then return end
    local way = C.Way(self.at, to, self.id)
    way.a, way.b, way.t, way.wait = { x = self.at.x, y = self.at.y }, to, 0, way.kind ~= "walk" and 0.22 or 0
    self.go, self.left = way, to.x < self.at.x or nil
    if abs(to.x - self.at.x) < 2 then self.left = nil end
    self.f:EnableMouse(false); if GameTooltip and GameTooltip:IsOwned(self.f) then GameTooltip:Hide() end
end
-- What it makes of a page, now and then.
local MOOD = { shop = "love", movies = "laugh", raffle = "shock", raidnight = "taunt", raids = "taunt", recipes = "shock", roster = "gg" }
function C:Arrive()
    local to = self.go.b
    self.go = nil
    stand(to.x, to.y); self.at.g, self.land = to.g, self.t
    self.f:EnableMouse(true)
    self.nextAt = self.t + REST[1] + random() * (REST[2] - REST[1])
    self.eye = to.mouse and self.t + 6 or random() < 0.35 and self.t + 5 or nil
    if to.btn and to.btn:IsVisible() and to.btn.LockHighlight then
        local b = to.btn
        pcall(b.LockHighlight, b); self.poke = self.t
        GuildOS.Compat.After(0.45, function() pcall(b.UnlockHighlight, b) end)
    end
    if to.hi then
        self.happy = self.t
        local G = GuildOS.PetCompany
        if G and G.v and G.v:IsShown() then G.hop = GetTime(); self.left = to.x > (G.x or 0) or nil end
    elseif random() < 0.22 then
        local w = host()
        self.mood, self.moodAt = MOOD[w.activeTab or ""] or ({ "love", "laugh", "gg" })[random(3)], self.t
    end
end
function C:Turn()       -- another page: what it stood on is gone
    if self.roam and self.at then self.scan, self.nextAt, self.go = nil, self.t + 0.5, nil; self.f:EnableMouse(true) end
end
function C:RoamTick(el, glad, nap, fr)
    local f, t = self.f, self.t
    if not self.at then      -- it comes in from the side
        local h = home()
        stand(h.x > host():GetWidth() / 2 and host():GetWidth() - BW or BW, h.y); self:Set(h)
    end
    local w = host()
    if w.activeTab ~= self.tab then self.tab = w.activeTab; if self.t > 3 then self:Turn() end end
    local size, foot, sq = WEE, WEE - FOOT, 1
    local y = 0
    local g = self.go
    if g then
        if g.wait > 0 then g.wait = g.wait - el; sq = 0.90
        else
            g.t = min(1, g.t + el / g.dur)
            local k = g.kind == "walk" and g.t or g.t * g.t * (3 - 2 * g.t)
            stand(g.a.x + (g.b.x - g.a.x) * k, g.a.y + (g.b.y - g.a.y) * k)
            if g.kind == "walk" then y = 4 * abs(sin(t * 11))
            else y = g.up * 4 * g.t * (1 - g.t) + (g.kind == "fly" and 4 * sin(t * 14) or 0); fr = g.kind == "hop" and 3 or fr end
            f.shadow:SetAlpha(max(0.15, 1 - y / 60))
            if g.t >= 1 then f.shadow:SetAlpha(1); self:Arrive() end
        end
    else
        local since = t - (self.land or -9)
        if since < 0.16 then sq = 0.92 end
        if self.eye and t < self.eye then
            local mx = mouse()
            if mx and abs(mx - self.at.x) > 12 then self.left = mx < self.at.x or nil end
        end
        if glad then y = 7 * abs(sin((t - self.happy) * 8))
        elseif self.poke and t - self.poke < 0.5 then y = 9 * abs(sin((t - self.poke) * 12)) end
        local G = B.s or self.drag or InCombatLockdown and InCombatLockdown() or f:IsMouseOver()
        if nap and t - self.last > NAP + 40 then self.last = t; self.nextAt = t end      -- slept enough
        if G then self.nextAt = max(self.nextAt or 0, t + 3)
        elseif nap then self.nextAt = max(self.nextAt or 0, t + 1)
        elseif t >= (self.nextAt or 0) and not glad then
            self.scan = self.scan or coroutine.create(look)
            local ok, o = coroutine.resume(self.scan)
            if coroutine.status(self.scan) == "dead" then
                self.scan, self.nextAt = nil, t + 8
                if ok and type(o) == "table" then
                    local mx, my = mouse()
                    local PC = GuildOS.PetCompany
                    local v = PC and PC.v and PC.v:IsShown() and PC.x and { x = max(BW, min(o.W - BW, PC.x + (PC.x > o.W / 2 and -74 or 74))), y = PC.y } or nil
                    self:Set(C.Pick(o, self.at, mx, my, v))
                elseif not ok then self.nextAt = t + 120; self.err = o end
            end
        end
    end
    B.Put(f.tex, f, self.key, fr, size / 2, foot - y, (size + 1.0 * sin(t * (nap and 1.2 or 2.6))) * sq, self.left)
    local mood = self.mood and t - self.moodAt < 2.4 and self.mood
    B.Item(f.say, not g and (nap and "emotes_sleep" or mood and "emotes_" .. mood) or nil, 26)
    f.heart:SetShown(glad and not g or false)
    if glad and not g then local h = t - self.happy; B.Item(f.heart, "auras_heart", 16); f.heart:SetPoint("CENTER", f, "TOP", 10 + 4 * sin(h * 6), -12 + h * 18); f.heart:SetAlpha(min(1, (1.4 - h) * 2)) end
end

if hooksecurefunc and GuildOS.UI and GuildOS.UI.OpenWindow then hooksecurefunc(GuildOS.UI, "OpenWindow", function() if not C.f then GuildOS:SafeCall(C.Refresh, C) end end) end
