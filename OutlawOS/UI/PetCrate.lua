-- UI/PetCrate.lua: the Pet Crate window. Marks buy a crate with three treats and a chance of a new pet. It opens from the
-- Crates page in the Shop and from My Pets. What is inside is worked out from the purchase (Modules/Pets.lua, CrateRoll);
-- this file only shows it. The pictures are loaded when the window opens and let go when it closes.
local GuildOS = _G.GuildOS
local P, B, V, ART = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage, GuildOS and GuildOS.PetArt
if not (P and B and V and ART) then return end
local C = {}
GuildOS.PetCrate = C

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT, RED, GREEN = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.80, 0.76, 0.68 }, { 0.95, 0.55, 0.45 }, { 0.62, 0.92, 0.62 }
local W, H, SCENE = 760, 640, 400
local CX, FOOT = W / 2, 352
local POP, OUT = 1.25, 1.55              -- the lid goes, and what was inside comes out
local sin, max, min, floor = math.sin, math.max, math.min, math.floor

local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, MEDIA .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end
local function smooth(x) x = max(0, min(1, x)); return x * x * (3 - 2 * x) end
local function bit(tex, i) local x, y = (i % 4) / 4, floor(i / 4) / 2; tex:SetTexture(MEDIA .. "bits"); tex:SetTexCoord(x + 0.002, x + 0.248, y + 0.004, y + 0.496) end
local function balance() local M = GuildOS.Marks; return M:Balance(M.me()) end

