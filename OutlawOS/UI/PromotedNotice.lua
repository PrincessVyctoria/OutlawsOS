----------------------------------------------------------------------
-- OutlawOS - "You've been promoted!" (3.13.01). When your rank went up while you were away, a window says so at the next login:
-- the new rank, who gave it to you when the roster log knows, and a thank you. It stays until you close it.
-- Each character's rank is noted at login, when it changes and at logout (db.myRank). The first time it only takes a note.
-- A promotion while you are on is not repeated: the game tells you that itself. /eko promoted [rank] shows it to look at.
----------------------------------------------------------------------
local PN = {}
GuildOS.PromotedNotice = PN
local KU = GuildOS.FestKitUI
local EKO = "Eastern Kingdoms Outlaws"
local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\"

local function me()
    local n = GuildOS.Compat and GuildOS.Compat.PlayerName and GuildOS.Compat.PlayerName() or UnitName("player")
    return n and n:lower() or nil
end
-- My guild, rank and its number (0 is the leader), or nil while the game doesn't say yet.
local function mine()
    if not (IsInGuild and IsInGuild()) then return nil end
    local guild, rank, index = GetGuildInfo("player")
    if type(guild) ~= "string" or type(rank) ~= "string" or rank == "" or type(index) ~= "number" then return nil end
    return guild, rank, index
end
local function book()
    local db = GuildOS.db
    if type(db) ~= "table" then return nil end
    if type(db.myRank) ~= "table" then db.myRank = {} end
    return db.myRank
end
function PN:Save()
    local b, k = book(), me()
    local guild, rank, index = mine()
    if b and k and guild then b[k] = { g = guild, r = rank, i = index, at = GetServerTime and GetServerTime() or time() } end
end
-- Higher than it was? The name has to be another one as well: a rank added or taken away moves everybody's number. An alt's
-- rank is no promotion.
function PN.Up(was, guild, rank, index)
    return type(was) == "table" and was.g == guild and type(was.i) == "number" and index < was.i and was.r ~= rank and not rank:lower():find("alter ego", 1, true) and not rank:lower():find("^alts?$")
end
-- Who it was, when the roster log has it
function PN:By(since, rank)
    local L = GuildOS.RosterLog
    local ok, log = pcall(function() return L:GetLog() end)
    local k = (me() or ""):match("^([^-]+)")
    for _, e in ipairs(ok and type(log) == "table" and log or {}) do
        if (e.timestamp or 0) < since - 600 then break end
        if e.action == "promote" and type(e.target) == "string" and (e.target:match("^([^-]+)") or ""):lower() == k and (not e.detail or e.detail == rank) and e.author and e.author ~= "" then return (e.author:match("^([^-]+)")), e.timestamp end
    end
end
-- true once it knows
function PN:Check()
    local b, k = book(), me()
    local guild, rank, index = mine()
    if not (b and k and guild) then return false end
    local was = b[k]
    if PN.Up(was, guild, rank, index) then self:Show(rank, guild, self:By(was.at or 0, rank)) end
    self:Save(); self.ready = true
    return true
end

local function build()
    local f = CreateFrame("Frame", "OutlawOSPromoted", UIParent)
    f:SetSize(520, 392); f:SetPoint("CENTER", 0, 90); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true); f:Hide()
    KU.edge(f, 0.84, 0.64, 0.28, 1, 2)
    local b = KU.fill(f, 0.035, 0.065, 0.125, 0.98, "BORDER", 2); b:SetAllPoints()
