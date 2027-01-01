-- UI/PetCompany.lua: a companion in company. A guildmate's pet that comes by for the day and greets yours, your companion
-- cheering when you level or win something epic, asleep beside the AFK screen, and [Pet: ...] links in chat.
local GuildOS = _G.GuildOS
local P, B, C, L = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetPal, GuildOS and GuildOS.PetLife
if not (P and B and C and L) then return end
local G = {}
GuildOS.PetCompany = G

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD = { 0.95, 0.91, 0.82 }, { 1.00, 0.84, 0.47 }
local sin, abs, min, max = math.sin, math.abs, math.min, math.max
local function settings() return GuildOS.db and GuildOS.db.settings or {} end
local function clock() return GetTime and GetTime() or 0 end
local function txt(...) return GuildOS.MarksPanel.txt(...) end
local function voice(id)
    local st = settings()
    if st.petMute or st.petNoVoice or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, MEDIA .. "v_" .. (B.VOICE[id] or "cat") .. "_a.mp3", GuildOS:SoundChannel("Master"))
end
local function shadow(f, w)
    local s = f:CreateTexture(nil, "BACKGROUND"); s:SetTexture(MEDIA .. "bits"); s:SetTexCoord(0.502, 0.748, 0.504, 0.996); s:SetSize(w * 0.72, w * 0.17); s:SetPoint("CENTER", f, "BOTTOM", 0, 7)
    return s
end

----------------------------------------------------------------------
-- The visitor stands next to your companion, on the OutlawOS window
----------------------------------------------------------------------
local SIZE = 92
local function host() return _G.GuildOSWindow end
function G:Guest()
    local v = L:Visitor()
    local f = self.v
    if not (v and host()) or settings().petNoVisit then if f then f:Hide() end return end
    if not f then
        f = CreateFrame("Button", nil, host()); self.v = f
        f:SetSize(SIZE, SIZE); f:SetFrameLevel((host():GetFrameLevel() or 1) + 59); f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        shadow(f, SIZE)
        f.tex = f:CreateTexture(nil, "ARTWORK")
        f.heart = f:CreateTexture(nil, "OVERLAY"); B.Item(f.heart, "auras_heart", 18); f.heart:Hide()
        f:SetScript("OnClick", function(_, btn)
            if btn == "RightButton" then L:SendHome(); f:Hide(); if GameTooltip then GameTooltip:Hide() end return end
            if IsShiftKeyDown and IsShiftKeyDown() then local ok, why = L:Send(f.info.who, f.info.e.id, f.info.e); if GuildOS.Print then GuildOS:Print(why) end; G:Bubble(why); if ok then G.hop = clock() end
            else G.hop = clock(); voice(f.info.e.id) end
        end)
        f:SetScript("OnEnter", function()
            if not GameTooltip then return end
            local i = f.info
            GameTooltip:SetOwner(f, "ANCHOR_TOP"); GameTooltip:SetText(i.e.name .. " is visiting", 1, 0.84, 0.47); GameTooltip:AddLine(i.name .. "'s " .. P.NameOf(i.e.id, i.e.lv) .. ", level " .. i.e.lv, 1, 1, 1)
            GameTooltip:AddLine("Click to pet it. Shift-click to give it one of your treats. Right-click to send it home for today.", 0.7, 0.9, 0.7, true); GameTooltip:Show()
        end)
        f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        f:SetScript("OnShow", function() G.came = clock() end)
        f:SetScript("OnUpdate", function(_, el) if not C.Away(f) then G:GuestTick(el) end end)
        f:SetScript("OnHide", function() f.tex:SetTexture(nil); f.key = nil end)
    end
    f.info = v; f:Show()
    self:Stand()
