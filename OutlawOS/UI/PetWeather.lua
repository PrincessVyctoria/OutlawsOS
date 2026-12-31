-- UI/PetWeather.lua: what the weather of a pet battle looks like, and the first lesson. The rules are in Modules/Pets.lua (P.WEATHER).
local GuildOS = _G.GuildOS
local P, B = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle
if not (P and B) then return end
local X = {}
GuildOS.PetWeather = X

local GOLD, IVORY = { 1.00, 0.84, 0.47 }, { 0.94, 0.90, 0.80 }
local AW, AH = 814, 458
local sin, min, max, random = math.sin, math.min, math.max, math.random
local function settings() return GuildOS.db and GuildOS.db.settings or {} end
local TINT = { rain = { 0.10, 0.16, 0.30, 0.30 }, fog = { 0.72, 0.76, 0.80, 0.42 }, snow = { 0.80, 0.90, 1.00, 0.20 }, sun = { 1.00, 0.72, 0.25, 0.17 } }
X.DROPS = 34

function X:Frame()
    local f = B.f
    if f.wx then return f.wx end
    local w = CreateFrame("Frame", nil, f.area); f.wx = w
    AW, AH = f.area:GetWidth() or AW, f.area:GetHeight() or AH
    w:SetAllPoints(f.area); w:SetFrameLevel(f.area:GetFrameLevel() + 1); w.a = 0
    w.tint = w:CreateTexture(nil, "BACKGROUND"); w.tint:SetAllPoints()
    w.d = {}
    for i = 1, X.DROPS do w.d[i] = { t = w:CreateTexture(nil, "ARTWORK"), x = random() * AW, y = random() * AH, v = 0.7 + random() * 0.6 } end
    w:Hide()
    return w
end
-- The kind that is on now, for the turn that is being played.
function X:Kind(s) return s and s.b and s.phase == "fight" and not s.evo and s.wxNow or nil end
function X:Tick(el)
    local s, f = B.s, B.f
    if not (s and f) then return end
    local k = self:Kind(s)
    if not k and not (f.wx and f.wx:IsShown()) then return end
    local w = self:Frame()
    el = min(el, 0.1)
    if k and w.k ~= k then
        w.k = k
        local c = TINT[k]; w.tint:SetColorTexture(c[1], c[2], c[3], c[4])
        for _, d in ipairs(w.d) do
            if k == "rain" then d.t:SetColorTexture(0.70, 0.82, 1, 0.55); d.t:SetSize(2, 22) else d.t:SetColorTexture(1, 1, 1, 0.85); d.w = 2 + random() * 3; d.t:SetSize(d.w, d.w) end
            d.t:SetShown((k == "rain" or k == "snow") and not settings().petCalm)
        end
    end
    w.a = max(0, min(1, w.a + (k and el or -el) * 1.6))
    w:SetAlpha(w.a); w:SetShown(w.a > 0)
    if w.a <= 0 then w.k = nil; return end
    w.c = (w.c or 0) + el
    if w.k == "fog" then w.tint:SetAlpha(0.85 + 0.15 * sin(w.c)) elseif w.k == "sun" then w.tint:SetAlpha(0.8 + 0.2 * sin(w.c * 1.5)) else
        w.tint:SetAlpha(1)
        if not settings().petCalm then
            for i, d in ipairs(w.d) do
                if w.k == "rain" then d.y = d.y + 620 * d.v * el; d.x = d.x - 70 * el else d.y = d.y + 70 * d.v * el; d.x = d.x - (150 + 40 * sin(w.c + i)) * el * d.v end
                if d.y > AH then d.y = d.y - AH end
                if d.x < 0 then d.x = d.x + AW end
                d.t:SetPoint("TOPLEFT", w, "TOPLEFT", d.x, -d.y)
            end
        end
    end
end
-- Called as each turn opens: the weather of that turn, and the words when it starts. Returns true when it said something.
function X:Turn(s)
    local on, k = P.WxNow(s.b)
    local was = s.wxNow
    s.wxNow = on and k or nil
    if on and was ~= k then return on[1] .. "!", on[2] end
end
function X:Text(s) local k = self:Kind(s); return k and P.WEATHER[k][1] .. ": " .. P.WEATHER[k][2] or nil end