for _, q in ipairs({ { "TOPLEFT", "TOPRIGHT", 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", -1 }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do      -- a thin line inside the edge
        local l = KU.fill(f, 0.42, 0.33, 0.18, 1, "BORDER", 4)
        l:SetPoint(q[1], q[1]:find("RIGHT") and -8 or 8, q[1]:find("BOTTOM") and 8 or -8); l:SetPoint(q[2], q[2]:find("RIGHT") and -8 or 8, q[2]:find("BOTTOM") and 8 or -8)
        if q[3] then l:SetHeight(1) else l:SetWidth(1) end
    end
    f.g = KU.glow(f, 330, 1, 0.72, 0.28, 0.6, "ARTWORK", 1); f.g:SetPoint("CENTER", f, "TOP", 0, -84)
    f.e = f:CreateTexture(nil, "ARTWORK", nil, 2); f.e:SetTexture(MEDIA .. "emblem"); f.e:SetPoint("CENTER", f, "TOP", 0, -84)
    f.s = f:CreateTexture(nil, "ARTWORK", nil, 3); f.s:SetTexture(MEDIA .. "ks_pop_spark"); f.s:SetBlendMode("ADD"); f.s:SetPoint("CENTER", f.e)
    local function line(size, kind, col, y) local t = KU.txt(f, size, kind, col, "CENTER"); t:SetWidth(470); t:SetPoint("TOP", 0, y); return t end
    f.h = line(25, "serifBold", KU.CREAM, -166); f.h:SetText("You've been promoted!")
    f.a = line(16, "serif", KU.DIM, -202); f.a:SetText("While you were away, you became")
    f.r = line(38, "serifBold", KU.GOLD, -224)
    f.b = line(15, "serif", KU.DIM, -272)
    f.t = line(19, "serif", KU.CREAM, -298)
    f.ok = GuildOS.MarksPanel.mkBtn(f, "Thank you!", 170, 38, "gold", 17); f.ok:SetPoint("BOTTOM", 0, 20); f.ok:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnUpdate", function(_, el)
        f.u = f.u + el
        local u, sin = f.u, math.sin
        local k = math.min(1, u / 0.35); f:SetAlpha(k)
        local size = 148 * (1 + 0.5 * (1 - math.min(1, u / 0.45)) ^ 2); f.e:SetSize(size, size)
        local p = (u - 0.3) / 1.2; f.s:SetShown(p > 0 and p < 1); if p > 0 and p < 1 then f.s:SetSize(140 + 320 * p, 140 + 320 * p); f.s:SetAlpha(1 - p) end
        f.g:SetAlpha(0.45 + 0.12 * sin(u * 1.8))
    end)
    if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSPromoted") end
    return f
end
function PN:Show(rank, guild, by, at)
    if InCombatLockdown and InCombatLockdown() then self.later = { rank, guild, by, at }; return end
    local f = self.f or build(); self.f = f
    KU.font(f.r, #rank > 20 and 27 or 38, "serifBold"); f.r:SetText(rank)
    f.b:SetText(by and "Promoted by " .. by .. (at and date(" on %B %d", at):gsub(" 0", " ") or "") or "")
    f.t:SetText(guild == EKO and "Thank you for being an Outlaw." or "Thank you for being part of " .. guild .. ".")
    f.t:ClearAllPoints(); f.t:SetPoint("TOP", 0, by and -298 or -284)
    f.u = 0; f:SetAlpha(0); f:Show()
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.LEVELUP or 888) end
end

local boot = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_GUILD_UPDATE", "PLAYER_LOGOUT", "PLAYER_REGEN_ENABLED" }) do pcall(boot.RegisterEvent, boot, e) end
boot:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_LOGIN" then
        -- as soon as the game knows the rank: usually within a second or two
        local n = 0
        local function look() n = n + 1; local ok, done = pcall(PN.Check, PN); if ok and not done and n < 60 then GuildOS.Compat.After(1, look) end end
        GuildOS.Compat.After(1, look)
    elseif e == "PLAYER_REGEN_ENABLED" then
        local l = PN.later
        if l then PN.later = nil; PN:Show(l[1], l[2], l[3], l[4]) end
    elseif PN.ready then pcall(PN.Save, PN) end
end)

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("promoted.notice", function()
        local w = { g = "A", r = "Initiate", i = 5 }
        if not PN.Up(w, "A", "Outlaw", 4) then return false, "up" end
        if PN.Up(w, "A", "Initiate", 4) or PN.Up(w, "A", "Recruit", 6) or PN.Up(w, "B", "Outlaw", 4) or PN.Up(nil, "A", "Outlaw", 4) or PN.Up(w, "A", "Alter Ego", 4) then return false, "not up" end
        return true
    end)
end
