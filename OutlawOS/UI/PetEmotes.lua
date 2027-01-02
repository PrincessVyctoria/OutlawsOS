-- UI/PetEmotes.lua: themed emote sets for pet battles (3.15.00). A set is the same six emotes in another style. Some cost Marks
-- (M.ITEMS, once, for the whole family), some come with a pet achievement (Modules/PetSolo.lua, S.ACH). The one you use is a setting of
-- yours; the other player and everybody watching see it too. It opens from the emote row in a battle, from Battle Items and with /petemotes.
-- Each set is one picture, Media\Pets\emo_<id>.blp, three across and two down; a set whose picture is not listed in ART is left out.
local GuildOS = _G.GuildOS
local P, B, M, ART = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.Marks, GuildOS and GuildOS.PetArt
if not (P and B and B.EMOTES and M and M.ITEMS and ART) then return end
local E = {}
GuildOS.PetEmotes = E

-- id, name, price in Marks or nil, the achievement that unlocks it or nil, a line about it
E.SETS = {
    { "classic", "Classic", nil, nil, "The ones everybody starts with." },
    { "fox", "Fox Cubs", 150, nil, "Cheeky, fluffy and never sorry." },
    { "tavern", "Tavern Mugs", 150, nil, "Straight from the bar at the Gilded Feather." },
    { "frost", "Snowfolk", 200, nil, "Cold hands, warm jokes." },
    { "dragon", "Little Dragons", 300, nil, "Small fire, big feelings." },
    { "bandit", "Masked Bandits", nil, "chapter", "You will never prove it was them." },
    { "ghost", "Friendly Ghosts", nil, "last", "They only came to say boo." },
    { "royal", "Royal Toads", nil, "king", "Kneel, or at least clap." },
    { "phoenix", "Phoenix Chicks", nil, "trial", "For those who beat the Matriarch." },
}
E.BY = {}
for _, s in ipairs(E.SETS) do
    E.BY[s[1]] = s
    if ART.emo and ART.emo[s[1]] then
        for i = 1, 6 do ART.items["emo_" .. s[1] .. i] = { "emo_" .. s[1], ((i - 1) % 3) * 170, math.floor((i - 1) / 3) * 170, 168, 168 } end
    end
    if s[3] then M.ITEMS["em_" .. s[1]] = { name = s[2] .. " (emotes)", price = s[3], kind = "once", info = "Six emotes for pet battles. " .. s[5] }; M.ONCE["em_" .. s[1]] = true end