----------------------------------------------------------------------
-- The first lesson: five turns with a coach. What the other pet does is written down, so the coach is always right.
----------------------------------------------------------------------
X.STEPS = {
    { "strike", "A Strike is steady: it nearly always hits. Press Strike!" },
    { "special", "Every pet has a special of its own. It's ready from turn 2, then every third turn. Use it now!" },
    { "guard", "Watch out, a Heavy is coming! Guard blocks half, and makes your next hit stronger." },
    { "heavy", "Now hit back! Heavy hits hardest, but goes last and can miss. After a Guard it hits even harder." },
    { "ultimate", "Your Ultimate is full! It charges when you hit, get hit or guard. It goes first and never misses." },
}
X.DONE = "That's all of it! Finish the fight any way you like. Point at a move to see what it can do."
local SAME = { fang = "cat", feather = "crow", shell = "turtle" }
function X:Lesson()
    if not B.s and GuildOS.PetStarter and GuildOS.PetStarter:Open(function() X:Lesson() end) then return end
    local d, id = P:DB(), nil
    local list = P:Playable()
    id = d.pal and d.own[d.pal] and d.pal or list[1]
    local lv = P:Level(id)
    B:Solo({ kind = "lesson", foe = "Coach Barley", line = "First time? I'll talk you through it.", skill = "easy", arena = "clearing", pet = id, plan = { "strike", "strike", "heavy", "strike", "strike" },
        bot = { id = SAME[P.SPECIES[id][1]], lv = max(1, lv - 2), name = "Coach's Pet", hpk = 1.25, fit = P.CleanOpt(1) }, setup = function(b) b.a.charge = 45; b.noItems = true; b.at = { crit = 0.05, heavy = -0.25 }; b.b.pow = b.b.pow * 0.65 end })
end
function X:Step(s) local m = s and s.mode; if not (m and m.kind == "lesson" and s.b and s.phase == "fight") then return nil end return X.STEPS[s.b.turn], s.b.turn > #X.STEPS end
-- A move that isn't the one of this turn waits for later.
local choose = B.Choose
function B:Choose(move)
    local st = X:Step(self.s)
    if st and move ~= st[1] and P.CanUse(self.s.b, self.s.me, st[1]) then
        local c = self.f.coach; if c then c.t:SetTextColor(1, 0.70, 0.45) end
        return
    end
    return choose(self, move)
end
function X:Coach()
    local s, f = B.s, B.f
    local st, free = X:Step(s)
    if not (st or free) then if f.coach then f.coach:Hide() end return end
    local c = f.coach
    if not c then
        c = CreateFrame("Frame", nil, f.hud); f.coach = c
        c:SetSize(560, 62); c:SetPoint("TOP", f.area, "TOP", 0, -96)
        local e = c:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
        local b = c:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.05, 0.08, 0.15, 0.95)
        c.t = GuildOS.MarksPanel.txt(c, 15, IVORY, "CENTER", true); c.t:SetPoint("CENTER"); c.t:SetWidth(530); c.t:SetWordWrap(true)
    end
    c.t:SetText(st and st[2] or X.DONE); c.t:SetTextColor(IVORY[1], IVORY[2], IVORY[3])
    c:SetShown(not s.busy and not s.wait)
end
-- One soft light round the button to press.
function X:Point()
    local s, f = B.s, B.f
    local st = X:Step(s)
    for m, b in pairs(f.moves) do
        local on = st and st[1] == m and not s.busy and not s.wait
        if on and not b.point then
            b.point = b:CreateTexture(nil, "BACKGROUND", nil, -8); b.point:SetPoint("TOPLEFT", -4, 4); b.point:SetPoint("BOTTOMRIGHT", 4, -4); b.point:SetColorTexture(0.45, 0.95, 0.50, 1)
        end
        if b.point then b.point:SetShown(on and true or false) end
    end
end
local extras = B.PaintExtras
function B:PaintExtras()
    extras(self)
    if not (self.f and self.s) then return end
    X:Coach(); X:Point()
    local t = X:Text(self.s)
    if t then local was = self.f.place:GetText() or ""; if not was:find(t, 1, true) then self.f.place:SetText(was .. (was ~= "" and "   " or "") .. t) end end
end
local tick = B.Tick
function B:Tick(el) tick(self, el); X:Tick(el) end
local close = B.Close
function B:Close(...) if self.f then if self.f.wx then self.f.wx:Hide(); self.f.wx.a, self.f.wx.k = 0, nil end; if self.f.coach then self.f.coach:Hide() end end return close(self, ...) end
SLASH_OUTLAWOSPETLESSON1 = "/petlesson"
SlashCmdList["OUTLAWOSPETLESSON"] = function() X:Lesson() end
