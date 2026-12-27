-- Raids > Raid Night (2.13.00), the page: your spot on the left, the roster on the right, the raid leader's tools below.
-- Everything it shows comes from Modules/RaidNight.lua and the calendar. It is laid out on a sheet 1672 wide, scaled to
-- the space there is, so the pieces keep their proportions at every window size.
local GuildOS = _G.GuildOS
local DIR = "Interface\\AddOns\\OutlawOS\\Media\\RaidNight\\"
local DESIGN_W, DESIGN_H = 1672, 941
local GOLD, CREAM, SOFT = { 1, 0.82, 0.30 }, { 0.98, 0.93, 0.82 }, { 0.70, 0.66, 0.58 }
local ROLE = {
    { key = "TANK",   one = "Tank",   many = "Tanks",   col = { 0.36, 0.67, 1.00 }, fill = "f_tank", icon = "ic_tank" },
    { key = "HEALER", one = "Healer", many = "Healers", col = { 0.52, 0.86, 0.36 }, fill = "f_heal", icon = "ic_heal" },
    { key = "DPS",    one = "Damage", many = "Damage",  col = { 1.00, 0.36, 0.30 }, fill = "f_dps",  icon = "ic_dps" },
}
local PURPLE = { 0.78, 0.48, 1.00 }

-- A stretchable frame from one picture: u, v are the corner's share of the picture (left/right, top, bottom), and the
-- numbers after them its size on the sheet. No middle row where top and bottom are 0.
local function nine(par, file, u, vt, vb, cw, ct, cb, layer)
    local set = { t = {} }
    local U, V = { 0, u, 1 - u, 1 }, (vt == 0) and { 0, 1 } or { 0, vt, 1 - vb, 1 }
    local rows = #V - 1
    for r = 1, rows do
        for c = 1, 3 do
            local x = par:CreateTexture(nil, layer or "BACKGROUND")
            x:SetTexture(DIR .. file)
            x:SetTexCoord(U[c], U[c + 1], V[r], V[r + 1])
            set.t[#set.t + 1] = x
            local l, rt = (c == 1) and 0 or (c == 2 and cw or nil), (c == 3) and 0 or (c == 2 and -cw or nil)
            local top, bot
            if rows == 1 then top, bot = 0, 0
            else
                top = (r == 1) and 0 or (r == 2 and -ct or nil)
                bot = (r == 3) and 0 or (r == 2 and cb or nil)
            end
            x.l, x.r, x.top, x.bot = l, rt, top, bot
            if l == nil then x:SetWidth(cw) elseif rt == nil then x:SetWidth(cw) end
            if rows == 3 and r == 1 then x:SetHeight(ct) elseif rows == 3 and r == 3 then x:SetHeight(cb) end
        end
    end
    function set:At(rel, o)
        o = o or 0
        for _, x in ipairs(self.t) do
            x:ClearAllPoints()
            if x.top and x.l then x:SetPoint("TOPLEFT", rel, "TOPLEFT", x.l - o, x.top + o) end
            if x.top and x.r then x:SetPoint("TOPRIGHT", rel, "TOPRIGHT", x.r + o, x.top + o) end
            if x.bot and x.l then x:SetPoint("BOTTOMLEFT", rel, "BOTTOMLEFT", x.l - o, x.bot - o) end
            if x.bot and x.r then x:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", x.r + o, x.bot - o) end
        end
        return self
    end
    function set:File(f) for _, x in ipairs(self.t) do x:SetTexture(DIR .. f) end end
    return set
end

local function T(par, size, col, kind, justify)
    local fs = par:CreateFontString(nil, "OVERLAY")
    GuildOS.Art.SetSerif(fs, size, "", kind or "serif")
    fs:SetTextColor(col[1], col[2], col[3])
    fs:SetJustifyH(justify or "LEFT"); fs:SetWordWrap(false)
    fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 0.95)
    return fs
end
local function pic(par, file, w, h, layer)
    local x = par:CreateTexture(nil, layer or "ARTWORK"); x:SetTexture(DIR .. file); x:SetSize(w, h)
    return x
