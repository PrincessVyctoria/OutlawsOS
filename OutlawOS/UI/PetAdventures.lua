-- UI/PetAdventures.lua: the Pet Adventures window (button on My Pets, or /petadventures). Story, ladder, survival, the daily
-- challenge, puzzles, quests and achievements. What they are and what they pay is in Modules/PetSolo.lua; the fights play in
-- the battle window. The quests have their own button on My Pets: the same window, without the tabs (Open("quests")). Made when it is first opened; its pictures are let go when it closes.
local GuildOS = _G.GuildOS
local P, B, V, S = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage, GuildOS and GuildOS.PetSolo
if not (P and B and V and S) then return end
local A = {}
GuildOS.PetAdventures = A

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT, GREEN = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.72, 0.70, 0.64 }, { 0.62, 0.92, 0.62 }
local floor, min, max, sin = math.floor, math.min, math.max, math.sin
local W, H = 900, 620
local self_                               -- the pet picked for Survival
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function plain(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "LEFT") end
local function button(p, text, w, h, style, size) return GuildOS.MarksPanel.mkBtn(p, text, w, h, style or "dark", size or 14) end
local TABS = { { "story", "Story" }, { "ladder", "Ladder" }, { "wave", "Survival" }, { "daily", "Daily Challenge" }, { "puzzle", "Puzzles" }, { "ach", "Achievements" } }
local HEAD = {
    story = { "Trouble in Town", "Twelve outlaws have had it all their own way for too long. Beat one to meet the next." },
    ladder = { "The Weekly Ladder", "Ten rungs, harder and harder. New opponents every week, the same for everybody. Losing costs nothing." },
    wave = { "Survival", "One pet, one opponent after the other. It rests a little in between. How far can it get?" },
    daily = { "The Daily Challenge", "Everybody gets the same borrowed pets and the same luck today. Three tries, your best one counts." },
    puzzle = { "Puzzles of the Week", "No luck at all, and you can see what they will do. Find the way to win in time." },
    quests = { "Quests", "Three small quests a day, three goals a week." },
    ach = { "Achievements", "Click one with a title to call your pets by it in battle." },
}

-- A small card with a pet on it.
local CW, CH = 136, 190
local function card(f, i)
    local c = f.cards[i]
    if c then return c end
    c = CreateFrame("Button", nil, f.page); f.cards[i] = c
    c:SetSize(CW, CH)
    c.edge = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.edge:SetAllPoints()
    c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.bg:SetPoint("TOPLEFT", 2, -2); c.bg:SetPoint("BOTTOMRIGHT", -2, 2)
    c.tex = c:CreateTexture(nil, "ARTWORK")
    c.top = txt(c, 13, SOFT); c.top:SetPoint("TOP", 0, -7); c.top:SetWidth(CW - 10)
    c.n = txt(c, 15, IVORY); c.n:SetPoint("BOTTOM", 0, 25); c.n:SetWidth(CW - 8)
    c.t = plain(c, 12, SOFT, "CENTER"); c.t:SetPoint("BOTTOM", 0, 9); c.t:SetWidth(CW - 8)
    c.mark = c:CreateTexture(nil, "OVERLAY"); c.mark:SetPoint("TOPRIGHT", -5, -22)
    c:SetScript("OnClick", function() if c.go then c.go() end end)
    c:SetScript("OnEnter", function()
        if c.go then c.bg:SetColorTexture(0.15, 0.21, 0.34, 1) end
        if c.tip and GameTooltip then GameTooltip:SetOwner(c, "ANCHOR_TOP"); GameTooltip:SetText(c.tip[1], 1, 0.84, 0.47); for k = 2, #c.tip do GameTooltip:AddLine(c.tip[k], 1, 1, 1, true) end GameTooltip:Show() end
    end)
    c:SetScript("OnLeave", function() c.bg:SetColorTexture(0.08, 0.12, 0.20, 1); if GameTooltip then GameTooltip:Hide() end end)
    return c
