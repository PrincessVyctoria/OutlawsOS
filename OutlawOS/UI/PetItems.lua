-- UI/PetItems.lua: the battle items Marks buy, one at a time (3.00.43). It opens from My Pets, from the Item button in a battle
-- and with /petitems. What each does is in Modules/Pets.lua (P.ITEMS); how many somebody has is P:Stock.
local GuildOS = _G.GuildOS
local P, B, V = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage
if not (P and B and V and GuildOS.Marks) then return end
local I = {}
GuildOS.PetItems = I

local IVORY, GOLD, SOFT, RED, GREEN = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.80, 0.76, 0.68 }, { 0.95, 0.55, 0.45 }, { 0.62, 0.92, 0.62 }
local CW, CH, GAP = 214, 226, 10
local W, H = 4 * CW + 3 * GAP + 48, 2 * CH + GAP + 176
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, "Interface\\AddOns\\OutlawOS\\Media\\Pets\\" .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end
-- A flat picture with a thin gold edge.
function I.Icon(p, size)
    local f = CreateFrame("Frame", nil, p); f:SetSize(size, size)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetPoint("TOPLEFT", 2, -2); f.tex:SetPoint("BOTTOMRIGHT", -2, 2); f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return f
end
function I:Build()
    local f = CreateFrame("Frame", "OutlawOSPetItems", UIParent)
    self.f = f
    f:SetSize(W, H); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 3, -3); b:SetPoint("BOTTOMRIGHT", -3, 3); b:SetColorTexture(0.05, 0.08, 0.15, 1)
    f.title = txt(f, 28, GOLD); f.title:SetPoint("TOP", 0, -16); f.title:SetText("Battle Items")
    f.sub = txt(f, 14, IVORY); f.sub:SetPoint("TOP", 0, -54); f.sub:SetWidth(W - 120)
    f.sub:SetText("One item a battle, and using it takes your turn. Each one you buy is used up. They work against guildmates, in practice, in Pet Adventures and on the guild boss.")
    f.cards = {}
    local n = 0
    for _, k in ipairs(P.ITEMS) do
        if k.price then
            n = n + 1
            local c = CreateFrame("Frame", nil, f); f.cards[n] = c; c.key = k[1]
            c:SetSize(CW, CH); c:SetPoint("TOPLEFT", 24 + ((n - 1) % 4) * (CW + GAP), -98 - math.floor((n - 1) / 4) * (CH + GAP))
            local ce = c:CreateTexture(nil, "BACKGROUND", nil, 2); ce:SetAllPoints(); ce:SetColorTexture(0.45, 0.36, 0.20, 1)
            local cb = c:CreateTexture(nil, "BACKGROUND", nil, 3); cb:SetPoint("TOPLEFT", 1, -1); cb:SetPoint("BOTTOMRIGHT", -1, 1); cb:SetColorTexture(0.07, 0.11, 0.19, 1)
            c.icon = I.Icon(c, 46); c.icon:SetPoint("TOP", 0, -12); c.icon.tex:SetTexture(B.ICON["bag_" .. k[1]])
            c.name = txt(c, 17, GOLD); c.name:SetPoint("TOP", 0, -64); c.name:SetWidth(CW - 12); c.name:SetText(k[2])
            c.text = txt(c, 13, IVORY); c.text:SetPoint("TOP", 0, -88); c.text:SetWidth(CW - 22); c.text:SetWordWrap(true); c.text:SetText(k[3])
            c.have = txt(c, 13, SOFT); c.have:SetPoint("BOTTOM", 0, 52); c.have:SetWidth(CW - 12)
            c.buy = GuildOS.MarksPanel.mkBtn(c, "", 168, 36, "gold", 14); c.buy:SetPoint("BOTTOM", 0, 10)
            c.buy:SetScript("OnClick", function() I:Buy(k[1]) end)
        end
    end
    f.note = txt(f, 13, SOFT); f.note:SetPoint("BOTTOM", 0, 52); f.note:SetWidth(W - 60); f.note:SetText("Snack, Smoke Bomb and War Horn are free in every battle. Even Levels and draft battles allow only those three.")
    f.bal = txt(f, 16, GOLD, "LEFT"); f.bal:SetPoint("BOTTOMLEFT", 26, 20)
    f.msg = txt(f, 14, GREEN); f.msg:SetPoint("BOTTOM", 0, 22); f.msg:SetWidth(W - 480)
    f.x = GuildOS.MarksPanel.mkBtn(f, "Close", 120, 34, "dark", 14); f.x:SetPoint("BOTTOMRIGHT", -22, 14); f.x:SetScript("OnClick", function() f:Hide() end)
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "OutlawOSPetItems") end
end
function I:Paint()
    local f, M = self.f, GuildOS.Marks
    if not (f and f:IsShown()) then return end
    local bal = M:Balance(M.me())
    f.bal:SetText("You have " .. (BreakUpLargeNumbers and BreakUpLargeNumbers(bal) or bal) .. " Marks")
    for _, c in ipairs(f.cards) do
        local n, price = P:Stock(c.key), P.ITEM_BY[c.key].price
        c.have:SetText(n > 0 and "In your bag: " .. n or "None in your bag"); local q = n > 0 and GREEN or SOFT; c.have:SetTextColor(q[1], q[2], q[3])
        c.buy.label:SetText(bal >= price and "Buy for " .. price .. " Marks" or "Needs " .. price .. " Marks"); c.buy:SetEnabled(bal >= price)
    end
end
function I:Buy(key)
    local done, why = GuildOS.Marks:BuyPetItem(key)
    local q = done and GREEN or RED
    self.f.msg:SetText(done and P.ITEM_BY[key][2] .. " is in your bag." or why or "That did not work."); self.f.msg:SetTextColor(q[1], q[2], q[3])
    if done then sound("turn") end
    self:Paint()
    if B.s and B.PaintHud then B:PaintHud() end
end
function I:Open()
    local M = GuildOS.Marks
    if P.Off() then return end
    if not (M.MyFam and M:MyFam()) then GuildOS:Print("Your Marks are still loading. Try again in a moment."); return end
    if not self.f then self:Build() end
    self.f.msg:SetText(""); self.f:Show(); self.f:Raise(); self:Paint()
end
SLASH_OUTLAWOSPETITEMS1 = "/petitems"
SlashCmdList["OUTLAWOSPETITEMS"] = function() I:Open() end
