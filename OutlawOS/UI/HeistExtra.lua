----------------------------------------------------------------------
-- OutlawOS - the Great Heist's side pages (3.13.00): the Warden's letter, the rooms behind the doors, the role quiz, today's
-- best, the traitor, the crew's hideout, wanted posters, the road home and the credits. What they show is worked out in
-- Modules/HeistExtra.lua. All of them use one stage: the painted frame of the mini-games with a scene behind it.
----------------------------------------------------------------------
local GuildOS = _G.GuildOS
local KU, H, G, Panel = GuildOS.FestKitUI, GuildOS.Heist, GuildOS.HeistGames, GuildOS.HeistPanel
if not (KU and H and G and Panel and H.Letter) then return end
local kit = Panel.kit
local txt, at, fill = KU.txt, KU.at, KU.fill
local spot, tip, box, pic, classed, color, up, did = kit.spot, kit.tip, kit.box, kit.pic, kit.classed, kit.color, kit.up, kit.did
local CREAM, GOLD, DIM, GREEN = KU.CREAM, KU.GOLD, KU.DIM, KU.GREEN
local TAN, NAR, UI_ = G.TAN, G.Narrow, G.UI
local INK, BROWN = { 0.20, 0.13, 0.05 }, { 0.42, 0.26, 0.10 }
local floor, max, min, sin, random = math.floor, math.max, math.min, math.sin, math.random
local FX, FY, FW, FH = 74, 96, 1196, 588      -- where the scene is inside the frame
local S, st = {}, nil

local function words(p, size, w, c, just, font) local t = txt(p, size, font or "serif", c or CREAM, just or "LEFT"); t:SetWidth(w); t:SetWordWrap(true); t:SetSpacing(4); return t end
local function clear(t) t:SetShadowOffset(0, 0) return t end
local function dark(p, x, y, w, h, a) local t = fill(p, 0.02, 0.03, 0.08, a or 0.72, "BACKGROUND", 3); t:SetSize(w, h); at(t, p, x, y) return t end

----------------------------------------------------------------------
-- The stage. Each page: title, scene, build(f), paint(f, arg), and maybe live(f, time, step). paint returns what the plates
-- at the sides say and what the big button is called and does; with nothing it closes the page.
----------------------------------------------------------------------
function Panel:Stage()
    if st then return st end
    local g = CreateFrame("Frame", nil, self.ui.c); st = g; self.stage = g
    g:SetAllPoints(); g:SetFrameLevel(self.ui.c:GetFrameLevel() + 60); g:EnableMouse(true); g:EnableMouseWheel(true); g:Hide()
    g:SetScript("OnMouseWheel", function(_, d) local P = g.kind and S[g.kind]; if P and P.wheel then P.wheel(g.parts[g.kind], d) end end)
    local b = fill(g, 0.01, 0.02, 0.05, 1, "BACKGROUND", -8); b:SetAllPoints()
    g.back = g:CreateTexture(nil, "BACKGROUND", nil, -7); g.back:SetSize(FW + 8, FH + 8); at(g.back, g, FX - 4, FY - 4)
    g.front = G.Frame(g, 12)
    local top = CreateFrame("Frame", nil, g); top:SetAllPoints(); top:SetFrameLevel(g:GetFrameLevel() + 14)
    g.title = txt(top, 34, "serifBold", TAN, "CENTER"); g.title:SetPoint("CENTER", top, "TOPLEFT", 671, -59)
    g.l = txt(top, 24, "serifBold", TAN, "CENTER"); g.l:SetWidth(200); g.l:SetPoint("CENTER", top, "TOPLEFT", 222, -122)
    g.r = txt(top, 26, "serifBold", TAN, "CENTER"); g.r:SetPoint("CENTER", top, "TOPLEFT", 1188, -122)
    g.flame = pic(top, "flame", 44, "ARTWORK", 3); g.flame:SetPoint("CENTER", top, "TOPLEFT", 138, -118); g.fg = KU.glow(top, 110, 1, 0.55, 0.2, 0.5, "ARTWORK", 2); g.fg:SetPoint("CENTER", g.flame)
    local go = CreateFrame("Button", nil, top); g.go = go; go:SetSize(264, 78); go:SetPoint("CENTER", top, "TOPLEFT", 671, -692)
    local hot = KU.glow(go, 10, 1, 0.8, 0.35, 0.5, "HIGHLIGHT"); hot:SetPoint("TOPLEFT", -40, 30); hot:SetPoint("BOTTOMRIGHT", 40, -30)
    go.label = txt(go, 30, "serifBold", { 1, 0.93, 0.72 }, "CENTER"); go.label:SetPoint("CENTER", 0, 1)
    go:SetScript("OnMouseDown", function() go.label:SetPoint("CENTER", 0, -1) end); go:SetScript("OnMouseUp", function() go.label:SetPoint("CENTER", 0, 1) end)
    go:SetScript("OnClick", function() if g.act then g.act() else Panel:Close() end end)
    g.x = spot(top, 1172, 688, 86, 36, function() Panel:Close() end, "join", "BACK", 18)
    g.parts = {}
    G.Live(g, function(t, el)
        g.fg:SetAlpha(g.flame:IsShown() and 0.4 + 0.15 * sin(t * 9) or 0)
        local P = g.kind and S[g.kind]; if P and P.live then P.live(g.parts[g.kind], t, el) end
    end)
    return g
end
function Panel:Open(kind, arg)
    local P = S[kind]
    if not P then return end
    local g = self:Stage()
    g.kind, g.arg = kind, arg
    local f = g.parts[kind]
    if not f then
        f = CreateFrame("Frame", nil, g); f:SetAllPoints(); f:SetFrameLevel(g:GetFrameLevel() + 2); g.parts[kind] = f
        local ok, err = pcall(P.build, f); if not ok then GuildOS:Print("The Great Heist: " .. tostring(err)) end
    end
    for k, q in pairs(g.parts) do q:SetShown(k == kind) end
    f.fresh = true
    g:Show(); self:Extra()
    G.Sound("turn")
end
function Panel:Close(quiet)
    if not (st and st:IsShown()) then return end
    st:Hide(); st.kind = nil
    if not quiet then self:Refresh() end
