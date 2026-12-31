-- UI/PetArena.lua: the Pet Arena window (button on My Pets, or /petarena). The season and its rewards, rankings and the belt, the
-- Weekly Cup, battles to watch, trophies, and for officers how each pet does. The numbers are in Modules/PetRank.lua.
-- The guild boss has its own button on My Pets: the same window, without the tabs (Open("boss")).
local GuildOS = _G.GuildOS
local P, B, V, R, S = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage, GuildOS and GuildOS.PetRank, GuildOS and GuildOS.PetSolo
if not (P and B and V and R and S) then return end
local A = {}
GuildOS.PetArena = A

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT, GREEN = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.72, 0.70, 0.64 }, { 0.62, 0.92, 0.62 }
local floor, min, max, sin = math.floor, math.min, math.max, math.sin
local W, H = 900, 600
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function plain(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "LEFT") end
local function button(p, t, w, h, style, size) return GuildOS.MarksPanel.mkBtn(p, t, w, h, style or "dark", size or 14) end
local TABS = { { "season", "Season" }, { "board", "Rankings" }, { "cup", "Weekly Cup" }, { "live", "Watch" }, { "troph", "Trophies" }, { "bal", "Balance" } }
local function clock() return GetTime and GetTime() or 0 end
local function left(sec) return sec >= 86400 and (floor(sec / 86400) .. "d " .. floor(sec % 86400 / 3600) .. "h") or (floor(sec / 3600) .. "h " .. floor(sec % 3600 / 60) .. "m") end
local function now() return (GetServerTime and GetServerTime()) or time() end

function A:Build()
    local f = CreateFrame("Frame", "OutlawOSPetArena", UIParent); self.f = f
    f:SetSize(W, H); f:SetPoint("CENTER", 0, 30); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.04, 0.07, 0.13, 1)
    f.bg = f:CreateTexture(nil, "BORDER"); f.bg:SetPoint("TOPLEFT", 2, -2); f.bg:SetPoint("BOTTOMRIGHT", -2, 2); f.bg:SetAlpha(0.22)
    local t = txt(f, 28, GOLD, "LEFT"); t:SetPoint("TOPLEFT", 24, -16); t:SetText("Pet Arena"); f.title = t
    local x = button(f, "X", 34, 34); x:SetPoint("TOPRIGHT", -14, -14); x:SetScript("OnClick", function() f:Hide() end)
    f.tabs = {}
    for i, d in ipairs(TABS) do
        local q = CreateFrame("Button", nil, f); f.tabs[i] = q; q:SetSize(112, 30); q:SetPoint("TOPLEFT", 22 + (i - 1) * 122, -58)
        q.bg = q:CreateTexture(nil, "ARTWORK"); q.bg:SetAllPoints(); q.t = txt(q, 15, IVORY); q.t:SetPoint("CENTER"); q.t:SetText(d[2])
        q:SetScript("OnClick", function() A.tab, A.last = d[1], d[1]; A:Paint() end)
    end
    f.find = button(f, "Find a Battle", 190, 34, "gold", 15); f.find:SetPoint("RIGHT", x, "LEFT", -12, 0)
    f.find:SetScript("OnClick", function() local N = GuildOS.PetNews; N:Look(not N:LookLeft()); if not B.s then A:Paint() else f:Hide() end end)
    f.p = CreateFrame("Frame", nil, f); f.p:SetPoint("TOPLEFT", 26, -102); f.p:SetSize(W - 52, H - 118)
    f.txt, f.bar, f.ic, f.btn = {}, {}, {}, {}
    f.box = CreateFrame("Frame", nil, f.p); f.box:SetSize(260, 240); f.pet = f.box:CreateTexture(nil, "ARTWORK")
    f:Hide()
    f:SetScript("OnHide", function() f:SetScript("OnUpdate", nil); f.bg:SetTexture(nil); f.pet:SetTexture(nil); f.key = nil; for _, i in ipairs(f.ic) do B.Item(i, nil) end end)
    if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSPetArena") end
end
function A:Open(tab)
    if B.s and not B.s.mode then return end
    if not self.f then self:Build() end
    self.tab = tab or self.last or "season"
    if self.tab ~= "boss" then self.last = self.tab end
    R:CupWinner(); R:BossGifts()
    self.f.bg:SetTexture(MEDIA .. "pg_hall"); self.f:Show(); self.f:Raise(); self:Paint()
    self.f:SetScript("OnUpdate", function(_, el)
        A.acc = (A.acc or 0) + el
        if A.acc < 0.05 or not A.f.key then return end
        A.acc = 0
        local t2 = clock(); B.Put(A.f.pet, A.f.box, A.f.key, t2 % 3.6 < 0.15 and 2 or 1, 130, 228, 226 + 3 * sin(t2 * 2.2), true)
    end)