end
local function tip(fr, fn)
    fr:SetScript("OnEnter", function(self)
        if self.Hot then self:Hot(true) end
        local title, body = fn(self)
        if not title then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(title, 1, 0.82, 0.2)
        if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    fr:SetScript("OnLeave", function(self) if self.Hot then self:Hot(false) end GameTooltip:Hide() end)
end

-- A square button of the answer and role rows. Its picture has room for the glow round it.
local function squareButton(par, w, h, label, size)
    local b = CreateFrame("Button", nil, par); b:SetSize(w, h)
    b.face = nine(b, "sq", 0.24, 0.24, 0.24, 32, 32, 32):At(b, 10)
    b.label = T(b, size or 32, CREAM, "serifBold", "CENTER"); b.label:SetText(label)
    function b:Paint()
        self.face:File(self.on and (self.dark and "sq_dark" or "sq_on") or (self.hot and not self.off and "sq_hot" or "sq"))
        self:SetAlpha(self.off and 0.45 or 1)
    end
    function b:Hot(v) self.hot = v; self:Paint() end
    return b
end
local function wideButton(par, w, label)
    local b = CreateFrame("Button", nil, par); b:SetSize(w, 58)
    b.face = nine(b, "wide", 0.14, 0, 0, 20, 0, 0):At(b, 0)
    b.label = T(b, 28, CREAM, "serifBold", "CENTER"); b.label:SetPoint("CENTER", 0, 1); b.label:SetText(label)
    function b:Hot(v) self.face:File(v and not self.off and "wide_hot" or "wide") end
    function b:Off(v) self.off = v and true or false; self:SetAlpha(v and 0.45 or 1); if v then self:Hot(false) end end
    return b
end

local ZONES = { Eastern = "E", Central = "C", Mountain = "M", Pacific = "P", Atlantic = "A", Alaskan = "AK" }
local function zone(ts)
    local z = date("%Z", ts)
    if type(z) ~= "string" then return "" end
    if z:match("^%u%u%u%u?$") then return " " .. z end
    local place, kind = z:match("^(%a+) (%a+) Time$")
    if place and ZONES[place] and (kind == "Standard" or kind == "Daylight") then return " " .. ZONES[place] .. kind:sub(1, 1) .. "T" end
    return ""
end
local function whenText(ts)
    local far = ts - GetServerTime() > 6 * 86400
    local clock = GuildOS:Clock(ts)
    local both = GuildOS:BothTimes(ts, true):match("^(.-) server %(")   -- another zone than the server's: its time too
    return date("%A", ts) .. (far and (", " .. date("%b ", ts) .. tonumber(date("%d", ts))) or "") .. ", " .. clock .. zone(ts) .. (both and (" (" .. both .. " server)") or "")
end
local function plural(n, w) return n .. " " .. w .. (n == 1 and "" or "s") end
local function untilText(ts)
    local s = ts - GetServerTime()
    if s <= 0 then return "Started" end
    local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
    if d > 0 then return "Starts in " .. plural(d, "day") .. (h > 0 and (" " .. plural(h, "hour")) or "") end
    if h > 0 then return "Starts in " .. plural(h, "hour") .. (m > 0 and (" " .. m .. " min") or "") end
    return "Starts in " .. math.max(1, m) .. " min"
end
-- The game's fonts have no emoji: they would show as boxes.
local function plain(s)
    s = tostring(s or ""):gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", ""):gsub("\226[\152-\158][\128-\191]", ""):gsub("\239\184\143", "")
    return (s:gsub("^%s+", ""))
end
local function short(n) return type(n) == "string" and (n:match("^([^-]+)") or n) or "" end

-- Add by Name: type part of a name, click the member, pick the role.
local function buildPicker(P, redraw)
    local f = CreateFrame("Frame", "OutlawOSRaidNightAdd", P.sheet)
    f:SetSize(620, 600); f:SetPoint("CENTER", 0, 0); f:SetFrameLevel(P.sheet:GetFrameLevel() + 60); f:EnableMouse(true); f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "OutlawOSRaidNightAdd") end
    nine(f, "panel", 0.09, 0.15, 0.09, 54, 74, 44):At(f, 0)
    local t = T(f, 36, GOLD, "serifBold"); t:SetPoint("LEFT", f, "TOPLEFT", 56, -40); t:SetText("Add by Name")
    local eb = CreateFrame("EditBox", nil, f); eb:SetSize(552, 50); eb:SetPoint("TOPLEFT", 34, -92); eb:SetAutoFocus(false); eb:SetMaxLetters(40)
    nine(eb, "track", 0.05, 0, 0, 18, 0, 0):At(eb, 0)
    GuildOS.Art.SetSerif(eb, 26, "", "serif"); eb:SetTextColor(CREAM[1], CREAM[2], CREAM[3]); eb:SetTextInsets(18, 18, 0, 0)
    local hint = T(eb, 26, SOFT); hint:SetPoint("LEFT", 18, 0); hint:SetText("Type a guild member's name")
    local rows, pick, role, pickFull, pickClass = {}, nil, "DPS", nil, nil
    local roleB, add = {}, nil
    local function paint()
        -- 2.30.01: read straight off the guild roster into the six rows, names that start with the text first, in the roster's
        -- order; nothing is copied, so opening this window costs nothing.
        local q = strtrim(eb:GetText() or ""):lower()
        hint:SetShown(q == "")
        local n = 0
        if q ~= "" then
            for pass = 1, 2 do
                for i = 1, (GetNumGuildMembers and GetNumGuildMembers() or 0) do
                    if n >= #rows then break end
                    local full, _, _, _, _, _, _, _, _, _, class = GetGuildRosterInfo(i)
                    local name = short(full)
                    local at = name:lower():find(q, 1, true)
                    if at and (at == 1) == (pass == 1) then
                        n = n + 1
                        local r = rows[n]
                        r.name, r.full, r.class = name, full, class
                    end
                end
            end
        end
        for i, r in ipairs(rows) do
            r:SetShown(i <= n)
            if i <= n then
                local cr, cg, cb = GuildOS:GetClassColor(r.class)
                r.fs:SetText(r.name); r.fs:SetTextColor(cr or 1, cg or 1, cb or 1)
                r.sel:SetShown(pick == r.name)
            else r.name = nil end
        end
        for k, b in pairs(roleB) do b.on = k == role; b:Paint() end
        add:Off(pick == nil)
        add.label:SetText(pick and ("Add " .. (pick:match("^%S+") or pick)) or "Add")
    end
    for i = 1, 6 do
        local r = CreateFrame("Button", nil, f); r:SetSize(552, 36); r:SetPoint("TOPLEFT", 34, -152 - (i - 1) * 37)
        r.sel = r:CreateTexture(nil, "BACKGROUND"); r.sel:SetColorTexture(1, 0.7, 0.2, 0.22); r.sel:SetAllPoints()
        local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetColorTexture(1, 0.9, 0.6, 0.10); hl:SetAllPoints()
        r.fs = T(r, 26, CREAM); r.fs:SetPoint("LEFT", 16, 0)
        r:SetScript("OnClick", function(self) pick, pickFull, pickClass = self.name, self.full, self.class; paint() end)
        rows[i] = r
    end
    for i, R in ipairs(ROLE) do
        local b = squareButton(f, 170, 84, R.one, 28); b.dark = true; b:SetPoint("TOPLEFT", 40 + (i - 1) * 186, -388)
        pic(b, R.icon, 44, 44):SetPoint("LEFT", 14, 0); b.label:SetPoint("CENTER", 24, 0)
        b:SetScript("OnClick", function() role = R.key; paint() end)
        roleB[R.key] = b
    end
    add = wideButton(f, 330, "Add"); add:SetPoint("BOTTOMLEFT", 40, 34)
    add:SetScript("OnClick", function()
        if add.off or not pick or not P.event then return end
        if GuildOS.Calendar:Seat(P.event.id, pickFull, role, "yes", pickClass) then
            GuildOS:Print(string.format("%s is on the list for %s.", pick, tostring(P.event.title or "the raid")))
        end
        pick = nil; eb:SetText(""); paint(); redraw()
    end)
    -- 2.46.00: the backup sign-up on Discord (OutlawBot's !raid), pasted in one line.
    local disc = UI:CreateButton(f, "From Discord", 130, 26); disc:SetPoint("RIGHT", f, "TOPRIGHT", -40, -42)
    UI:AddTooltip(disc, "From Discord", { "Paste the list from OutlawBot's sign-up post (Copy for OutlawOS).", "Whoever answered in OutlawOS keeps that answer." })
    disc:SetScript("OnClick", function()
        local e = P.event
        if not e then return end
        GuildOS.EKO:TextPopup("Sign-ups from Discord", "Press Copy for OutlawOS on the bot's post, copy the line, paste it here, then Save.", "", function(t)
            local _, say = GuildOS.StaffKit:TakeSignups(t, e.id)
            if say then GuildOS:Print(say) end
            redraw()
        end)
    end)
    local done = wideButton(f, 190, "Done"); done:SetPoint("BOTTOMRIGHT", -40, 34); done:SetScript("OnClick", function() f:Hide() end)
    tip(add, function() return nil end); tip(done, function() return nil end)
    for _, b in pairs(roleB) do tip(b, function() return nil end) end
    eb:SetScript("OnTextChanged", function() paint() end)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    eb:SetScript("OnEnterPressed", function() local r = rows[1]; if r.name then pick, pickFull, pickClass = r.name, r.full, r.class; paint() end eb:ClearFocus() end)
    f:SetScript("OnHide", function() pick = nil end)
    f:SetScript("OnShow", function() pick = nil; eb:SetText(""); paint(); eb:SetFocus() end)
    return f
end

local TOP = 60   -- above the page
local function over(P, name, w, h, title)
    local f = CreateFrame("Frame", name, P.sheet)
    f:SetSize(w, h); f:SetPoint("CENTER"); f:SetFrameLevel(P.sheet:GetFrameLevel() + TOP); f:EnableMouse(true); f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, name) end
    nine(f, "panel", 0.09, 0.15, 0.09, 54, 74, 44):At(f, 0)
    f.title = T(f, 36, GOLD, "serifBold"); f.title:SetPoint("LEFT", f, "TOPLEFT", 56, -40); f.title:SetText(title or "")
    return f
end
local function none() return nil end

