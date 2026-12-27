----------------------------------------------------------------------
-- OutlawOS - Thank-you notes (2.34.00)
-- A short thank-you left on a guildmate's card for everyone to read. Free, three a day, one a day to the same person.
-- The one thanked can take a note off their own card, and so can an officer or whoever wrote it. Every client keeps
-- the newest KEEP for each member; a login catches up through LoginSync, by the same sums as the ban list.
----------------------------------------------------------------------
local T = {}
GuildOS.ThankYou = T
T.MAX, T.DAY_MAX, T.KEEP, T.KEEP_DAYS = 120, 3, 8, 180

local clean, short = GuildOS.Reports.Clean, GuildOS.Reports.short
local function now() return GetServerTime() end
local function me() return short(GuildOS.Compat.PlayerName()) or "" end
local function same(a, b) return type(a) == "string" and type(b) == "string" and a:lower() == b:lower() end

-- [id] = { to, from, t = text, at, off = time it was taken down }
function T:DB()
    local db = GuildOS.db
    if not db then return {} end
    db.thanks = db.thanks or {}
    return db.thanks
end

function T:For(name)
    local out = {}
    for id, n in pairs(self:DB()) do if not n.off and same(n.to, short(name)) then n.id = id; out[#out + 1] = n end end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.id < b.id end)
    return out
end

function T:WhyNot(to)
    to = short(to)
    if not IsInGuild() then return "You are not in a guild." end
    if same(to, me()) then return "Thank someone else!" end
    for _, k in ipairs(GuildOS:GetLinkedChars(GuildOS:GetPlayerKey(me())) or {}) do if same(short(k), to) then return "That is your own character." end end
    if not GuildOS:GetMemberRecord(to) then return to .. " is not in the guild." end
    local n = 0
    for _, x in pairs(self:DB()) do
        if same(x.from, me()) and now() - x.at < 86400 then
            if same(x.to, to) then return "You already thanked " .. to .. " today." end
            n = n + 1
        end
    end
    if n >= self.DAY_MAX then return "Three notes a day is the limit." end
end

local function store(id, n)
    local d = T:DB()
    d[id] = n
    local list = T:For(n.to)
    for i = T.KEEP + 1, #list do d[list[i].id] = nil end
    if T.onChange then GuildOS:SafeCall(T.onChange) end
end

function T:Send(to, text)
    local why = self:WhyNot(to)
    if why then return false, why end
    text = clean(text or "", self.MAX)
    if #text < 3 then return false, "Write a few words first." end
    local id = string.format("%s%d", me():lower():gsub("[^%a]", ""):sub(1, 6), now())
    local n = { to = short(to), from = me(), t = text, at = now() }
    store(id, n)
    GuildOS.SyncService:Publish("thanks", "add", { id = id, to = n.to, from = n.from, t = n.t, at = n.at }, { priority = "NORMAL" })
    return true, "Your note is on " .. n.to .. "'s card."
end

function T:MayTakeOff(n, who)
    return same(n.to, who) or same(n.from, who) or GuildOS:IsOfficerByName(who)
end
function T:TakeOff(id)
    local n = self:DB()[id]
    if not n or not self:MayTakeOff(n, me()) then return end
    n.off, n.t = now(), ""
    GuildOS.SyncService:Publish("thanks", "off", { id = id, at = n.off }, { priority = "NORMAL" })
    if self.onChange then self.onChange() end
end

-- LoginSync: what this client holds, and what the one asking lacks.
local function stamps() local m = {} for id, n in pairs(T:DB()) do m[id] = n.off or n.at end return m end
function T:Digest() local _, s = GuildOS.LoginSync.AltDigest(stamps(), nil, GuildOS.LoginSync.FEW) return s end
function T:Backfill(since, have)
    if not GuildOS:IsOfficer() or type(have.k) ~= "table" then return end
    local LS, mine = GuildOS.LoginSync, self:Digest()
    local list, n = {}, 0
    for id, x in pairs(self:DB()) do
        local b = LS.Hash(id) % LS.FEW + 1
        local h = self._heard and self._heard[id]
        if mine[b] ~= have.k[b] and not (h and h >= since) and n < 200 then n = n + 1; list[id] = { x.to, x.from, x.t, x.at, x.off } end
    end
    if n > 0 then GuildOS.SyncService:Publish("thanks", "list", list, { target = have.direct }) end
end

local function take(id, to, from, text, at, off)
    if type(id) ~= "string" or #id > 24 or type(to) ~= "string" or type(from) ~= "string" then return end
    at, off = tonumber(at), tonumber(off)
    if not at or at > now() + 300 or at < now() - T.KEEP_DAYS * 86400 then return end
    T._heard = T._heard or {}
    T._heard[id] = GetTime()
    local cur = T:DB()[id]
    if cur then
        if off and not cur.off then cur.off, cur.t = off, "" ; if T.onChange then T.onChange() end end
        return
    end
    to, from = clean(short(to), 40), clean(short(from), 40)
    if same(to, from) or to == "" or from == "" then return end
    store(id, { to = to, from = from, t = off and "" or clean(text, T.MAX), at = at, off = off })
    return true
end

if GuildOS.SyncService then
    GuildOS.SyncService.GUILD_ONLY_DOMAINS.thanks = true
    GuildOS.SyncService:On("thanks", function(env, sender)
        local d = env.data
        if type(d) ~= "table" then return end
        if env.act == "add" then
            if not same(d.from, short(sender)) then return end
            local n = 0
            for _, x in pairs(T:DB()) do if same(x.from, d.from) and now() - x.at < 86400 then n = n + 1 end end
            if n > T.DAY_MAX then return end
            if take(d.id, d.to, d.from, d.t, d.at) and same(short(d.to), me()) then
                GuildOS:Print(string.format("|cffffd070%s left a thank-you on your card:|r %s", short(d.from), clean(d.t, T.MAX)))
            end
        elseif env.act == "off" then
            local x = type(d.id) == "string" and T:DB()[d.id]
            if x and not x.off and T:MayTakeOff(x, short(sender)) then x.off, x.t = tonumber(d.at) or now(), ""; if T.onChange then T.onChange() end end
        elseif env.act == "list" and GuildOS:IsOfficerByName(sender) then
            local mine = 0
            for id, x in pairs(d) do
                if type(x) == "table" and take(id, x[1], x[2], x[3], x[4], x[5]) and not x[5] and same(x[1], me()) then mine = mine + 1 end
            end
            if mine > 0 then GuildOS:CatchUp(mine == 1 and "someone left a thank-you on your card" or mine .. " new thank-you notes on your card") end
        end
    end)
    GuildOS.Compat.After(120, function()
        for id, n in pairs(T:DB()) do if type(n) ~= "table" or n.at < now() - T.KEEP_DAYS * 86400 then T:DB()[id] = nil end end
    end)
end

----------------------------------------------------------------------
-- The window: a member's notes, and a line to write one
----------------------------------------------------------------------
local win
local function build()
    local UI, Col = GuildOS.UI, GuildOS.Colors
    local f = UI:CreatePanel(UIParent, "OutlawOSThankYou")
    f:SetSize(470, 470); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true); f:SetToplevel(true)
    f.title = UI:CreateTitle(f, "", 15); f.title:SetPoint("TOPLEFT", 16, -14)
    local x = UI:CreateCloseButton(f); x:SetPoint("TOPRIGHT", -6, -6); x:SetScript("OnClick", function() f:Hide() end)
    f.none = UI:CreateText(f, "", 12, Col.textSoft.r, Col.textSoft.g, Col.textSoft.b); f.none:SetPoint("TOPLEFT", 18, -50)
    f.rows = {}
    for i = 1, T.KEEP do
        local r = CreateFrame("Frame", nil, f); r:SetSize(438, 36); r:SetPoint("TOPLEFT", 16, -46 - (i - 1) * 38)
        r.a = UI:CreateText(r, "", 12, Col.text.r, Col.text.g, Col.text.b); r.a:SetPoint("TOPLEFT"); r.a:SetWidth(404); r.a:SetJustifyH("LEFT"); r.a:SetWordWrap(true)
        r.x = UI:CreateButton(r, "X", 24, 20); r.x:SetPoint("TOPRIGHT")
        UI:AddTooltip(r.x, "Take this note off", { "It goes from the card for everyone." })
        r.x:SetScript("OnClick", function() if r.id then T:TakeOff(r.id) end end)
        f.rows[i] = r
    end
    f.box = UI:CreateTextArea(f, 330, 44, { max = T.MAX, counter = true, placeholder = "What are you thanking them for?" }); f.box:SetPoint("BOTTOMLEFT", 16, 34)
    f.send = UI:CreateButton(f, "Leave note", 96, 24); f.send:SetPoint("BOTTOMRIGHT", -16, 44)
    f.msg = UI:CreateText(f, "", 11, Col.textSoft.r, Col.textSoft.g, Col.textSoft.b); f.msg:SetPoint("BOTTOMLEFT", 16, 12)
    f.send:SetScript("OnClick", function()
        local ok, why = T:Send(f.who, f.box.edit:GetText())
        if ok then f.box.edit:SetText("") end
        f:Paint(); f.msg:SetText(why)
    end)
    function f:Paint()
        local list, UI2 = T:For(self.who), GuildOS.UI
        self.title:SetText("Thank-you notes for " .. self.who)
        self.none:SetText(#list == 0 and "No notes yet. Be the first." or "")
        for i, r in ipairs(self.rows) do
            local n = list[i]
            r:SetShown(n ~= nil); r.id = n and n.id
            if n then
                r.a:SetText("\"" .. n.t .. "\"  |cffb9ab8e" .. n.from .. ", " .. GuildOS:TimeAgo(n.at) .. "|r")
                r.x:SetShown(T:MayTakeOff(n, me()))
            end
        end
        local why = T:WhyNot(self.who)
        UI2:SetOn(self.send, not why, why or false)
        self.msg:SetText(why or "Everyone in the guild can read it.")
    end
    T.onChange = function() if f:IsShown() then f:Paint() end if T.onCard then T.onCard() end end
    table.insert(UISpecialFrames, "OutlawOSThankYou")
    f:Hide()
    return f
end
function T:Open(name)
    win = win or build()
    win.who = short(name)
    win.box.edit:SetText("")
    win:Show(); win:Raise(); win:Paint()
end
