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
    local clock = date("%I:%M %p", ts):gsub("^0", "")
    return date("%A", ts) .. (far and (", " .. date("%b ", ts) .. tonumber(date("%d", ts))) or "") .. ", " .. clock .. zone(ts)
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
    local rows, pick, role = {}, nil, "DPS"
    local roleB, add = {}, nil
    local function paint()
        local q, list = strtrim(eb:GetText() or ""):lower(), {}
        hint:SetShown(q == "")
        if q ~= "" then
            for n, g in pairs(P.roster or {}) do if n:lower():find(q, 1, true) then list[#list + 1] = g end end
            table.sort(list, function(a, b)
                local x, y = a.name:lower():find(q, 1, true) == 1, b.name:lower():find(q, 1, true) == 1
                if x ~= y then return x end
                return a.name < b.name
            end)
        end
        for i, r in ipairs(rows) do
            local g = list[i]; r.g = g; r:SetShown(g ~= nil)
            if g then
                local cr, cg, cb = GuildOS:GetClassColor(g.class)
                r.fs:SetText(g.name); r.fs:SetTextColor(cr or 1, cg or 1, cb or 1)
                r.sel:SetShown(pick ~= nil and pick.name == g.name)
            end
        end
        for k, b in pairs(roleB) do b.on = k == role; b:Paint() end
        add:Off(pick == nil)
        add.label:SetText(pick and ("Add " .. (pick.name:match("^%S+") or pick.name)) or "Add")
    end
    for i = 1, 6 do
        local r = CreateFrame("Button", nil, f); r:SetSize(552, 36); r:SetPoint("TOPLEFT", 34, -152 - (i - 1) * 37)
        r.sel = r:CreateTexture(nil, "BACKGROUND"); r.sel:SetColorTexture(1, 0.7, 0.2, 0.22); r.sel:SetAllPoints()
        local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetColorTexture(1, 0.9, 0.6, 0.10); hl:SetAllPoints()
        r.fs = T(r, 26, CREAM); r.fs:SetPoint("LEFT", 16, 0)
        r:SetScript("OnClick", function(self) pick = self.g; paint() end)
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
        if GuildOS.Calendar:Seat(P.event.id, pick.full, role, "yes", pick.class) then
            GuildOS:Print(string.format("%s is on the list for %s.", pick.name, tostring(P.event.title or "the raid")))
        end
        pick = nil; eb:SetText(""); paint(); redraw()
    end)
    local done = wideButton(f, 190, "Done"); done:SetPoint("BOTTOMRIGHT", -40, 34); done:SetScript("OnClick", function() f:Hide() end)
    tip(add, function() return nil end); tip(done, function() return nil end)
    for _, b in pairs(roleB) do tip(b, function() return nil end) end
    eb:SetScript("OnTextChanged", function() paint() end)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    eb:SetScript("OnEnterPressed", function() if rows[1].g then pick = rows[1].g; paint() end eb:ClearFocus() end)
    f:SetScript("OnShow", function() P.roster = GuildOS.RaidNight:Roster(); pick = nil; eb:SetText(""); paint(); eb:SetFocus() end)
    return f
end

