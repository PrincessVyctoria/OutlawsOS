-- UI/PetCrowd.lua: what the seats can do in a pet battle (3.00.31): pick who wins, and cheer. Both use the battle's chat
-- channel (UI/PetTalk.lua): G|battle|a is a pick, J|battle|a|n are n cheers for that side, saved up for a moment so that
-- clicking fast costs one message.
local GuildOS = _G.GuildOS
local P, B, T, S = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetTalk, GuildOS and GuildOS.PetSolo
if not (P and B and T and S) then return end
local C = {}
GuildOS.PetCrowd = C
C.UNTIL, C.TREATS, C.DAILY = 2, 2, 5          -- picks close after turn 2; a right one is worth two treats, five times a day
local EVERY, MOST = 2.5, 5
local BITS = { "auras_heart", "auras_star", "ui_i_paw", "auras_sparkle" }
local min, max, sin, random, floor = math.min, math.max, math.sin, math.random, math.floor
local function clock() return GetTime and GetTime() or 0 end
local function off() local st = GuildOS.db.settings or {}; return st.petNoCrowd or st.petNoEmotes end
local function nameOf(s, w)
    local host, guest = s.foe, s.other
    if not s.watch then local me = GuildOS.Compat.PlayerName(); if s.host then host, guest = me, s.foe else guest = me end end
    return (w == "a" and host or guest) or "?"
end
local function seat(s) return s and s.watch and not s.replay and s.phase == "fight" and s.b and not s.b.over end