function C:Build()
    local f = CreateFrame("Frame", "OutlawOSPetCrate", UIParent)
    self.f = f
    f:SetSize(W + 8, H + 8); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local a = CreateFrame("Frame", nil, f); a:SetSize(W, H); a:SetPoint("TOPLEFT", 4, -4); f.area = a
    local base = f:CreateTexture(nil, "BACKGROUND", nil, 1); base:SetAllPoints(a); base:SetColorTexture(0.05, 0.08, 0.15, 1)
    f.bg = f:CreateTexture(nil, "BACKGROUND", nil, 2); f.bg:SetPoint("TOPLEFT", a); f.bg:SetSize(W, SCENE)
    local line = f:CreateTexture(nil, "BACKGROUND", nil, 3); line:SetPoint("TOPLEFT", a, 0, -SCENE); line:SetSize(W, 2); line:SetColorTexture(0.80, 0.62, 0.28, 1)
    local veil = f:CreateTexture(nil, "BACKGROUND", nil, 3); veil:SetPoint("TOPLEFT", a); veil:SetSize(W, 86); veil:SetColorTexture(0.03, 0.05, 0.10, 0.72)
    f.title = txt(a, 30, GOLD); f.title:SetPoint("TOP", 0, -14); f.title:SetWidth(W - 160)
    f.sub = txt(a, 15, IVORY); f.sub:SetPoint("TOP", 0, -54); f.sub:SetWidth(W - 60)
    f.shadow = a:CreateTexture(nil, "ARTWORK", nil, -3); f.shadow:SetSize(250, 48); f.shadow:SetPoint("CENTER", a, "TOPLEFT", CX, -(FOOT + 2))
    f.rays = a:CreateTexture(nil, "ARTWORK", nil, -2); f.rays:SetBlendMode("ADD"); f.rays:Hide()
    f.crate = a:CreateTexture(nil, "ARTWORK", nil, -1)
    f.pet = a:CreateTexture(nil, "ARTWORK", nil, 2); f.pet:Hide()
    f.treat = {}
    for i = 1, P.CRATE.treats * 2 do f.treat[i] = a:CreateTexture(nil, "ARTWORK", nil, 4); f.treat[i]:Hide() end

    f.look = a:CreateTexture(nil, "ARTWORK", nil, 3); f.look:Hide()       -- an outfit piece or something for the home

    -- who is in there
    f.left = txt(a, 16, GOLD); f.left:SetPoint("TOP", a, "TOP", 0, -(SCENE + 8))
    f.faces = {}
    for i, id in ipairs(P.CRATE_PETS) do
        local c = CreateFrame("Button", nil, a); f.faces[i] = c; c.id = id
        c:SetSize(82, 82); c:SetPoint("TOPLEFT", W / 2 + (i - 1 - #P.CRATE_PETS / 2) * 90 + 4, -(SCENE + 31))
        c.edge = c:CreateTexture(nil, "BACKGROUND"); c.edge:SetAllPoints()
        local bk = c:CreateTexture(nil, "BACKGROUND", nil, 1); bk:SetPoint("TOPLEFT", 2, -2); bk:SetPoint("BOTTOMRIGHT", -2, 2); bk:SetColorTexture(0.07, 0.11, 0.19, 1)
        c.face = c:CreateTexture(nil, "ARTWORK"); c.face:SetPoint("BOTTOM", 0, 4)
        c:SetScript("OnEnter", function()
            if not GameTooltip then return end
            local ty, got = P.SPECIES[id][1], P:Crates().got[id]
            GameTooltip:SetOwner(c, "ANCHOR_TOP"); GameTooltip:SetText(P.NameOf(id, 1), 1, 0.84, 0.47)
            GameTooltip:AddLine((P.SPECIES[id][7] == "legendary" and "Legendary. " or "") .. P.TYPE_NAME[ty] .. ", strong against " .. P.TYPE_NAME[P.BEATS[ty]], 1, 1, 1)
            GameTooltip:AddLine(got and "You found it!" or "Still in a crate somewhere.", 0.7, 0.9, 0.7); GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    f.odds = txt(a, 13, SOFT); f.odds:SetPoint("TOP", a, "TOP", 0, -(SCENE + 118)); f.odds:SetWidth(W - 40)
    f.sure = txt(a, 14, IVORY); f.sure:SetPoint("TOP", a, "TOP", 0, -(SCENE + 152)); f.sure:SetWidth(W - 40)

    local btn = GuildOS.MarksPanel.mkBtn
    f.yes = btn(a, "", 260, 46, "gold", 17); f.yes:SetPoint("BOTTOM", 0, 14); f.yes:SetScript("OnClick", function() C:Buy() end)
    f.no = btn(a, "Close", 120, 34, "dark", 13); f.no:SetPoint("BOTTOMRIGHT", -18, 20); f.no:SetScript("OnClick", function() C:Close() end)
    f.my = btn(a, "My Pets", 150, 34, "dark", 13); f.my:SetPoint("BOTTOMLEFT", 18, 20)
    f.my:SetScript("OnClick", function() local id = C.r and C.r.pet; C:Close(); if id then V.sel = id end; if V:IsOpen() then V:Paint() else V:Go() end end)
    f:Hide()
    f:SetScript("OnHide", function() C:Close() end)      -- after the Hide above, or it would close what is just being opened
end

-- The gift to open: the one picked in the Shop's Inventory, else the oldest waiting.
function C:Gift()
    local l = GuildOS.Marks:PetInbox()
    for _, g in ipairs(l) do if g.key == self.key then return g end end
    return l[1], #l
end
function C:Open(key)   -- `key`: a gift from the Inventory
    local M = GuildOS.Marks
    if not (M and M.MyFam and M:MyFam()) then if GuildOS.Print then GuildOS:Print("Your Marks are still loading. Try again in a moment.") end return end
    -- the free first pet comes before any crate: a pet out of a crate would take its place
    if GuildOS.PetStarter and GuildOS.PetStarter:Open(function() C:Open(key) end) then return end
    if not self.f then self:Build() end
    local f = self.f
    self.t, self.acc, self.r, self.op, self.key = 0, 1, nil, nil, type(key) == "string" and key or nil
    f.bg:SetTexture(MEDIA .. "pg_stage"); f.crate:SetTexture(MEDIA .. "fx_petcrate"); bit(f.shadow, 6); bit(f.rays, 5)
    f:Show(); f:Raise()
    self:Paint()
    f:SetScript("OnUpdate", function(_, el) C:Tick(el) end)
    sound("turn")
end

function C:Paint()
    local f, own, left = self.f, P:Crates(), P:CrateLeft()
    local any = not P:CrateEmpty()
    local busy = self.op ~= nil and self.op < OUT
    local price, bal = P.CRATE.price, balance()
    local free = any and GuildOS.PetSolo and GuildOS.PetSolo:FreeCrate()
    local gift = any and (self.key or not free) and self:Gift() or nil
    if free or gift then price = 0 end
    for _, c in ipairs(f.faces) do
        -- the new one stays a secret until it is out
        local got = own.got[c.id] and not (busy and self.r and self.r.pet == c.id)
        V.Face(c.face, c.id .. "1", 74)
        c.face:SetVertexColor(got and 1 or 0, got and 1 or 0, got and 1 or 0); c.face:SetAlpha(got and 1 or 0.6)
        local lg = P.SPECIES[c.id][7] == "legendary"
        c.edge:SetColorTexture(lg and 0.95 or 0.55, lg and 0.55 or 0.45, lg and 0.20 or 0.28, got and 1 or 0.55)
    end
    if not busy then
        local looks = P:LooksLeft()
        f.left:SetText((#P.CRATE_PETS - left) .. " of " .. #P.CRATE_PETS .. " crate pets found. Still in the crates: " .. looks .. " outfits and home items, " .. P:DyesLeft() .. " dyes")
        local n = P.CRATE.sure - own.miss
        local also = "Outfit or home item: " .. P.CRATE.look .. "%. Dye: " .. P.CRATE.dye .. "%."
        if left == 0 then
            f.odds:SetText("Every crate: " .. P.CRATE.treats .. " treats. " .. also .. " Never one you already have.")
            f.sure:SetText(not any and "" or n <= 1 and "The next crate has something new for certain!" or "Something new for certain within " .. n .. " crates")
        elseif not P:RaresLeft() then
            f.odds:SetText("Every crate: " .. P.CRATE.treats .. " treats. " .. P.CRATE.chance .. "% are lucky: a legendary pet (" .. P.CRATE.hard .. "%) or something else new. " .. also)
            n = P.CRATE.dry - (own.dry or 0)
            f.sure:SetText(n <= 1 and "The next lucky crate has a legendary pet for certain!" or "Every 4th crate is lucky for certain. A legendary for certain within " .. n .. " lucky crates")
        else
            f.odds:SetText("Every crate: " .. P.CRATE.treats .. " treats. New pet: " .. P.CRATE.chance .. "%, and " .. P.CRATE.legend .. "% of those are legendary. " .. also)
            f.sure:SetText(n <= 1 and "The next crate has a new pet for certain!" or "A new pet for certain within " .. n .. " crates")
        end
        local c = n <= 1 and GREEN or IVORY; f.sure:SetTextColor(c[1], c[2], c[3])
    end
    if self.err then f.title:SetText("Pet Crate"); f.sub:SetText(self.err); f.sub:SetTextColor(RED[1], RED[2], RED[3])
    else
        f.sub:SetTextColor(IVORY[1], IVORY[2], IVORY[3])
        local r = self.r
        if busy then f.title:SetText("Something is moving in there..."); f.sub:SetText("")
        elseif r then
            local names, new = {}, {}
            for i, t in ipairs(r.treats) do names[i] = P.TREAT_NAME[t]:lower() end
            for _, k in ipairs({ r.look or false, r.dye and "c:" .. r.dye or false }) do if k and P.WEAR_BY[k] then new[#new + 1] = P.WEAR_BY[k].name end end
            f.title:SetText(r.pet and P.NameOf(r.pet, 1) .. "!" or new[1] and new[1] .. "!" or r.more and "A lucky crate!" or "Snack time!")
            local say = r.pet and (P.SPECIES[r.pet][7] == "legendary" and "A legendary friend joins you" or "A new friend joins you")
                or r.look and (r.look:match("^[dg]:") and "For your pets' home" or "For your pets to wear, under Dress Up") or r.dye and "A rare dye, under Dress Up" or r.more and "Extra snacks this time" or "No new friend this time"
            f.sub:SetText(say .. ", with treats: " .. table.concat(names, ", ") .. "." .. (r.pet and new[1] and "  Also: " .. table.concat(new, " and ") .. "!" or new[2] and "  Also: " .. new[2] .. "!" or ""))
        elseif gift then f.title:SetText("Pet Crate"); f.sub:SetText("A gift from " .. GuildOS.Marks:Proper(gift.from) .. (gift.note and (": " .. gift.note) or "."))
        elseif free == "h4" or free == "h6" then f.title:SetText("Loot from the Heist!"); f.sub:SetText("A Pet Crate out of the Frozen Vault, on the house.")
        elseif free == "u" then f.title:SetText("A thank-you gift!"); f.sub:SetText("Five Pet Crates on the house for keeping OutlawOS up to date. Open them by January 31.")
        else f.title:SetText("Pet Crate"); f.sub:SetText("Treats, and maybe a new friend, an outfit or something for their home.") end
    end
    f.sure:SetText((f.sure:GetText() or ""):gsub("%s*|cffffd675.*$", "") .. "   |cffffd675You have " .. (BreakUpLargeNumbers and BreakUpLargeNumbers(bal) or bal) .. " Marks|r")
    f.yes.label:SetText(not any and "All found" or gift and "Open your gift" or free == "u" and "Open a free crate (" .. GuildOS.Marks:PetCrateFree("u") .. " left)" or free and "Open your free crate" or bal < price and ("Needs " .. price .. " Marks") or (self.r and "Open another for " or "Open for ") .. price .. " Marks")
    f.yes:SetEnabled(not busy and any and bal >= price)
    f.my.label:SetText(self.r and self.r.pet and not busy and "Say hello" or "My Pets"); f.my:SetEnabled(not busy)
end

function C:Buy()
    if self.op and self.op < OUT then return end
    local free = GuildOS.PetSolo and GuildOS.PetSolo:FreeCrate() or nil
    local gift = (self.key or not free) and self:Gift() or nil
    local r, why = GuildOS.Marks:BuyPetCrate(free, gift and gift.key)
    if r and gift then self.key = nil end
    if r and GuildOS.Marks.onChange then pcall(GuildOS.Marks.onChange) end      -- the Shop behind it shows what is left
    self.err = not r and why or nil
    if r then
        self.r, self.op, self.shook, self.popped, self.told = r, 0, nil, nil, nil
        local f = self.f
        f.pet:Hide(); f.rays:Hide()
        if r.pet then
            f.pet:SetTexture(MEDIA .. "pet_" .. r.pet .. "1")
            local id = r.pet
            GuildOS.Compat.After(OUT + 1, function() if GuildOS.PetNews then GuildOS.PetNews:Found(id) end end)
        end
        for i, t in ipairs(f.treat) do B.Item(t, r.treats[i] and "treats_" .. r.treats[i] or nil, 62); t:Hide() end
        f.look:Hide(); f.lookW = nil
        local w = r.look and P.WEAR_BY[r.look]
        if w then
            local size = r.pet and 84 or 128
            if w.slot == "g" then B.Item(f.look, nil); f.look:SetTexture(MEDIA .. w.art); f.look:SetTexCoord(0.15, 0.85, 0.05, 0.95); f.look:SetSize(size * 1.7, size); f.lookW = size * 1.7
            else B.Item(f.look, w.art, size); f.lookW = f.look:GetWidth() end
        end
        sound("start")
    end
    self:Paint()
end

function C:Close()
    local f = self.f
    if not f or self.closing then return end
    self.closing = true
    f:SetScript("OnUpdate", nil); f:Hide()
    f.bg:SetTexture(nil); f.crate:SetTexture(nil); f.pet:SetTexture(nil); f.pet:Hide(); f.rays:SetTexture(nil); f.rays:Hide(); f.shadow:SetTexture(nil)
    for _, t in ipairs(f.treat) do B.Item(t, nil); t:Hide() end
    B.Item(f.look, nil); f.look:SetTexture(nil); f.look:Hide(); f.lookW = nil
    for _, c in ipairs(f.faces) do c.face:SetTexture(nil) end
    self.closing, self.r, self.op, self.err = nil, nil, nil, nil
end

function C:Tick(el)
    self.t, self.acc = self.t + el, self.acc + el
    if self.op then self.op = self.op + el end
    if self.acc < 0.033 then return end
    self.acc = 0
    local f, t, op, r = self.f, self.t, self.op, self.r
    if not op then B.PutFx(f.crate, f.area, "petcrate", t % 3.2 > 2.8 and (floor(t * 14) % 2 == 0 and 2 or 1) or 1, CX, 222, 250, false); return end
    -- shaking, harder and harder; then the lid
    local fr, dx = 1, 0
    if op < POP then
        local k = op / POP
        fr = k > 0.55 and 3 or floor(op * 9) % 2 == 0 and 2 or 1
        dx = (2 + 7 * k) * sin(op * 46)
        local n = floor(op / 0.3); if self.shook ~= n then self.shook = n; sound("strike") end
    elseif op < OUT then fr = 4
    elseif op < OUT + 0.9 or not r.pet then fr = 5 else fr = 6 end
    if op >= POP and not self.popped then self.popped = true; sound("crit") end
    -- with a pet out in front the crate moves back a little
    local back = r.pet and smooth((op - OUT) / 0.4) or 0
    B.PutFx(f.crate, f.area, "petcrate", fr, CX + dx - 120 * back, 222 - 10 * back, 250 - 40 * back, false)
    local u = op - OUT
    if u < 0 then return end
    if not self.told then
        self.told = r
        sound(r.pet and "evolve" or "level")
        if r.pet and GuildOS.PetNews then GuildOS.PetNews:Changed() end
        self:Paint()
        if V:IsOpen() then V:Paint() end
    end
    if r.pet then
        local k = smooth(u / 0.45)
        f.rays:Show(); f.rays:SetAlpha(0.75 * k); f.rays:SetSize(420 + 20 * sin(t * 2), 420 + 20 * sin(t * 2)); f.rays:ClearAllPoints(); f.rays:SetPoint("CENTER", f.area, "TOPLEFT", CX + 50, -240)
        local lg = P.SPECIES[r.pet][7] == "legendary"; f.rays:SetVertexColor(1, lg and 0.55 or 0.85, lg and 0.20 or 0.45)
        f.pet:Show()
        B.Put(f.pet, f.area, r.pet .. "1", u < 2.4 and 3 or t % 3.4 < 0.13 and 2 or 1, CX + 50 * k, FOOT - 90 * (1 - k) - max(0, 60 * sin(min(1, u / 0.45) * math.pi)), (60 + 170 * k) + 3 * sin(t * 2.6), false)
    end
    if f.lookW then
        local v = smooth(u / 0.5)
        f.look:SetShown(v > 0); f.look:SetAlpha(v); f.look:ClearAllPoints()
        f.look:SetPoint("CENTER", f.area, "TOPLEFT", CX + (r.pet and 250 * v or 0), -(222 - (r.pet and 30 or 62) * v + 4 * sin(t * 2.4)))
        if not r.pet then
            f.rays:Show(); f.rays:SetAlpha(0.6 * v); f.rays:SetSize(300, 300); f.rays:SetVertexColor(1, 0.85, 0.45); f.rays:ClearAllPoints(); f.rays:SetPoint("CENTER", f.area, "TOPLEFT", CX, -160)
        end
    end
    for i, x in ipairs(f.treat) do
        local v = smooth((u - 0.08 * i) / 0.5)
        local on = v > 0 and r.treats[i] ~= nil
        x:SetShown(on)
        if on then
            local tx = CX + (r.pet and ({ -290, -215, 280 })[i] or #r.treats > 3 and (i - (#r.treats + 1) / 2) * 112 or (i - 2) * 190)
            local ty = r.pet and FOOT - 34 or FOOT - 26
            x:ClearAllPoints()
            x:SetPoint("CENTER", f.area, "TOPLEFT", CX + (tx - CX) * v, -(200 + (ty - 200) * v - 90 * sin(v * math.pi)) + 3 * sin(t * 3 + i))
        end
    end
end
SLASH_OUTLAWOSPETCRATE1 = "/petcrate"
SlashCmdList["OUTLAWOSPETCRATE"] = function() C:Open() end