end
-- d: { id, lv, w, dark, frame }
local function show(c, x, y, d, top, n, t, state, go, tip)
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, -y); c:Show()
    c.d, c.go, c.tip = d, go, tip
    c.top:SetText(top or ""); c.n:SetText(n or ""); c.t:SetText(t or "")
    local e = state == "next" and { 1, 0.80, 0.36 } or state == "done" and { 0.40, 0.75, 0.45 } or { 0.28, 0.33, 0.44 }
    c.edge:SetColorTexture(e[1], e[2], e[3], 1); c.bg:SetColorTexture(0.08, 0.12, 0.20, 1)
    B.Item(c.mark, state == "done" and "ui_i_trophy" or state == "lock" and "ui_i_lock" or nil, 24)
    c.tex.outfit = not d.dark and d.w or nil
    c.key = B.Sheet(d.id, d.lv)
    c.tex:SetTexture(MEDIA .. "pet_" .. c.key); c.tex:Show()
    B.Put(c.tex, c, c.key, 1, CW / 2, 140, 104, d.mirror ~= false)
    if not c.tex.dyed then local k = d.dark and 0 or 1; c.tex:SetVertexColor(k, k, k) end
    c.tex:SetAlpha(d.dark and 0.55 or 1)
    c:SetAlpha(1)
end
-- A line with a bar: quests, goals, achievements.
local function row(f, i, w)
    local r = f.rows[i]
    if not r then
        r = CreateFrame("Button", nil, f.page); f.rows[i] = r
        r.edge = r:CreateTexture(nil, "BACKGROUND", nil, 1); r.edge:SetAllPoints()
        r.bg = r:CreateTexture(nil, "BACKGROUND", nil, 2); r.bg:SetPoint("TOPLEFT", 1, -1); r.bg:SetPoint("BOTTOMRIGHT", -1, 1); r.bg:SetColorTexture(0.08, 0.12, 0.20, 1)
        r.back = r:CreateTexture(nil, "ARTWORK"); r.back:SetPoint("BOTTOMLEFT", 12, 7); r.back:SetHeight(6); r.back:SetColorTexture(0.03, 0.05, 0.09, 1)
        r.fill = r:CreateTexture(nil, "ARTWORK", nil, 1); r.fill:SetPoint("LEFT", r.back); r.fill:SetHeight(6)
        r.n = txt(r, 15, IVORY, "LEFT"); r.n:SetPoint("TOPLEFT", 12, -5)
        r.v = plain(r, 12, SOFT, "RIGHT"); r.v:SetPoint("TOPRIGHT", -12, -8)
        r.t = plain(r, 12, SOFT); r.t:SetPoint("TOPLEFT", 12, -24)
        r:SetScript("OnClick", function() if r.go then r.go() end end)
        r:SetScript("OnEnter", function() if r.go then r.bg:SetColorTexture(0.15, 0.21, 0.34, 1) end end)
        r:SetScript("OnLeave", function() r.bg:SetColorTexture(0.08, 0.12, 0.20, 1) end)
    end
    r.w = w
    r.n:SetWidth(w - (w < 250 and 66 or 100)); r.t:SetWidth(w - 24); r.back:SetWidth(w - 24)
    return r
end
local function line(r, x, y, h, name, have, need, text, col, go)
    r:SetSize(r.w, h); r:ClearAllPoints(); r:SetPoint("TOPLEFT", x, -y); r:Show(); r.go = go
    have = min(have, need)
    local done = have >= need
    r.n:SetText(name); r.t:SetText(text or ""); r.v:SetText(done and "Done" or have .. " / " .. need)
    local c = done and GREEN or SOFT; r.v:SetTextColor(c[1], c[2], c[3])
    local k = have / need
    r.fill:SetShown(k > 0); r.fill:SetWidth(max(1, (r.w - 24) * k)); r.fill:SetColorTexture(done and 0.40 or 0.85, done and 0.75 or 0.65, done and 0.45 or 0.28, 1)
    local e = col or (done and { 0.32, 0.55, 0.36 }) or { 0.22, 0.27, 0.37 }; r.edge:SetColorTexture(e[1], e[2], e[3], 1)
end

