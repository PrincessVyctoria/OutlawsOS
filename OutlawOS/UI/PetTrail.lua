-- UI/PetTrail.lua: the trail of the starlit stoat, a pet nobody is told about. After dark (server time) a little star shows on
-- My Pets. Clicking it finds the first of four riddles, each about a place; whistle there and the trail goes on. The last one
-- wants the dark again. How far somebody is stays in their own saved data. Nothing is sent to anybody.
local GuildOS = _G.GuildOS
local P, B, V = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage
if not (P and B and V) then return end
local T = {}
GuildOS.PetTrail = T

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local IVORY, GOLD, SOFT = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.72, 0.76, 0.90 }
-- the answer is the name of the zone, as the game gives it
T.STEPS = {
    { zone = "Westfall", text = "Gold that no outlaw can pocket sways here in the wind, and the scarecrows walk when nobody is looking.", found = "A trail of tiny star prints runs between the rows of wheat, and away to the north and east." },
    { zone = "Loch Modan", text = "The dwarves built a wall of stone to hold back the water. On a still night, the whole sky lies down in it.", found = "Something small splashed through the stars here. The wet prints head south, to where the sun gave up." },
    { zone = "Duskwood", text = "Noon and midnight look the same in this forest, and its watch never puts the lanterns out.", found = "A flash of silver between the trees! It isn't afraid of you anymore. It's going home." },
    { zone = "Elwynn Forest", night = true, text = "Where so many stories begin, under the trees beyond the lion's gate. Come after dark, when the stars are out, and whistle once more.", found = "" },
}
local function txt(p, size, col) return GuildOS.MarksPanel.txt(p, size, col, "CENTER", true) end
local function sound(name)
    local st = GuildOS.db and GuildOS.db.settings or {}
    if st.petMute or st.marksSoundOff or not PlaySoundFile then return end
    pcall(PlaySoundFile, MEDIA .. name .. ".mp3", GuildOS:SoundChannel("Master"))
end
function T.Night()
    local h = GetGameTime and GetGameTime()
    return type(h) == "number" and (h >= 20 or h < 6)
end
function T:Step() local d = P:DB(); return d and d.trail or 0 end
function T:Done() return P:Own("stoat") ~= nil end

-- The star on the stage of My Pets: only after dark until it is found, then always, to open the riddle again.
function T:Star(r)
    local s = r.star
    if not s then
        s = CreateFrame("Button", nil, r.mid); r.star = s
        s:SetSize(26, 30); s:SetPoint("TOPLEFT", 58, -100); s:SetFrameLevel(r.mid:GetFrameLevel() + 5)
        s.t = s:CreateTexture(nil, "ARTWORK"); B.Item(s.t, "auras_sparkle", 26); s.t:SetPoint("CENTER")
        s:SetScript("OnClick", function() T:Open() end)
        s:SetScript("OnUpdate", function(_, el) s.at = (s.at or 0) + el; s.t:SetAlpha(0.45 + 0.4 * math.sin(s.at * 2.2)) end)
    end
    s:SetShown(not self:Done() and (self:Step() > 0 or T.Night()))
end

function T:Build()
    local f = CreateFrame("Frame", "OutlawOSPetTrail", UIParent); self.f = f
    f:SetSize(460, 300); f:SetPoint("CENTER", 0, 80); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.62, 0.66, 0.95, 1)
    local b = f:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.04, 0.05, 0.14, 1)
    f.stars = {}
    for i = 1, 26 do
        local s = f:CreateTexture(nil, "BORDER"); f.stars[i] = s
        local x, y = (i * 173 + i * i * 31) % 430, (i * 89 + i * i * 47) % 270
        if y > 60 and y < 215 and x > 24 and x < 400 then x = i % 2 == 0 and x % 22 or 410 + x % 24 end      -- not over the words
        s:SetSize(2 + i % 3, 2 + i % 3); s:SetPoint("TOPLEFT", 12 + x, -(12 + y)); s:SetColorTexture(0.85, 0.88, 1, 1)
    end
    f.title = txt(f, 24, GOLD); f.title:SetPoint("TOP", 0, -20); f.title:SetWidth(420)
    f.text = txt(f, 17, IVORY); f.text:SetPoint("TOP", 0, -66); f.text:SetWidth(400); f.text:SetWordWrap(true)
    f.note = txt(f, 14, SOFT); f.note:SetPoint("BOTTOM", 0, 78); f.note:SetWidth(410); f.note:SetWordWrap(true)
    f.dots = {}
    for i = 1, #T.STEPS do local d = f:CreateTexture(nil, "ARTWORK"); f.dots[i] = d; B.Item(d, "auras_star", 18); d:SetPoint("CENTER", f, "BOTTOM", (i - 2.5) * 30, 66) end
    local btn = GuildOS.MarksPanel.mkBtn
    f.go = btn(f, "Whistle", 180, 40, "gold", 16); f.go:SetPoint("BOTTOM", -60, 14); f.go:SetScript("OnClick", function() T:Whistle() end)
    f.no = btn(f, "Close", 100, 32, "dark", 13); f.no:SetPoint("BOTTOM", 92, 18); f.no:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnUpdate", function(_, el) f.t = (f.t or 0) + el; for i, s in ipairs(f.stars) do s:SetAlpha(0.35 + 0.35 * math.sin(f.t * (0.8 + i % 4 * 0.3) + i)) end end)
    f:Hide()
end
function T:Open()
    if self:Done() then return end
    if not self.f then self:Build() end
    local d = P:DB()
    if not d.trail then d.trail = 1; sound("lantern") end
    self.f.note:SetText("Go where the riddle leads, open this again from the star on My Pets or with /startrail, and whistle.")
    self.f:Show(); self.f:Raise(); self:Paint()
    if V:IsOpen() then T:Star(V.r) end
end
function T:Paint()
    local f, n = self.f, self:Step()
    for i, s in ipairs(f.dots) do s:SetDesaturated(i >= n); s:SetAlpha(i >= n and 0.35 or 1) end
    f.title:SetText(n == 1 and "A tiny star print..." or n == #T.STEPS and "The trail ends close to home" or "The trail goes on")
    f.text:SetText(T.STEPS[n].text)
end
function T:Whistle()
    local n = self:Step()
    local s = T.STEPS[n]
    if not s then return end
    local here = GetRealZoneText and GetRealZoneText() or ""
    sound("gale")
    if here ~= s.zone then self.f.note:SetText("You whistle. Nothing answers here."); return end
    if s.night and not T.Night() then self.f.note:SetText("You whistle. Something stirs, but it's too bright. Come back after 8 in the evening, server time."); return end
    local d = P:DB()
    if n < #T.STEPS then
        d.trail = n + 1
        sound("lantern"); self:Paint(); self.f.note:SetText(s.found)
        return
    end
    self.f:Hide(); sound("evolve")
    P:Earned("stoat")
    if V:IsOpen() then V.sel = "stoat"; V:Paint() end
end
SLASH_OUTLAWOSTRAIL1 = "/startrail"
SlashCmdList["OUTLAWOSTRAIL"] = function() if T:Done() then GuildOS:Print("The starlit stoat is already with you.") elseif T:Step() > 0 then T:Open() else GuildOS:Print("You haven't found a trail yet.") end end