end
local function scene(key, k, wide, mid, down) G.Scene(st.back, key, FW, FH, mid or 0.5, down or 0.5, wide); st.back:SetVertexColor(k or 1, k or 1, min(1, (k or 1) * 1.1)) end
local function left(n) n = max(0, n); local d, h, m = floor(n / 86400), floor(n % 86400 / 3600), floor(n % 3600 / 60); return d > 0 and d .. "d " .. h .. "h" or h > 0 and h .. "h " .. m .. "m" or m .. "m" end
local function clockText()
    local t = H:Now()
    if t < H.SHOW_FROM then return left(H.SHOW_FROM - t) elseif t < H.FINALE_AT then return left(H.FINALE_AT - t) elseif not H:Closed() then return left(H.CLOSE_AT - t) end
    return "Jan 25"
end
-- Called with every refresh of the page: the stage, the small buttons, and what opens by itself.
function Panel:Extra()
    self:PaintTools()
    local g = st
    if g and g:IsShown() and g.kind then
        local f = g.parts[g.kind]
        g.flame:Hide(); g.r:SetText(clockText())
        local l, go, act = S[g.kind].paint(f, g.arg)
        g.l:ClearAllPoints(); g.l:SetPoint("CENTER", g.l:GetParent(), "TOPLEFT", g.flame:IsShown() and 222 or 190, -122)      -- in the middle of its plate
        g.title:SetText(type(S[g.kind].title) == "function" and S[g.kind].title(g.arg) or S[g.kind].title)
        KU.font(g.title, 34, "serifBold"); local tw = g.title:GetStringWidth() or 0      -- a long title keeps clear of the scrolls beside it
        if tw > 372 then KU.font(g.title, max(20, floor(34 * 372 / tw)), "serifBold") end
        g.l:SetText(l or ""); g.act = act; g.go.label:SetText(go or "CLOSE"); KU.font(g.go.label, #(go or "CLOSE") > 10 and 23 or 30, "serifBold")
        g.x:SetShown(act ~= nil)
        f.fresh = nil
        return
    end
    if H.demo or not (self.ui.c:IsVisible() and self.ui.view == "vault") or not H:Mine().r or H:Live() then return end
    local s = H:Data()
    if H:Closed() then if not s.rolled and H:DaysDone() > 0 then s.rolled = true; self:Open("credits") end
    elseif H:LetterNew() then self:Open("letter") end
end

----------------------------------------------------------------------
-- The row of small buttons at the top of the page
----------------------------------------------------------------------
local TOOLS = {
    { "letter", "LETTER", "The Warden writes every morning.", function() return H:LetterDay() > 0 end, function() return H:LetterNew() end },
    { "board", "THE BEST", "The best at each of the four mini-games today.", function() return H:Day() ~= nil and not H:RoadOpen() end },
    { "traitor", "TRAITOR", "Somebody tipped off the Warden. Who was it?", function() return (H:Day() or H.DAYS) >= H.VOTE_FROM and H:Now() >= H.SHOW_FROM end, function() return H:VoteOpen() and not H:MyVote() end },
    { "hideout", "HIDEOUT", "Your crew's own place.", function() return H:MyCrew() ~= nil end },
    { "wanted", "WANTED", "Your pet on a poster.", function() return H:Mine().r ~= nil end },
    { "road", "ROAD HOME", "Everybody's sled, and the Warden behind them.", function() return H:RoadOpen() end, function() return not H:Closed() end },
    { "credits", "CREDITS", "Everybody who was in it.", function() return H:RoadOpen() end, function() return H:Closed() end },
}
function Panel:Tools(head)
    local l = {}; self.tools = l
    for i, T in ipairs(TOOLS) do
        local b = spot(head, 0, 0, 82, 30, function() Panel:Open(T[1]) end, "join", T[2], #T[2] > 8 and 11 or 13); l[i] = b
        b.g = KU.glow(b, 10, 1, 0.75, 0.3, 1, "BACKGROUND", 1); b.g:SetPoint("TOPLEFT", -22, 20); b.g:SetPoint("BOTTOMRIGHT", 22, -20); b.g:SetAlpha(0)
        tip(b, function() return T[2], T[3] end)
        G.Live(b, function(t) b.g:SetAlpha(b.new and 0.55 + 0.3 * sin(t * 4) or 0) end)
    end
end
function Panel:PaintTools()
    if not self.tools then return end
    local n, show = 0, {}
    for i, T in ipairs(TOOLS) do show[i] = T[4]() and true or false; if show[i] then n = n + 1 end end
    local x = 816 - n * 43
    for i, b in ipairs(self.tools) do
        b:SetShown(show[i]); b.new = show[i] and TOOLS[i][5] and TOOLS[i][5]() and true or false
        if show[i] then b:ClearAllPoints(); at(b, b:GetParent(), x + 2, 94); x = x + 86 end
    end
end

----------------------------------------------------------------------
-- The letter
----------------------------------------------------------------------
S.letter = { title = "THE WARDEN'S LETTER", build = function(f)
    f.g = KU.glow(f, 900, 0.5, 0.75, 1, 0.35, "BACKGROUND", 2); f.g:SetPoint("CENTER", f, "TOPLEFT", 672, -390)
    f.p = f:CreateTexture(nil, "ARTWORK", nil, 1); G.Pic(f.p, "paper1"); f.p:SetSize(372, 546); at(f.p, f, 486, 104)
    f.t = clear(words(f, 17, 276, INK)); at(f.t, f, 536, 168); f.s = clear(words(f, 20, 190, BROWN, "LEFT", "serifBold")); f.s:SetText("Warden Hoarfrost"); f.ps = clear(words(f, 14, 190, BROWN))
    f.was = spot(f, 340, 360, 120, 38, function() st.arg = f.day - 1; Panel:Extra() end, "join", "EARLIER", 16); f.nxt = spot(f, 884, 360, 120, 38, function() st.arg = f.day + 1; Panel:Extra() end, "join", "LATER", 16)
end, paint = function(f, day)
    scene("corridor", 0.42)
    local now_ = H:LetterDay()
    day = max(1, min(now_, day or now_)); f.day = day
    if not H.demo then H:LetterRead(day) end
    local t, ps = H:Letter(day)
    f.t:SetText(t or ""); f.ps:SetText(ps or "")
    -- as large as the sheet has room for: a short letter is written large
    local h, y
    for _, z in ipairs({ 24, 22, 20, 18, 17, 16, 15 }) do
        KU.font(f.t, z, "serif"); KU.font(f.ps, max(14, z - 3), "serif"); KU.font(f.s, max(20, z + 1), "serifBold")
        h = f.t:GetStringHeight() or 0; y = 166 + h + 20
        local low = y + 34 > 470      -- beside the seal
        f.ps:SetWidth(low and 190 or 276); f.s:SetWidth(low and 200 or 276)
        if y + 34 + (f.ps:GetStringHeight() or 0) < (low and 610 or 500) then break end
    end
    f.s:ClearAllPoints(); at(f.s, f, 536, y); f.ps:ClearAllPoints(); at(f.ps, f, 536, y + 34)
    f.was:SetShown(day > 1); f.nxt:SetShown(day < now_)
    return "Day " .. day
end, live = function(f, t) f.g:SetAlpha(0.28 + 0.07 * sin(t * 1.5)) end }

----------------------------------------------------------------------
-- Behind a door
----------------------------------------------------------------------
S.room = { title = function(i) return up(H.DOORS[i or 1].name) end, build = function(f)
    dark(f, FX, 512, FW, 172, 0.74)
    f.t = words(f, 20, 940, CREAM, "CENTER"); at(f.t, f, 202, 526); f.n = words(f, 18, 940, { 0.62, 0.85, 1 }, "CENTER")
    f.was = spot(f, 96, 560, 92, 34, function() f.go(-1) end, "join", "BACK UP", 13); f.nxt = spot(f, 1156, 560, 92, 34, function() f.go(1) end, "join", "FURTHER", 13)
    f.fire = {}; for i = 1, 7 do f.fire[i] = KU.glow(f, 200, 1, 0.58, 0.20, 0.5, "ARTWORK", 1); f.fire[i]:Hide() end
    f.eyes = KU.glow(f, 60, 1, 0.5, 0.2, 0.6, "ARTWORK", 1); f.eyes:SetPoint("CENTER", f, "TOPLEFT", FX + FW * 0.63, -(FY + FH * 0.485))
    G.Snow(f, FX, FY, FW, FH, 34)
    f.in_ = CreateFrame("Frame", nil, f); f.in_:SetSize(FW, FH); at(f.in_, f, FX, FY); f.heart = G.Heart(f.in_, 206, f.in_, 1, 23)
    function f.go(by) local i = (st.arg or 1) + by; if i >= 1 and i <= 6 and H:DoorOpen(i) then st.arg = i; f.u = 0; G.Sound("heavy"); Panel:Extra() end end
end, paint = function(f, i)
    i = i or 1; f.i = i
    scene("room" .. i)
    local R = H.ROOMS[i]
    f.t:SetText(R[1]); f.n:ClearAllPoints(); at(f.n, f, 202, 526 + (f.t:GetStringHeight() or 24) + 10); f.n:SetText(i < 6 and not H:DoorOpen(i + 1) and R[2] or i == 6 and R[2] or "")
    f.was:SetShown(i > 1); f.nxt:SetShown(i < 6 and H:DoorOpen(i + 1))
    -- where the fires are in each picture
    local L = ({ { { 0.465, 0.36 }, { 0.573, 0.38 }, { 0.80, 0.28 }, { 0.757, 0.42 } }, { { 0.717, 0.55, 340 } }, { { 0.66, 0.55, 260 } }, { { 0.625, 0.205, 260 } }, { { 0.343, 0.86, 260 }, { 0.05, 0.31 }, { 0.96, 0.29 }, { 0.73, 0.35 } }, {} })[i]
    for n, t in ipairs(f.fire) do local q = L[n]; t:SetShown(q ~= nil); if q then t:SetSize(q[3] or 170, q[3] or 170); t:ClearAllPoints(); t:SetPoint("CENTER", f, "TOPLEFT", FX + FW * q[1], -(FY + FH * q[2])) end end
    f.eyes:SetShown(i == 4); if i ~= 6 then f.heart:Live(0, 0) end
    local can = not H:Got(i) and H:MayCollect(i)
    return "Door " .. i .. " of 6", can and "COLLECT" or nil, can and function() local ok, t = H:Collect(i); if ok then KU.Burst(Panel.ui, GOLD, 672, 560); G.Sound("win") end did(ok, t) end or nil
end, live = function(f, t)
    for i, q in ipairs(f.fire) do if q:IsShown() then q:SetAlpha(0.42 + 0.10 * sin(t * 7 + i * 2) + 0.07 * sin(t * 17 + i)) end end
    if f.i == 4 then f.eyes:SetAlpha(t % 5 < 0.2 and 0 or 0.4 + 0.1 * sin(t * 2)) elseif f.i == 6 then f.heart:Live(t, 1) end
end }

----------------------------------------------------------------------
-- Which role are you?
----------------------------------------------------------------------
S.quiz = { title = "WHICH ROLE ARE YOU?", build = function(f)
    dark(f, 250, 190, 844, 450, 0.80)
    f.h = words(f, 30, 780, GOLD, "CENTER", "serifBold"); at(f.h, f, 282, 218)
    f.a = {}
    for i = 1, 4 do
        local b = CreateFrame("Button", nil, f); b:SetSize(640, 74); at(b, f, 352, 290 + (i - 1) * 82); f.a[i] = b
        local t = b:CreateTexture(nil, "ARTWORK", nil, 1); t:SetAllPoints(); G.Pic(t, "crewrow"); local hl = fill(b, 1, 0.8, 0.4, 0.14, "HIGHLIGHT"); hl:SetPoint("TOPLEFT", 8, -8); hl:SetPoint("BOTTOMRIGHT", -8, 8)
        b.t = words(b, 21, 560, CREAM, "CENTER"); b.t:SetPoint("CENTER")
        b:SetScript("OnClick", function() f.said[#f.said + 1] = b.r; G.Sound("turn"); Panel:Extra() end)
    end
    f.pic = pic(f, "lock", 190); f.pic:SetPoint("CENTER", f, "TOPLEFT", 672, -380); f.pg = KU.glow(f, 380, 1, 0.75, 0.3, 0.5, "ARTWORK", 0); f.pg:SetPoint("CENTER", f.pic)
    f.t = words(f, 21, 700, CREAM, "CENTER"); at(f.t, f, 322, 500)
    f.again = spot(f, 612, 590, 120, 34, function() f.said = {}; Panel:Extra() end, "join", "AGAIN", 15)
end, paint = function(f)
    scene("desk", 0.45)
    if f.fresh then f.said = {} end
    local n = #f.said + 1
    local Q = H.QUIZ[n]
    for i, b in ipairs(f.a) do b:SetShown(Q ~= nil); if Q then b.r = Q[2][i][1]; b.t:SetText(Q[2][i][2]) end end
    f.pic:SetShown(not Q); f.pg:SetShown(not Q); f.t:SetShown(not Q); f.again:SetShown(not Q)
    if Q then f.h:SetText(Q[1]); return n .. " of " .. #H.QUIZ end
    local r = H:QuizRole(f.said)
    local R = H.ROLES[r]
    G.Fit(f.pic, R.id, 190); f.h:SetText("You're " .. (r == 3 and "the " or "a ") .. R.name .. "!"); f.t:SetText(R.text)
    return "Done!", H:Open() and "THAT'S ME!" or nil, H:Open() and function() local ok, why = H:SetRole(r); if ok then Panel.ui.views.jobs.change = nil; Panel:Close(); KU.Burst(Panel.ui, GOLD) end did(ok, ok and "Welcome to the job, " .. R.name .. "!" or why) end or nil
end }

----------------------------------------------------------------------
-- Today's best
----------------------------------------------------------------------
S.board = { title = "TODAY'S BEST", build = function(f)
    f.c = {}
    for g = 1, 4 do
        local c = box(f, 92 + (g - 1) * 292, 200, 284, 436, 0.90); f.c[g] = c
        c.lit = KU.glow(c, 420, 1, 0.75, 0.3, 0.22, "BORDER", 2); c.lit:SetPoint("TOP", 0, 90)
        local p = pic(c, H.ROLES[g].id, 74); p:SetPoint("TOP", 0, -12)
        local h = txt(c, 22, "serifBold", TAN, "CENTER"); h:SetPoint("TOP", 0, -90); h:SetText(H.BOARD[g][1])
        c.tw = NAR(c, 15, { 0.62, 0.85, 1 }, "CENTER"); c.tw:SetWidth(264); c.tw:SetWordWrap(true); c.tw:SetPoint("TOP", 0, -118); tip(c, function() if c.twist then return "Today: " .. c.twist[2], c.twist[3] end end)
        c.r = {}
        for i = 1, 5 do
            local y = 148 + (i - 1) * 40
            local r = { b = fill(c, 1, 1, 1, i % 2 == 1 and 0.05 or 0, "ARTWORK", 1) }; r.b:SetSize(268, 38); at(r.b, c, 8, y)
            r.m = i < 4 and UI_(c, "medal" .. i, 12, y + 3, "ARTWORK", 2) or nil; if r.m then r.m:SetSize(24, 32) end
            r.n = txt(c, 17, "serif", CREAM); r.n:SetWidth(138); r.n:SetWordWrap(false); at(r.n, c, 44, y + 10); r.v = NAR(c, 17, GOLD, "RIGHT"); r.v:SetPoint("TOPRIGHT", c, "TOPLEFT", 274, -(y + 10)); c.r[i] = r
        end
        c.none = NAR(c, 17, DIM, "CENTER"); c.none:SetWidth(230); c.none:SetWordWrap(true); c.none:SetSpacing(4); c.none:SetPoint("TOP", 0, -196)
        local l = fill(c, 0.55, 0.43, 0.27, 1, "ARTWORK", 1); l:SetSize(250, 1); at(l, c, 17, 362); c.e = NAR(c, 15, TAN, "CENTER"); c.e:SetWidth(264); c.e:SetWordWrap(true); c.e:SetSpacing(3); c.e:SetPoint("TOP", 0, -374)
    end
end, paint = function(f)
    scene("corridor", 0.5)
    local me_, my = H:Key(), H:Mine().r
    for g, c in ipairs(f.c) do
        local l, e = H:Top(g, 5), H:Top(g, 1, true)[1]
        c.twist = H:Twist(g); c.tw:SetText(c.twist and "Today: " .. c.twist[2] or "No twist today"); c.lit:SetShown(g == my)
        for i, r in ipairs(c.r) do
            local x = l[i]; if r.m then r.m:SetShown(x ~= nil) end r.n:SetText(x and classed(x.k) or ""); r.v:SetText(x and H:ScoreText(g, x.v):gsub("^clean, ", "") or "")
            r.b:SetAlpha(x and x.k == me_ and 3 or 1)
        end
        c.none:SetText(#l == 0 and "Nobody yet today.\n" .. (g == my and "Go on, be the first!" or "") or "")
        c.e:SetText(e and "Best of the Heist: |cffffd25c" .. H:ScoreText(g, e.v) .. "|r\n" .. H:Called(e.k) or "")
    end
    local play = my and H:Day() ~= nil
    return "Day " .. (H:Day() or H.DAYS), play and "PLAY" or nil, play and function() Panel:Close(true); Panel:Show("jobs"); Panel:PlayGame() end or nil
end }

----------------------------------------------------------------------
-- The traitor
----------------------------------------------------------------------
S.traitor = { title = "WHO TIPPED HIM OFF?", build = function(f)
    f.c = {}
    for i, q in ipairs(H.SUSPECTS) do
        local c = CreateFrame("Button", nil, f); c:SetSize(206, 306); at(c, f, 232 + (i - 1) * 224, 196); f.c[i] = c
        local p = fill(c, 0.90, 0.84, 0.70, 1, "BORDER", 1); p:SetAllPoints(); c.lit = KU.glow(c, 10, 1, 0.75, 0.3, 0.9, "BACKGROUND", 4); c.lit:SetPoint("TOPLEFT", -40, 40); c.lit:SetPoint("BOTTOMRIGHT", 40, -40)
        local b = c:CreateTexture(nil, "ARTWORK", nil, 1); b:SetSize(186, 156); at(b, c, 10, 10); local a = G.ART["suspect" .. i]; G.Pic(b, "suspect" .. i); b:SetTexCoord(a[2], a[3], a[4], a[4] + (a[5] - a[4]) * 156 / 186)
        local pin = KU.glow(c, 22, 1, 0.2, 0.15, 1, "OVERLAY", 2); pin:SetBlendMode("BLEND"); pin:SetPoint("TOP", 0, 6)
        local n = clear(txt(c, 19, "serifBold", INK, "CENTER")); n:SetPoint("TOP", 0, -172); n:SetText(q[1])
        local t = clear(words(c, 13, 186, BROWN, "CENTER")); t:SetSpacing(2); at(t, c, 10, 196); t:SetText(q[2])
        c.v = clear(NAR(c, 16, { 0.55, 0.10, 0.08 }, "CENTER")); c.v:SetPoint("BOTTOM", 0, 7)
        local hl = fill(c, 1, 0.8, 0.4, 0.12, "HIGHLIGHT"); hl:SetAllPoints()
        c:SetScript("OnClick", function() if H:VoteOpen() then did(H:Vote(i)) end end)
        G.Live(c, function(t2) c.lit:SetAlpha(c.on and 0.75 + 0.2 * sin(t2 * 3) or 0) end)
    end
    dark(f, 232, 514, 878, 128, 0.86)
    f.h = txt(f, 19, "serifBold", GOLD, "CENTER"); f.h:SetWidth(850); at(f.h, f, 246, 522)
    f.t = words(f, 17, 850, CREAM, "CENTER"); at(f.t, f, 246, 548); f.cl = {}
    for i = 1, 4 do f.cl[i] = words(f, 16, 410, CREAM); at(f.cl[i], f, 252 + ((i - 1) % 2) * 432, 552 + floor((i - 1) / 2) * 42) end
end, paint = function(f)
    scene("desk", 0.85, 0.66, 0.5, 0.36)
    local mine, n, all = H:MyVote(), H:Votes()
    local who, knew = H:Verdict()
    local day, see = H:Day() or H.DAYS, mine ~= nil or not H:VoteOpen()
    for i, c in ipairs(f.c) do
        c.on = who and i == who or not who and i == mine
        c.v:SetText(see and n[i] .. (n[i] == 1 and " vote" or " votes") .. (i == mine and ", yours too" or "") or "Click if you think so"); c:SetAlpha(who and i ~= who and 0.55 or 1)
    end
    f.h:SetText(who and (knew and "You knew it!" or all > 0 and "Nobody saw that coming." or "The truth comes out.") or "The clues from his letters")
    f.t:SetText(who and H.CONFESSION or "")
    for i, t in ipairs(f.cl) do local q = H.CLUES[i]; t:SetText(who and "" or day >= q[1] and "|cffffd25cDay " .. q[1] .. ":|r " .. q[2] or "|cff7f8aa0Day " .. q[1] .. ": a new letter, a new clue.|r") end
    return all .. (all == 1 and " vote" or " votes")
end }

----------------------------------------------------------------------
-- The crew's hideout: everybody's pet around the table
----------------------------------------------------------------------
local PET = { { 0.155, 0.80, 168 }, { 0.315, 0.885, 196 }, { 0.685, 0.885, 196 }, { 0.845, 0.80, 168 } }
local function petOf(k)      -- what somebody's companion looks like, as far as this client has heard
    local N, B, P = GuildOS.PetNews, GuildOS.PetBattle, GuildOS.Pets
    if not (N and B and P) then return nil end
    local ok, l = pcall(N.Of, N, k == H:Key() and H.Me() or H:Called(k))
    local e = ok and l and l[1]
    if not e and H.demo then local id = ({ "coon", "penguin", "duck", "dillo", "fox" })[#k % 5 + 1]; e = P.SPECIES[id] and { id = id, lv = 8 + #k % 12 } end
    if not (e and P.SPECIES[e.id]) then return nil end
    return e, B.Sheet(e.id, e.lv, e.f)
end
local function petOn(t, e, key) G.Put(t, "Interface\\AddOns\\OutlawOS\\Media\\Pets\\pet_" .. key); t.outfit = e.w; t.key = key end
S.hideout = { title = function() local c = H:MyCrew(); return c and up(c.name) or "THE HIDEOUT" end, build = function(f)
    for _, q in ipairs({ { 0.308, 0.25 }, { 0.685, 0.25 }, { 0.38, 0.53 }, { 0.61, 0.53 } }) do G.Torch(f, FX + FW * q[1], FY + FH * q[2], 210) end
    f.top = dark(f, 400, 190, 544, 62, 0.72); f.rv = words(f, 18, 530, CREAM, "CENTER"); at(f.rv, f, 407, 198)
    f.p = {}
    for i, q in ipairs(PET) do
        local w = CreateFrame("Frame", nil, f); w:SetSize(220, 230); w:SetPoint("BOTTOM", f, "TOPLEFT", FX + FW * q[1], -(FY + FH * q[2])); w:SetFrameLevel(f:GetFrameLevel() + (q[2] > 0.9 and 3 or 1)); f.p[i] = w; w:EnableMouse(true)
        w.sh = KU.glow(w, 10, 0, 0, 0, 0.7, "BACKGROUND", 1); w.sh:SetBlendMode("BLEND"); w.sh:SetSize(170, 40); w.sh:SetPoint("CENTER", w, "BOTTOM", 0, 6)
        w.t = w:CreateTexture(nil, "ARTWORK", nil, 1); w.alt = pic(w, "lock", 90); w.alt:SetPoint("BOTTOM", 0, 20)
        w.nb = dark(w, 20, 232, 180, 26, 0.7); w.n = txt(w, 17, "serif", CREAM, "CENTER"); w.n:SetWidth(180); w.n:SetWordWrap(false); w.n:SetPoint("TOP", w, "BOTTOM", 0, -6); w.ok = UI_(w, "tick", 176, 200, "OVERLAY", 2)
        tip(w, function() return w.tip1, w.tip2 end)
    end
    -- the crest, and for whoever started the crew a choice of them
    f.cr = CreateFrame("Button", nil, f); f.cr:SetSize(120, 120); at(f.cr, f, 612, 262); f.crest = kit.crestOn(f.cr, 0, 0, 120); local hl = KU.glow(f.cr, 190, 1, 0.9, 0.6, 0.3, "HIGHLIGHT"); hl:SetPoint("CENTER")
    f.cr:SetScript("OnClick", function() if f.lead then f.ch:SetShown(not f.ch:IsShown()) end end); tip(f.cr, function() return "Your crest", f.lead and "Click to change it." or "Whoever started the crew picks it." end)
    local c = box(f, 437, 392, 470, 236, 0.97); f.ch = c; c:SetFrameLevel(f:GetFrameLevel() + 8); c:EnableMouse(true); c:Hide()
    c.e, c.c = {}, {}
    for i = 1, 10 do
        local b = CreateFrame("Button", nil, c); b:SetSize(78, 62); at(b, c, 26 + ((i - 1) % 5) * 85, 14 + floor((i - 1) / 5) * 68); c.e[i] = b
        b.b = fill(b, 1, 1, 1, 0.10, "BORDER", 2); b.b:SetAllPoints(); local t = pic(b, "em" .. i, 50); t:SetPoint("CENTER"); local h2 = fill(b, 1, 0.8, 0.4, 0.2, "HIGHLIGHT"); h2:SetAllPoints()
        b:SetScript("OnClick", function() did(H:SetCrest(i, nil)) end); tip(b, function() return H.CREST_NAMES[i] end)
    end
    for i, q in ipairs(H.CREST_COLORS) do
        local b = CreateFrame("Button", nil, c); b:SetSize(44, 44); at(b, c, 30 + (i - 1) * 52, 164); c.c[i] = b
        b.b = fill(b, 1, 0.85, 0.5, 1, "BORDER", 2); b.b:SetAllPoints(); local t = fill(b, min(1, q[1] * 1.5), min(1, q[2] * 1.5), min(1, q[3] * 1.5), 1, "ARTWORK", 1); t:SetPoint("TOPLEFT", 3, -3); t:SetPoint("BOTTOMRIGHT", -3, 3)
        b:SetScript("OnClick", function() did(H:SetCrest(nil, i)) end)
    end
end, paint = function(f)
    scene("hideout")
    local c, day = H:MyCrew(), H:Day()
    if f.fresh then f.ch:Hide() end
    if not c then f.ch:Hide(); f.cr:Hide(); for _, w in ipairs(f.p) do w:Hide() end f.rv:SetText("No crew yet. Start one, or let us find you one, under Crews."); return "" end
    f.cr:Show(); f.lead = c.id == H:Key(); f.crest:Set(c.id)
    local em, co = H:Crest(c.id)
    for i, b in ipairs(f.ch.e) do b.b:SetAlpha(i == em and 3.5 or 1) end for i, b in ipairs(f.ch.c) do b.b:SetAlpha(i == co and 1 or 0.15) end
    for i, w in ipairs(f.p) do
        local k = c.who[i]; w:SetShown(k ~= nil); w.key = nil
        if k then
            local p = H:Data().p[k]
            local e, key = petOf(k)
            w.t:SetShown(key ~= nil); w.alt:SetShown(key == nil)
            if key then petOn(w.t, e, key); w.key, w.size, w.flip = key, PET[i][3], i > 2 else G.Fit(w.alt, H.ROLES[p.r or 1].id, 90) end
            w.n:SetText(classed(k)); w.ok:SetShown(day ~= nil and H.JobCount(p.d[day]) > 0)
            w.tip1, w.tip2 = H:Called(k), (p.r and H.ROLES[p.r].name or "") .. (e and e.name and ", with " .. e.name or "") .. "."
        end
    end
    local n, today = H:Streak(c)
    G.Fit(st.flame, n >= 7 and "flame2" or "flame", 26 + min(10, n) * 2.4); st.flame:SetShown(n > 0)
    local o, a, b = H:Rival(c)
    f.rv:SetText(not o and (#c.who < H.CREW_MIN and "Three of you make a real crew: then a streak and a rival come too." or "No rival today. Nobody dares.") or "Today against |cffffd25c" .. o.name .. "|r\n" .. (a > b and "You're ahead, " or a < b and "They're ahead, " or "All square, ") .. a .. " to " .. b)
    return n > 0 and "    " .. n .. (n == 1 and " day" or " days") .. (today and "" or "...") or "No streak"
end, live = function(f, t)
    local B = GuildOS.PetBattle
    for i, w in ipairs(f.p) do if w.key and w:IsShown() then B.Put(w.t, w, w.key, w:IsMouseOver() and 3 or (t + i) % 3.6 < 0.15 and 2 or 1, 110, 222, w.size + 2 * sin(t * 2.4 + i), w.flip) end end
end }

----------------------------------------------------------------------
-- Wanted
----------------------------------------------------------------------
S.wanted = { title = "WANTED", build = function(f)
    f.g = KU.glow(f, 900, 1, 0.7, 0.35, 0.3, "BACKGROUND", 2); f.g:SetPoint("CENTER", f, "TOPLEFT", 672, -390)
    f.w = CreateFrame("Frame", nil, f); f.w:SetSize(393, 564); at(f.w, f, 476, 98)
    local p = f.w:CreateTexture(nil, "ARTWORK", nil, 1); G.Pic(p, "paper2"); p:SetAllPoints()
    f.h = clear(txt(f.w, 46, "serifBold", INK, "CENTER")); f.h:SetPoint("CENTER", f.w, "TOP", -2, -79); f.h:SetText("WANTED")
    f.in_ = CreateFrame("Frame", nil, f.w); f.in_:SetSize(254, 250); at(f.in_, f.w, 69, 145); f.t = f.in_:CreateTexture(nil, "ARTWORK", nil, 4); f.alt = pic(f.in_, "lock", 180, "ARTWORK", 4); f.alt:SetPoint("CENTER")
    f.n = clear(txt(f.w, 23, "serifBold", INK, "CENTER")); f.n:SetWidth(310); f.n:SetPoint("TOP", -2, -414)
    f.k = clear(NAR(f.w, 14, BROWN, "CENTER")); f.k:SetWidth(310); f.k:SetPoint("TOP", -2, -440)
    f.c = clear(words(f.w, 15, 296, INK, "CENTER")); f.c:SetSpacing(1); f.c:SetPoint("TOP", -2, -460); f.r = clear(txt(f.w, 15, "serifBold", { 0.50, 0.10, 0.06 }, "CENTER")); f.r:SetPoint("TOP", -2, -502)
    spot(f, 290, 360, 160, 40, function() f.i = f.i + 1; Panel:Extra() end, "join", "NEW CRIME", 15)
    spot(f, 894, 360, 160, 40, function() if Screenshot then Screenshot() end end, "join", "SCREENSHOT", 15)
end, paint = function(f)
    scene("room2", 0.5)
    local p = H:Mine()
    if f.fresh then f.i = random(0, 19) end
    local r = p.r or 1
    local C, k = H.CRIMES[r], H:Key()
    local e, key = petOf(k)
    f.t:SetShown(key ~= nil); f.alt:SetShown(key == nil); f.key = key
    if key then petOn(f.t, e, key) else G.Fit(f.alt, H.ROLES[r].id, 180) end
    local P = GuildOS.Pets
    f.n:SetText(e and (e.name or P.NameOf(e.id, e.lv)) or H:Called(k)); KU.font(f.n, #(f.n:GetText() or "") > 18 and 18 or 23, "serifBold")
    f.k:SetText(H.ROLES[r].name .. (e and ". Seen with " .. H:Called(k) or "")); f.c:SetText("\"" .. C[f.i % #C + 1] .. "\""); f.r:SetText("Reward: " .. H.REWARDS[f.i % #H.REWARDS + 1])
    return H.ROLES[r].name
end, live = function(f, t) if f.key and GuildOS.PetBattle then GuildOS.PetBattle.Put(f.t, f.in_, f.key, t % 3.6 < 0.15 and 2 or 1, 127, 232, 214 + 2 * sin(t * 2.4), false) end end }

----------------------------------------------------------------------
-- The road home. The road in the picture: how far along (0 to 1), where, and how big a sled is there.
----------------------------------------------------------------------
local ROAD = { { 0, 0.252, 0.450, 0.34 }, { 0.08, 0.325, 0.480, 0.38 }, { 0.14, 0.348, 0.525, 0.44 }, { 0.20, 0.310, 0.578, 0.50 }, { 0.28, 0.225, 0.625, 0.60 }, { 0.35, 0.165, 0.690, 0.74 }, { 0.41, 0.172, 0.765, 0.86 }, { 0.48, 0.235, 0.828, 0.95 }, { 0.55, 0.315, 0.835, 0.92 }, { 0.62, 0.390, 0.800, 0.84 }, { 0.69, 0.455, 0.735, 0.74 }, { 0.76, 0.530, 0.688, 0.66 }, { 0.83, 0.610, 0.690, 0.60 }, { 0.90, 0.700, 0.692, 0.54 }, { 0.96, 0.770, 0.668, 0.50 }, { 1, 0.812, 0.640, 0.46 } }
local function road(u)
    for i = 2, #ROAD do local a, b = ROAD[i - 1], ROAD[i]; if u <= b[1] then local k = (u - a[1]) / (b[1] - a[1]); return FX + FW * (a[2] + (b[2] - a[2]) * k), FY + FH * (a[3] + (b[3] - a[3]) * k), a[4] + (b[4] - a[4]) * k, b[2] < a[2] end end
    local b = ROAD[#ROAD]; return FX + FW * b[2], FY + FH * b[3], b[4]
end
S.road = { title = "THE ROAD HOME", build = function(f)
    G.Snow(f, FX, FY, FW, FH, 60); G.Torch(f, FX + FW * 0.835, FY + FH * 0.60, 260); G.Torch(f, FX + FW * 0.87, FY + FH * 0.585, 180)
    f.s = {}
    function f.sled(i)      -- made when there is somebody for it
        if f.s[i] then return f.s[i] end
        local s = CreateFrame("Frame", nil, f); s:SetSize(60, 48); s:EnableMouse(true); f.s[i] = s
        s.g = KU.glow(s, 120, 1, 0.8, 0.3, 0.6, "BACKGROUND", 1); s.g:SetPoint("CENTER"); s.t = s:CreateTexture(nil, "ARTWORK", nil, 2); G.Pic(s.t, "sled2"); s.t:SetAllPoints(); s.n = txt(s, 15, "serifBold", GOLD, "CENTER"); s.n:SetPoint("BOTTOM", s, "TOP", 0, 0)
        tip(s, function() return s.who, s.u >= 1 and "Home already, boots by the fire." or floor(s.u * 100) .. "% of the way home." end)
        return s
    end
    f.w = CreateFrame("Frame", nil, f); f.w:SetSize(90, 110); f.w:EnableMouse(true); f.war = G.Reel(f.w, 110, "ARTWORK", 3); f.war:Point("CENTER", f.w, "CENTER"); tip(f.w, function() return "Warden Hoarfrost", "One boot, and very cross. The hotter it is, the closer he gets." end)
    dark(f, 412, 158, 520, 36, 0.72); f.t = NAR(f, 17, CREAM, "CENTER"); f.t:SetWidth(500); at(f.t, f, 422, 167)
    f.h = words(f, 19, 620, CREAM, "CENTER"); at(f.h, f, 362, 204)
end, paint = function(f)
    scene("road2")
    local l, me_ = H:Sleds(), H:Key()
    local most = min(40, #l); local mine = nil
    if #l > 40 then for i, x in ipairs(l) do if x.k == me_ and i > 40 then mine = x end end end
    local home = 0
    for i = 1, max(most, #f.s) do
        local s, x = f.sled(i), i <= most and (i == 40 and mine or l[i]) or nil; s:SetShown(x ~= nil)
        if x then
            s.to, s.u, s.who, s.me = x.u, x.u, H:Called(x.k), x.k == me_; s.k = (#x.k * 7 + x.k:byte(1) * 3) % 11 / 10 - 0.5; if f.fresh or not s.at then s.at = f.fresh and 0 or x.u end
            s.n:SetText(s.me and "You" or ""); s.g:SetShown(s.me); s:SetFrameLevel(f:GetFrameLevel() + (s.me and 6 or 3))
        end
    end
    for _, x in ipairs(l) do if x.u >= 1 then home = home + 1 end end
    f.to = H:WardenAt(); f.at = f.fresh and 0 or f.at or f.to
    f.h:SetText(H:Closed() and "Home! And the Warden is having soup." or ""); f.t:SetText(H:Closed() and home .. " sleds made it all the way home." or "Jobs on Jan 17 and 18 move your sled. " .. home .. " home so far.")
    return "Heat " .. H:Heat() .. "%"
end, live = function(f, t, el)
    local mine
    for _, s in ipairs(f.s) do
        if s:IsShown() then
            s.at = s.at + (s.to - s.at) * min(1, el * 1.1)
            local x, y, k, back = road(0.06 + 0.94 * s.at); k = s.me and max(0.52, k * 1.2) or k * 0.9      -- they wait a little way from the gate: that is where he stands
            if s.me then mine = 0.06 + 0.94 * s.at end
            s:SetSize(78 * k, 63 * k); s:ClearAllPoints(); s:SetPoint("CENTER", f, "TOPLEFT", x + s.k * 46 * k, -(y - 14 * k + s.k * 26 * k + 1.5 * sin(t * 8 + s.k * 9)))
            if s.back ~= back then s.back = back; local a = G.ART.sled2; s.t:SetTexCoord(back and a[3] or a[2], back and a[2] or a[3], a[4], a[5]) end
        end
    end
    f.at = f.at + (f.to - f.at) * min(1, el * 1.1)
    local spot_ = f.at
    if mine and math.abs(spot_ - mine) < 0.06 then spot_ = max(0, mine - 0.06) end      -- right behind your sled, not on top of it
    local x, y, k = road(spot_); f.w:ClearAllPoints(); f.w:SetPoint("CENTER", f, "TOPLEFT", x - 20 * k, -(y - 40 * k)); f.war:Size(130 * k); f.war:Set("warden", H:Closed() and 15 or 1 + floor(t * 3) % 2, true)
end }

----------------------------------------------------------------------
-- The credits
----------------------------------------------------------------------
S.credits = { title = "THE GREAT HEIST", build = function(f)
    local in_ = CreateFrame("Frame", nil, f); in_:SetSize(FW, FH); at(in_, f, FX, FY); f.heart = G.Heart(in_, 206, in_, 1, 23)
    local w = CreateFrame("Frame", nil, f); w:SetSize(1000, 440); at(w, f, 172, 196); w:SetFrameLevel(f:GetFrameLevel() + 3); if w.SetClipsChildren then w:SetClipsChildren(true) end f.w = w
    local b = fill(w, 0.02, 0.03, 0.08, 0.62, "BACKGROUND", 1); b:SetAllPoints()
    f.roll = CreateFrame("Frame", nil, w); f.roll:SetSize(1000, 10); f.l = {}
end, paint = function(f)
    scene("vault", 0.75)
    if f.fresh then
        local y = 0
        local C = H:Credits()
        for i, q in ipairs(C) do
            local t = f.l[i] or { a = txt(f.roll, 20, "serif", CREAM, "CENTER"), b = txt(f.roll, 18, "serif", CREAM, "LEFT") }; f.l[i] = t
            local k = q[1]
            t.a:ClearAllPoints(); t.b:ClearAllPoints(); t.b:SetText("")
            if k == "p" then t.a:SetWidth(440); t.a:SetJustifyH("RIGHT"); at(t.a, f.roll, 30, y); KU.font(t.a, 20, "serif"); color(t.a, TAN); t.b:SetWidth(470); at(t.b, f.roll, 500, y); t.b:SetText(q[3] or "")
            else t.a:SetWidth(900); t.a:SetJustifyH("CENTER"); t.a:SetWordWrap(true); at(t.a, f.roll, 50, y); KU.font(t.a, k == "b" and 46 or k == "h" and 27 or 19, k == "t" and "serif" or "serifBold"); color(t.a, k == "t" and CREAM or GOLD) end
            t.a:SetText(k == "" and "" or q[2])
            y = y + (k == "" and 34 or max(k == "b" and 60 or k == "h" and 42 or 30, (t.a:GetStringHeight() or 0) + 10, (t.b:GetStringHeight() or 0) + 8))
        end
        for i = #C + 1, #f.l do f.l[i].a:SetText(""); f.l[i].b:SetText("") end
        f.len, f.y = y, -250
    end
    return H:Cut() .. " Marks each", "FOR DISCORD", function() H:CopyBox("The Great Heist, for Discord", H:CreditsText()) end
end, wheel = function(f, d) f.y = max(-440, min(f.len, f.y - d * 60)) end, live = function(f, t, el)
    f.heart:Live(t, 1)
    if f.len then f.y = f.y + el * 36; if f.y > f.len + 30 then f.y = -440 end f.roll:ClearAllPoints(); f.roll:SetPoint("TOPLEFT", f.w, "TOPLEFT", 0, f.y) end
end }

-- A text to copy: Ctrl+C takes it, Escape closes it.
function H:CopyBox(title, text)
    local f = self.copy
    if not f then
        f = CreateFrame("Frame", "OutlawOSHeistCopy", UIParent); self.copy = f
        f:SetSize(560, 440); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true)
        KU.edge(f, 0.80, 0.60, 0.25, 1); local b = fill(f, 0.03, 0.05, 0.11, 0.98, "BACKGROUND", 1); b:SetAllPoints()
        f.h = txt(f, 20, "serifBold", GOLD); at(f.h, f, 20, 16); local s = txt(f, 14, "serif", DIM); at(s, f, 20, 44); s:SetText("Press Ctrl+C, then paste it in Discord.")
        local sc = CreateFrame("ScrollFrame", nil, f); sc:SetPoint("TOPLEFT", 20, -72); sc:SetPoint("BOTTOMRIGHT", -20, 58); sc:EnableMouseWheel(true)
        f.e = CreateFrame("EditBox", nil, sc); f.e:SetMultiLine(true); f.e:SetAutoFocus(false); f.e:SetWidth(516); f.e:SetFontObject("ChatFontNormal"); sc:SetScrollChild(f.e)
        sc:SetScript("OnMouseWheel", function(_, d) sc:SetVerticalScroll(max(0, min(sc:GetVerticalScrollRange() or 0, sc:GetVerticalScroll() - d * 40))) end)
        f.e:SetScript("OnEscapePressed", function() f:Hide() end)
        local x = kit.button(f, "Close", 120, 32, function() f:Hide() end, "dark", 14); x:SetPoint("BOTTOMRIGHT", -16, 14)
        if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSHeistCopy") end
    end
    f.h:SetText(title); f.e:SetText(text); f:Show(); f.e:SetFocus(); f.e:HighlightText()
end