-- A click on a name: whisper, invite, and for who leads, the role, standby, a job, and off the list. Built on the first
-- click; one window for every name.
local JOB_ORDER = { "MT", "OT", "TH", "RH", "CC", "IN", "PU", "SU" }
local function buildMenu(P)
    local f = over(P, "OutlawOSRaidNightName", 560, 560)
    local all = {}
    local function b(w, x, y, label, fn, lead, on)
        local k = wideButton(f, w, label); k:SetHeight(50); k:SetPoint("TOPLEFT", x, y); k.lead, k.isOn = lead, on
        if w < 200 then GuildOS.Art.SetSerif(k.label, 24, "", "serifBold") end
        k:SetScript("OnClick", function() if not k.off then fn(); f:Hide() end end)
        tip(k, none); all[#all + 1] = k
        return k
    end
    local function target() return GuildOS.WhisperTarget and GuildOS:WhisperTarget(f.name) or f.name end
    b(236, 34, -92, "Whisper", function()
        if ChatFrame_SendTell then ChatFrame_SendTell(target()) elseif ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(target()) end
    end)
    b(236, 290, -92, "Invite", function() GuildOS.Compat.InviteUnit(target()) end)
    f.l1 = T(f, 26, SOFT); f.l1:SetPoint("TOPLEFT", 36, -158); f.l1:SetText("Move to")
    for i, x in ipairs({ { "TANK", "Tank" }, { "HEALER", "Healer" }, { "DPS", "Damage" }, { "wait", "Standby" } }) do
        b(118, 34 + (i - 1) * 125, -190, x[2], function() P.Place(f.key, f.name, x[1]) end, true, function() return f.at == x[1] end)
    end
    f.miss = CreateFrame("Button", nil, f); f.miss:SetSize(360, 28); f.miss:SetPoint("TOPRIGHT", -38, -158)
    f.miss.fs = T(f.miss, 22, { 1, 0.60, 0.33 }, nil, "RIGHT"); f.miss.fs:SetPoint("RIGHT")
    tip(f.miss, function() return "No-shows", "Counted on your computer from the raid reports, and shown to raid leaders only. Click to excuse the latest one." end)
    f.miss:SetScript("OnClick", function() GuildOS.RaidNight:Excuse(f.name); f:Missed() end)
    function f:Missed()
        local n, miss, last = GuildOS.RaidNight:Shows(self.name)
        self.miss:SetShown(self.leads and miss > 0)
        if miss > 0 then self.miss.fs:SetText(string.format("Missed %d of %d raids, last %s", miss, n, date("%b %d", last.when))) end
    end
    f.l2 = T(f, 26, SOFT); f.l2:SetPoint("TOPLEFT", 36, -256); f.l2:SetText("Job (click again to clear)")
    for i, code in ipairs(JOB_ORDER) do
        local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
        b(236, 34 + col * 256, -288 - line * 53, GuildOS.Calendar.JOBS[code], function()
            local e = P.event; local a = e and e.rsvps and e.rsvps[f.key]
            if a then GuildOS.Calendar:Seat(e.id, a.name or f.name, a.role, a.status == "wait" and "wait" or "yes", a.class, { q = a.q, job = a.job ~= code and code or false }) end
        end, true, function() return f.job == code end)
    end
    f.off = b(236, 34, -503, "Take off list", function() local a = P.event and P.event.rsvps[f.key]; if a then GuildOS.Calendar:Seat(P.event.id, a.name or f.name, a.role, "no", a.class) end end, true)
    b(236, 290, -503, "Close", function() end)
    function f:Open(row)
        self.key, self.name, self.at = row.key, row.name, row.at
        local a = P.event and P.event.rsvps and P.event.rsvps[row.key]
        self.job = a and a.job
        self.title:SetText(row.name)
        local lead = P.event and not P.past and GuildOS.Calendar:MaySeat(P.event) and a ~= nil
        for _, k in ipairs(all) do
            k:SetShown(lead or not k.lead)
            k:Off(false)
            local c = k.isOn and k.isOn() and GOLD or CREAM; k.label:SetTextColor(c[1], c[2], c[3])
        end
        self.leads = P.event and GuildOS.Calendar:MaySeat(P.event) or false
        self:Missed()
        self.l1:SetShown(lead); self.l2:SetShown(lead); self:SetHeight(lead and 572 or 240)
        local close = all[#all]; close:ClearAllPoints(); close:SetPoint("BOTTOMRIGHT", -34, 22)
        self:Show()
    end
    return f
end

-- The boss notes: one text, put together when it opens and let go of when it closes.
local function buildNotes(P)
    local f = over(P, "OutlawOSRaidNightBosses", 1120, 720)
    f.text = T(f, 25, CREAM); f.text:SetPoint("TOPLEFT", 40, -92); f.text:SetWidth(1040); f.text:SetWordWrap(true); f.text:SetSpacing(5)
    local c = wideButton(f, 170, "Close"); c:SetPoint("BOTTOMRIGHT", -34, 22); tip(c, none); c:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnShow", function()
        local i = P.event and GuildOS.RaidNight.Info(P.event.title)
        f.title:SetText(P.event and tostring(P.event.title) or "")
        f.text:SetText(i and ((i.more and ("|cff9fd8ff" .. i.more .. "|r\n") or "") .. i.notes):gsub("([^|\n]+)|([^\n]+)", "|cffffd14d%1:|r %2") or "")
        f:SetHeight(math.max(320, math.min(P.H - 20, (f.text:GetStringHeight() or 500) + 190)))
    end)
    f:SetScript("OnHide", function() f.text:SetText("") end)
    return f
end

-- After the raid, in the place of Your Spot: bosses, time, who came, loot, stars, and the next raid with its sign-up.
local function buildRecap(P, L1)
    local RN, Cal = GuildOS.RaidNight, GuildOS.Calendar
    local f = CreateFrame("Frame", nil, L1); f:SetAllPoints()
    f.head = T(f, 40, GOLD, "serifBold", "CENTER"); f.head:SetPoint("CENTER", f, "TOP", 0, -112)
    f.text = T(f, 23, CREAM); f.text:SetPoint("TOPLEFT", 34, -142); f.text:SetWordWrap(true); f.text:SetSpacing(2)
    f.ask = T(f, 28, CREAM); f.ask:SetPoint("BOTTOMLEFT", 34, 206)
    f.star = {}
    for i = 1, 5 do
        local b = squareButton(f, 56, 50, tostring(i), 28); b:SetPoint("BOTTOMRIGHT", -34 - (5 - i) * 66, 194); b.label:SetPoint("CENTER")
        b:SetScript("OnClick", function() if P.event then RN:Rate(P.event, i) end end)
        tip(b, function() return i .. " out of 5", "Only whoever leads this raid sees the answers." end)
        f.star[i] = b
    end
    f.box = CreateFrame("Frame", nil, f); f.box:SetPoint("BOTTOMLEFT", 10, 10); f.box:SetPoint("BOTTOMRIGHT", -10, 10); f.box:SetHeight(168)
    nine(f.box, "box", 0.07, 0.17, 0.17, 42, 38, 38):At(f.box, 0)
    f.n1 = T(f.box, 32, GOLD, "serifBold"); f.n1:SetPoint("TOPLEFT", 46, -14)
    f.n2 = T(f.box, 27, CREAM); f.n2:SetPoint("TOPLEFT", 46, -52)
    f.go = wideButton(f.box, 260, "Sign Up"); f.go:SetPoint("BOTTOM", 0, 14); tip(f.go, none)
    f.go:SetScript("OnClick", function()
        local e = f.nextRaid
        if not e then return end
        local role = RN:LastRole()
        if not Cal:MyRsvp(e) and role and not Cal:IsWebEvent(e) then RN:Answer(e, "yes", role) end
        P.id = e.id; P.role = nil; P.Draw()
    end)
    return f
end

function GuildOS:CreateRaidNightPage(host)
    local RN, Cal = GuildOS.RaidNight, GuildOS.Calendar
    local P = { off = 0, id = nil, role = nil, bring = {}, wait = {} }
    local S = CreateFrame("Frame", nil, host); S:SetPoint("TOPLEFT"); P.sheet = S
    local draw

    ------------------------------------------------------------------ the banner
    local ban = CreateFrame("Frame", nil, S); ban:SetPoint("TOPLEFT", 14, -4); ban:SetPoint("TOPRIGHT", -14, -4); ban:SetHeight(160)
    local bt = ban:CreateTexture(nil, "BACKGROUND"); bt:SetTexture(DIR .. "banner"); bt:SetAllPoints()
    P.title = T(ban, 58, GOLD, "serifBold", "CENTER"); P.title:SetPoint("CENTER", ban, "TOP", 0, -46); P.title:SetWidth(560)
    P.lead = T(ban, 36, CREAM, nil, "CENTER"); P.start = T(ban, 36, CREAM, nil, "CENTER"); P.whenT = T(ban, 36, CREAM, nil, "CENTER")
    P.b1 = pic(ban, "rule_v", 8, 44); P.b2 = pic(ban, "rule_v", 8, 44)
    P.start:SetPoint("CENTER", ban, "TOP", 0, -121)
    local tb = CreateFrame("Button", nil, ban); tb:SetSize(560, 74); tb:SetPoint("CENTER", ban, "TOP", 0, -46); P.titleB = tb
    tip(tb, function() if P.event and not P.past then return tostring(P.event.title), "Shift-click to link this raid in chat. Anyone with OutlawOS can click it to sign up." end end)
    tb:SetScript("OnClick", function()
        if not (P.event and IsShiftKeyDown and IsShiftKeyDown()) then return end
        local t = "[Raid: " .. tostring(P.event.title):gsub("[|%c%]]", "") .. "]"
        local eb = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
        if eb then eb:Insert(t) elseif ChatFrame_OpenChat then ChatFrame_OpenChat("/g " .. t) end
    end)
    P.b1:SetPoint("RIGHT", P.start, "LEFT", -42, 0); P.b2:SetPoint("LEFT", P.start, "RIGHT", 42, 0)
    P.whenT:SetPoint("RIGHT", P.b1, "LEFT", -42, 0); P.lead:SetPoint("LEFT", P.b2, "RIGHT", 42, 0)
    local function arrow(txt, side, step)
        local b = CreateFrame("Button", nil, ban); b:SetSize(54, 60); b:SetPoint("CENTER", ban, side < 0 and "LEFT" or "RIGHT", side * -96, -4)
        b.fs = T(b, 54, GOLD, "serifBold", "CENTER"); b.fs:SetPoint("CENTER", 0, 4); b.fs:SetText(txt)
        function b:Hot(v) self.fs:SetTextColor(1, v and 0.95 or 0.82, v and 0.7 or 0.30) end
        tip(b, function() return step > 0 and "Next raid" or "Earlier raid" end)
        b:SetScript("OnClick", function()
            local list = RN:Raids()
            for i, e in ipairs(list) do if e.id == P.id and list[i + step] then P.id = list[i + step].id; P.off = 0; P.role = nil; P.also = nil; P.first = nil; break end end
            if P.menu then P.menu:Hide() end
            draw()
        end)
        return b
    end
    P.prev, P.next = arrow("\226\128\185", -1, -1), arrow("\226\128\186", 1, 1)

    ------------------------------------------------------------------ the leader's bar
    local bar = CreateFrame("Frame", nil, S); bar:SetPoint("BOTTOMLEFT", 14, 8); bar:SetPoint("BOTTOMRIGHT", -14, 8); bar:SetHeight(90)
    P.bar = bar
    nine(bar, "bar", 0.06, 0, 0, 56, 0, 0):At(bar, 0)
    pic(bar, "ic_crown", 66, 66):SetPoint("LEFT", 50, 1)
    local rl = T(bar, 35, GOLD, "serifBold"); rl:SetPoint("LEFT", 124, 0); rl:SetText("Raid Leader Tools")
    pic(bar, "rule_v", 8, 58):SetPoint("LEFT", 406, 0)
    P.addB = wideButton(bar, 226, "Add by Name"); P.addB:SetPoint("LEFT", 430, 0)
    P.invB = wideButton(bar, 176, "Invite All"); P.invB:SetPoint("LEFT", P.addB, "RIGHT", 14, 0)
    P.copyB = wideButton(bar, 262, "Copy for Discord"); P.copyB:SetPoint("LEFT", P.invB, "RIGHT", 14, 0)
    P.lockB = wideButton(bar, 186, "Lock Roster"); GuildOS.Art.SetSerif(P.lockB.label, 25, "", "serifBold"); P.lockB:SetPoint("LEFT", P.copyB, "RIGHT", 14, 0)
    tip(P.lockB, function()
        if Cal.IsLocked(P.event) then return "Unlock Roster", "Sign-ups count again, in the order they came." end
        return "Lock Roster", "New sign-ups go to standby from now on. You can still move people yourself."
    end)
    P.lockB:SetScript("OnClick", function() if P.event and not P.lockB.off then Cal:Lock(P.event.id, not Cal.IsLocked(P.event)) end end)
    P.editB = wideButton(bar, 170, "Edit Raid"); P.editB:SetPoint("RIGHT", -46, 0)
    pic(bar, "rule_v", 8, 58):SetPoint("RIGHT", P.editB, "LEFT", -14, 0)
    tip(P.addB, function() return "Add by Name", "Put a guild member on the list yourself, for people who can't use OutlawOS. Click a name on the roster for everything else." end)
    tip(P.invB, function() return "Invite All", "Invites everyone on the roster who is online, and turns the party into a raid. Standby is not invited." end)
    tip(P.copyB, function() return "Copy for Discord", "The raid, its time and who is in, ready to paste." end)
    tip(P.editB, function() return "Edit Raid", "Opens the calendar's editor: time, spots, notes and repeats." end)
    P.addB:SetScript("OnClick", function()
        if P.addB.off or not P.event then return end
        P.picker = P.picker or buildPicker(P, draw)
        P.picker:SetShown(not P.picker:IsShown())
    end)
    P.invB:SetScript("OnClick", function() if P.event and not P.invB.off then RN:InviteAll(P.event) end end)
    P.copyB:SetScript("OnClick", function()
        if P.event and GuildOS.EKO and GuildOS.EKO.TextPopup then
            GuildOS.EKO:TextPopup("Copy for Discord", "Ctrl+C to copy, then paste it in Discord.", RN:DiscordText(P.event))
        end
    end)
    P.editB:SetScript("OnClick", function() if not P.editB.off then GuildOS.OpenEventEditor(P.event) end end)

    ------------------------------------------------------------------ your spot
    local L1 = CreateFrame("Frame", nil, S); P.left = L1
    nine(L1, "panel", 0.09, 0.15, 0.09, 54, 74, 44):At(L1, 0)
    local yt = T(L1, 42, GOLD, "serifBold"); yt:SetPoint("LEFT", L1, "TOPLEFT", 58, -40); P.spotT = yt
    local B = CreateFrame("Frame", nil, L1); B:SetAllPoints(); P.body = B
    P.status = T(B, 48, GOLD, "serifBold", "CENTER"); P.status:SetPoint("CENTER", B, "TOP", 0, -108)
    P.alert = T(B, 25, { 1, 0.70, 0.35 }, nil, "CENTER"); P.alert:SetPoint("CENTER", B, "TOP", 0, -148)
    local function role() return P.role end
    local function answer(status, late)
        local e = P.event
        if not e then return end
        if Cal:IsWebEvent(e) then GuildOS:Print("Sign-ups for this raid are on the website.") return end
        if status == "yes" and not role() and not e.noRole then P.needRole = true; draw() return end
        RN:Answer(e, status, role(), late, P.also and P.also ~= "" and P.also or nil, P.first)
        draw()
    end
    P.ans = {}
    for i, a in ipairs({ { "in", "I'm In", "yes" }, { "late", "Late", "yes", true }, { "maybe", "Maybe", "tentative" }, { "no", "Can't", "no" } }) do
        local b = squareButton(B, 140, 96, a[2], 33); b.label:SetPoint("CENTER", 0, 1)
        b:SetScript("OnClick", function() if not b.off then answer(a[3], a[4]) end end)
        P.ans[i] = b; b.key = a[1]
    end
    local ATIP = { ["in"] = "You'll be there on time.", late = "You keep your spot, and the raid leader sees you'll be late.",
        maybe = "You don't take a spot. Come back and press I'm In when you know.", no = "You won't be there. Your spot goes to the next in line." }
    for _, b in ipairs(P.ans) do tip(b, function() return b.label:GetText(), ATIP[b.key] end) end
    P.roles = {}
    for i, R in ipairs(ROLE) do
        local b = squareButton(B, 166, 130, R.one, 32); b.dark = true
        pic(b, R.icon, 70, 70):SetPoint("TOP", 0, -14); b.label:SetPoint("BOTTOM", 0, 12)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, btn)
            if b.off or not P.event then return end
            local letter = R.key:sub(1, 1)
            if btn == "RightButton" then   -- a role they could play too
                if P.role == R.key then return end
                local mine = Cal:MyRsvp(P.event)
                local have = mine and mine.also or P.also or ""
                have = have:find(letter, 1, true) and have:gsub(letter, "") or (have .. letter):sub(-2)
                P.also = have
                if mine and mine.status ~= "no" then RN:Answer(P.event, mine.status == "tentative" and "tentative" or "yes", mine.role, mine.late, have ~= "" and have or false) end
                draw() return
            end
            if P.also then P.also = P.also:gsub(letter, "") end
            P.role = R.key; P.needRole = nil
            local mine = Cal:MyRsvp(P.event)
            if mine and mine.status ~= "no" and mine.role ~= R.key then
                RN:Answer(P.event, mine.status == "wait" and "yes" or mine.status, R.key, mine.late, mine.also and mine.also:gsub(letter, "") or nil)
            end
            if mine and RN:IsWeekly(P.event) then RN:SetWeekly(P.event, R.key) end
            draw()
        end)
        tip(b, function()
            local mine = P.event and Cal:MyRsvp(P.event)
            return R.one, mine and mine.status ~= "no" and "Changing your role puts you at the end of that role's line.\n\nRight-click if you could play this one too." or "The role you'll play in this raid.\n\nRight-click if you could play this one too."
        end)
        P.roles[i] = b; b.key = R.key
    end
    local wk = CreateFrame("Button", nil, B); wk:SetSize(290, 52); P.week = wk
    wk.box = pic(wk, "check0", 50, 50); wk.box:SetPoint("LEFT", 0, 0)
    wk.fs = T(wk, 28, CREAM); wk.fs:SetPoint("LEFT", 60, 0); wk.fs:SetText("Sign me up weekly")
    tip(wk, function() return "Sign me up every week", "Each week you're signed up for this raid by yourself when you log in, in the role you picked. Can't make it once? Press Can't for that week." end)
    wk:SetScript("OnClick", function()
        local e = P.event
        if not e or wk.off then return end
        if RN:IsWeekly(e) then RN:SetWeekly(e, nil)
        elseif not role() then P.needRole = true
        else
            RN:SetWeekly(e, role())
            if not Cal:MyRsvp(e) then RN:Answer(e, "yes", role()) end
        end
        draw()
    end)
    local fi = CreateFrame("Button", nil, B); fi:SetSize(250, 52); P.firstB = fi
    fi.box = pic(fi, "check0", 50, 50); fi.box:SetPoint("LEFT", 0, 0)
    fi.fs = T(fi, 28, CREAM); fi.fs:SetPoint("LEFT", 60, 0); fi.fs:SetText("My first time")
    tip(fi, function() return "My first time here", "The raid leader sees you're new to this raid, so people can help you out." end)
    fi:SetScript("OnClick", function()
        if not P.event or fi.off then return end
        local mine = Cal:MyRsvp(P.event)
        P.first = not (mine and mine.first or (not mine and P.first)) and true or false
        if not P.first and RN.NotFirst then RN:NotFirst(P.event) end
        if mine and mine.status ~= "no" then RN:Answer(P.event, mine.status == "tentative" and "tentative" or "yes", mine.role, mine.late, nil, P.first) end
        draw()
    end)
    local box = CreateFrame("Frame", nil, B); P.box = box
    nine(box, "box", 0.07, 0.17, 0.17, 42, 38, 38):At(box, 0)
    local wt = T(box, 32, GOLD, "serifBold"); wt:SetPoint("TOPLEFT", 46, -10); P.bringT = wt
    box:EnableMouse(true)
    tip(box, function()
        local note = P.event and strtrim(tostring(P.event.note or "")) or ""
        if note ~= "" then return P.bringT:GetText(), plain(note) end
    end)
    P.bossB = wideButton(box, 160, "Boss Notes"); P.bossB:SetHeight(42); P.bossB:SetPoint("TOPRIGHT", -34, -10); GuildOS.Art.SetSerif(P.bossB.label, 24, "", "serifBold")
    tip(P.bossB, function() return "Boss Notes", "A quick line for each boss." end)
    P.bossB:SetScript("OnClick", function() P.notes = P.notes or buildNotes(P); P.notes:SetShown(not P.notes:IsShown()) end)
    for i = 1, 6 do
        local dot, fs = pic(box, "ic_dot", 16, 16), T(box, 26, CREAM)
        fs:SetPoint("TOPLEFT", 76, -47 - (i - 1) * 28); fs:SetPoint("RIGHT", box, "RIGHT", -24, 0); dot:SetPoint("RIGHT", fs, "LEFT", -14, 0)
        P.bring[i] = { dot = dot, fs = fs }
    end

    ------------------------------------------------------------------ the roster
    local R1 = CreateFrame("Frame", nil, S); P.right = R1
    nine(R1, "panel", 0.09, 0.15, 0.09, 54, 74, 44):At(R1, 0)
    P.rosterT = T(R1, 42, GOLD, "serifBold"); P.rosterT:SetPoint("LEFT", R1, "TOPLEFT", 58, -40)
    P.maybeT = T(R1, 26, SOFT, nil, "RIGHT"); P.maybeT:SetPoint("RIGHT", R1, "TOPRIGHT", -64, -40)
    local mt = CreateFrame("Frame", nil, R1); mt:SetSize(560, 50); mt:SetPoint("RIGHT", R1, "TOPRIGHT", -60, -40); mt:EnableMouse(true)
    tip(mt, function()
        if not P.event or P.past then return nil end
        local line, who = Cal:Lineup(P.event), nil
        for _, m in ipairs(line.maybe) do who = (who and who .. ", " or "Maybe: ") .. short(m.name) end
        return "Who's coming", (who and who .. "\n\n" or "") .. RN.BUFF_TIP
    end)
    P.cols = {}
    for i, R in ipairs(ROLE) do
        local c = { def = R }
        c.top = CreateFrame("Frame", nil, R1); c.top:SetHeight(84)
        c.lab = T(c.top, 31, CREAM); c.lab:SetPoint("TOPLEFT", 0, -2); c.lab:SetText(R.many)
        c.num = T(c.top, 31, CREAM, nil, "RIGHT"); c.num:SetPoint("TOPRIGHT", 0, -2)
        c.track = CreateFrame("Frame", nil, c.top); c.track:SetPoint("BOTTOMLEFT", 0, 8); c.track:SetPoint("BOTTOMRIGHT", 0, 8); c.track:SetHeight(32)
        nine(c.track, "track", 0.05, 0, 0, 16, 0, 0):At(c.track, 0)
        c.fill = c.track:CreateTexture(nil, "ARTWORK"); c.fill:SetTexture(DIR .. R.fill); c.fill:SetPoint("TOPLEFT", 7, -5); c.fill:SetPoint("BOTTOMLEFT", 7, 5)
        c.body = CreateFrame("Frame", nil, R1)
        c.head = T(c.body, 33, R.col, "serifBold"); c.head:SetPoint("TOPLEFT", 0, 0); c.head:SetText(R.many)
        c.rows = {}
        if i > 1 then c.r1 = pic(R1, "rule_v", 7, 80); c.r2 = pic(R1, "rule_v", 7, 200) end
        P.cols[i] = c
    end
    P.h1, P.h2, P.h3 = pic(R1, "rule_h", 900, 7), pic(R1, "rule_h", 900, 7), pic(R1, "rule_h", 900, 7)
    P.more = T(R1, 24, SOFT, nil, "RIGHT")
    P.stand = CreateFrame("Frame", nil, R1)
    local st = T(P.stand, 32, GOLD, "serifBold"); st:SetPoint("TOPLEFT", 0, -4); st:SetText("Standby")
    P.standNone = T(P.stand, 27, SOFT); P.standNone:SetPoint("TOPLEFT", 6, -44)
    P.none = CreateFrame("Frame", nil, R1); P.none:EnableMouse(true)
    P.noneT = T(P.none, 31, CREAM); P.noneT:SetPoint("LEFT", 0, 0)
    P.remB = wideButton(R1, 196, "Remind")
    tip(P.remB, function() return "Remind", "Posts one line in guild chat about this raid." end)
    P.remB:SetScript("OnClick", function()
        if P.remB.off or not P.event then return end
        Cal:PostReminder(P.event); draw()
    end)
    tip(P.none, function()
        local n = P.missing
        if P.past or not n or #n == 0 then return nil end
        local show = {}
        for i = 1, math.min(#n, 40) do show[i] = n[i] end
        return "No answer yet", table.concat(show, ", ") .. (#n > 40 and (" and " .. (#n - 40) .. " more") or "")
    end)
    R1:EnableMouseWheel(true)
    R1:SetScript("OnMouseWheel", function(_, d) P.off = math.max(0, math.min(P.maxOff or 0, P.off - d * 2)); draw() end)

    ------------------------------------------------------------------ no raid planned
    local em = CreateFrame("Frame", nil, S); P.empty = em; em:SetSize(900, 360)
    nine(em, "box", 0.07, 0.17, 0.17, 60, 54, 54):At(em, 0)
    pic(em, "ic_dps", 90, 90):SetPoint("TOP", 0, -44)
    local e1 = T(em, 46, GOLD, "serifBold", "CENTER"); e1:SetPoint("TOP", 0, -146); e1:SetText("No raid is planned yet")
    local e2 = T(em, 30, CREAM, nil, "CENTER"); e2:SetPoint("TOP", 0, -206); e2:SetText("When a raid goes on the calendar, you sign up for it here.")
    P.plan = wideButton(em, 260, "Plan a Raid"); P.plan:SetPoint("BOTTOM", 0, 40)
    tip(P.plan, function() return nil end)
    P.plan:SetScript("OnClick", function() GuildOS.OpenEventEditor(nil) end)

    -- A name moves to a role or to standby: by the menu, or dropped there. A full role makes room: its last one waits.
    function P.Place(key, name, where)
        local e = P.event
        local a = e and e.rsvps and e.rsvps[key]
        if not a or P.past or not Cal:MaySeat(e) then return end
        if where == "wait" then Cal:Seat(e.id, a.name or name, a.role, "wait", a.class, { q = a.q }) return end
        local line = Cal:Lineup(e)
        local list, cap, q = line[where], line.cap[where], tonumber(a.q) or tonumber(a.ts)
        for _, x in ipairs(list) do if x.key == key then return end end   -- already in it
        if #list > 0 and ((cap and #list >= cap) or (line.size > 0 and line.total >= line.size)) then q = math.min(q, list[1].q - 1) end
        if Cal.IsLocked(e) then q = math.min(q, e.lock.at) end
        Cal:Seat(e.id, a.name or name, where, "yes", a.class, { q = q })
    end
    -- What is being dragged, beside the cursor. Its OnUpdate runs only while something is.
    local ghost
    local function dragStop()
        if not ghost or not ghost.key then return end
        local key, name = ghost.key, ghost.name
        ghost.key = nil; ghost:SetScript("OnUpdate", nil); ghost:Hide()
        for _, c in ipairs(P.cols) do if c.body:IsMouseOver() or c.top:IsMouseOver() then P.Place(key, name, c.def.key) return end end
        if P.stand:IsMouseOver() then P.Place(key, name, "wait") end
    end
    local function follow(self)
        local x, y = GetCursorPosition()
        local sc = S:GetEffectiveScale()
        self:ClearAllPoints(); self:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / sc + 14, y / sc)
    end
    local function dragStart(r)
        if P.past or not (r.key and P.event and Cal:MaySeat(P.event)) then return end
        if not ghost then
            ghost = CreateFrame("Frame", nil, S); ghost:SetSize(10, 30); ghost:SetFrameLevel(S:GetFrameLevel() + TOP + 20)
            ghost.fs = T(ghost, 30, GOLD, "serifBold"); ghost.fs:SetPoint("LEFT")
        end
        ghost.key, ghost.name = r.key, r.name
        ghost.fs:SetText(r.name); ghost:Show(); ghost:SetScript("OnUpdate", follow)
        GameTooltip:Hide()
    end
    local function rowTip(r)
        local e = P.event
        local a = r.key and e and e.rsvps and e.rsvps[r.key]
        if not a then return nil end
        local t = {}
        if a.class then t[1] = a.class:sub(1, 1) .. a.class:sub(2):lower() end
        if a.job then t[#t + 1] = "Job: " .. Cal.JOBS[a.job] end
        if a.also then t[#t + 1] = "Can also play: " .. a.also:gsub("T", "Tank "):gsub("H", "Healer "):gsub("D", "Damage ") end
        if a.first then t[#t + 1] = "First time in this raid." end
        if a.late then t[#t + 1] = "Coming late." end
        local info = RN.Info(e.title)
        if info and info.item and not (info.one and not a.key) then t[#t + 1] = a.key and ("Has the " .. info.has .. ".") or a.key == false and ("Doesn't have the " .. info.has .. " yet.") or nil end
        if RN.Shows and Cal:MaySeat(e) then
            local n, miss = RN:Shows(r.name)
            if miss > 0 then t[#t + 1] = string.format("|cffff9a55Missed %d of the last %d raids they signed up for.|r Only raid leaders see this.", miss, n) end
        end
        if P.sat and P.sat[r.name] and r.at == "wait" then t[#t + 1] = "|cffffd14dSat out last time.|r A fair pick when a spot opens." end
        if a.by then t[#t + 1] = "Placed by " .. short(a.by) .. "." end
        if not P.past then t[#t + 1] = Cal:MaySeat(e) and "Click for more. Drag to another role or to standby." or "Click to whisper or invite." end
        return r.name, table.concat(t, "\n")
    end
    local function rowClick(r)
        if not r.key then return end
        P.menu = P.menu or buildMenu(P)
        P.menu:Open(r)
    end
    -- One line of a list: a dot for who is online, the name, tags, and its number, with an hourglass for who comes late.
    local function row(par, list, i)
        local r = list[i]
        if r then return r end
        r = CreateFrame("Button", nil, par); r:RegisterForClicks("LeftButtonUp", "RightButtonUp"); r:RegisterForDrag("LeftButton")
        r.mine = r:CreateTexture(nil, "BACKGROUND"); r.mine:SetColorTexture(1, 0.75, 0.25, 0.20); r.mine:SetAllPoints(); r.mine:Hide()
        r.dot = pic(r, "ic_dot", 15, 15); r.dot:SetDesaturated(true); r.dot:SetVertexColor(0.45, 1, 0.45); r.dot:SetPoint("LEFT", -4, 0)
        r.fs = T(r, 30, CREAM); r.fs:SetPoint("LEFT", 14, 0)
        r.num = T(r, 30, CREAM, nil, "RIGHT"); r.num:SetPoint("RIGHT", 0, 0)
        r.late = pic(r, "ic_wait", 22, 22)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetColorTexture(1, 0.9, 0.6, 0.08); r.hl:SetAllPoints()
        tip(r, rowTip)
        r:SetScript("OnClick", rowClick); r:SetScript("OnDragStart", dragStart); r:SetScript("OnDragStop", dragStop)
        list[i] = r
        return r
    end
    -- The entry's own words are kept, never the entry: Lineup fills those again.
    local function setRow(r, a, where)
        r.key, r.name, r.at = a.key, short(a.name), where
        r.mine:SetShown(P.me == r.name); r.dot:SetShown(RN.online[r.name] == true and not P.past)
    end
    local function tags(a, info, tight)
        local t = short(a.name)
        if tight then t = t:match("^%S+") or t end   -- two columns: the first name; pointing at it shows the rest
        if a.job then t = t .. " |cffffd14d" .. a.job .. "|r" end
        if a.first then t = t .. " |cff7fe08fnew|r" end
        if a.also and not tight and #t < 16 then t = t .. " |cff9a9184+" .. a.also:lower() .. "|r" end
        if info and info.item and not P.past then
            if info.one then if a.holds then t = t .. " |cffffd14dkey|r" end
            elseif a.holds == false then t = t .. " |cffff6a55no key|r" end
        end
        return t
    end

    ------------------------------------------------------------------ layout and drawing
    local function layout()
        local w, h = host:GetWidth() or 0, host:GetHeight() or 0
        if w < 50 or h < 50 then return false end
        local s = math.min(w / DESIGN_W, h / DESIGN_H)
        P.W, P.H = w / s, h / s
        S:SetScale(s); S:SetSize(P.W, P.H)
        return true
    end

    local function drawLeft(e, line)
        local where, n, mine = RN:Spot(e, line)
        local web, block = Cal:IsWebEvent(e), Cal:SignupBlock(e)
        if mine and mine.role and where ~= "no" and not P.roleTouched then P.role = mine.role end
        P.role = P.role or RN:LastRole()
        local rn = RN.ROLE_NAME[mine and mine.role or P.role or ""]
        local cap = mine and line.cap[mine.role or "DPS"]
        local txt
        if P.needRole then txt = "Pick your role first"
        elseif web then txt = "Sign up on the website"
        elseif where == "in" then txt = (mine.late and "In, coming late! " or "You're in! ") .. (rn and (rn .. " " .. n .. (cap and (" of " .. cap) or "")) or "")
        elseif where == "wait" then txt = "Standby, " .. (n == 1 and "next" or ("#" .. n)) .. " in line" .. (rn and (" for " .. rn) or "")
        elseif where == "maybe" then txt = "You're a maybe"
        elseif where == "no" then txt = mine.by and "You're not on the list" or "You can't make it"
        elseif block then txt = "Sign-ups are closed"
        else txt = "Are you coming?" end
        P.status:SetText(txt)
        -- One line under it, the most pressing thing: a clash, a key that is missing, the job, a lock.
        local key, info = RN:Key(e)
        local clash = where ~= "no" and RN:Overlap(e)
        local warn, good = nil, nil
        if clash then warn = "Clashes with " .. tostring(clash.title or "another event") .. " at " .. GuildOS:Clock(clash.when)
        elseif key == "bank" then warn = "Your " .. info.has .. " is in the bank"
        elseif key == false and not info.one and where ~= "no" then warn = "You still need the " .. info.has
        elseif info and (UnitLevel("player") or 0) < info.level and where ~= "no" then warn = "You need to be level " .. info.level
        elseif mine and mine.job then good = "Your job: " .. Cal.JOBS[mine.job]
        elseif Cal.IsLocked(e) and where ~= "in" then warn = "The roster is locked: new sign-ups go to standby"
        elseif info and info.one and key == true then good = "You have the " .. info.has .. ". Bring it!" end
        P.alert:SetText(warn or good or "")
        if warn then P.alert:SetTextColor(1, 0.66, 0.36) else P.alert:SetTextColor(0.55, 0.90, 0.45) end
        local W = P.leftW
        -- Long lines step down in size so they never leave the panel.
        local size = 48
        GuildOS.Art.SetSerif(P.status, size, "", "serifBold")
        while size > 30 and (P.status:GetStringWidth() or 0) > W - 60 do size = size - 3; GuildOS.Art.SetSerif(P.status, size, "", "serifBold") end
        local sel = where == "in" and (mine.late and "late" or "in") or (where == "wait" and (mine.late and "late" or "in")) or where
        local gap, bw = 14, (W - 52 - 3 * 14) / 4
        for i, b in ipairs(P.ans) do
            b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("TOPLEFT", 26 + (i - 1) * (bw + gap), -170)
            b.on = sel == b.key; b.off = web or (block and b.key ~= "no") or false; b:Paint()
        end
        local rw = math.min(178, (W - 100) / 3 - 24)
        local rg = (W - 100 - 3 * rw) / 2
        for i, b in ipairs(P.roles) do
            b:SetWidth(rw); b:ClearAllPoints(); b:SetPoint("TOPLEFT", 50 + (i - 1) * (rw + rg), -294)
            b.on = P.role == b.key and not e.noRole; b.off = web or e.noRole or false; b:Paint()
            local also = mine and mine.also or (not mine and P.also) or nil
            local too = not b.on and also ~= nil and also:find(b.key:sub(1, 1), 1, true) ~= nil
            b.label:SetText(too and ("or " .. ROLE[i].one) or ROLE[i].one)
            if too then b.label:SetTextColor(0.55, 0.90, 0.45) else b.label:SetTextColor(CREAM[1], CREAM[2], CREAM[3]) end
        end
        P.week:ClearAllPoints(); P.week:SetPoint("TOPLEFT", 40, -444)
        P.firstB:ClearAllPoints(); P.firstB:SetPoint("TOPRIGHT", -24, -444)
        -- Ticked by itself where this character has no kill or report of that raid; a click changes it.
        if P.first == nil and not mine and e and RN.LooksFirst then P.first = RN:LooksFirst(e) end
        P.firstB.off = web; P.firstB:SetAlpha(web and 0.45 or 1)
        P.firstB.box:SetTexture(DIR .. ((mine and mine.first or not mine and P.first) and "check1" or "check0"))
        P.week.off = web or not mine and block and true or false; P.week:SetAlpha(P.week.off and 0.45 or 1)
        P.week.box:SetTexture(DIR .. (RN:IsWeekly(e) and "check1" or "check0"))
        P.box:ClearAllPoints(); P.box:SetPoint("TOPLEFT", 10, -500); P.box:SetPoint("BOTTOMRIGHT", -10, 10)
        -- The raid's note, a line each; lines the box has no room for end in the last one it has.
        local lines = P.lines or {}; P.lines = lines; wipe(lines)
        local gate = info and ("Level " .. info.level .. (info.item and ((info.one and ". One person needs the " or ". Needs the ") .. info.has .. (key == true and " (you have it)" or "")) or ", no attunement")) or nil
        local min = info and info.level == 60 and GuildOS.Readiness and GuildOS.Readiness.GetMinIlvl and GuildOS.Readiness:GetMinIlvl()
        if min then
            local mineLvl = GetAverageItemLevel and select(2, GetAverageItemLevel())
            lines[1] = "Item level " .. min .. "+" .. (type(mineLvl) == "number" and mineLvl > 0 and (" (yours: " .. math.floor(mineLvl) .. ")") or "")
        end
        if gate then table.insert(lines, 1, gate) end
        local base = #lines
        P.bossB:SetShown(info ~= nil)
        local note = plain(e.note)
        P.bringT:SetText((note == "" or note:lower():find("bring", 1, true)) and "What to bring" or "Raid notes")
        for l in (note .. "\n"):gmatch("(.-)\n") do
            for part in (l .. ";"):gmatch("(.-);") do
                part = strtrim((part:gsub("^%s*\226\128\162%s*", ""):gsub("^%s*[%-%*]%s+", "")))
                if part ~= "" then lines[#lines + 1] = part end
            end
        end
        if #lines == base and base == 0 then lines[1] = Cal:MayEdit(e) and "Nothing listed. Add it as the note in Edit Raid." or "The raid leader hasn't listed anything." end
        local fit = math.max(1, math.min(#P.bring, math.floor((P.panelH - 510 - 60) / 28)))
        if #lines > fit then lines[fit] = table.concat(lines, "; ", fit); for i = #lines, fit + 1, -1 do lines[i] = nil end end
        for i, b in ipairs(P.bring) do
            local t = i <= fit and lines[i] or nil
            b.fs:SetText(t or ""); b.dot:SetShown(t ~= nil)
            -- Too long for the box: cut at a word, and the whole note shows on hover.
            local cut, room = t, P.leftW - 140
            while cut and #cut > 8 and (b.fs.GetUnboundedStringWidth and b.fs:GetUnboundedStringWidth() or 0) > room do
                cut = cut:match("^(.+)%s+%S+$") or cut:sub(1, 8)
                b.fs:SetText(cut:gsub("[;,%s]+$", "") .. "...")
            end
        end
    end

    local function drawRight(e, line)
        local W, Ht = P.rightW, P.panelH
        P.rosterT:SetText("Roster " .. line.total .. (line.size > 0 and (" / " .. line.size) or ""))
        local info = RN.Info(e.title)
        local top = Cal.IsLocked(e) and "|cffffd14dLocked|r" or nil
        if #line.maybe > 0 then top = (top and top .. "  " or "") .. plural(#line.maybe, "maybe") end
        local buffs = not P.past and RN:MissingBuffs(line)
        if buffs then top = (top and top .. "  " or "") .. "|cffffa85c" .. buffs .. "|r" end
        if info and info.one and not P.past and line.total > 0 then
            local has = false
            for _, R in ipairs(ROLE) do for _, a in ipairs(line[R.key]) do has = has or a.holds == true end end
            if not has then top = (top and top .. "  " or "") .. "|cffff6a55No " .. info.has .. "|r" end
        end
        P.maybeT:SetText(top or "")
        P.me = short(GuildOS.Compat.PlayerName())
        if not P.past then RN:Scan(e) end
        local boot, sh = 84, 92               -- the last strip and the standby strip
        local bodyTop = 188
        local bodyH = Ht - bodyTop - boot - sh - 18
        local most, dps = math.max(#line.TANK, #line.HEALER), #line.DPS
        local rh, fsz = 38, 30
        if math.max(most, dps) * rh > bodyH - 44 then rh, fsz = 30, 25 end
        local fit = math.max(1, math.floor((bodyH - 44) / rh))
        -- Damage that does not fit in one column takes two, and the others give it the room.
        local two = dps > fit
        if two then rh, fsz = 28, 23; fit = math.max(1, math.floor((bodyH - 44) / rh)) end
        P.maxOff = math.max(0, most - fit, dps - fit * (two and 2 or 1))
        P.off = math.min(P.off, P.maxOff)
        local x = 30
        for i, c in ipairs(P.cols) do
            local list, cap = line[c.def.key], line.cap[c.def.key]
            local cw = (W - 60) * (two and (i == 3 and 0.46 or 0.27) or 1 / 3)
            c.top:ClearAllPoints(); c.top:SetPoint("TOPLEFT", x + (i > 1 and 22 or 4), -84); c.top:SetWidth(cw - (i > 1 and 44 or 26))
            c.num:SetText(#list .. (cap and (" / " .. cap) or ""))
            local room = c.top:GetWidth() - 14
            local of = cap or (line.size > 0 and line.size) or math.max(1, #list)
            local share = math.min(1, #list / of)
            c.fill:SetShown(share > 0); c.fill:SetWidth(math.max(1, room * share)); c.fill:SetTexCoord(0, math.max(0.02, share), 0, 1)
            c.body:ClearAllPoints(); c.body:SetPoint("TOPLEFT", x + (i > 1 and 24 or 6), -bodyTop); c.body:SetSize(cw - (i > 1 and 46 or 28), bodyH)
            if c.r1 then
                c.r1:ClearAllPoints(); c.r1:SetPoint("TOP", R1, "TOPLEFT", x, -84)
                c.r2:ClearAllPoints(); c.r2:SetPoint("TOP", R1, "TOPLEFT", x, -bodyTop); c.r2:SetHeight(bodyH - 6)
            end
            local wide = two and i == 3
            local slots = wide and fit * 2 or fit
            local bw = c.body:GetWidth()
            local rw = wide and (bw - 14) / 2 or bw
            for k = 1, math.max(slots, #c.rows) do
                local a = k <= slots and list[k + P.off] or nil
                if a or c.rows[k] then
                    local r = row(c.body, c.rows, k)
                    r:SetShown(a ~= nil)
                    if a then
                        local second = k > fit
                        setRow(r, a, c.def.key)
                        r:SetSize(rw, rh); r:ClearAllPoints(); r:SetPoint("TOPLEFT", 4 + (second and rw + 14 or 0), -42 - ((second and k - fit or k) - 1) * rh)
                        if r.sz ~= fsz then GuildOS.Art.SetSerif(r.fs, fsz, "", "serif"); GuildOS.Art.SetSerif(r.num, fsz, "", "serif"); r.sz = fsz end
                        r.fs:SetWidth(rw - (a.late and 72 or 46)); r.fs:SetText(tags(a, info, two))
                        if P.past and not RN.WasThere(e, a.name) then r.fs:SetTextColor(0.5, 0.47, 0.42) else r.fs:SetTextColor(c.def.col[1], c.def.col[2], c.def.col[3]) end
                        r.num:SetText(k + P.off); r.late:SetShown(a.late and true or false); r.late:SetPoint("RIGHT", -fsz - 6, 0)
                    else r.key = nil end
                end
            end
            x = x + cw
        end
        for i, y in ipairs({ bodyTop - 10, bodyTop + bodyH, bodyTop + bodyH + sh }) do
            local x = P["h" .. i]; x:ClearAllPoints(); x:SetPoint("TOPLEFT", 20, -y); x:SetWidth(W - 40)
        end
        P.more:ClearAllPoints(); P.more:SetPoint("BOTTOMRIGHT", R1, "TOPRIGHT", -34, -(bodyTop + bodyH + 36))
        P.more:SetText(P.maxOff > 0 and (P.off < P.maxOff and ("Scroll for " .. (P.maxOff - P.off) .. " more") or "End of the list") or "")
        P.stand:ClearAllPoints(); P.stand:SetPoint("TOPLEFT", 32, -(bodyTop + bodyH + 8)); P.stand:SetSize(W - 64, sh - 12)
        P.standNone:SetText(#line.wait == 0 and "Nobody is waiting." or "")
        local per = 3
        local sw = (W - 64) / per
        for k = 1, math.max(per, #P.wait) do
            local a = k <= per and line.wait[k] or nil
            if a or P.wait[k] then
                local r = row(P.stand, P.wait, k); r:SetShown(a ~= nil)
                if not a then r.key = nil end
                if a then
                    r:SetSize(sw - 16, 38); r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6 + (k - 1) * sw, -42)
                    setRow(r, a, "wait")
                    local extra = (k == per and #line.wait > per) and ("  +" .. (#line.wait - per)) or ""
                    r.fs:SetWidth(sw - 20); r.fs:SetTextColor(PURPLE[1], PURPLE[2], PURPLE[3])
                    r.fs:SetText("|cfffaedd1" .. k .. ".|r  " .. (P.sat[short(a.name)] and "|cffffd14dsat out|r " or "") .. tags(a, info) .. " |cff9a9184(" .. RN.ROLE_NAME[a.role]:lower() .. ")|r|cffb3a894" .. extra .. "|r")
                    r.num:SetText(""); r.late:Hide()
                end
            end
        end
        P.missing = RN.missing
        local nm = #P.missing
        P.none:ClearAllPoints(); P.none:SetPoint("BOTTOMLEFT", 34, 14); P.none:SetSize(W - 290, boot - 18)
        if P.past then
            local n = 0; for _ in e.recap and e.recap.p:gmatch("[^;]+") or none do n = n + 1 end
            P.noneT:SetText(e.recap and ("There that night: " .. n .. ". Names in grey didn't come.") or "No report for this raid.")
            P.remB:Hide() return
        end
        P.noneT:SetText(nm == 0 and "Every raider has answered." or ("No answer yet: " .. plural(nm, "raider")))
        P.remB:ClearAllPoints(); P.remB:SetPoint("BOTTOMRIGHT", -26, 16)
        P.remB:SetShown(Cal:MayPostReminder(e) and true or false)
        local last = Cal._postedSeen and Cal._postedSeen[e.id]
        P.remB:Off(last and GetServerTime() - last < 600)
    end

    local function drawPast(e, nextRaid)
        P.recap = P.recap or buildRecap(P, L1)
        local f, c = P.recap, e.recap
        local bosses, there, info = 0, 0, RN.Info(e.title)
        local text = ""
        if c then
            for _ in c.b:gmatch("[^;]+") do bosses = bosses + 1 end
            local mins = math.max(1, math.floor((c.z - c.a) / 60))
            text = "|cffffd14dDown:|r " .. c.b:gsub(";", ", ") .. "\n|cffffd14dTime:|r " .. (mins >= 60 and (math.floor(mins / 60) .. "h ") or "") .. (mins % 60) .. "m from first pull to last kill"
            local gone, line = nil, Cal:Lineup(e)
            for _, R in ipairs(ROLE) do for _, a in ipairs(line[R.key]) do if not RN.WasThere(e, a.name) then gone = (gone and gone .. ", " or "") .. short(a.name) else there = there + 1 end end end
            text = text .. "\n|cffffd14dSigned up and came:|r " .. there .. " of " .. line.total .. (gone and ("\n|cffffd14dDidn't make it:|r " .. gone) or "")
            if c.l then text = text .. "\n|cffffd14dLoot:|r " .. c.l:gsub(";", ", ") end
        end
        f.head:SetText(c and (bosses .. (info and info.bosses and info.bosses >= bosses and ("/" .. info.bosses) or "") .. " bosses down") or "No report")
        f.text:SetWidth(P.leftW - 68); f.text:SetHeight(math.max(60, P.panelH - 142 - 262)); f.text:SetJustifyV("TOP"); f.text:SetText(text)
        local mine, lead = RN:MyStars(e), Cal:MaySeat(e)
        local avg, n = RN.Stars(e)
        local can = c ~= nil and RN.WasThere(e, GuildOS.Compat.PlayerName())
        f.ask:SetText((lead and avg) and string.format("Raiders gave it %.1f / 5 (%d)", avg, n) or can and (mine and "Thanks!" or "How did it go?") or "")
        for i, b in ipairs(f.star) do b:SetShown(can and true or false); b.on = mine ~= nil and i <= mine; b:Paint() end
        f.nextRaid = nextRaid
        f.n1:SetText(nextRaid and ("Next: " .. tostring(nextRaid.title)) or "No other raid planned yet")
        local m2 = nextRaid and Cal:MyRsvp(nextRaid)
        f.n2:SetText(nextRaid and (whenText(nextRaid.when) .. " (" .. untilText(nextRaid.when):lower() .. ")") or "")
        f.go:SetShown(nextRaid ~= nil); f.go.label:SetText(m2 and m2.status ~= "no" and "You're Signed Up" or "Sign Up")
        f:Show()
    end

    function draw()
        if not host:IsVisible() or not layout() then return end
        if RN.want then P.id = RN.want; RN.want = nil; P.off = 0; P.role = nil; P.also = nil; P.first = nil end
        local list, ahead = RN:Raids()
        local e, at = nil, 1
        for i, x in ipairs(list) do if x.id == P.id then e, at = x, i end end
        if not e then
            e = ahead or list[#list]; P.off = 0; P.role = nil; P.also = nil; P.first = nil
            for i, x in ipairs(list) do if x == e then at = i end end
        end
        P.past = e ~= nil and RN.IsPast(e)
        P.event, P.id = e, e and e.id or nil
        P.empty:SetShown(not e); P.left:SetShown(e ~= nil); P.right:SetShown(e ~= nil)
        P.prev:SetShown(e ~= nil and at > 1); P.next:SetShown(e ~= nil and list[at + 1] ~= nil); P.titleB:SetShown(e ~= nil)
        P.b1:SetShown(e ~= nil); P.b2:SetShown(e ~= nil)
        if not e then
            P.title:SetText("Raid Night"); P.whenT:SetText(""); P.lead:SetText(""); P.start:SetText("Nothing on the calendar")
            P.bar:Hide(); P.empty:ClearAllPoints(); P.empty:SetPoint("TOP", S, "TOP", 0, -250)
            P.plan:SetShown(GuildOS:MayCreateEvents() and true or false)
            if P.picker then P.picker:Hide() end
            return
        end
        P.title:SetText(tostring(e.title or "Raid"))
        local size = 58
        GuildOS.Art.SetSerif(P.title, size, "", "serifBold")
        while size > 30 and (P.title.GetUnboundedStringWidth and P.title:GetUnboundedStringWidth() or 0) > 556 do size = size - 4; GuildOS.Art.SetSerif(P.title, size, "", "serifBold") end
        P.whenT:SetText(whenText(e.when or 0)); P.start:SetText(P.past and "Finished" or untilText(e.when or 0))
        P.lead:SetText("Raid leader: " .. short(e.lead or e.author or "?"))
        local seat, manage = Cal:MaySeat(e) and not P.past, Cal:MayEdit(e) and not P.past
        local tools = seat or manage or (GuildOS.CoreManager and GuildOS.CoreManager:IsRaidLeader()) or false
        P.bar:SetShown(tools); P.addB:Off(not seat); P.editB:Off(not manage); P.lockB:Off(not seat); P.invB:Off(P.past)
        P.lockB.label:SetText(Cal.IsLocked(e) and "Unlock Roster" or "Lock Roster")
        if P.picker and not tools then P.picker:Hide() end
        local top, bot = 172, tools and 108 or 12
        P.panelH = P.H - top - bot
        P.leftW = math.floor((P.W - 28 - 14) * 0.38); P.rightW = P.W - 28 - 14 - P.leftW
        P.left:ClearAllPoints(); P.left:SetPoint("TOPLEFT", 14, -top); P.left:SetSize(P.leftW, P.panelH)
        P.right:ClearAllPoints(); P.right:SetPoint("TOPRIGHT", -14, -top); P.right:SetSize(P.rightW, P.panelH)
        P.spotT:SetText(P.past and "How It Went" or "Your Spot")
        P.body:SetShown(not P.past)
        if P.past then drawPast(e, ahead)
        else
            if P.recap then P.recap:Hide() end
            P.sat = RN:SatOut(e)   -- first: it reads an older raid's list, and there is one table for all
            drawLeft(e, Cal:Lineup(e))
        end
        drawRight(e, Cal:Lineup(e))
    end
    host:SetScript("OnShow", function() P.needRole = nil; draw() end)
    host:SetScript("OnHide", function() for _, k in ipairs({ "menu", "notes", "picker" }) do if P[k] then P[k]:Hide() end end end)
    host:SetScript("OnSizeChanged", function() draw() end)
    -- Answers that arrive together are drawn once; a closed page is not drawn at all.
    local queued
    RN.uiRefresh = function()
        if queued or not host:IsVisible() then return end
        queued = true
        GuildOS.Compat.After(0.2, function() queued = nil; draw() end)
    end
    -- The countdown, while the page is open.
    local t = 0
    host:SetScript("OnUpdate", function(_, dt)
        t = t + dt
        if t >= 30 then t = 0; if P.event and not P.past then P.start:SetText(untilText(P.event.when or 0)) end end
    end)
    GuildOS.Art.OnFontsRedrawn(host, function() draw() end)
    P.Draw = draw
    host.P = P
    draw()
end