----------------------------------------------------------------------
-- Cheers: hearts, stars and paws that drift up on the side that is cheered for.
----------------------------------------------------------------------
local bits = {}
function C:Shower(w, n)
    local f, s = B.f, B.s
    if not (f and s and s.b) or off() then return end
    local x = (w == s.me) and 215 or 585
    for _ = 1, min(12, n * 3) do
        local p
        for _, q in ipairs(bits) do if not q.t then p = q break end end
        if not p then
            if #bits >= 36 then return end
            p = { tex = f.hud:CreateTexture(nil, "OVERLAY", nil, 3) }; bits[#bits + 1] = p
        end
        p.x, p.y, p.k, p.t, p.z = x + random(-130, 130), 430 + random(0, 40), random() * 6, -random() * 0.5, 0.7 + random() * 0.6
        B.Item(p.tex, BITS[random(1, #BITS)], 26 * p.z); p.tex:Hide()
    end
end
local tick = B.TickEmotes
function B:TickEmotes(el)
    tick(self, el)
    for _, p in ipairs(bits) do
        if p.t then
            p.t = p.t + el
            if p.t > 2 then p.t = nil; p.tex:Hide(); B.Item(p.tex, nil)
            elseif p.t > 0 then
                p.tex:ClearAllPoints(); p.tex:SetPoint("CENTER", self.f.area, "TOPLEFT", p.x + 14 * sin(p.t * 3 + p.k), -(p.y - 150 * p.t * p.z))
                p.tex:SetAlpha(min(1, p.t * 5, (2 - p.t) * 1.4)); p.tex:Show()
            end
        end
    end
    C:Flush()
end
local function clear() for _, p in ipairs(bits) do p.t = nil; p.tex:Hide(); B.Item(p.tex, nil) end end
function C:Cheer(w)
    local s = B.s
    if not seat(s) then return end
    local t = clock()
    if s.cheered and t - s.cheered < 0.25 then return end
    s.cheered = t
    s.cheer = s.cheer or { a = 0, b = 0 }; s.cheer[w] = min(MOST, s.cheer[w] + 1)
    self:Shower(w, 1); self:Flush()
end
function C:Flush()
    local s = B.s
    if not (s and s.cheer) or (s.cheerAt and clock() - s.cheerAt < EVERY) then return end
    for _, w in ipairs({ "a", "b" }) do if s.cheer[w] > 0 then T.Send("J", w .. "|" .. s.cheer[w]); s.cheer[w], s.cheerAt = 0, clock() return end end
end
local heard = {}
T.on.J = function(s, who, rest)
    local w, n = rest:match("^([ab])|(%d)$")
    n = tonumber(n)
    if not n or who == s.foe or who == s.other or (heard[who] and clock() - heard[who] < 1.5) or GuildOS.Compat.IsIgnored(who) then return end
    heard[who] = clock()
    C:Shower(w, min(MOST, n))
end

----------------------------------------------------------------------
-- Pick a winner
----------------------------------------------------------------------
local function today() return floor(((GetServerTime and GetServerTime()) or time()) / 86400) end
function C:Left()
    local d = P:DB()
    if not d then return 0 end
    if type(d.guess) ~= "table" or d.guess.d ~= today() then d.guess = { d = today(), n = 0, r = type(d.guess) == "table" and d.guess.r or 0 } end
    return max(0, C.DAILY - d.guess.n)
end
function C:Open(s) return seat(s) and not s.pick and s.b.turn <= C.UNTIL and (s.other ~= nil) end
function C:Pick(w)
    local s = B.s
    if not self:Open(s) then return end
    s.pick = w; s.picks = s.picks or {}; s.picks[GuildOS.Compat.PlayerName()] = w
    T.Send("G", w); T:Line(nil, "You think " .. nameOf(s, w) .. " will win.")
    B:Paint()
end
T.on.G = function(s, who, rest)
    if rest ~= "a" and rest ~= "b" or who == s.foe or who == s.other then return end
    s.picks = s.picks or {}
    if s.picks[who] or not s.b or s.b.turn > C.UNTIL + 1 then return end
    s.picks[who] = rest
    T:Line(nil, who .. " thinks " .. nameOf(s, rest) .. " will win.")
end
local begin = B.Begin
function B:Begin(...) local s = self.s; s.pick, s.picks, s.paidPick = nil, nil, nil; clear(); return begin(self, ...) end
local finish = B.Finish
function B:Finish()
    finish(self)
    local s = self.s
    if not (s and s.watch and s.phase == "over" and s.pick and not s.paidPick and s.end_) then return end
    s.paidPick = true
    if s.b.winner ~= s.pick then s.end_.line = s.end_.line .. "   Not who you picked!"; return end
    local d, left = P:DB(), self and C:Left() or 0
    d.guess.r = (d.guess.r or 0) + 1
    if left > 0 then d.guess.n = d.guess.n + 1; s.end_.line = s.end_.line .. "   You picked right: +" .. S:Treats(C.TREATS)
    else s.end_.line = s.end_.line .. "   You picked right!" end
end

----------------------------------------------------------------------
-- The two buttons in the row where a fighter has the moves.
----------------------------------------------------------------------
local function row()
    local f, s = B.f, B.s
    if not (f and s) then return end
    if not seat(s) then if f.crowd then for _, b in pairs(f.crowd) do b:Hide() end end; return end
    if not f.crowd then
        f.crowd = {}
        for w, x in pairs({ a = -190, b = 190 }) do
            local b = GuildOS.MarksPanel.mkBtn(f, "", 300, 42, "gold", 16); f.crowd[w] = b; b:SetPoint("BOTTOM", x, 22)
            b:SetScript("OnClick", function() if C:Open(B.s) then C:Pick(w) else C:Cheer(w) end end)
        end
    end
    local pick = C:Open(s)
    for w, b in pairs(f.crowd) do b.label:SetText((pick and "I pick " or "Cheer for ") .. nameOf(s, w)); b:Show() end
    if pick then f.status:SetText(C:Left() > 0 and "Who wins? A right pick is worth " .. C.TREATS .. " treats." or "Who wins?")
    else
        local n = { a = 0, b = 0 }; for _, w in pairs(s.picks or {}) do n[w] = n[w] + 1 end
        f.status:SetText((s.pick and "You picked " .. nameOf(s, s.pick) .. ".  " or "") .. (n.a + n.b > 0 and "The crowd: " .. n.a .. " for " .. nameOf(s, "a") .. ", " .. n.b .. " for " .. nameOf(s, "b") or "You are watching " .. nameOf(s, "a") .. " against " .. nameOf(s, "b") .. "."))
    end
end
local paint, hud = B.Paint, B.PaintHud
function B:Paint(...) paint(self, ...); row() end
function B:PaintHud(...) hud(self, ...); row() end
local close = B.Close
function B:Close(...) if self.f then clear() end; return close(self, ...) end
