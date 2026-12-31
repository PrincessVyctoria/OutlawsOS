-- UI/PetPal.lua: the pet that keeps you company. It stands on the OutlawOS window on every page, wherever you drag it.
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
    f:SetScript("OnDragStart", function() f:StartMoving(); C.drag = true; if GameTooltip then GameTooltip:Hide() end end)
    f:SetScript("OnDragStop", function()
        f:StopMovingOrSizing(); C.drag = nil
        local w = host()
        local x, y = f:GetCenter()
        local l, b, W, H = w:GetLeft(), w:GetBottom(), w:GetWidth(), w:GetHeight()
        if x and l and W > 0 and H > 0 then P:DB().spot = { x = (x - l) / W, y = (y - b) / H } end
        place()
    end)
    f:SetScript("OnEnter", function() C.last = C.t; if GameTooltip and not C.drag then GameTooltip:SetOwner(f, "ANCHOR_TOP"); GameTooltip:SetText(C.guest and P.NameOf(C.id, 1) or P:Called(C.id), 1, 0.84, 0.47); GameTooltip:AddLine("Click to pet. Drag to move. Right-click for My Pets.", 1, 1, 1); GameTooltip:Show() end end)
    f:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f:SetScript("OnShow", function() C.last = C.t; C:Refresh() end)
    f:SetScript("OnUpdate", function(_, el) C:Tick(el) end)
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
    place(); self.f:Show()
    self.busy = nil
end
function C:Tick(el)
    self.t = self.t + el; self.acc = self.acc + el
    if self.acc < 0.05 or not self.key then return end
    self.acc = 0
    local f, t = self.f, self.t
    local h = self.happy and t - self.happy
    local glad, nap = h and h < 1.4, t - self.last > NAP
    local fr = glad and 3 or (nap or t % 3.9 < 0.15) and 2 or 1
    B.Put(f.tex, f, self.key, fr, SIZE / 2, SIZE - 7 - (glad and 7 * math.abs(sin(h * 8)) or 0), SIZE + 1.5 * sin(t * (nap and 1.2 or 2.6)), self.left)
    B.Item(f.say, nap and "emotes_sleep" or nil, 34)
    f.heart:SetShown(glad or false)
    if glad then B.Item(f.heart, "auras_heart", 20); f.heart:SetPoint("CENTER", f, "TOP", 14 + 5 * sin(h * 6), -20 + h * 24); f.heart:SetAlpha(min(1, (1.4 - h) * 2)) end
end


if hooksecurefunc and GuildOS.UI and GuildOS.UI.OpenWindow then hooksecurefunc(GuildOS.UI, "OpenWindow", function() if not C.f then GuildOS:SafeCall(C.Refresh, C) end end) end
