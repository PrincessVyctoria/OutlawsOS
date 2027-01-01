-- UI/PetWardrobe.lua: Dress Up on My Pets. It opens over the stats. Click a piece and the pet on the stage tries it on, before
-- anything is paid; then buy it, or put it on or take it off. Everything bought fits every pet.
local GuildOS = _G.GuildOS
local P, B, V = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage
if not (P and B and V and P.WEAR and GuildOS.PetDress) then return end
local W = {}
GuildOS.PetWardrobe = W

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT, GREEN, RED = { 0.93, 0.90, 0.83 }, { 1.00, 0.84, 0.47 }, { 0.70, 0.68, 0.62 }, { 0.62, 0.92, 0.62 }, { 0.95, 0.55, 0.45 }
local floor = math.floor
local PER = 12
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function balance() local M = GuildOS.Marks; return M:Balance(M.me()) end
local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, MEDIA .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end

function W:Build(side)
    local f = CreateFrame("Frame", nil, side); self.f = f
    f:SetAllPoints(); f:SetFrameLevel(side:GetFrameLevel() + 8); f:EnableMouse(true); f:Hide()
    local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetPoint("TOPLEFT", 6, -6); bg:SetPoint("BOTTOMRIGHT", -6, 6); bg:SetColorTexture(0.03, 0.06, 0.11, 1)
    local t = txt(f, 21, GOLD, "LEFT"); t:SetPoint("TOPLEFT", 20, -16); t:SetText("Wardrobe")
    f.marks = txt(f, 14, IVORY, "RIGHT"); f.marks:SetPoint("TOPRIGHT", -20, -22)
    f.tabs = {}
    for i, s in ipairs(P.WEAR_SLOTS) do
        local b = CreateFrame("Button", nil, f); f.tabs[i] = b; b.slot = s
        b:SetSize(80, 26); b:SetPoint("TOPLEFT", 20 + ((i - 1) % 4) * 85, -48 - floor((i - 1) / 4) * 30)
        b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.bg:SetAllPoints()
        b.t = txt(b, 14, IVORY); b.t:SetPoint("CENTER"); b.t:SetText(P.WEAR[s].label)
        b:SetScript("OnClick", function() W.slot, W.pick = s, nil; W:Paint() end)
    end
    f.cells = {}
    for i = 1, PER do
        local c = CreateFrame("Button", nil, f); f.cells[i] = c
        c:SetSize(80, 82); c:SetPoint("TOPLEFT", 20 + ((i - 1) % 4) * 85, -114 - floor((i - 1) / 4) * 87)
        c.edge = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.edge:SetAllPoints()
        c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.bg:SetPoint("TOPLEFT", 2, -2); c.bg:SetPoint("BOTTOMRIGHT", -2, 2); c.bg:SetColorTexture(0.08, 0.12, 0.20, 1)
        c.ic = c:CreateTexture(nil, "ARTWORK"); c.ic:SetPoint("CENTER", 0, 8)
        c.t = txt(c, 13, IVORY); c.t:SetPoint("BOTTOM", 0, 5); c.t:SetWidth(76)
        c:SetScript("OnClick", function() W.pick = W.pick ~= c.id and c.id or nil; W.err = nil; W:Try(); W:Paint() end)
        c:SetScript("OnEnter", function() if GameTooltip and c.name then GameTooltip:SetOwner(c, "ANCHOR_TOP"); GameTooltip:SetText(c.name, 1, 0.84, 0.47); GameTooltip:Show() end end)
        c:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    f.name = txt(f, 18, GOLD); f.name:SetPoint("BOTTOM", 0, 92); f.name:SetWidth(340)
    f.info = txt(f, 13, SOFT); f.info:SetPoint("BOTTOM", 0, 70); f.info:SetWidth(344)
    local btn = GuildOS.MarksPanel.mkBtn
    f.go = btn(f, "", 210, 40, "gold", 16); f.go:SetPoint("BOTTOMLEFT", 20, 20); f.go:SetScript("OnClick", function() W:Go() end)
    f.done = btn(f, "Done", 110, 34, "dark", 14); f.done:SetPoint("BOTTOMRIGHT", -20, 23); f.done:SetScript("OnClick", function() W:Hide() end)
end

function W:Open()
    local r = V.r
    if not (r and V.sel and P:Own(V.sel)) then return end
    if not self.f then self:Build(r.side) end
    if self.f:IsShown() then self:Hide(); return end
    self.slot, self.pick, self.err = self.slot or "h", nil, nil
    if GuildOS.PetSkills then GuildOS.PetSkills:Hide() end
    self.f:Show(); self:Paint()
end
function W:Hide()
    if not self.f then return end
    self.f:Hide(); self.pick = nil; V.anim = nil
    for _, c in ipairs(self.f.cells) do B.Item(c.ic, nil) end
    self:Dress()
end

-- What the pet on the stage shows: its own things, with the picked piece tried on.
function W:Dress()
    local r = V.r
    if not (r and V.sel) then return end
    local o = P:Outfit(V.sel)
    if self.f and self.f:IsShown() and self.pick then
        local c = {}
        for k, v in pairs(o or {}) do c[k] = v end
        c[self.slot] = self.pick; o = c
    end
    r.pet.outfit = o
