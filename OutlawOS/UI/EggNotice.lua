-- UI/EggNotice.lua: "You have a funny feeling you're being followed..." (3.15.00). A small window when an egg comes along: from a
-- dungeon or raid boss, or for a recruit who stayed. Right away, or as soon as the fight is over. It goes by itself after seven
-- seconds; a click opens the nest. /petegg [raid|recruit] shows it to look at, without an egg.
local GuildOS = _G.GuildOS
local E, N, P, KU = GuildOS and GuildOS.PetEggs, GuildOS and GuildOS.PetNest, GuildOS and GuildOS.Pets, GuildOS and GuildOS.FestKitUI
if not (E and N and P and KU) then return end
local G = { wait = {} }
GuildOS.EggNotice = G
local HOLD, OUT = 7, 0.6
local sin, min = math.sin, math.min

local function build()
    local f = CreateFrame("Button", "OutlawOSEggNotice", UIParent)
    f:SetSize(500, 150); f:SetPoint("TOP", 0, -130); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetClampedToScreen(true); f:Hide()
    KU.edge(f, 0.84, 0.64, 0.28, 1, 2)
    KU.fill(f, 0.035, 0.065, 0.125, 0.97, "BORDER", 2):SetAllPoints()
    f.g = KU.glow(f, 190, 1, 0.72, 0.28, 0.6, "ARTWORK", 1); f.g:SetPoint("CENTER", f, "LEFT", 78, 0)
    f.e = f:CreateTexture(nil, "ARTWORK", nil, 3); f.e:SetSize(78, 117); f.e:SetPoint("CENTER", f, "LEFT", 78, 0)
    local function line(size, kind, col, y) local t = KU.txt(f, size, kind, col, "LEFT"); t:SetWidth(330); t:SetPoint("TOPLEFT", 150, y); return t end
    f.a = line(18, "serif", KU.CREAM, -18); f.a:SetText("You have a funny feeling you're being followed...")
    f.r = line(25, "serifBold", KU.GOLD, -66)
    f.b = line(13, "serif", KU.DIM, -112); f.b:SetText("Click to see your nest.")
    f:SetScript("OnClick", function() f:Hide(); if not f.look then N:Open() end end)
    f:SetScript("OnUpdate", function(_, el)
        f.u = f.u + el
        local u = f.u
        if u >= HOLD + OUT then f:Hide() return end
        f:SetAlpha(u > HOLD and 1 - (u - HOLD) / OUT or min(1, u / 0.3))
        -- it wobbles twice, then again and again after a pause
        local w = u % 2.4
        N.Egg(f.e, f.kind, w < 0.8 and 1 + (sin(w * 16) > 0.25 and 1 or sin(w * 16) < -0.25 and 2 or 0) or 1)
        local hop = w < 0.8 and math.abs(sin(w * 8)) * 7 or 0
        if hop ~= f.hop then f.hop = hop; f.e:ClearAllPoints(); f.e:SetPoint("CENTER", f, "LEFT", 78, hop) end
        f.g:SetAlpha(0.45 + 0.15 * sin(u * 2.2))
    end)
    f:SetScript("OnHide", function() GuildOS.Compat.After(0.4, function() G:Next() end) end)
    return f
end
function G:Next()
    local f = self.f
    if f and f:IsShown() or not self.wait[1] then return end
    if InCombatLockdown and InCombatLockdown() then return end      -- PLAYER_REGEN_ENABLED looks again
    local q = table.remove(self.wait, 1)
    f = f or build(); self.f = f
    f.kind, f.look, f.u, f.hop = q[1], q[2], 0, nil
    f.r:SetText("You received a " .. E.KIND[q[1]][1] .. "!")
    f:SetAlpha(0); f:Show()
    local st = GuildOS.db and GuildOS.db.settings or {}
    if not (st.petMute or st.marksSoundOff) and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST or SOUNDKIT.IG_QUEST_LIST_COMPLETE or 878) end
end
function G:Show(kind, look)
    if not E.KIND[kind] or #self.wait >= 5 then return end
    self.wait[#self.wait + 1] = { kind, look }
    self:Next()
end
E.onEgg = function(kind) G:Show(kind) end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function() if G.wait[1] then GuildOS.Compat.After(1, function() G:Next() end) end end)
SLASH_OUTLAWOSEGGNOTICE1 = "/petegg"
SlashCmdList["OUTLAWOSEGGNOTICE"] = function(m) m = strtrim(m or ""):lower(); G:Show(m == "raid" and "raid" or m == "recruit" and "recruit" or "party", true) end
