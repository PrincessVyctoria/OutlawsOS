-- UI/PetPreview.lua: /petpreview opens a small menu to look at the pet pop-ups and screens without owning, changing or
-- sending anything (the practice battle is the real one, and earns its usual practice experience). /petpreview starter|evolve|news|crate|pal|page|
-- battle plays one straight away.
local GuildOS = _G.GuildOS
if not GuildOS then return end
local PV = {}
GuildOS.PetPreview = PV

local function say(m) if GuildOS.Print then GuildOS:Print(m) end end
local function pick()      -- any pet that evolves
    local P, id = GuildOS.Pets
    repeat id = P.ORDER[math.random(1, #P.ORDER)] until #P.SPECIES[id][2] > 1
    return id
end

PV.LIST = {
    { "starter", "First pet pop-up", "The free 'choose your first pet' window. Picking does not give you anything.", function()
        local S = GuildOS.PetStarter
        if not S then return say("The first pet pop-up is not loaded.") end
        S:Open(nil, true)
    end },
    { "evolve", "Evolution scene", "The full evolving animation in the battle window, on a borrowed pet (random). Nothing is saved.", function()
        local B = GuildOS.PetBattle
        if B then B:PreviewEvolve(pick()) end
    end },
    { "news", "Guildmate evolved pop-up", "The banner shown when somebody else's pet evolves.", function()
        local N, P = GuildOS.PetNews, GuildOS.Pets
        if not (N and P) then return end
        N:Pop({ who = UnitName("player") or "Someone", id = pick(), lv = P.EVOLVE[2], at = 0 }, 0)
    end },
    { "crate", "Guildmate found a pet pop-up", "The banner shown when somebody else finds a pet in a Pet Crate. Click again for a legendary, then for several finds at once.", function()
        local N, P = GuildOS.PetNews, GuildOS.Pets
        if not (N and P) then return end
        PV.nth = (PV.nth or 0) % 3 + 1
        local l = {}
        for _, id in ipairs(P.CRATE_PETS) do if (P.SPECIES[id][7] == "legendary") == (PV.nth > 1) then l[#l + 1] = id end end
        N:Pop({ who = UnitName("player") or "Someone", id = l[math.random(1, #l)], lv = 1, crate = true, lg = PV.nth > 1, at = 0 }, PV.nth == 3 and 4 or 0)
    end },
    { "pal", "Companion pet greeting", "A pet comes by on the OutlawOS window for 12 seconds and greets you. Click it to pet it.", function()
        local C = GuildOS.PetPal
        if not C then return end
        GuildOS.UI:OpenWindow("mychar")
        GuildOS.Compat.After(0.4, function() C:Visit(pick()) end)      -- once the window is up
    end },
    { "page", "My Pets page", "Opens your pets page.", function()
        if GuildOS.PetsPage then GuildOS.PetsPage:Go() end
    end },
    { "battle", "Practice battle", "A real practice battle. Your own pets earn practice experience here, as usual.", function()
        if GuildOS.PetBattle then GuildOS.PetBattle:Practice() end
    end },
}

function PV:Run(key)
    for _, e in ipairs(self.LIST) do
        if e[1] == key then
            if self.f then self.f:Hide() end
            local ok, err = pcall(e[4])
            if not ok then say("Preview failed: " .. tostring(err)) end
            return true
        end
    end
end

function PV:Build()
    local f = CreateFrame("Frame", "OutlawOSPetPreview", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    self.f = f
    local H = 74 + #self.LIST * 34
    f:SetSize(380, H); f:SetPoint("CENTER", 0, 120); f:SetFrameStrata("DIALOG")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
        f:SetBackdropColor(0.05, 0.04, 0.09, 0.97); f:SetBackdropBorderColor(0.80, 0.62, 0.28, 1)
    else
        local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.05, 0.04, 0.09, 0.97)
    end
    local t = f:CreateFontString(nil, "OVERLAY"); t:SetFont(STANDARD_TEXT_FONT, 16, "OUTLINE"); t:SetPoint("TOP", 0, -12)
    t:SetText("|cffffd578Pet previews|r")
    local s = f:CreateFontString(nil, "OVERLAY"); s:SetFont(STANDARD_TEXT_FONT, 11); s:SetPoint("TOP", t, "BOTTOM", 0, -4)
    s:SetText("|cffbbb5a8Nothing is given or sent. Practice battle is the real one.|r")
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", 2, 2)
    for i, e in ipairs(self.LIST) do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(340, 28); b:SetPoint("TOP", 0, -50 - (i - 1) * 34)
        b:SetText(e[2])
        b:SetScript("OnClick", function() PV:Run(e[1]) end)
        b:SetScript("OnEnter", function(self) if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(e[3], 1, 1, 1, 1, true); GameTooltip:Show() end end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    tinsert(UISpecialFrames, "OutlawOSPetPreview")
    f:Hide()
end

function PV:Toggle()
    if not self.f then self:Build() end
    self.f:SetShown(not self.f:IsShown())
end

SLASH_OUTLAWOSPETPREVIEW1, SLASH_OUTLAWOSPETPREVIEW2 = "/petpreview", "/pp"
SlashCmdList["OUTLAWOSPETPREVIEW"] = function(msg)
    local a = (msg or ""):match("^%s*(%S*)"):lower()
    if a == "" or a == "menu" then PV:Toggle(); return end
    if not PV:Run(a) then
        local k = {}
        for _, e in ipairs(PV.LIST) do k[#k + 1] = e[1] end
        say("Pet previews: /petpreview opens the menu, or use /petpreview " .. table.concat(k, ", ") .. ".")
    end
end