end
function W:Try()
    self:Dress()
    V.anim = (self.slot == "e" or self.slot == "v") and self.pick and { k = self.slot, id = self.pick, t = 0 } or nil
    if self.pick then sound("turn") end
end

function W:Paint()
    local f, id = self.f, V.sel
    if not (f and f:IsShown()) then return end
    if not (id and P:Own(id)) then self:Hide(); return end
    local list, on = P.WEAR[self.slot], P:Own(id).w2 or {}
    f.marks:SetText(balance() .. " Marks")
    for _, b in ipairs(f.tabs) do
        local s = b.slot == self.slot
        b.bg:SetColorTexture(s and 0.62 or 0.13, s and 0.46 or 0.17, s and 0.20 or 0.26, 1)
    end
    for i, c in ipairs(f.cells) do
        local w = list[i]
        c.id = w and w[1]; c.name = w and w[2]; c:SetShown(w ~= nil)
        if w then
            local own = P:HasWear(self.slot .. ":" .. w[1])
            if self.slot == "c" then
                B.Item(c.ic, nil); c.ic:SetTexture(MEDIA .. "pet_" .. B.Sheet(id, P:Level(id), P:Founder(id))); V.Face(c.ic, B.Sheet(id, P:Level(id), P:Founder(id)), 46); c.ic:SetVertexColor(w[4][1], w[4][2], w[4][3]); c.ic.item = "dye"
            else c.ic:SetVertexColor(1, 1, 1); B.Item(c.ic, w[4], 46) end
            c.ic:SetAlpha(own and 1 or 0.75)
            local wear, sel = on[self.slot] == w[1] and own, self.pick == w[1]
            c.edge:SetColorTexture(sel and 1 or wear and 0.45 or 0.30, sel and 0.84 or wear and 0.80 or 0.32, sel and 0.47 or wear and 0.45 or 0.38, 1)
            c.t:SetText(wear and "Wearing" or own and "Yours" or w[3] and (GuildOS.Marks:PetPrice(self.slot .. ":" .. w[1]) or w[3]) or w[5] or "In crates")
            local col = wear and GREEN or own and IVORY or GOLD; c.t:SetTextColor(col[1], col[2], col[3])
        end
    end
    local w = self.pick and P.WEAR_BY[self.slot .. ":" .. self.pick]
    f.info:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
    if not w then
        f.name:SetText(P.WEAR[self.slot].label)
        f.info:SetText(self.slot == "c" and "Dyes are rare finds in Pet Crates." or "Click one to try it on. What you buy fits every pet. Some come out of Pet Crates too.")
        f.go.label:SetText("Pick something"); f.go:SetEnabled(false)
        return
    end
    local own, wear = P:HasWear(self.slot .. ":" .. w.id), on[self.slot] == w.id
    f.name:SetText(w.name)
    if self.err then f.info:SetText(self.err); f.info:SetTextColor(RED[1], RED[2], RED[3])
    elseif self.slot == "h" and (P.NOHAT[id] or P.NOHAT[B.Sheet(id, P:Level(id))]) then f.info:SetText((P.Base(id) == "duck" and "Captain Quackbeard never takes his own hat off." or P.Base(id) == "dillo" and "The Desert Marshal never takes his own hat off." or id == "phoenix" and "The phoenix has a crown of its own." or "The Toad King keeps his crown.") .. " Your other pets can wear it.")
    elseif self.slot == "r" then f.info:SetText("Around its picture in your collection and on your member card.")
    elseif self.slot == "e" then f.info:SetText("How it comes into a battle.")
    elseif self.slot == "v" then f.info:SetText("What it does when it wins.")
    else f.info:SetText(own and "" or "Trying it on. Nothing is paid yet.") end
    if own then f.go.label:SetText(wear and "Take it off" or "Put it on"); f.go:SetEnabled(true)
    elseif not w.price then f.go.label:SetText(w.id == "golden" and "A gift at 16 pets" or w.id == "heist" and "Loot from the Great Heist" or "Found in Pet Crates"); f.go:SetEnabled(false)
    else
        local price, was = GuildOS.Marks:PetPrice(self.slot .. ":" .. w.id)
        f.go.label:SetText((was and "On sale: " or "Buy for ") .. price .. " Marks"); f.go:SetEnabled(balance() >= price)
    end
end

function W:Go()
    local id, key = V.sel, self.pick and self.slot .. ":" .. self.pick
    if not (id and key) then return end
    if not P:HasWear(key) then
        local ok, why = GuildOS.Marks:BuyPetWear(key)
        if not ok then self.err = why; self:Paint(); return end
        if P:HasWear(key) and (P:Own(id).w2 or {})[self.slot] ~= self.pick then P:PutOn(id, self.slot, self.pick) end
        sound("level")
    else P:PutOn(id, self.slot, self.pick); sound("turn") end
    self.err = nil
    if (P:Own(id).w2 or {})[self.slot] ~= self.pick then self.pick = nil; V.anim = nil end     -- taken off: show it without
    self:Dress(); V:Paint(); self:Paint()
    if GuildOS.PetPal then GuildOS.PetPal:Refresh() end
    GuildOS.PetNews:Changed()
end