function A:Build()
    local f = CreateFrame("Frame", "OutlawOSPetAdventures", UIParent); self.f = f
    f:SetSize(W, H); f:SetPoint("CENTER", 0, 30); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.04, 0.07, 0.13, 1)
    f.bg = f:CreateTexture(nil, "BORDER"); f.bg:SetPoint("TOPLEFT", 2, -2); f.bg:SetPoint("BOTTOMRIGHT", -2, 2); f.bg:SetAlpha(0.22)
    local t = txt(f, 28, GOLD, "LEFT"); t:SetPoint("TOPLEFT", 24, -16); t:SetText("Pet Adventures"); f.title = t
    local x = button(f, "X", 34, 34); x:SetPoint("TOPRIGHT", -14, -14); x:SetScript("OnClick", function() A:Close() end)
    f.tabs = {}
    local at = 22
    for i, d in ipairs(TABS) do
        local w = (d[1] == "daily" or d[1] == "ach") and 156 or 126
        local q = CreateFrame("Button", nil, f); f.tabs[i] = q; q:SetSize(w, 30); q:SetPoint("TOPLEFT", at, -58); at = at + w + 9
        q.bg = q:CreateTexture(nil, "ARTWORK"); q.bg:SetAllPoints()
        q.t = txt(q, 15, IVORY); q.t:SetPoint("CENTER"); q.t:SetText(d[2])
        q:SetScript("OnClick", function() A.tab, A.last = d[1], d[1]; A:Paint() end)
    end
    f.head = txt(f, 21, GOLD, "LEFT"); f.head:SetPoint("TOPLEFT", 26, -102)
    f.sub = plain(f, 13, SOFT); f.sub:SetPoint("TOPLEFT", 26, -128); f.sub:SetWidth(W - 52)
    f.page = CreateFrame("Frame", nil, f); f.page:SetPoint("TOPLEFT", 26, -154); f.page:SetSize(W - 52, H - 170)
    f.cards, f.rows, f.lines = {}, {}, {}
    for i = 1, 14 do local l = plain(f.page, 14, IVORY); l:Hide(); f.lines[i] = l end
    f.big = txt(f.page, 30, GOLD); f.mid = txt(f.page, 16, IVORY); f.mid:SetWordWrap(true)
    f.go = button(f.page, "", 240, 46, "gold", 17); f.go:SetScript("OnClick", function() if f.go.run then f.go.run() end end)
    f:Hide()
    f:SetScript("OnHide", function() A:Drop() end)
    if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSPetAdventures") end
end
function A:Open(tab)
    if not next(P:DB() and P:DB().own or {}) then if GuildOS.PetStarter and GuildOS.PetStarter:Open(function() A:Open(tab) end) then return end end
    if B.s and not B.s.mode then return end
    if not self.f then self:Build() end
    for _, d in ipairs(TABS) do if d[1] == tab then self.last = tab end end
    self.tab = tab == "quests" and tab or self.last or "story"
    S:Check()
    self.f.bg:SetTexture(MEDIA .. "pg_hall")
    self.f:Show(); self.f:Raise(); self:Paint()
    self.t = 0
    self.f:SetScript("OnUpdate", function(_, el) A:Tick(el) end)
end
function A:Drop()
    local f = self.f
    f:SetScript("OnUpdate", nil)
    f.bg:SetTexture(nil)
    for _, c in ipairs(f.cards) do c.tex:SetTexture(nil); B.Item(c.mark, nil); c:Hide() end
end
function A:Close() if self.f and self.f:IsShown() then self.f:Hide() end end
-- Off to the battle window; it opens this one again when it is done.
local function fight(fn, ...) if InCombatLockdown and InCombatLockdown() then if GuildOS.Print then GuildOS:Print("Finish your fight first.") end return end A:Close(); fn(S, ...) end
A.Fight = fight

local function text(i, x, y, w, s, col, just)
    local l = A.f.lines[i]
    l:ClearAllPoints(); l:SetPoint("TOPLEFT", x, -y); l:SetWidth(w); l:SetJustifyH(just or "LEFT"); l:SetText(s)
    col = col or IVORY; l:SetTextColor(col[1], col[2], col[3]); l:Show()
end
local function go(label, x, y, run, on)
    local g = A.f.go
    g:ClearAllPoints(); g:SetPoint("TOP", A.f.page, "TOPLEFT", x, -y); g.label:SetText(label); g.run = run; g:SetEnabled(on ~= false); g:Show()