end
local function settings() return GuildOS.db and GuildOS.db.settings or {} end
function E.Has(id) return id == "classic" or ART.items["emo_" .. tostring(id) .. "1"] ~= nil end
function E:List() local out = {}; for _, s in ipairs(self.SETS) do if E.Has(s[1]) then out[#out + 1] = s end end return out end
function E:Mine(id)
    local s = self.BY[id]
    if not s then return false elseif id == "classic" then return true end
    if s[3] then return M:Owns("em_" .. id) end
    local d = GuildOS.PetSolo and GuildOS.PetSolo:DB()
    return d and d.ach and d.ach[s[4]] and true or false
end
function E:Current() local id = settings().petEmoSet; return id and E.Has(id) and self:Mine(id) and id or "classic" end
function E:Use(id) if E.Has(id) and self:Mine(id) then settings().petEmoSet = id ~= "classic" and id or nil; return true end end
-- The picture of emote i in a set; a set this client does not know yet shows as the classic one.
function E.Key(i, set) local k = set and "emo_" .. set .. i; return k and ART.items[k] and k or B.EMOTES[i][1] end
-- Whose emote it is, and so which set: mine, or what the other side said they use.
function E:SetOf(s, theirs)
    if not theirs and not s.watch then return self:Current() end
    local who = theirs and s.watch and s.other or s.foe
    return s.eset and s.eset[who] or nil
end

-- On the wire: "M|battle|set" goes ahead of the emote, to the other player when it is new and to the seats each time (somebody may just have sat down).
local function heard(s, who, set)
    set = tostring(set or ""):match("^%l+$")
    if s and who and set and #set <= 12 then s.eset = s.eset or {}; s.eset[who] = set end
end
local tell, on = B.SendEmote, B.OnMessage
function B:SendEmote(i)
    local s = self.s
    if s and not s.shown_ and not s.practice then
        local set = E:Current()
        if set ~= (s.esent or "classic") then s.esent = set; self:Tell("M|" .. s.id .. "|" .. set) end
        if GuildOS.PetTalk and (set ~= "classic" or s.esaid) then s.esaid = true; GuildOS.PetTalk.Send("M", set) end
    end
    return tell(self, i)
end
function B:OnMessage(msg, sender)
    local id, set = tostring(msg):match("^M|(%x+)|(%l+)$")
    if not id then return on(self, msg, sender) end
    local s, who = self.s, tostring(sender or ""):match("^([^-]+)")
    if s and s.id == id and who == s.foe then heard(s, who, set) end
end
if GuildOS.PetTalk then GuildOS.PetTalk.on.M = function(s, who, rest) if who == s.foe or who == s.other then heard(s, who, rest) end end end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local IVORY, GOLD, SOFT, RED, GREEN = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.80, 0.76, 0.68 }, { 0.95, 0.55, 0.45 }, { 0.62, 0.92, 0.62 }
local CW, CH, GAP, COLS = 234, 212, 10, 5
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function paint(t, q) t:SetTextColor(q[1], q[2], q[3]) end
function E:Build()
    local list = self:List()
    local rows = math.ceil(#list / COLS)
    local wide = math.max(3, math.min(COLS, #list))
    local W, H = wide * CW + (wide - 1) * GAP + 48, rows * CH + (rows - 1) * GAP + 152
    local f = CreateFrame("Frame", "OutlawOSPetEmotes", UIParent)
    self.f = f
    f:SetSize(W, H); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 3, -3); b:SetPoint("BOTTOMRIGHT", -3, 3); b:SetColorTexture(0.05, 0.08, 0.15, 1)
    local face = f:CreateTexture(nil, "ARTWORK"); face:SetPoint("TOPLEFT", 20, -12); B.Item(face, "ui_emote", 66)
    f.title = txt(f, 28, GOLD); f.title:SetPoint("TOP", 0, -16); f.title:SetText("Emote Sets")
    f.sub = txt(f, 14, IVORY); f.sub:SetPoint("TOP", 0, -54); f.sub:SetWidth(W - 200)
    f.sub:SetText("Pick the look of your emotes in pet battles. Everybody in the battle sees yours.")
    f.cards = {}
    for n, s in ipairs(list) do
        local c = CreateFrame("Frame", nil, f); f.cards[n] = c; c.set = s
        c:SetSize(CW, CH); c:SetPoint("TOPLEFT", 24 + ((n - 1) % COLS) * (CW + GAP), -92 - math.floor((n - 1) / COLS) * (CH + GAP))
        c.edge = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.edge:SetAllPoints()
        local cb = c:CreateTexture(nil, "BACKGROUND", nil, 3); cb:SetPoint("TOPLEFT", 2, -2); cb:SetPoint("BOTTOMRIGHT", -2, 2); cb:SetColorTexture(0.07, 0.11, 0.19, 1)
        c.name = txt(c, 18, GOLD); c.name:SetPoint("TOP", 0, -10); c.name:SetWidth(CW - 12); c.name:SetText(s[2])
        c.face = {}
        for i = 1, 6 do local t = c:CreateTexture(nil, "ARTWORK"); c.face[i] = t; t:SetPoint("CENTER", c, "TOP", ((i - 1) % 3 - 1) * 62, -66 - math.floor((i - 1) / 3) * 55) end
        c.how = txt(c, 12, SOFT); c.how:SetPoint("BOTTOM", 0, 46); c.how:SetWidth(CW - 16)
        c.go = GuildOS.MarksPanel.mkBtn(c, "", 180, 32, "gold", 14); c.go:SetPoint("BOTTOM", 0, 9)
        c.go:SetScript("OnClick", function() E:Click(s) end)
    end
    f.bal = txt(f, 16, GOLD, "LEFT"); f.bal:SetPoint("BOTTOMLEFT", 26, 20)
    f.msg = txt(f, 14, GREEN); f.msg:SetPoint("BOTTOM", 0, 22); f.msg:SetWidth(W - 440)
    f.x = GuildOS.MarksPanel.mkBtn(f, "Close", 120, 34, "dark", 14); f.x:SetPoint("BOTTOMRIGHT", -22, 14); f.x:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnHide", function() for _, c in ipairs(f.cards) do for _, t in ipairs(c.face) do B.Item(t, nil) end end end)
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "OutlawOSPetEmotes") end
end
function E:Paint()
    local f = self.f
    if not (f and f:IsShown()) then return end
    local bal, cur = M:Balance(M.me()), self:Current()
    f.bal:SetText("You have " .. (BreakUpLargeNumbers and BreakUpLargeNumbers(bal) or bal) .. " Marks")
    local So = GuildOS.PetSolo
    for _, c in ipairs(f.cards) do
        local s, mine, on = c.set, self:Mine(c.set[1]), c.set[1] == cur
        c.edge:SetColorTexture(on and 0.95 or 0.45, on and 0.74 or 0.36, on and 0.32 or 0.20, 1)
        for i, t in ipairs(c.face) do B.Item(t, E.Key(i, s[1]), s[1] == "classic" and 52 or 57); t:SetAlpha(mine and 1 or 0.6) end
        local a = s[4] and So and So.ACH_BY[s[4]]
        local d = a and not mine and So:DB()
        c.how:SetText(a and not mine and (a[3] .. "  " .. math.min(a[4], d and a[5](d) or 0) .. " of " .. a[4]) or s[5])
        c.go.label:SetText(on and "In use" or mine and "Use" or s[3] and (bal >= s[3] and "Buy for " .. s[3] .. " Marks" or "Needs " .. s[3] .. " Marks") or "Locked")
        c.go:SetEnabled(not on and (mine or (s[3] and bal >= s[3])) and true or false)
    end
end
function E:Click(s)
    local f, ok, why = self.f, true, nil
    if not self:Mine(s[1]) then
        if not s[3] then return end
        ok, why = M:BuyItem("em_" .. s[1])
        if ok and M.onChange then pcall(M.onChange) end
    end
    if ok then self:Use(s[1]) end
    f.msg:SetText(ok and "You are using " .. s[2] .. "." or why or "That did not work."); paint(f.msg, ok and GREEN or RED)
    self:Paint()
    if B.f and B.f.bEmo and B.f.bEmo.Fill then B.f.bEmo.Fill() end
end
function E:Open()
    if P.Off() then return end
    if not (M.MyFam and M:MyFam()) then GuildOS:Print("Your Marks are still loading. Try again in a moment."); return end
    if not self.f then self:Build() end
    self.f.msg:SetText(""); self.f:Show(); self.f:Raise(); self:Paint()
end
SLASH_OUTLAWOSPETEMOTES1 = "/petemotes"
SlashCmdList["OUTLAWOSPETEMOTES"] = function() E:Open() end