end
-- Pieces are used again on every page: each page starts from nothing.
local n
local function T(s, x, y, w, size, col, just, serif)
    n.t = n.t + 1
    local key = (serif and "s" or "p") .. size
    local pool = A.f.txt[key]; if not pool then pool = { at = 0 }; A.f.txt[key] = pool end
    pool.at = pool.at + 1
    local l = pool[pool.at]
    if not l then l = (serif and txt or plain)(A.f.p, size, IVORY); l:SetWordWrap(true); pool[pool.at] = l end
    l:ClearAllPoints(); l:SetPoint("TOPLEFT", x, -y); l:SetWidth(w); l:SetJustifyH(just or "LEFT"); l:SetText(s); col = col or IVORY; l:SetTextColor(col[1], col[2], col[3]); l:Show()
    return l
end
local function I(item, x, y, h) n.i = n.i + 1; local t = A.f.ic[n.i]; if not t then t = A.f.p:CreateTexture(nil, "OVERLAY"); A.f.ic[n.i] = t end; t.item = nil; B.Item(t, item, h); t:ClearAllPoints(); t:SetPoint("CENTER", A.f.p, "TOPLEFT", x, -y); t:SetAlpha(1); t:Show(); return t end
local function Bar(x, y, w, h, k, col)
    n.b = n.b + 1
    local b = A.f.bar[n.b]
    if not b then b = { bg = A.f.p:CreateTexture(nil, "ARTWORK"), fl = A.f.p:CreateTexture(nil, "ARTWORK", nil, 1) }; A.f.bar[n.b] = b end
    b.bg:ClearAllPoints(); b.bg:SetPoint("TOPLEFT", x, -y); b.bg:SetSize(w, h); b.bg:SetColorTexture(0.10, 0.14, 0.22, 1); b.bg:Show()
    b.fl:ClearAllPoints(); b.fl:SetPoint("TOPLEFT", x, -y); b.fl:SetSize(max(1, w * min(1, k)), h); b.fl:SetShown(k > 0); b.fl:SetColorTexture(col[1], col[2], col[3], 1)
end
local function Go(s, x, y, w, run, on)
    n.g = n.g + 1
    local b = A.f.btn[n.g]
    if not b then b = button(A.f.p, "", w, 36, "gold", 15); A.f.btn[n.g] = b; b:SetScript("OnClick", function() if b.run then b.run() end end) end
    b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); b.label:SetText(s); b.run = run; b:SetEnabled(on ~= false); b:Show()
end