end
local function big(s, x, y, w) local l = A.f.big; l:ClearAllPoints(); l:SetPoint("TOP", A.f.page, "TOPLEFT", x, -y); l:SetWidth(w); l:SetText(s); l:Show() end
local function mid(s, x, y, w) local l = A.f.mid; l:ClearAllPoints(); l:SetPoint("TOP", A.f.page, "TOPLEFT", x, -y); l:SetWidth(w); l:SetText(s); l:Show() end
local function left(sec) return sec >= 86400 and (floor(sec / 86400) .. "d " .. floor(sec % 86400 / 3600) .. "h") or (floor(sec / 3600) .. "h " .. floor(sec % 3600 / 60) .. "m") end
local function now() return (GetServerTime and GetServerTime()) or time() end
local function perkName(k) return P.PERK_BY[k or ""] and P.PERK_BY[k][2] or "no perk" end
local function typ(id) return P.TYPE_NAME[P.SPECIES[id][1]] end

local PAGE = {}
function PAGE.story(f, s)
    for i, c in ipairs(S.STORY) do
        local x, y = ((i - 1) % 6) * 142.5, floor((i - 1) / 6) * 200
        local done, open = i <= s.story, i == s.story + 1
        local seen = done or open
        show(card(f, i), x, y, { id = c[3], lv = c[4], w = c[7], dark = not seen }, "Chapter " .. i, seen and c[1] or "???", seen and (c[2] .. ", level " .. c[4]) or "Beat chapter " .. (i - 1), done and "done" or open and "next" or "lock",
            seen and function() fight(S.StoryFight, i) end or nil, seen and { c[1], "\"" .. c[10] .. "\"", typ(c[3]) .. " in " .. B.ARENAS[c[6]].name .. (c[8] and ". Perk: " .. perkName(c[8]) or ""), done and "Beaten. Click to fight again." or "Click to fight." } or nil)
    end
end
function PAGE.ladder(f, s)
    for i = 1, S.RUNGS do
        local d = S:Rung(i)
        local x, y = 71 + ((i - 1) % 5) * 142.5, floor((i - 1) / 5) * 200
        local done, open = i <= s.week.rung, i == s.week.rung + 1
        show(card(f, i), x, y, { id = d.id, lv = d.lv, w = d.w, dark = not (done or open) }, "Rung " .. i, (done or open) and P.NameOf(d.id, d.lv) or "???", "Level " .. d.lv, done and "done" or open and "next" or "lock",
            open and function() fight(S.LadderFight) end or nil, open and { P.NameOf(d.id, d.lv), typ(d.id) .. ". Perk: " .. perkName(d.fit.perk), "Click to fight." } or nil)
    end
    text(1, 0, 412, W - 52, (s.week.rung >= S.RUNGS and "You are at the top! " or "A treat every second rung, four treats and 100 experience at the top. ") .. "New ladder in " .. left((S.Week() + 1) * 604800 - 3 * 86400 - now()) .. ".", SOFT, "CENTER")
