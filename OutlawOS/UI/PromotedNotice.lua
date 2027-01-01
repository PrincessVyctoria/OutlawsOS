----------------------------------------------------------------------
-- OutlawOS - "You've been promoted!" (3.13.01, for everybody who is on 3.13.02). When your rank goes up, a window says so: the
-- new rank, who gave it to you when the roster log knows, and a thank you. Right away when you are on, at the next login when you
-- were away. Never in a fight, a dungeon, a raid or a battleground: it waits until you are out, even over a logout.
-- It goes by itself after five seconds, or with a click. Each character's rank is noted (db.myRank); the first time it only takes a note.
-- /eko promoted [rank] shows it to look at.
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
-- wait: a promotion that could not be shown yet, { rank, by, at, away }
function PN:Save(wait)
    local b, k = book(), me()
    local guild, rank, index = mine()
    if b and k and guild then b[k] = { g = guild, r = rank, i = index, at = GetServerTime and GetServerTime() or time(), w = wait } end
end
function PN.Busy()
    if InCombatLockdown and InCombatLockdown() then return true end
    local ok, inside = pcall(function() return (IsInInstance()) end)
    return ok and (inside == true or inside == 1) or false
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
-- Looks whether my rank went up, and shows what is due if this is a good moment. away: I just logged in. True once the game knows
-- my rank.
function PN:Check(away)
    local b, k = book(), me()
    local guild, rank, index = mine()
    if not (b and k and guild) then return false end
    local was = b[k]
    if was and self.ready and not away and was.r == rank and was.i == index and was.g == guild and not was.w then return true end      -- nothing new: most of the time
    local wait = type(was) == "table" and type(was.w) == "table" and was.w[1] == rank and was.w or nil      -- still that rank?
    if PN.Up(was, guild, rank, index) then
        local by, at = self:By(away and was.at or (GetServerTime and GetServerTime() or time()), rank)
        wait = { rank, by or false, at or false, away and true or false }
    end
    if wait and not PN.Busy() then self:Show(rank, guild, wait[2] or nil, wait[3] or nil, wait[4]); wait = nil end
    self:Save(wait); self.ready = true
    return true
end

local HOLD, OUT = 5, 0.6      -- seconds it stays, and it takes to fade
local function build()
    local f = CreateFrame("Frame", "OutlawOSPromoted", UIParent)
    f:SetSize(520, 340); f:SetPoint("CENTER", 0, 130); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true); f:Hide()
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
    f.a = line(16, "serif", KU.DIM, -202); f.a:SetText("")
    f.r = line(38, "serifBold", KU.GOLD, -224)
    f.b = line(15, "serif", KU.DIM, -272)
    f.t = line(19, "serif", KU.CREAM, -298)
f:SetScript("OnMouseDown", function() f.u = math.max(f.u, HOLD) end)
    f:SetScript("OnUpdate", function(_, el)
        f.u = f.u + el
        local u, sin = f.u, math.sin
        if u >= HOLD + OUT then f:Hide() return end
        f:SetAlpha(u > HOLD and 1 - (u - HOLD) / OUT or math.min(1, u / 0.35))
        local size = 148 * (1 + 0.5 * (1 - math.min(1, u / 0.45)) ^ 2); f.e:SetSize(size, size)
        local p = (u - 0.3) / 1.2; f.s:SetShown(p > 0 and p < 1); if p > 0 and p < 1 then f.s:SetSize(140 + 320 * p, 140 + 320 * p); f.s:SetAlpha(1 - p) end
        f.g:SetAlpha(0.45 + 0.12 * sin(u * 1.8))
    end)
    if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSPromoted") end
    return f
end
function PN:Show(rank, guild, by, at, away)
    local f = self.f or build(); self.f = f
    KU.font(f.r, #rank > 20 and 27 or 38, "serifBold"); f.r:SetText(rank)
    f.a:SetText(away and "While you were away, you became" or "Your new rank")
    f.b:SetText(by and "Promoted by " .. by .. (at and away and date(" on %B %d", at):gsub(" 0", " ") or "") or "")
    f.t:SetText(guild == EKO and "Thank you for being an Outlaw." or "Thank you for being part of " .. guild .. ".")
    f.t:ClearAllPoints(); f.t:SetPoint("TOP", 0, by and -298 or -284)
    f.u = 0; f:SetAlpha(0); f:Show()
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.LEVELUP or 888) end
end

local boot = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_GUILD_UPDATE", "GUILD_ROSTER_UPDATE", "CHAT_MSG_SYSTEM", "PLAYER_LOGOUT", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do pcall(boot.RegisterEvent, boot, e) end
local soon
local function look(sec)      -- once, a moment from now: the roster log hears of it first
    if soon or not PN.ready then return end
    soon = true
    GuildOS.Compat.After(sec or 1, function() soon = nil; pcall(PN.Check, PN) end)
end
function PN.OnEvent(_, e, msg)
    if e == "PLAYER_LOGIN" then
        -- a few seconds after the loading screen, so nobody misses it
        local n = 0
        local function first() n = n + 1; local ok, done = pcall(PN.Check, PN, true); if ok and not done and n < 60 then GuildOS.Compat.After(1, first) end end
        GuildOS.Compat.After(4, first)
    elseif not PN.ready then return
    elseif e == "PLAYER_LOGOUT" then local b, k = book(), me(); local was = b and k and b[k]; pcall(PN.Save, PN, was and was.w)
    elseif e == "CHAT_MSG_SYSTEM" then
        -- "X has promoted me to Y": ask for the roster, so the new rank is known at once
        local C, L = GuildOS.Compat, GuildOS.RosterLog
        if type(msg) ~= "string" or (C.IsSecret and C.IsSecret(msg)) or not (L and L._ParseSystem) then return end
        local ok, x = pcall(L._ParseSystem, L, msg)
        if ok and x and x.action == "promote" and type(x.target) == "string" and (x.target:match("^([^-]+)") or ""):lower() == (me() or ""):match("^([^-]+)") then
            if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) elseif GuildRoster then pcall(GuildRoster) end
            look(1); GuildOS.Compat.After(5, function() look(0.1) end)
        end
    elseif e == "GUILD_ROSTER_UPDATE" or e == "PLAYER_GUILD_UPDATE" then
        local b, k = book(), me()
        local _, rank, index = mine()
        local was = b and k and b[k]
        if rank and (not was or was.i ~= index or was.r ~= rank) then look(1) end
    else
        local b, k = book(), me()
        if b and k and b[k] and b[k].w then look(3) end      -- out of the fight or the dungeon: is one waiting?
    end
end
boot:SetScript("OnEvent", PN.OnEvent)

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("promoted.notice", function()
        local w = { g = "A", r = "Initiate", i = 5 }
        if not PN.Up(w, "A", "Outlaw", 4) then return false, "up" end
        if PN.Up(w, "A", "Initiate", 4) or PN.Up(w, "A", "Recruit", 6) or PN.Up(w, "B", "Outlaw", 4) or PN.Up(nil, "A", "Outlaw", 4) or PN.Up(w, "A", "Alter Ego", 4) then return false, "not up" end
        return true
    end)
end
