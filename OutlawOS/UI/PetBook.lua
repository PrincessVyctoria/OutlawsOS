-- UI/PetBook.lua: a book about your pets. The diary of each one, and a guide to everything there is to know.
local GuildOS = _G.GuildOS
local P, B, V, L = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage, GuildOS and GuildOS.PetLife
if not (P and B and V and L) then return end
local K = {}
GuildOS.PetBook = K

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local INK, FAINT, RUST = { 0.26, 0.16, 0.08 }, { 0.50, 0.38, 0.25 }, { 0.60, 0.20, 0.10 }
local floor, min, max, sin = math.floor, math.min, math.max, math.sin
local W, H = 1024, 512
local function clock() return GetTime and GetTime() or 0 end
local function ink(p, size, col, just, serif) local t = GuildOS.MarksPanel.txt(p, size, col, just or "LEFT", serif); t:SetShadowOffset(0, 0); return t end

-- Short chapters: a title, and paragraphs.
K.GUIDE = {
    { "Types", { "Fang is strong against Feather. Feather is strong against Shell. Shell is strong against Fang.", "It is a small edge, not a sure win. A good player with the wrong type still wins often.", "Fang pets hit hard. Feather pets are quick and dodge. Shell pets are tough and throw damage back." } },
    { "Moves", { "Strike is steady. Heavy hits half again as hard, but goes last and can miss. Guard blocks half and makes your next hit stronger.", "Your special is ready on turn 2, then every third turn. From level 5 a pet can use a second one: pick it under Moves & Perk.", "The Ultimate charges when you hit, get hit or guard. It hits twice as hard as Strike, goes first and never misses. Guard still blocks it." } },
    { "Combos", { "Breaker: Strike, Strike, Heavy. The Heavy can't miss and hits 15% harder.", "Riposte: Strike, Guard, Strike. The last Strike hits 20% harder.", "Flurry: Heavy, Strike, special. The special hits 20% harder.", "Crossed swords on a move mean it finishes a combo." } },
    { "Conditions", { "Burning and Poisoned hurt at the end of each turn. Bleeding hurts after a turn it attacks. Dizzy: a third of its attacks miss. Chilled: weaker and slower. Exposed: takes more damage.", "Good ones come from items: Toughened takes less damage, Fired Up hits harder, Mending heals each turn.", "Most last two turns. The Cool Head perk makes bad ones wear off a turn sooner." } },
    { "Arenas" }, { "Finding pets" },
    { "Friendship", { "Feed your pets on My Pets, or click one once a day. Every pet has a favorite treat, worth twice as much.", "A happy pet learns 10% faster for a day. Friendship never goes down.", "Treats come in Pet Crates, from quests, from your first win each day and from petting. You can also send one to a guildmate's pet." } },
    { "Eggs", { "Dungeon bosses leave an egg 3% of the time, raid bosses 10%. Every recruit of yours who stays a week brings one too. Your nest holds five.", "The egg you carry gets warmer with every battle you win and every boss you beat. Then you hatch it on My Pets, under Eggs.", "Inside is a random pet, also one you have already. The raccoon, the duck and the armadillo only come from eggs. Only raid eggs hold legendaries, and the Three-Headed Pup hatches nowhere else.", "Set one free on My Pets when you have too many: it leaves three treats." } },
    { "Traits", { "Every pet has one trait, for good. It's a small edge: Hasty is quicker, Lazy heals when it guards.", "Hatched pets also differ by up to 5% in health, power, defense and speed. What one has more of, it has less of somewhere else.", "Point at the trait on My Pets to see it all." } },
    { "Weather and drafts", { "Four in ten battles get weather, for three turns. Rain puts out burns, fog makes attacks miss, a blizzard lets the slower pet go first, and the sun charges Ultimates.", "In a draft you and your opponent choose from the same five pets, all level 20. It's fair for everybody, and nobody learns from it." } },
    { "Levels", { "Pets learn from every battle, up to level 30. Most evolve at level 10 and 25; legendary and earned pets once, at 25 (the Cinder Whelp twice).", "A higher level counts in battle: ten levels ahead wins about three in four. Beat a pet five or more levels above yours and it learns extra. A pet that is behind all the others learns 25% faster. Your companion also learns from dungeon and raid bosses.", "After level 30, experience turns into stars, up to five." } },
    { "Arena and trades", { "Battles with guildmates count for the season: climb the ranks, win the Weekly Cup, take the champion's belt. It is all in the Pet Arena.", "In teams of two or three, swapping takes your turn. Once a battle an item can be used instead of a move. Three are free, and the rest are under Items on My Pets.", "The Guild Boss button on My Pets: every week the whole guild fights one boss together, with three tries a day each.", "To trade, visit a guildmate's pet home and offer one of yours. A pet keeps its level, stars and name." } },
    { "Company", { "Your companion stands on the OutlawOS window. It cheers when you level or loot something epic, and naps while you are away.", "Every day another guildmate's pet comes to visit. Shift-click it to share a treat.", "Shift-click a pet on My Pets to show it in chat." } },
}
local function chapter(c)
    if c[2] then return c[2] end
    local t = {}
    if c[1] == "Arenas" then for _, k in ipairs({ "clearing", "deck", "canyon", "snow", "forge", "grave", "vault" }) do t[#t + 1] = B.ARENAS[k].name .. ". " .. P.ARENA[k].text end
    else local had = {}; for _, k in ipairs(P:Listed()) do local id = P.Base(k); if not had[id] then had[id] = true; t[#t + 1] = (P:Has(id) and "|cff4a7a2a" or "|cff43290f") .. P.NameOf(id, 1) .. "|r: " .. (P:Has(id) and "found." or V.How(id)) end end end
    return t
end

function K:Build()
    local f = CreateFrame("Frame", "OutlawOSPetBook", UIParent); self.f = f
    f:SetSize(W, H); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    f.title = ink(f, 25, RUST, "LEFT", true); f.title:SetPoint("TOPLEFT", 128, -44); f.title:SetWidth(360)
    f.lines = {}
    -- the right page is for the portrait or the chapters: the ribbon lies across its left half
    f.pet = CreateFrame("Frame", nil, f); f.pet:SetSize(230, 190); f.pet:SetPoint("TOPLEFT", 648, -44)
    f.tex = f.pet:CreateTexture(nil, "ARTWORK")
    f.n = ink(f, 20, INK, "CENTER", true); f.n:SetPoint("TOP", f.pet, "BOTTOM", 0, 2); f.n:SetWidth(235)
    f.s = ink(f, 13, FAINT, "CENTER"); f.s:SetPoint("TOP", f.pet, "BOTTOM", 0, -28); f.s:SetWidth(235); f.s:SetWordWrap(true); if f.s.SetSpacing then f.s:SetSpacing(2) end
    f.ch = {}
    for i, c in ipairs(K.GUIDE) do
        local b = CreateFrame("Button", nil, f); f.ch[i] = b; b:SetSize(210, 25); b:SetPoint("TOPLEFT", 668, -50 - (i - 1) * 26)
        b.t = ink(b, 18, INK, "LEFT", true); b.t:SetPoint("LEFT", 6, 0); b.t:SetText(c[1])
        b.u = b:CreateTexture(nil, "ARTWORK"); b.u:SetPoint("BOTTOMLEFT", 4, 3); b.u:SetSize(150, 1); b.u:SetColorTexture(0.60, 0.20, 0.10, 0.8)
        b:SetScript("OnClick", function() K.at, K.page = i, 1; K:Paint() end)
        b:SetScript("OnEnter", function() b.t:SetTextColor(RUST[1], RUST[2], RUST[3]) end); b:SetScript("OnLeave", function() local c2 = K.at == i and RUST or INK; b.t:SetTextColor(c2[1], c2[2], c2[3]) end)
    end
    local btn = GuildOS.MarksPanel.mkBtn
    f.x = btn(f, "X", 34, 34, "dark", 14); f.x:SetPoint("TOPRIGHT", -20, -8); f.x:SetScript("OnClick", function() f:Hide() end)
    f.tab = btn(f, "", 130, 32, "gold", 14); f.tab:SetPoint("BOTTOMLEFT", 128, 24); f.tab:SetScript("OnClick", function() K.kind = K.kind == "diary" and "guide" or "diary"; K.page = 1; K:Paint() end)
    f.prev = btn(f, "<", 40, 32, "dark", 16); f.prev:SetPoint("LEFT", f.tab, "RIGHT", 10, 0); f.prev:SetScript("OnClick", function() K:Turn(-1) end)
    f.next = btn(f, ">", 40, 32, "dark", 16); f.next:SetPoint("LEFT", f.prev, "RIGHT", 6, 0); f.next:SetScript("OnClick", function() K:Turn(1) end)
    f.pg = ink(f, 13, { 0.95, 0.88, 0.75 }, "LEFT"); f.pg:SetPoint("LEFT", f.next, "RIGHT", 10, 0)
    f:Hide()
    f:SetScript("OnHide", function() f:SetScript("OnUpdate", nil); f.bg:SetTexture(nil); f.tex:SetTexture(nil); f.key = nil end)
    if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSPetBook") end
end
function K:Open(kind)
    if not self.f then self:Build() end
    local f = self.f
    if f:IsShown() and self.kind == kind then f:Hide(); return end
    self.kind, self.page, self.at = kind, 1, self.at or 1
    self.id = V.sel and P:Own(V.sel) and V.sel or self.id
    if not (self.id and P:Own(self.id)) then self.id = next(P:DB().own) end
    if kind == "diary" and not self.id then self.kind = "guide" end
    f.bg:SetTexture(MEDIA .. "pg_journal"); f:Show(); f:Raise(); self:Paint()
    f:SetScript("OnUpdate", function(_, el)
        f.acc = (f.acc or 0) + el
        if f.acc < 0.05 or not f.key then return end
        f.acc = 0
        local t = clock(); B.Put(f.tex, f.pet, f.key, t % 3.6 < 0.15 and 2 or 1, 115, 184, 176 + 2 * sin(t * 2.6), true)
    end)
end
-- In the diary the arrows turn pages, and then go on to the next pet.
function K:Turn(d)
    if self.page + d >= 1 and self.page + d <= self.pages then self.page = self.page + d; self:Paint(); return end
    if self.kind == "guide" then self.at = (self.at - 1 + d) % #K.GUIDE + 1; self.page = 1; self:Paint(); return end
    local own = {}
    for _, id in ipairs(P:All()) do own[#own + 1] = id end
    for i, id in ipairs(own) do if id == self.id then self.id = own[(i - 1 + d) % #own + 1]; break end end
    self.page = 1; self:Paint()
end
-- Fills the left page from the top; returns how many went on it.
local LEFT, TOPY, ROOM, WIDE = 128, 82, 326, 372
local function fill(f, list, from)
    local y, n = 0, 0
    for i = from, #list do
        local l = f.lines[n + 1]
        if not l then l = ink(f, 14, INK); l:SetWidth(WIDE); l:SetWordWrap(true); l:SetJustifyV("TOP"); if l.SetSpacing then l:SetSpacing(2) end f.lines[n + 1] = l end
        l:SetText(list[i])
        local h = max(17, (l.GetStringHeight and l:GetStringHeight() or 17) + 9)
        if y + h > ROOM and n > 0 then break end
        l:ClearAllPoints(); l:SetPoint("TOPLEFT", LEFT, -(TOPY + y)); l:Show()
        y, n = y + h, n + 1
    end
    for i = n + 1, #f.lines do f.lines[i]:Hide() end
    return n
end
function K:Paint()
    local f = self.f
    if not (f and f:IsShown()) then return end
    local diary = self.kind == "diary"
    f.pet:SetShown(diary); f.n:SetShown(diary); f.s:SetShown(diary)
    for i, b in ipairs(f.ch) do b:SetShown(not diary); b.u:SetShown(i == self.at); local c = i == self.at and RUST or INK; b.t:SetTextColor(c[1], c[2], c[3]) end
    f.tab.label:SetText(diary and "Pet Guide" or "Pet Diary")
    local list = {}
    if diary then
        local id, o = self.id, P:Own(self.id)
        for _, e in ipairs(L:Diary(id)) do list[#list + 1] = "|cff9a3318" .. date("%d %b", e[1]) .. "|r  " .. e[2] end
        if #list == 0 then list[1] = "Nothing written yet. Let's go on an adventure!" end
        f.title:SetText("Diary of " .. P:Called(id))
        f.key = B.Sheet(id, P:Level(id), P:Founder(id)); f.tex:SetTexture(MEDIA .. "pet_" .. f.key); f.tex.outfit = P:Outfit(id)
        local _, _, nm = P.BondOf(o.b)
        f.n:SetText(P:Called(id))
        f.s:SetText(P.NameOf(id, P:Level(id)) .. ", level " .. P:Level(id) .. "\n" .. nm .. "\n" .. (o.w or 0) .. " wins, " .. (o.l or 0) .. " losses\nLoves " .. P.TREAT_NAME[P.FAV[id]]:lower())
    else
        f.key = nil; f.tex:SetTexture(nil)
        f.title:SetText(K.GUIDE[self.at][1]); list = chapter(K.GUIDE[self.at])
    end
    -- where each page starts
    local starts, at = { 1 }, 1
    while #starts < 30 do at = at + fill(f, list, at); if at > #list then break end starts[#starts + 1] = at end
    self.pages = #starts; self.page = max(1, min(self.pages, self.page))
    fill(f, list, starts[self.page])
    f.pg:SetText(self.pages > 1 and ("Page " .. self.page .. " of " .. self.pages) or "")
end