end
-- What the visitor answers, in a bubble over its head.
function G:Bubble(t)
    local f = self.v
    if not (f and f:IsShown() and type(t) == "string") then return end
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(f) then GameTooltip:Hide() end      -- it would cover the bubble
    local b = self.b
    if not b then
        b = CreateFrame("Frame", nil, f); self.b = b; b:SetFrameLevel(f:GetFrameLevel() + 3)
        b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetAllPoints(); b.edge:SetColorTexture(0.80, 0.62, 0.28, 1)
        b.bg = b:CreateTexture(nil, "BORDER"); b.bg:SetPoint("TOPLEFT", 1, -1); b.bg:SetPoint("BOTTOMRIGHT", -1, 1); b.bg:SetColorTexture(0.05, 0.08, 0.15, 0.97)
        b.t = txt(b, 14, IVORY, "CENTER", true); b.t:SetPoint("CENTER"); b.t:SetWidth(204); b.t:SetWordWrap(true)
    end
    b.t:SetText(t); b:SetSize(224, (b.t:GetStringHeight() or 16) + 18)
    local half, w = 112, host():GetWidth() or 0      -- never past the edge of the window
    local off = max(half - (self.x or half), min(0, w - half - (self.x or 0)))
    b:ClearAllPoints(); b:SetPoint("BOTTOM", f, "TOP", off, 2); b:Show(); self.bt = clock()