function GuildOS:CreateRaidNightPage(host)
    local RN, Cal = GuildOS.RaidNight, GuildOS.Calendar
    local P = { off = 0, id = nil, role = nil, names = {}, bring = {}, wait = {} }
    local S = CreateFrame("Frame", nil, host); S:SetPoint("TOPLEFT"); P.sheet = S
    local draw

    ------------------------------------------------------------------ the banner
    local ban = CreateFrame("Frame", nil, S); ban:SetPoint("TOPLEFT", 14, -4); ban:SetPoint("TOPRIGHT", -14, -4); ban:SetHeight(160)
    local bt = ban:CreateTexture(nil, "BACKGROUND"); bt:SetTexture(DIR .. "banner"); bt:SetAllPoints()
    P.title = T(ban, 58, GOLD, "serifBold", "CENTER"); P.title:SetPoint("CENTER", ban, "TOP", 0, -46); P.title:SetWidth(560)
    P.lead = T(ban, 36, CREAM, nil, "CENTER"); P.start = T(ban, 36, CREAM, nil, "CENTER"); P.whenT = T(ban, 36, CREAM, nil, "CENTER")
    P.b1 = pic(ban, "rule_v", 8, 44); P.b2 = pic(ban, "rule_v", 8, 44)
    P.start:SetPoint("CENTER", ban, "TOP", 0, -121)
    P.b1:SetPoint("RIGHT", P.start, "LEFT", -42, 0); P.b2:SetPoint("LEFT", P.start, "RIGHT", 42, 0)
    P.whenT:SetPoint("RIGHT", P.b1, "LEFT", -42, 0); P.lead:SetPoint("LEFT", P.b2, "RIGHT", 42, 0)
    local function arrow(txt, side, step)
        local b = CreateFrame("Button", nil, ban); b:SetSize(54, 60); b:SetPoint("CENTER", ban, side < 0 and "LEFT" or "RIGHT", side * -96, -4)
        b.fs = T(b, 54, GOLD, "serifBold", "CENTER"); b.fs:SetPoint("CENTER", 0, 4); b.fs:SetText(txt)
        function b:Hot(v) self.fs:SetTextColor(1, v and 0.95 or 0.82, v and 0.7 or 0.30) end
        tip(b, function() return step > 0 and "Next raid" or "Earlier raid" end)
        b:SetScript("OnClick", function()
            local list = RN:Raids()
            for i, e in ipairs(list) do if e.id == P.id and list[i + step] then P.id = list[i + step].id; P.off = 0; P.role = nil; break end end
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
    local rl = T(bar, 38, GOLD, "serifBold"); rl:SetPoint("LEFT", 128, 0); rl:SetText("Raid Leader Tools")
    pic(bar, "rule_v", 8, 58):SetPoint("LEFT", 446, 0)
    P.addB = wideButton(bar, 270, "Add by Name"); P.addB:SetPoint("LEFT", 482, 0)
    P.invB = wideButton(bar, 234, "Invite All"); P.invB:SetPoint("LEFT", P.addB, "RIGHT", 28, 0)
    P.copyB = wideButton(bar, 292, "Copy for Discord"); P.copyB:SetPoint("LEFT", P.invB, "RIGHT", 28, 0)
    P.editB = wideButton(bar, 212, "Edit Raid"); P.editB:SetPoint("RIGHT", -52, 0)
    pic(bar, "rule_v", 8, 58):SetPoint("RIGHT", P.editB, "LEFT", -34, 0)
    tip(P.addB, function() return "Add by Name", "Put a guild member on the list yourself, for people who can't use OutlawOS. Right-click a name on the roster to take it off." end)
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
    local yt = T(L1, 42, GOLD, "serifBold"); yt:SetPoint("LEFT", L1, "TOPLEFT", 58, -40); yt:SetText("Your Spot")
    P.status = T(L1, 48, GOLD, "serifBold", "CENTER"); P.status:SetPoint("CENTER", L1, "TOP", 0, -118)
    local function role() return P.role end
    local function answer(status, late)
        local e = P.event
        if not e then return end
        if Cal:IsWebEvent(e) then GuildOS:Print("Sign-ups for this raid are on the website.") return end
        if status == "yes" and not role() and not e.noRole then P.needRole = true; draw() return end
        RN:Answer(e, status, role(), late)
        draw()
    end
    P.ans = {}
    for i, a in ipairs({ { "in", "I'm In", "yes" }, { "late", "Late", "yes", true }, { "maybe", "Maybe", "tentative" }, { "no", "Can't", "no" } }) do
        local b = squareButton(L1, 140, 96, a[2], 33); b.label:SetPoint("CENTER", 0, 1)
        b:SetScript("OnClick", function() if not b.off then answer(a[3], a[4]) end end)
        P.ans[i] = b; b.key = a[1]
    end
    local ATIP = { ["in"] = "You'll be there on time.", late = "You keep your spot, and the raid leader sees you'll be late.",
        maybe = "You don't take a spot. Come back and press I'm In when you know.", no = "You won't be there. Your spot goes to the next in line." }
    for _, b in ipairs(P.ans) do tip(b, function() return b.label:GetText(), ATIP[b.key] end) end
    P.roles = {}
    for i, R in ipairs(ROLE) do
        local b = squareButton(L1, 166, 130, R.one, 32); b.dark = true
        pic(b, R.icon, 70, 70):SetPoint("TOP", 0, -14); b.label:SetPoint("BOTTOM", 0, 12)
        b:SetScript("OnClick", function()
            if b.off or not P.event then return end
            P.role = R.key; P.needRole = nil
            local mine = Cal:MyRsvp(P.event)
            if mine and mine.status ~= "no" and mine.role ~= R.key then RN:Answer(P.event, mine.status == "wait" and "yes" or mine.status, R.key, mine.late) end
            if mine and RN:IsWeekly(P.event) then RN:SetWeekly(P.event, R.key) end
            draw()
        end)
        tip(b, function()
            local mine = P.event and Cal:MyRsvp(P.event)
            return R.one, mine and mine.status ~= "no" and "Changing your role puts you at the end of that role's line." or "The role you'll play in this raid."
        end)
        P.roles[i] = b; b.key = R.key
    end
    local wk = CreateFrame("Button", nil, L1); wk:SetSize(420, 52); P.week = wk
    wk.box = pic(wk, "check0", 50, 50); wk.box:SetPoint("LEFT", 0, 0)
    wk.fs = T(wk, 32, CREAM); wk.fs:SetPoint("LEFT", 76, 0); wk.fs:SetText("Sign me up every week")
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
    local box = CreateFrame("Frame", nil, L1); P.box = box
    nine(box, "box", 0.07, 0.17, 0.17, 42, 38, 38):At(box, 0)
    local wt = T(box, 32, GOLD, "serifBold"); wt:SetPoint("TOPLEFT", 46, -10); P.bringT = wt
    box:EnableMouse(true)
    tip(box, function()
        local note = P.event and strtrim(tostring(P.event.note or "")) or ""
        if note ~= "" then return P.bringT:GetText(), plain(note) end
    end)
    for i = 1, 8 do
        local dot, fs = pic(box, "ic_dot", 16, 16), T(box, 26, CREAM)
        fs:SetPoint("TOPLEFT", 76, -47 - (i - 1) * 28); fs:SetPoint("RIGHT", box, "RIGHT", -24, 0); dot:SetPoint("RIGHT", fs, "LEFT", -14, 0)
        P.bring[i] = { dot = dot, fs = fs }
    end

    ------------------------------------------------------------------ the roster
    local R1 = CreateFrame("Frame", nil, S); P.right = R1
    nine(R1, "panel", 0.09, 0.15, 0.09, 54, 74, 44):At(R1, 0)
    P.rosterT = T(R1, 42, GOLD, "serifBold"); P.rosterT:SetPoint("LEFT", R1, "TOPLEFT", 58, -40)
    P.maybeT = T(R1, 28, SOFT, nil, "RIGHT"); P.maybeT:SetPoint("RIGHT", R1, "TOPRIGHT", -64, -40)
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
        local n = P.missing or {}
        if #n == 0 then return nil end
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

    -- One line of a list: the name, its number, and an hourglass for who comes late.
    local function row(par, list, i)
        local r = list[i]
        if r then return r end
        r = CreateFrame("Button", nil, par); r:RegisterForClicks("RightButtonUp")
        r.fs = T(r, 30, CREAM); r.fs:SetPoint("LEFT", 0, 0)
        r.num = T(r, 30, CREAM, nil, "RIGHT"); r.num:SetPoint("RIGHT", 0, 0)
        r.late = pic(r, "ic_wait", 24, 24); r.late:SetPoint("RIGHT", -38, 0)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetColorTexture(1, 0.9, 0.6, 0.08); r.hl:SetAllPoints()
        tip(r, function()
            local a = r.a
            if not a then return nil end
            local t = {}
            if a.late then t[#t + 1] = "Coming late." end
            if a.by then t[#t + 1] = "Added by " .. short(a.by) .. "." end
            if P.event and Cal:MaySeat(P.event) then t[#t + 1] = "Right-click to take them off the list." end
            return short(a.name), #t > 0 and table.concat(t, "\n") or nil
        end)
        r:SetScript("OnClick", function()
            if not (r.a and P.event and Cal:MaySeat(P.event)) then return end
            local a = r.a
            GuildOS.Dialogs["OUTLAWOS_RAIDNIGHT_OFF"] = GuildOS.Dialogs["OUTLAWOS_RAIDNIGHT_OFF"] or { text = "Take %s off the list for this raid?", button1 = YES, button2 = NO,
                OnAccept = function(_, d) GuildOS.Calendar:Seat(d.id, d.who, d.role, "no", d.class) end, timeout = 0, whileDead = true, hideOnEscape = true }
            GuildOS:ShowDialog("OUTLAWOS_RAIDNIGHT_OFF", short(a.name), nil, { id = P.event.id, who = a.name, role = a.role, class = a.class })
        end)
        list[i] = r
        return r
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
        end
        P.week:ClearAllPoints(); P.week:SetPoint("TOP", 10, -444)
        P.week.off = web or not mine and block and true or false; P.week:SetAlpha(P.week.off and 0.45 or 1)
        P.week.box:SetTexture(DIR .. (RN:IsWeekly(e) and "check1" or "check0"))
        P.box:ClearAllPoints(); P.box:SetPoint("TOPLEFT", 10, -500); P.box:SetPoint("BOTTOMRIGHT", -10, 10)
        -- The raid's note, a line each; lines the box has no room for end in the last one it has.
        local lines = {}
        local note = plain(e.note)
        P.bringT:SetText((note == "" or note:lower():find("bring", 1, true)) and "What to bring" or "Raid notes")
        for l in (note .. "\n"):gmatch("(.-)\n") do
            for part in (l .. ";"):gmatch("(.-);") do
                part = strtrim((part:gsub("^%s*\226\128\162%s*", ""):gsub("^%s*[%-%*]%s+", "")))
                if part ~= "" then lines[#lines + 1] = part end
            end
        end
        if #lines == 0 then lines = { Cal:MayManage(e) and "Nothing listed. Add it as the note in Edit Raid." or "The raid leader hasn't listed anything." } end
        local fit = math.max(1, math.min(#P.bring, math.floor((P.panelH - 510 - 60) / 28)))
        if #lines > fit then lines[fit] = table.concat(lines, "; ", fit) end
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
        P.maybeT:SetText(#line.maybe > 0 and (plural(#line.maybe, "maybe")) or "")
        local cw = (W - 60) / 3
        local boot, sh = 84, 92               -- the last strip and the standby strip
        local bodyTop = 188
        local bodyH = Ht - bodyTop - boot - sh - 18
        local most = 0
        for _, R in ipairs(ROLE) do most = math.max(most, #line[R.key]) end
        local rh, fsz = 38, 30
        if most * rh > bodyH - 44 then rh, fsz = 30, 25 end
        local fit = math.max(1, math.floor((bodyH - 44) / rh))
        P.maxOff = math.max(0, most - fit)
        P.off = math.min(P.off, P.maxOff)
        for i, c in ipairs(P.cols) do
            local list, cap, x = line[c.def.key], line.cap[c.def.key], 30 + (i - 1) * cw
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
            for k = 1, math.max(fit, #c.rows) do
                local a = k <= fit and list[k + P.off] or nil
                if a or c.rows[k] then
                    local r = row(c.body, c.rows, k)
                    r:SetShown(a ~= nil); r.a = a
                    if a then
                        r:SetSize(c.body:GetWidth(), rh); r:ClearAllPoints(); r:SetPoint("TOPLEFT", 4, -42 - (k - 1) * rh)
                        if r.sz ~= fsz then GuildOS.Art.SetSerif(r.fs, fsz, "", "serif"); GuildOS.Art.SetSerif(r.num, fsz, "", "serif"); r.sz = fsz end
                        r.fs:SetWidth(r:GetWidth() - (a.late and 70 or 44)); r.fs:SetText(short(a.name)); r.fs:SetTextColor(c.def.col[1], c.def.col[2], c.def.col[3])
                        r.num:SetText(k + P.off); r.late:SetShown(a.late and true or false)
                    end
                end
            end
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
                local r = row(P.stand, P.wait, k); r:SetShown(a ~= nil); r.a = a
                if a then
                    r:SetSize(sw - 16, 38); r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6 + (k - 1) * sw, -42)
                    local extra = (k == per and #line.wait > per) and ("  +" .. (#line.wait - per)) or ""
                    r.fs:SetWidth(sw - 20); r.fs:SetTextColor(PURPLE[1], PURPLE[2], PURPLE[3])
                    r.fs:SetText("|cfffaedd1" .. k .. ".|r  " .. short(a.name) .. "|cffb3a894" .. extra .. "|r")
                    r.num:SetText(""); r.late:Hide()
                end
            end
        end
        P.missing = RN:NoAnswer(e)
        local nm = #P.missing
        P.none:ClearAllPoints(); P.none:SetPoint("BOTTOMLEFT", 34, 14); P.none:SetSize(W - 290, boot - 18)
        P.noneT:SetText(nm == 0 and "Every raider has answered." or ("No answer yet: " .. plural(nm, "raider")))
        P.remB:ClearAllPoints(); P.remB:SetPoint("BOTTOMRIGHT", -26, 16)
        P.remB:SetShown(Cal:MayPostReminder(e) and true or false)
        local last = Cal._postedSeen and Cal._postedSeen[e.id]
        P.remB:Off(last and GetServerTime() - last < 600)
    end

    function draw()
        if not host:IsVisible() or not layout() then return end
        local list, e, at = RN:Raids(), nil, 1
        for i, x in ipairs(list) do if x.id == P.id then e, at = x, i end end
        if not e then e, at = list[1], 1; P.off = 0; P.role = nil end
        P.event, P.id = e, e and e.id or nil
        P.empty:SetShown(not e); P.left:SetShown(e ~= nil); P.right:SetShown(e ~= nil)
        P.prev:SetShown(e ~= nil and at > 1); P.next:SetShown(e ~= nil and list[at + 1] ~= nil)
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
        P.whenT:SetText(whenText(e.when or 0)); P.start:SetText(untilText(e.when or 0))
        P.lead:SetText("Raid leader: " .. short(e.lead or e.author or "?"))
        local seat, manage = Cal:MaySeat(e), Cal:MayManage(e)
        local tools = seat or manage or (GuildOS.CoreManager and GuildOS.CoreManager:IsRaidLeader()) or false
        P.bar:SetShown(tools); P.addB:Off(not seat); P.editB:Off(not manage)
        if P.picker and not tools then P.picker:Hide() end
        local top, bot = 172, tools and 108 or 12
        P.panelH = P.H - top - bot
        P.leftW = math.floor((P.W - 28 - 14) * 0.38); P.rightW = P.W - 28 - 14 - P.leftW
        P.left:ClearAllPoints(); P.left:SetPoint("TOPLEFT", 14, -top); P.left:SetSize(P.leftW, P.panelH)
        P.right:ClearAllPoints(); P.right:SetPoint("TOPRIGHT", -14, -top); P.right:SetSize(P.rightW, P.panelH)
        local line = Cal:Lineup(e)
        drawLeft(e, line); drawRight(e, line)
    end
    host:SetScript("OnShow", function() P.needRole = nil; draw() end)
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
        if t >= 30 then t = 0; if P.event then P.start:SetText(untilText(P.event.when or 0)) end end
    end)
    GuildOS.Art.OnFontsRedrawn(host, function() draw() end)
    P.Draw = draw
    host.P = P
    draw()
end