end
function PAGE.wave(f, s)
    big((s.wave or 0) > 0 and ("Your record: " .. s.wave) or "No record yet", 424, 20, 700)
    local list = P:Playable()
    local best = S.Best() or list[1]
    local sel = self_ and P:Own(self_) and self_ or best
    self_ = sel
    mid("Who goes in? It only gets a third of its health back between fights.", 424, 66, 600)
    local n = min(#list, 12)
    local order, at = {}, 0
    for _, id in ipairs(list) do order[#order + 1] = id end
    table.sort(order, function(a, b) local x, y = P:Level(a), P:Level(b); if x ~= y then return x > y end return a < b end)
    local per = min(6, n)
    A.wavePage = A.wavePage and min(A.wavePage, math.ceil(#order / 6)) or 1
    for i = 1, 6 do
        local id = order[(A.wavePage - 1) * 6 + i]
        if id then at = at + 1; show(card(f, at), (W - 52 - min(6, #order) * 142.5) / 2 + (i - 1) * 142.5, 100, { id = id, lv = P:Level(id), w = P:Outfit(id), mirror = false }, "Level " .. P:Level(id), P:Called(id), typ(id), id == sel and "next" or nil, function() self_ = id; A:Paint() end) end
    end
    go("Start", 424, 312, function() fight(S.SurvivalFight, 1, nil, sel) end)
    if #order > 6 then
        text(1, 0, 372, W - 52, "|cffffd678" .. "More pets: page " .. A.wavePage .. " of " .. math.ceil(#order / 6) .. "|r", SOFT, "CENTER")
        local r = row(f, 1, 160); r:SetSize(160, 26); r:ClearAllPoints(); r:SetPoint("TOP", f.page, "TOPLEFT", 424, -392); r.n:SetText(""); r.t:SetText(""); r.v:SetText(""); r.fill:Hide(); r.back:SetWidth(1); r.edge:SetColorTexture(0.45, 0.38, 0.22, 1); r.n:SetText("Next page"); r.n:SetWidth(140); r:Show()
        r.go = function() A.wavePage = A.wavePage % math.ceil(#order / 6) + 1; A:Paint() end
    end
    text(2, 0, 424, W - 52, "A treat for every third opponent you beat, up to nine a day.", SOFT, "CENTER")
end
function PAGE.daily(f, s)
    local d = S:Daily()
    show(card(f, 1), 40, 30, { id = d.mine.id, lv = 20, mirror = false }, "You play", P.NameOf(d.mine.id, 20), perkName(d.mine.perk), "next", nil, { P.NameOf(d.mine.id, 20), typ(d.mine.id) .. ", level 20", "Special: " .. P.SpecialOf(d.mine.id, d.mine.alt), "Perk: " .. perkName(d.mine.perk) })
    show(card(f, 2), 290, 30, { id = d.bot.id, lv = 20 }, "Against", P.NameOf(d.bot.id, 20), perkName(d.bot.fit.perk), nil, nil, { P.NameOf(d.bot.id, 20), typ(d.bot.id) .. ", level 20", "Special: " .. P.SpecialOf(d.bot.id, d.bot.fit.alt), "Perk: " .. perkName(d.bot.fit.perk) })
    text(1, 176, 110, 114, "VS", GOLD, "CENTER")
    text(2, 40, 232, 386, B.ARENAS[d.arena].name .. ". " .. (P.ARENA[d.arena] and P.ARENA[d.arena].text or "No tricks here: a plain, fair fight."), SOFT, "CENTER")
    local n = S.TRIES - s.day.try
    go(n > 0 and (s.day.try == 0 and "Play" or "Try again (" .. n .. " left)") or "Back tomorrow", 233, 272, function() fight(S.DailyFight) end, n > 0)
    text(3, 40, 332, 386, s.day.try > 0 and "Your best today: " .. s.day.best or "Win for two treats. The more health you keep and the faster you are, the higher your score.", IVORY, "CENTER")
    text(4, 40, 374, 386, "New challenge in " .. left((S.Day() + 1) * 86400 - now()) .. ".", SOFT, "CENTER")
    text(5, 500, 26, 340, "Today's scores", GOLD)
    local bd = S:Board()
    for i = 1, 8 do
        local at = i
        if i == 8 then for k = 9, #bd do if bd[k][3] then at = k end end end      -- you, if you are further down
        local e = bd[at]
        if e then text(5 + i, 500, 28 + i * 27, 340, at .. ".  " .. e[1] .. ":  " .. e[2], e[3] and GREEN or IVORY) end
    end
    if #bd == 0 then text(6, 500, 56, 340, "Nobody yet. Be the first!", SOFT) end
    text(14, 500, 290, 340, (#bd > 8 and #bd .. " guildmates played today. " or "") .. "Scores made while you were away arrive within a minute or two of logging in, from anybody who is on.", SOFT)
end
function PAGE.puzzle(f, s)
    local NAME = { "Warm-up", "Tricky", "Brain teaser" }
    for i = 1, 3 do
        local z, x = S:Puzzle(i), 10 + (i - 1) * 284
        local done = s.week.puz[i]
        show(card(f, i * 2 - 1), x, 34, { id = z.mine.id, lv = 15, mirror = false }, "You play", P.NameOf(z.mine.id, 15), perkName(z.mine.perk), done and "done" or "next", function() fight(S.PuzzleFight, i) end)
        show(card(f, i * 2), x + 126, 34, { id = z.bot.id, lv = 15 }, "Against", P.NameOf(z.bot.id, 15), perkName(z.bot.fit.perk), done and "done" or nil, function() fight(S.PuzzleFight, i) end)
        text(i, x, 6, 262, i .. ". " .. NAME[i], GOLD, "CENTER")
        text(3 + i, x, 236, 262, "Win in " .. z.turns .. " turns.", IVORY, "CENTER")
        local N, p = { strike = "Strike", heavy = "Heavy", guard = "Guard" }, {}
        for t, m in ipairs(z.plan) do p[t] = N[m] end
        text(6 + i, x, 258, 262, "They will: " .. table.concat(p, ", "), SOFT, "CENTER")
        text(9 + i, x, 298, 262, done and "Solved!" or (i == 1 and "Worth a treat" or "Worth " .. i .. " treats"), done and GREEN or SOFT, "CENTER")
    end
    if S:PuzzlesDone() == 3 then
        local free = S:FreeCrate("p")
        go(free and "Open your free Pet Crate" or "Crate opened", 424, 332, function() A:Close(); GuildOS.PetCrate:Open() end, free and true or false)
    else mid("Nothing misses and there are no critical hits. Point at a move in the battle to see exactly what it does. Try as often as you like.", 424, 336, 700) end
    local n = S:PuzzlesDone()
    text(14, 0, 416, W - 52, n < 3 and "Solve all 3 for a free Pet Crate: " .. n .. " of 3 solved." or S:FreeCrate("p") and "All 3 solved! Open your crate before the new puzzles come." or "All 3 solved!", n < 3 and GOLD or GREEN, "CENTER")
    text(13, 0, 394, W - 52, "New puzzles in " .. left((S.Week() + 1) * 604800 - 3 * 86400 - now()) .. ".", SOFT, "CENTER")
end
function PAGE.quests(f, s)
    text(1, 0, 0, 410, "Today", GOLD); text(2, 438, 0, 410, "This week: 3 goals", GOLD)
    for i, q in ipairs(S:Quests()) do line(row(f, i, 410), 0, 26 + (i - 1) * 58, 50, q[3], s.day.n[q[1]] or 0, q[2], "A treat and " .. S.QUEST_XP .. " experience") end
    for i, q in ipairs(S:Goals()) do line(row(f, 3 + i, 410), 438, 26 + (i - 1) * 58, 50, q[3], s.week.n[q[1]] or 0, q[2], "Goal " .. i .. " of 3. Finish all 3 goals for a free Pet Crate") end
    local n, free = S:GoalsDone(), S:FreeCrate("w")
    go(free and "Open your free Pet Crate" or n >= 3 and "Crate opened" or "Free crate: " .. n .. " of 3 goals", 643, 210, function() A:Close(); GuildOS.PetCrate:Open() end, free and true or false)
    text(3, 0, 214, 410, "Experience goes to your companion, or to your best pet. A pet that is behind the others learns 25% faster.", SOFT)
    f.lines[3]:SetWordWrap(true)
    local have = 0
    have = P:Kinds()
    text(4, 0, 276, 800, "Your collection", GOLD)
    for i, g in ipairs(S.GIFTS) do line(row(f, 6 + i, 202), (i - 1) * 215, 302, 50, g[2], have, g[1], g[1] .. " pets") end
    text(5, 0, 372, W - 52, "Your companion also learns from dungeon and raid bosses you beat together: " .. (s.day.boss or 0) .. " of " .. S.BOSS.day .. " experience today.", SOFT)
end
function PAGE.ach(f, s)
    local title = S:Title()
    for i, a in ipairs(S.ACH) do
        local ok = s.ach[a[1]]
        local on = title == a[1]
        line(row(f, i, 416), ((i - 1) % 2) * 432, floor((i - 1) / 2) * 41, 39, a[2] .. (a[6] and (on and "  |cff9fe09f" or "  |cffb8ad99") .. "\"" .. a[6] .. "\"|r" or ""), ok and a[4] or a[5](s), a[4], a[3], on and { 1, 0.80, 0.36 } or nil, ok and a[6] and function() S:SetTitle(a[1]); A:Paint() end or nil)
        f.rows[i].back:SetWidth(0.01); f.rows[i].fill:Hide()
    end
end

function A:Paint()
    local f, s = self.f, S:DB()
    if not (f and f:IsShown() and s) then return end
    for i, d in ipairs(TABS) do local on = d[1] == self.tab; f.tabs[i].bg:SetColorTexture(on and 0.62 or 0.13, on and 0.46 or 0.17, on and 0.20 or 0.26, 1) end
    local solo = self.tab == "quests"
    for _, q in ipairs(f.tabs) do q:SetShown(not solo) end
    f.title:SetText(solo and "Pet Quests" or "Pet Adventures"); f.head:SetShown(not solo); f:SetHeight(solo and 520 or H)
    f.sub:ClearAllPoints(); f.sub:SetPoint("TOPLEFT", 26, solo and -58 or -128); f.page:ClearAllPoints(); f.page:SetPoint("TOPLEFT", 26, solo and -92 or -154)
    f.head:SetText(HEAD[self.tab][1]); f.sub:SetText(HEAD[self.tab][2])
    for _, c in ipairs(f.cards) do c:Hide(); c.tex:SetTexture(nil) end
    for _, r in ipairs(f.rows) do r:Hide(); r.go = nil end
    for _, l in ipairs(f.lines) do l:Hide(); l:SetWordWrap(true) end
    f.big:Hide(); f.mid:Hide(); f.go:Hide()
    PAGE[self.tab](f, s)
end
S.onBoard = function() if A.f and A.f:IsShown() and A.tab == "daily" then A:Paint() end end
function A:Tick(el)
    self.t, self.acc = self.t + el, (self.acc or 0) + el
    if self.acc < 0.08 then return end
    self.acc = 0
    for i, c in ipairs(self.f.cards) do
        if c:IsShown() and c.d and not c.d.dark then
            local over = c.IsMouseOver and c:IsMouseOver()
            B.Put(c.tex, c, c.key, over and 3 or (self.t + i * 0.7) % 3.4 < 0.15 and 2 or 1, CW / 2, 140, 104, c.d.mirror ~= false)
        end
    end
end
-- After a battle: what the big button does, and what it says.
function A:After(s)
    local m, d, win = s.mode, S:DB(), s.end_ and s.end_.win
    local function again(fn, ...) local a = { ... }; return function() s.mode = nil; B:Close(false); fn(S, a[1], a[2], a[3]) end end
    if m.kind == "story" then
        if not win then return again(S.StoryFight, m.at), "Try again" end
        if m.at < #S.STORY then return again(S.StoryFight, m.at + 1), "Next: " .. S.STORY[m.at + 1][1] end
    elseif m.kind == "ladder" then if d.week.rung < S.RUNGS then return again(S.LadderFight), win and "Next rung" or "Try again" end
    elseif m.kind == "wave" then
        if win then return again(S.SurvivalFight, m.at + 1, min(1, s.b[s.me].hp / s.b[s.me].max + S.REST), s.mine.id), "Next opponent" end
        return again(S.SurvivalFight, 1, nil, s.mine.id), "Start over"
    elseif m.kind == "boss" then local r = GuildOS.PetRank:DB(); if r.boss.try < GuildOS.PetRank.BOSS_TRIES then return function() s.mode = nil; B:Close(false); GuildOS.PetRank:BossFight() end, "Use another try (" .. (GuildOS.PetRank.BOSS_TRIES - r.boss.try) .. " left)" end
    elseif m.kind == "daily" then if d.day.try < S.TRIES then return again(S.DailyFight), "Try again (" .. (S.TRIES - d.day.try) .. " left)" end
    elseif m.kind == "puzzle" and not win then return again(S.PuzzleFight, m.at), "Try again"
    elseif m.kind == "puzzle" and S:FreeCrate("p") then return function() s.mode = nil; B:Close(false); A:Close(); GuildOS.PetCrate:Open() end, "Open Pet Crate" end
end
SLASH_OUTLAWOSPETADV1, SLASH_OUTLAWOSPETADV2 = "/petadventures", "/pa"
SlashCmdList["OUTLAWOSPETADV"] = function() A:Open() end