end
L.tell[#L.tell + 1] = function(t, good) if good and G.v and G.v:IsShown() then G.hop = clock(); voice(G.v.info.e.id) end G:Bubble(t) end
-- Beside the companion, on the side where there is room; at the companion's usual spot when there is none.
function G:Stand()
    local f, w, c = self.v, host(), C.f
    local W, H = w:GetWidth() or 0, w:GetHeight() or 0
    local s = P:DB().spot
    local x, y = (s and s.x or 0.94) * W, (s and s.y or 0.10) * H
    local both = c and c:IsShown() and not C.roam      -- one that wanders comes by when it likes
    self.left = x > W / 2
    if both then x = x + (self.left and -88 or 88) end
    f:ClearAllPoints(); f:SetPoint("CENTER", w, "BOTTOMLEFT", max(SIZE / 2, min(W - SIZE / 2, x)), max(SIZE / 2, min(H - SIZE / 2, y - 4)))
    self.x, self.y = max(SIZE / 2, min(W - SIZE / 2, x)), max(4, max(SIZE / 2, min(H - SIZE / 2, y - 4)) - SIZE / 2 + 7)
    f.key = B.Sheet(f.info.e.id, f.info.e.lv, f.info.e.f); f.tex:SetTexture(MEDIA .. "pet_" .. f.key); f.tex.outfit = f.info.e.w
    if not C.roam then C.left = both and not self.left or nil end      -- they look at each other
end
function G:GuestTick(el)
    self.acc = (self.acc or 0) + el
    if self.acc < 0.05 then return end
    self.acc = 0
    local f, t = self.v, clock()
    if not f.key then return end
    if self.b and self.b:IsShown() and t - (self.bt or 0) > 6 then self.b:Hide() end
    local both = C.f and C.f:IsShown() and not C.roam
    -- a hello when it arrives, and again now and then
    local u = t - (self.came or 0) - 1.2
    if both and u >= 0 and u % 45 < 0.06 and (not self.hi or t - self.hi > 5) then self.hi = t; self.hop = t; C.happy = C.t; C.last = C.t end
    local h = self.hop and t - self.hop
    local glad = h and h < 1.4
    B.Put(f.tex, f, f.key, glad and 3 or (t + 1.7) % 4.3 < 0.15 and 2 or 1, SIZE / 2, SIZE - 7 - (glad and 7 * abs(sin(h * 8)) or 0), SIZE + 1.5 * sin(t * 2.4), not self.left)
    f.heart:SetShown(glad or false)
    if glad then f.heart:SetPoint("CENTER", f, "TOP", 12 + 5 * sin(h * 6), -18 + h * 22); f.heart:SetAlpha(min(1, (1.4 - h) * 2)) end
end
if hooksecurefunc then
    hooksecurefunc(C, "Refresh", function() if C.f and C.f:IsShown() then GuildOS:SafeCall(G.Guest, G) end end)
    if GuildOS.UI and GuildOS.UI.OpenWindow then hooksecurefunc(GuildOS.UI, "OpenWindow", function() GuildOS:SafeCall(G.Guest, G) end) end
end

----------------------------------------------------------------------
-- A cheer: the companion pops up at the bottom of the screen for a moment. Never in combat.
----------------------------------------------------------------------
local STAY = 4.6
function G:Cheer(text, id)
    local d = P:DB()
    id = id or d and d.pal
    if not (d and id and d.own[id]) or settings().petNoCheer then return end
    if InCombatLockdown and InCombatLockdown() then self.later = { text, id }; return end
    local f = self.c
    if not f then
        f = CreateFrame("Frame", nil, UIParent); self.c = f
        f:SetSize(340, 130); f:SetPoint("BOTTOM", 0, 190); f:SetFrameStrata("MEDIUM")
        f.pet = CreateFrame("Frame", nil, f); f.pet:SetSize(120, 120); f.pet:SetPoint("BOTTOMLEFT", 0, 0); shadow(f.pet, 120)
        f.tex = f.pet:CreateTexture(nil, "ARTWORK")
        f.edge = f:CreateTexture(nil, "BACKGROUND"); f.edge:SetSize(214, 52); f.edge:SetPoint("LEFT", f.pet, "RIGHT", 4, 14); f.edge:SetColorTexture(0.80, 0.62, 0.28, 1)
        f.bg = f:CreateTexture(nil, "BORDER"); f.bg:SetPoint("TOPLEFT", f.edge, 1, -1); f.bg:SetPoint("BOTTOMRIGHT", f.edge, -1, 1); f.bg:SetColorTexture(0.05, 0.08, 0.15, 0.95)
        f.t = txt(f, 15, IVORY, "CENTER", true); f.t:SetPoint("CENTER", f.edge); f.t:SetWidth(200); f.t:SetWordWrap(true)
        f:Hide()
    end
    self.ct, self.cid = 0, id
    f.t:SetText(text); f.key = B.Sheet(id, P:Level(id), P:Founder(id)); f.tex:SetTexture(MEDIA .. "pet_" .. f.key); f.tex.outfit = P:Outfit(id)
    f:SetAlpha(0); f:Show(); voice(id)
    f:SetScript("OnUpdate", function(_, el) G:CheerTick(el) end)
    return true
end
function G:CheerTick(el)
    local f = self.c
    self.ct = self.ct + el
    local t = self.ct
    if t > STAY then f:SetScript("OnUpdate", nil); f:Hide(); f.tex:SetTexture(nil); return end
    f:SetAlpha(min(1, t * 5, (STAY - t) * 2.5))
    B.Put(f.tex, f.pet, f.key, 3, 60, 112 - (t < 2.6 and 16 * abs(sin(t * 6)) or 0), 118, false)
end
local LOOT = 90
function G:Loot(msg, who)
    if type(msg) ~= "string" or settings().petNoCheer or (self.lootAt and clock() - self.lootAt < LOOT) then return end
    local mine = GuildOS.Compat.PlayerName()
    who = type(who) == "string" and who:match("^([^-]+)") or ""
    if not mine or (who ~= mine and who ~= (UnitName and UnitName("player"))) then return end
    local epic = msg:find("a335ee", 1, true) or msg:find("cnIQ4", 1, true)
    if not (epic or msg:find("ff8000", 1, true) or msg:find("cnIQ5", 1, true)) then return end
    self.lootAt = clock()
    self:Cheer(epic and "Ooh, purple! Can I sniff it?" or "ORANGE?! We are famous!")
end
local LEVEL = { "Level %d! I knew you could do it!", "Level %d! You smell stronger.", "Level %d! Does that mean a treat?" }
do
    local f = CreateFrame("Frame")
    local R = GuildOS.Compat and GuildOS.Compat.RegisterEvent
    if R then for _, e in ipairs({ "PLAYER_LEVEL_UP", "CHAT_MSG_LOOT", "PLAYER_REGEN_ENABLED", "PLAYER_FLAGS_CHANGED" }) do R(f, e) end end
    f:SetScript("OnEvent", function(_, ev, a, b)
        local X = GuildOS.Compat.IsSecret
        if ev == "CHAT_MSG_LOOT" then if not (X and X(a, b)) then GuildOS:SafeCall(G.Loot, G, a, b) end
        elseif ev == "PLAYER_LEVEL_UP" then
            if X and X(a) then return end
            GuildOS.Compat.After(2, function() GuildOS:SafeCall(G.Cheer, G, string.format(LEVEL[math.random(1, #LEVEL)], tonumber(a) or 0)) end)
        elseif ev == "PLAYER_REGEN_ENABLED" then
            if G.later then local l = G.later; G.later = nil; GuildOS:SafeCall(G.Cheer, G, l[1], l[2]) end
        elseif a == "player" then GuildOS:SafeCall(G.Away, G) end
    end)
end

----------------------------------------------------------------------
-- Asleep while you are away
----------------------------------------------------------------------
function G:Away()
    local A = GuildOS.AFKScreen
    local away = A and A.PlayerIsAFK and A.PlayerIsAFK()
    if away and not self.since then self.since = clock()
    elseif not away and self.since then local s = clock() - self.since; self.since = nil; L:Nap(s) end
end
function G:Bed()
    local A, d = GuildOS.AFKScreen, P:DB()
    local host_ = A and A.frame and A.frame.body
    local id = d and d.pal
    local f = self.b
    if not (host_ and id and d.own[id]) then if f then f:Hide() end return end
    if not f then
        f = CreateFrame("Frame", nil, host_); self.b = f
        f:SetSize(150, 150); f:SetFrameLevel((host_:GetFrameLevel() or 1) + 12)
        f.bed = f:CreateTexture(nil, "BACKGROUND", nil, 1); f.bed:SetPoint("BOTTOM", 0, 2)
        f.tex = f:CreateTexture(nil, "ARTWORK"); f.z = f:CreateTexture(nil, "OVERLAY"); f.z:SetPoint("BOTTOMLEFT", f, "TOP", 18, -34)
        f.n = txt(f, 13, GOLD, "CENTER", true); f.n:SetPoint("LEFT", f, "RIGHT", 4, -30)
        f:SetScript("OnUpdate", function(_, el)
            f.acc = (f.acc or 0) + el
            if f.acc < 0.07 or not f.key then return end
            f.acc = 0
            local t = clock()
            B.Put(f.tex, f, f.key, 2, 75, 128, 122 + 2.5 * sin(t * 1.2), false); f.z:SetAlpha(0.65 + 0.35 * sin(t * 1.6))
        end)
        f:SetScript("OnHide", function() f.tex:SetTexture(nil); f.key = nil; B.Item(f.bed, nil); B.Item(f.z, nil) end)
    end
    f:ClearAllPoints(); f:SetPoint("BOTTOM", host_, "BOTTOMRIGHT", -290, (A.frame.art and 80 + 510 or 46 + 400) - 4)
    f:Show()
    f.key = B.Sheet(id, P:Level(id), P:Founder(id)); f.tex:SetTexture(MEDIA .. "pet_" .. f.key); f.tex.outfit = P:Outfit(id)
    B.Item(f.bed, "props_cushion", 132); B.Item(f.z, "emotes_sleep", 40)
    f.n:SetText(P:Called(id) .. " is having a nap")
end
-- UI/AFKScreen.lua loads after this file, so its door is only there a moment later.
GuildOS.Compat.After(1, function()
    if hooksecurefunc and GuildOS.AFKScreen and GuildOS.AFKScreen.Show then hooksecurefunc(GuildOS.AFKScreen, "Show", function() GuildOS:SafeCall(G.Bed, G) end) end
end)

----------------------------------------------------------------------
-- Links in chat
----------------------------------------------------------------------
local function filter(_, _, msg, author, ...)
    if GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(msg, author) then return false end
    local ok, new = pcall(L.Linkify, msg, author)
    if ok and new then return false, new, author, ... end
    return false
end
local seen, at = nil, 0
function G.OnLink(link)
    if type(link) ~= "string" or (GuildOS.Compat.IsSecret and GuildOS.Compat.IsSecret(link)) then return end
    local id, lv, name, who = link:match("^addon:outlawos:pet:(%l+):(%d+):([^:]*):(.*)$")
    lv = tonumber(lv)
    if not (id and P.SPECIES[id] and lv and lv >= 1 and lv <= P.MAX_LEVEL) then return end
    if link == seen and clock() - at < 0.2 then return end      -- both ways of hearing a click fire
    seen, at = link, clock()
    if ItemRefTooltip and ItemRefTooltip:IsShown() then ItemRefTooltip:Hide() end
    G:Show(id, lv, name, who ~= "" and who or nil)
end
-- A small card of somebody's pet.
function G:Show(id, lv, name, who)
    local f = self.card
    if not f then
        f = CreateFrame("Frame", "OutlawOSPetCard", UIParent); self.card = f
        f:SetSize(300, 330); f:SetPoint("CENTER", 0, 60); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing); f:SetClampedToScreen(true)
        local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
        local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.05, 0.08, 0.15, 1)
        f.n = txt(f, 22, GOLD, "CENTER", true); f.n:SetPoint("TOP", 0, -14); f.n:SetWidth(280)
        f.k = txt(f, 13, IVORY, "CENTER"); f.k:SetPoint("TOP", 0, -42); f.k:SetWidth(280)
        f.o = txt(f, 13, { 0.72, 0.70, 0.64 }, "CENTER"); f.o:SetPoint("TOP", 0, -60); f.o:SetWidth(280)
        f.tex = f:CreateTexture(nil, "ARTWORK")
        f.b1 = GuildOS.MarksPanel.mkBtn(f, "Visit its home", 134, 32, "gold", 13); f.b1:SetPoint("BOTTOMLEFT", 12, 12)
        f.b2 = GuildOS.MarksPanel.mkBtn(f, "Close", 134, 32, "dark", 13); f.b2:SetPoint("BOTTOMRIGHT", -12, 12); f.b2:SetScript("OnClick", function() f:Hide() end)
        f:SetScript("OnUpdate", function(_, el) f.acc = (f.acc or 0) + el; if f.acc < 0.05 then return end f.acc = 0; local t = clock(); if f.key then B.Put(f.tex, f, f.key, f:IsMouseOver() and 3 or t % 3.6 < 0.15 and 2 or 1, 150, 270, 190 + 2 * sin(t * 2.6), false) end end)
        f:SetScript("OnHide", function() f.tex:SetTexture(nil); f.key = nil end)
        if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSPetCard") end
    end
    f.n:SetText(name ~= "" and name or P.NameOf(id, lv)); f.k:SetText(P.NameOf(id, lv) .. ", level " .. lv .. ", " .. P.TYPE_NAME[P.SPECIES[id][1]]); f.o:SetText(who and (L.Proper(who) .. "'s pet") or "")
    f.key = B.Sheet(id, lv); f.tex:SetTexture(MEDIA .. "pet_" .. f.key); f.tex.outfit = nil
    for _, e in ipairs(who and GuildOS.PetNews and GuildOS.PetNews:Of(who) or {}) do if e.id == id then f.tex.outfit = e.w; if e.f then f.key = B.Sheet(id, lv, true); f.tex:SetTexture(MEDIA .. "pet_" .. f.key) end end end
    f.b1:SetShown(who ~= nil and GuildOS.PetHome ~= nil); f.b1:SetScript("OnClick", function() f:Hide(); GuildOS.PetHome:Open(who) end)
    f:Show(); f:Raise(); voice(id)
end
do
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then for _, ev in ipairs({ "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM" }) do pcall(add, ev, filter) end end
    if EventRegistry and EventRegistry.RegisterCallback then pcall(EventRegistry.RegisterCallback, EventRegistry, "SetItemRef", function(_, link) G.OnLink(link) end, G) end
    if hooksecurefunc and SetItemRef then pcall(hooksecurefunc, "SetItemRef", function(link) G.OnLink(link) end) end
end
