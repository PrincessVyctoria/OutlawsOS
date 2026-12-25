----------------------------------------------------------------------
-- OutlawOS - Interests (2.36.00): what a member enjoys, picked in the welcome wizard or later in Settings > Profile
-- (/outlawos interests opens the same picker). One number rides the member data everybody sends anyway, one bit for each
-- line of LIST, so it costs a few bytes. It shows on the Ledger's tooltip, the Ledger's search finds it ("raiding"), and
-- officers see the whole guild's picks in Inner Circle > People > Officer Activity > Interests.
----------------------------------------------------------------------
local I = {}
GuildOS.Interests = I

-- Order is part of the format: add new ones at the end only.
I.LIST = {
    { "Raiding", "Raid nights and getting ready for them." },
    { "Dungeons", "Groups, the Bounty Board and gear runs." },
    { "Leveling", "Questing and leveling with others." },
    { "Crafting", "Professions, orders and materials." },
    { "Guild events", "Location of the Week, movie nights, raffles and games." },
    { "Hanging out", "Guild chat, voice and good company." },
    { "Learning", "New here, and happy to be shown how things work." },
    { "Teaching", "Glad to help new members out." },
}
local MAX = 2 ^ #I.LIST - 1
local floor = math.floor
local function has(mask, i) return floor((mask or 0) / 2 ^ (i - 1)) % 2 == 1 end
I.Has = has

local function profile()
    GuildOS.db.profile = GuildOS.db.profile or {}
    return GuildOS.db.profile
end
-- nil: never asked or never answered; 0: answered, nothing picked.
function I:Mine() return GuildOS.db and tonumber(profile().interests) or nil end
function I:Toggle(i)
    local m = self:Mine() or 0
    profile().interests = has(m, i) and m - 2 ^ (i - 1) or m + 2 ^ (i - 1)
    self:Later()
end
-- Clicks come in bursts: the guild hears the result once, a few seconds after the last.
function I:Later()
    local key = GuildOS:GetPlayerKey(GuildOS.Compat.PlayerName(), GetRealmName())
    local row = GuildOS.db.members and GuildOS.db.members[key]
    if row then row.interests = self:Mine() end
    self.turn = (self.turn or 0) + 1
    local turn = self.turn
    C_Timer.After(5, function()
        if turn == I.turn and GuildOS.CommSystem then GuildOS.CommSystem:BroadcastMyData(true) end
    end)
end

-- A whole number within range from a record, or nil: what others send is never trusted.
function I.Clean(v)
    v = tonumber(v)
    if not v or v < 0 or v ~= floor(v) then return nil end
    return v % (MAX + 1)
end
function I:Of(rec) return type(rec) == "table" and I.Clean(rec.interests) or nil end
function I:Text(mask)
    if not mask or mask == 0 then return "" end
    local out = {}
    for i, d in ipairs(self.LIST) do if has(mask, i) then out[#out + 1] = d[1] end end
    return table.concat(out, ", ")
end
-- Does somebody's list have what was typed ("raid", "craft")? For the Ledger's search.
function I:Match(rec, typed)
    local m = self:Of(rec)
    if not m or m == 0 or #typed < 4 then return false end
    for i, d in ipairs(self.LIST) do if has(m, i) and d[1]:lower():find(typed, 1, true) then return true end end
    return false
end

-- The guild's picks: rows[i] = { name, note, names (sorted, online first), online }, who answered and out of how many.
function I:Board()
    local E = GuildOS.EKO
    local rows, answered, total = {}, 0, 0
    for i, d in ipairs(self.LIST) do rows[i] = { name = d[1], note = d[2], who = {}, online = 0 } end
    for name, m in pairs(E and E.Roster and E:Roster() or {}) do
        local mask = self:Of(E:MemberRecord(name, m.full))
        total = total + 1
        if mask and mask > 0 then
            answered = answered + 1
            for i = 1, #rows do
                if has(mask, i) then
                    rows[i].who[#rows[i].who + 1] = m
                    if m.online then rows[i].online = rows[i].online + 1 end
                end
            end
        end
    end
    for _, r in ipairs(rows) do
        table.sort(r.who, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
    end
    return rows, answered, total
end

----------------------------------------------------------------------
-- The picker: `cols` columns of toggles on `parent`. Returns its height.
----------------------------------------------------------------------
function I:BuildPick(parent, w, h, cols, gap)
    local UI = GuildOS.UI
    gap = gap or 6
    local b = {}
    local function paint()
        local m = I:Mine() or 0
        for i, x in ipairs(b) do UI:SetSelected(x, has(m, i)); x.label:SetText((has(m, i) and "|cff66dd66+|r " or "") .. I.LIST[i][1]) end
    end
    for i, d in ipairs(self.LIST) do
        local x = UI:CreateButton(parent, d[1], w, h)
        x:SetPoint("TOPLEFT", ((i - 1) % cols) * (w + gap), -floor((i - 1) / cols) * (h + gap))
        x:SetScript("OnClick", function() I:Toggle(i); paint() end)
        UI:AddTooltip(x, d[1], { d[2] })
        b[i] = x
    end
    parent:HookScript("OnShow", paint)
    parent.PaintPicks = paint
    paint()
    return math.ceil(#self.LIST / cols) * (h + gap) - gap
end

function I:Open()
    local UI, C = GuildOS.UI, GuildOS.Colors
    local f = self.frame
    if not f then
        f = UI:CreatePanel(UIParent, "OutlawOSInterests")
        f:SetSize(500, 214); f:SetPoint("CENTER", 0, 80); f:SetFrameStrata("DIALOG"); f:EnableMouse(true)
        local t = UI:CreateText(f, "What do you enjoy?", 16, C.gold.r, C.gold.g, C.gold.b); t:SetPoint("TOPLEFT", 18, -16)
        local s = UI:CreateText(f, "Pick as many as you like. Your guildmates see it on your name in the Ledger, and it helps us plan things you will like.", 12, C.textSoft.r, C.textSoft.g, C.textSoft.b)
        s:SetPoint("TOPLEFT", 18, -40); s:SetWidth(464); s:SetJustifyH("LEFT"); s:SetWordWrap(true)
        local host = CreateFrame("Frame", nil, f); host:SetPoint("TOPLEFT", 18, -78); host:SetSize(464, 84)
        self:BuildPick(host, 150, 26, 3, 7)
        local ok = UI:CreateButton(f, "Done", 110, 26); ok:SetPoint("BOTTOMRIGHT", -18, 10)
        ok:SetScript("OnClick", function() if not I:Mine() then profile().interests = 0 end f:Hide() end)
        tinsert(UISpecialFrames, "OutlawOSInterests")
        f:Hide()
        self.frame = f
    end
    f:Show()
end