local PAGE = {}
function PAGE.season(f, r)
    local k, _, nx = R.RankOf(r.p)
    T(R.SeasonName(r.s), 0, 0, 500, 22, GOLD, "LEFT", true)
    T("Ends in " .. left(R.SeasonEnds()) .. ". Battle guildmates to climb: up to " .. R.PERDAY .. " ranked battles a day with the same one.", 0, 30, 848, 13, SOFT)
    I(k[3], 70, 116, 104)
    T(k[2], 142, 68, 380, 28, GOLD, "LEFT", true)
    T(r.p .. " rank points" .. (nx and "  (" .. nx[2] .. " at " .. nx[1] .. ")" or ""), 144, 104, 420, 14)
    T(r.w .. " wins, " .. r.l .. " losses.  Streak: " .. r.k .. "  (best " .. (r.best or 0) .. ")", 144, 126, 420, 14, SOFT)
    if nx then Bar(144, 150, 320, 8, (r.p - k[1]) / (nx[1] - k[1]), { 0.85, 0.65, 0.28 }) end
    for i, q in ipairs(R.RANKS) do local x = 560 + ((i - 1) % 3) * 104; local y = 80 + floor((i - 1) / 3) * 74; local t = I(q[3], x, y, 40); t:SetAlpha(r.p >= q[1] and 1 or 0.35); T(q[2], x - 52, y + 22, 104, 12, r.p >= q[1] and IVORY or SOFT, "CENTER") end
    T("Season rewards", 0, 216, 400, 20, GOLD, "LEFT", true)
    T(r.pt .. " season points. A win gives 20, a loss 8.", 200, 221, 500, 13, SOFT)
    local last = R.TRACK[#R.TRACK][1]
    Bar(10, 262, 820, 14, r.pt / last, { 0.85, 0.65, 0.28 })
    for i, t in ipairs(R.TRACK) do
        local x = 10 + (i - 0.5) * 820 / #R.TRACK
        local g = t[3]
        local d = type(g) == "string" and g:match("^d:(%l+)$")
        local pic = I(d and GuildOS.PetLife.DECOR_BY[d][4] or g == "dye" and "auras_petal" or g == "trophy" and "ui_i_trophy" or "treats_" .. P.TREATS[(i - 1) % #P.TREATS + 1], x, 318, 48); pic:SetAlpha(r.got[i] and 1 or 0.55)
        T(t[2], x - 50, 350, 100, 13, r.got[i] and GREEN or IVORY, "CENTER"); T(r.got[i] and "Yours" or t[1] .. " points", x - 50, 384, 100, 12, SOFT, "CENTER")
    end
end
local function list(rows, x, y, cols, most)
    for i = 1, min(most, #rows) do
        for c, w in ipairs(cols) do local v = rows[i][c]; if v then T(v, x + w[1], y + (i - 1) * 27, w[2], 15, rows[i].col or IVORY, w[3]) end end
    end
end
function PAGE.board(f, r)
    T("Rankings", 0, 0, 400, 22, GOLD, "LEFT", true)
    local out = {}
    for i, e in ipairs(R:Board()) do local k = R.RankOf(e[2]); out[i] = { i .. ".", R.Name(e[1]), k[2], e[2], e[3] .. " - " .. e[4], e[5] >= 3 and e[5] .. " in a row" or "", col = e[6] and GREEN or nil } end
    if #out == 0 then T("Nobody has played a ranked battle this season. Right-click a guildmate and pick Invite to Pet Battle!", 0, 40, 520, 14, SOFT) end
    list(out, 0, 40, { { 0, 34 }, { 36, 190 }, { 230, 90 }, { 320, 60, "RIGHT" }, { 396, 80, "CENTER" }, { 480, 100 } }, 15)
    I("ui_i_trophy", 716, 70, 92); T("The Champion's Belt", 590, 126, 256, 20, GOLD, "CENTER", true)
    T(r.belt.h and R.Name(r.belt.h) or "Nobody yet", 590, 156, 256, 22, IVORY, "CENTER", true)
    T(r.belt.h and "Beat the holder in a battle to take it. After two weeks without a win anybody can claim it." or "The first to win a ranked battle takes it.", 600, 190, 236, 13, SOFT, "CENTER")
end
function PAGE.cup(f, r)
    T("The Weekly Cup", 0, 0, 500, 22, GOLD, "LEFT", true)
    T("3 points for a win and 1 for a loss, once a day against each guildmate. Ends in " .. left((S.Week() + 1) * 604800 - 3 * 86400 - now()) .. ".", 0, 30, 848, 13, SOFT)
    local out = {}
    for i, e in ipairs(R:Cup(S.Week())) do out[i] = { i .. ".", R.Name(e[1]), e[2] .. (e[2] == 1 and " point" or " points"), col = e[3] and GREEN or nil } end
    if #out == 0 then T("No points yet this week. Be the first!", 0, 70, 500, 14, SOFT) end
    list(out, 0, 66, { { 0, 34 }, { 36, 240 }, { 290, 100, "RIGHT" } }, 14)
    local w = R:CupWinner()
    I("ui_i_trophy", 660, 130, 110); T("Last week's winner", 530, 200, 260, 16, SOFT, "CENTER", true); T(w and R.Name(w[1]) or "Nobody", 530, 226, 260, 26, GOLD, "CENTER", true); if w then T(w[2] .. " points", 530, 262, 260, 14, IVORY, "CENTER") end
    T("The winner gets a trophy and five treats.", 530, 296, 260, 13, SOFT, "CENTER")
end
function PAGE.boss(f, r)
    local b = R:Boss()
    local done, who = R:BossDone()
    f.key = B.Sheet(b[2], 30); f.pet:SetTexture(MEDIA .. "pet_" .. f.key); f.pet.outfit = b[5]; f.box:ClearAllPoints(); f.box:SetPoint("TOPLEFT", 0, -56); f.box:Show(); B.Put(f.pet, f.box, f.key, 1, 130, 228, 226, true)
    T(b[1], 0, 0, 500, 26, GOLD, "LEFT", true); T("\"" .. b[3] .. "\"", 0, 34, 500, 14, SOFT)
    T("This week's boss", 300, 70, 540, 18, IVORY, "LEFT", true)
    Bar(300, 104, 540, 24, 1 - done / R.BOSS_HP, { 0.72, 0.28, 0.24 })
    T(done >= R.BOSS_HP and "Beaten!" or (R.BOSS_HP - done) .. " / " .. R.BOSS_HP .. " health left", 300, 108, 540, 14, IVORY, "CENTER")
    T((who == 0 and "Nobody has hit it yet." or who .. (who == 1 and " member has" or " members have") .. " hit it.") .. "  Your damage: " .. r.boss.d, 300, 138, 540, 14, SOFT)
    for i, s in ipairs(R.STEPS) do local x = 300 + (i - 1) * 136; Bar(x, 172, 128, 44, 0, GOLD); T(floor(s[1] * 100) .. "% done", x, 176, 128, 14, r.boss.got[i] and GREEN or IVORY, "CENTER"); T(r.boss.got[i] and "Yours" or s[2] .. " treats", x, 196, 128, 12, SOFT, "CENTER") end
    local n2 = R.BOSS_TRIES - r.boss.try
    Go(done >= R.BOSS_HP and "The boss is beaten" or n2 > 0 and "Attack (" .. n2 .. " left today)" or "More tries tomorrow", 300, 240, 260, function() A.f:Hide(); R:BossFight() end, n2 > 0 and done < R.BOSS_HP)
    T("You have " .. R.BOSS_TURNS .. " turns to hit it as hard as you can. Everybody's damage counts together, all week. Who helped gets the treats.", 300, 290, 540, 14, IVORY)
    T("New boss in " .. left((S.Week() + 1) * 604800 - 3 * 86400 - now()) .. ".", 300, 344, 540, 13, SOFT)
end
local function ago(at) local m = floor((now() - at) / 60); return m < 60 and max(1, m) .. " min ago" or m < 1440 and floor(m / 60) .. " h ago" or floor(m / 1440) .. " days ago" end
function PAGE.live(f, r)
    T("Battles right now", 0, 0, 400, 20, GOLD, "LEFT", true)
    local l, y = R:LiveNow(), 34
    if #l == 0 then T("Nobody is battling at the moment.", 0, y, 400, 14, SOFT); y = y + 34 end
    for i = 1, min(5, #l) do
        local e = l[i]
        T(R.Name(e.who) .. "  against  " .. R.Name(e.foe), 0, y, 300, 14, IVORY, "LEFT", true); T("Started " .. ago(e.at), 0, y + 18, 290, 12, SOFT)
        Go(e.r == P.RULES and "Watch" or "Other version", 306, y, e.r == P.RULES and 96 or 130, function() A.f:Hide(); B:Watch(R.Name(e.who), e.id) end, e.r == P.RULES); y = y + 44
    end
    y = max(y + 14, 150)
    T("Looking for a battle", 0, y, 400, 20, GOLD, "LEFT", true); y = y + 34
    local lk = GuildOS.PetNews:Looking()
    if #lk == 0 then T("Nobody yet. Press Find a Battle and the guild gets a banner.", 0, y, 400, 14, SOFT) end
    for i = 1, min(5, #lk) do T(lk[i], 0, y + 8, 290, 16, IVORY, "LEFT", true); Go("Battle", 306, y, 96, function() A.f:Hide(); GuildOS.PetNews:Challenge(lk[i]) end); y = y + 44 end
    local Q = GuildOS.PetReplay
    T("Replays", 446, 0, 400, 20, GOLD, "LEFT", true); y = 34
    local list = Q:List()
    if #list == 0 then T("Your last 10 battles against guildmates are kept here, and what guildmates share.", 446, y, 390, 14, SOFT) end
    for i = 1, min(10, #list) do
        local e = list[i]
        T(e.w == "a" and e.a .. "  beat  " .. e.b or e.w == "b" and e.b .. "  beat  " .. e.a or e.a .. "  and  " .. e.b .. ", a draw", 446, y, 226, 14, IVORY, "LEFT", true)
        T((e.from and "Shared by " .. e.from .. ", " or "") .. ago(e.at) .. (Q:Plays(e) and "" or ". From an older version"), 446, y + 18, 226, 12, SOFT)
        if Q:Plays(e) then Go("Watch", e.from and 756 or 680, y, 84, function() A.f:Hide(); B:Film(e) end) end
        if not e.from and Q:Plays(e) then Go(e.sent and "Shared" or "Share", 770, y, 78, function() Q:Share(e); A:Paint() end, not e.sent) end
        y = y + 44
    end
end
function PAGE.troph(f, r)
    T("Your trophies", 0, 0, 500, 22, GOLD, "LEFT", true)
    if #r.troph == 0 then T("An empty shelf, for now. Finish a season, win the Weekly Cup, take the belt or help beat a guild boss.", 0, 44, 600, 15, SOFT) end
    for i = 1, min(16, #r.troph) do
        local e, x, y = r.troph[i], ((i - 1) % 2) * 420, 50 + floor((i - 1) / 2) * 50
        I("ui_i_trophy", x + 20, y + 16, 36); T(e[2], x + 48, y + 2, 360, 16, IVORY, "LEFT", true); T(date("%d %b %Y", e[1]), x + 48, y + 22, 300, 12, SOFT)
    end
end
function PAGE.bal(f, r)
    T("How the pets do, " .. R.SeasonName(R.Season()), 0, 0, 600, 22, GOLD, "LEFT", true)
    T("Battles between guildmates that your game heard about. Close to 50% is fair; under 20 battles is mostly luck.", 0, 30, 848, 13, SOFT)
    local m, rows, ty = r.bal.s == R.Season() and r.bal.m or {}, {}, { fang = { 0, 0 }, feather = { 0, 0 }, shell = { 0, 0 } }
    for id, e in pairs(m) do if P.SPECIES[id] then local c = e.w + e.l; rows[#rows + 1] = { id = id, n = c, k = e.w / max(1, c) }; local t = ty[P.SPECIES[id][1]]; t[1], t[2] = t[1] + e.w, t[2] + c end end
    table.sort(rows, function(a, b) if a.k ~= b.k then return a.k > b.k end return a.id < b.id end)
    if #rows == 0 then T("Nothing yet this month.", 0, 70, 400, 15) end
    for i, e in ipairs(rows) do
        local x, y = ((i - 1) % 2) * 424, 62 + floor((i - 1) / 2) * 36
        T(P.NameOf(e.id, 1), x, y, 170, 14); Bar(x + 172, y + 3, 150, 11, e.k, e.n < 20 and { 0.45, 0.48, 0.55 } or (e.k > 0.58 or e.k < 0.42) and { 0.85, 0.42, 0.35 } or { 0.40, 0.70, 0.45 }); T(floor(e.k * 100 + 0.5) .. "%  of " .. e.n, x + 330, y, 90, 13, SOFT)
    end
    local t = {}
    for _, k in ipairs({ "fang", "feather", "shell" }) do t[#t + 1] = P.TYPE_NAME[k] .. " " .. (ty[k][2] > 0 and floor(ty[k][1] / ty[k][2] * 100 + 0.5) .. "%" or "-") end
    T("By type:  " .. table.concat(t, "   "), 0, 404, 848, 15, GOLD)
end
function A:Paint()
    local f, r = self.f, R:DB()
    if not (f and f:IsShown() and r) then return end
    local officer = GuildOS:IsOfficer() and true or false
    local solo = self.tab == "boss"
    f.title:SetText(solo and "Guild Boss" or "Pet Arena"); f:SetHeight(solo and 500 or H)
    f.p:ClearAllPoints(); f.p:SetPoint("TOPLEFT", 26, solo and -72 or -102)
    if self.tab == "bal" and not officer then self.tab = "season" end
    for i, d in ipairs(TABS) do local on = d[1] == self.tab; f.tabs[i]:SetShown(not solo and (d[1] ~= "bal" or officer)); f.tabs[i].bg:SetColorTexture(on and 0.62 or 0.13, on and 0.46 or 0.17, on and 0.20 or 0.26, 1) end
    n = { t = 0, i = 0, b = 0, g = 0 }
    for _, pool in pairs(f.txt) do pool.at = 0; for _, l in ipairs(pool) do l:Hide() end end
    for _, i in ipairs(f.ic) do i:Hide() end
    for _, b in ipairs(f.bar) do b.bg:Hide(); b.fl:Hide() end
    for _, b in ipairs(f.btn) do b:Hide() end
    f.find:SetShown(not solo); local lk = GuildOS.PetNews:LookLeft(); f.find.label:SetText(lk and "Looking... (" .. lk .. " min)" or "Find a Battle")
    f.box:Hide(); f.key = nil; f.pet:SetTexture(nil)
    PAGE[self.tab](f, r)
end
R.onNews = function() if A.f and A.f:IsShown() then A:Paint() end end
SLASH_OUTLAWOSPETARENA1 = "/petarena"
SlashCmdList["OUTLAWOSPETARENA"] = function() A:Open() end
