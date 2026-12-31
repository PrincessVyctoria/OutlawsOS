----------------------------------------------------------------------
-- OutlawOS - Staff Kit, the page (2.46.00). Modules/StaffKit.lua answers; this draws it, as a page of Inner Circle and
-- as a window of its own (/outlawos staff). Rows and texts are made once and filled again.
----------------------------------------------------------------------
local K = GuildOS.StaffKit
local UI, C = GuildOS.UI, GuildOS.Colors
local gold = K.Gold
local SOFT, GOLD, GOOD, BAD = { C.textSoft.r, C.textSoft.g, C.textSoft.b }, { C.gold.r, C.gold.g, C.gold.b }, { C.ok.r, C.ok.g, C.ok.b }, { 1, 0.5, 0.42 }
local KIND = { guild = GOLD, trial = { 0.75, 0.65, 1 }, note = SOFT, strike = BAD, raid = { 0.55, 0.8, 1 }, away = SOFT, prize = GOOD }
local DAYS = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }

local function go(tab, sub)
    if tab == "staffkit" then return K:Open(sub) end
    UI:OpenWindow(tab, sub)
end

function K:BuildSub(panel)
    local st = { view = "howto" }
    local refresh, tabs = nil, {}
    local x = 0
    for _, v in ipairs({ { "howto", "How-to", 90 }, { "week", "First week", 100 }, { "events", "Events", 90 }, { "gold", "Gold", 80 }, { "person", "Member history", 130 } }) do
        local b = UI:CreateButton(panel, v[2], v[3], 24)
        b:SetPoint("TOPLEFT", x, 0); x = x + v[3] + 6
        b:SetScript("OnClick", function() st.view = v[1]; refresh() end)
        tabs[v[1]] = b
    end
    local box = UI:CreateInput(panel, 190, 24, { placeholder = "Member's name" }); box:SetPoint("TOPLEFT", x + 8, 0)
    box:SetScript("OnEnterPressed", function(self) st.who = strtrim(self:GetText() or ""); self:ClearFocus(); refresh() end)
    local note = UI:CreateText(panel, "", 11, SOFT[1], SOFT[2], SOFT[3]); note:SetPoint("TOPLEFT", 0, -32); note:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
    note:SetJustifyH("LEFT"); note:SetWordWrap(false)
    local scroll, child = UI:CreateScrollFrame(panel, nil)
    scroll:SetPoint("TOPLEFT", 0, -54); scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    UI:BindScrollChildWidth(scroll, child)
    local reuse = UI:CreateReuse(child)
    local y, n

    local function row(h, click)
        n = n + 1
        local r = reuse:Row(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("TOPRIGHT", 0, -y); r:SetHeight(h or 26)
        local c = n % 2 == 0 and C.row1 or C.row2; r:SetBackdropColor(c.r, c.g, c.b, c.a or 1)
        if not r.hit then
            r.hit = CreateFrame("Button", nil, r); r.hit:SetAllPoints()
            local hl = r.hit:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.9, 0.6, 0.07)
            r.btn = UI:CreateButton(r, "", 110, 20); r.btn:SetPoint("RIGHT", -8, 0)
        end
        r.hit:SetShown(click ~= nil); r.hit:SetScript("OnClick", click)
        r.btn:Hide()
        y = y + (h or 26) + 2
        return r
    end
    local function put(r, s, size, px, col, w)
        local f = reuse:Text(r, s, size, (col or { C.text.r, C.text.g, C.text.b })[1], (col or { C.text.r, C.text.g, C.text.b })[2], (col or { C.text.r, C.text.g, C.text.b })[3])
        f:SetPoint("LEFT", px, 0)
        if w then f:SetWidth(w); f:SetWordWrap(false) end
        return f
    end
    local function act(r, label, fn, w) r.btn:SetWidth(w or 110); r.btn.label:SetText(label); r.btn:SetScript("OnClick", fn); r.btn:Show(); r.btn:SetFrameLevel(r.hit:GetFrameLevel() + 2) end
    local function head(s) y = y + (y > 4 and 10 or 0); local t = reuse:Text(child, s, 15, GOLD[1], GOLD[2], GOLD[3]); t:SetPoint("TOPLEFT", 8, -y); y = y + 24; n = 0 end
    local function para(s, col, indent)
        local t = reuse:Text(child, s, 13, (col or SOFT)[1], (col or SOFT)[2], (col or SOFT)[3])
        t:SetPoint("TOPLEFT", indent or 8, -y); t:SetWidth(math.max(200, (child:GetWidth() or 0) > 1 and child:GetWidth() - (indent or 8) - 12 or 560)); t:SetWordWrap(true)
        y = y + math.max(16, math.ceil(t:GetStringHeight() or 16)) + 6
    end

    local draw = {}
    function draw.howto(role)
        note:SetText("Click a job to see the steps. The button opens the page it is done on.")
        for i, g in ipairs(K:Guides(role)) do
            local r = row(28, function() st.open = st.open ~= i and i or nil; refresh() end)
            put(r, g[1], 14, 12, st.open == i and GOLD or nil)
            act(r, "Take me there", function() go(g[4], g[5]) end)
            if st.open == i then
                y = y + 4
                for k, s in ipairs(g[3]) do para(k .. ".  " .. s, { C.text.r, C.text.g, C.text.b }, 28) end
                y = y + 4
            end
        end
    end
    function draw.week(role)
        local list, done, at = K:Week(role)
        if not list then
            note:SetText("A checklist for a leader's first week.")
            local r = row(34); put(r, "Start the first-week checklist for: " .. role, 14, 12)
            act(r, "Start", function() K:StartWeek(role); refresh() end, 80)
            return
        end
        note:SetText(string.format("%s, started %s. %d of %d done. Click a line to tick it; some tick themselves.", role, date("%b %d", at), done, #list))
        for _, e in ipairs(list) do
            local t = e.t
            local r = row(28, not e.auto and function() K:Tick(t[1], not e.done); refresh() end or nil)
            put(r, e.done and "Done" or "To do", 12, 12, e.done and GOOD or SOFT)
            put(r, t[2], 14, 70, e.done and SOFT or nil)
            if t[4] == "tour" then act(r, "Take it", function() GuildOS:ShowRoleTour(role) end, 80)
            elseif t[4] == "howto" then act(r, "Read", function() st.view = "howto"; refresh() end, 80)
            elseif t[5] then act(r, "Open", function() go(t[5], t[6]) end, 80) end
        end
        if done == #list then y = y + 8; para("That's the whole list. Well done, and thank you!", GOOD) end
    end
    function draw.events()
        note:SetText("From the last " .. K.EVENT_DAYS .. " days on this computer's calendar. Came is counted from raid reports.")
        local kinds, nights = K:Events()
        head("Which events people come to")
        if #kinds == 0 then para("No events in this time yet.") end
        for _, k in ipairs(kinds) do
            local r = row()
            put(r, k.name, 14, 12)
            put(r, string.format("%d held", k.n), 12, 170, SOFT)
            put(r, string.format("%.1f signed up", k.yes), 13, 260, GOLD)
            put(r, k.came and string.format("%.1f came", k.came) or "", 13, 390, GOOD)
            put(r, k.best and string.format("Best: %s (%d)", k.best, k.most) or "", 12, 490, SOFT, 330)
        end
        head("Best raid nights")
        local total = 0
        for _, d in ipairs(nights) do total = total + d.n end
        if total == 0 then para("No raids in this time yet.") end
        for _, d in ipairs(nights) do
            local r = row()
            put(r, DAYS[d.name], 14, 12)
            put(r, string.format("%d raid%s", d.n, d.n == 1 and "" or "s"), 12, 170, SOFT)
            put(r, string.format("%.1f signed up", d.yes), 13, 260, GOLD)
            put(r, d.came and string.format("%.1f came", d.came) or "", 13, 390, GOOD)
        end
        if total > 0 and total < 8 then para("Only " .. total .. " raid" .. (total == 1 and "" or "s") .. " to go on so far, so don't read too much into it yet.") end
    end
    function draw.gold()
        local g = K:GoldNow()
        note:SetText("Only officers see this. The bank's numbers are from the last time someone with OutlawOS opened it" .. (g.bankAt and ", " .. GuildOS:TimeAgo(g.bankAt) or "") .. ".")
        local promised = g.owed + g.open
        if g.bank and promised > g.bank then
            para(string.format("More is promised than the bank holds: %s promised, %s in the bank, %s short.", gold(promised), gold(g.bank), gold(promised - g.bank)), BAD)
        end
        head("Now")
        local r = row(); put(r, "In the bank", 14, 12); put(r, g.bank and gold(g.bank) or "Not read yet", 14, 260, GOLD)
        r = row(); put(r, "Owed to winners", 14, 12); put(r, gold(g.owed), 14, 260, g.owed > 0 and BAD or GOOD)
        r = row(); put(r, "This week can still cost", 14, 12); put(r, gold(g.open), 14, 260, GOLD); put(r, "Raffle places open now, and spots nobody has found", 12, 400, SOFT)
        head("Prize budget for " .. date("%B"))
        r = row(); put(r, "Budget", 14, 12); put(r, g.budget and gold(g.budget) or "Not set", 14, 260, GOLD)
        act(r, "Change", function()
            GuildOS.EKO:TextPopup("Prize budget", "For one month, like 60g. 0 takes it off.", g.budget and gold(g.budget) or "", function(t)
                t = strtrim(t or ""); K:SetBudget(GuildOS.Toolkit.ParseMoney(t:match("^%d+$") and t .. "g" or t)); refresh()
            end)
        end, 90)
        r = row(); put(r, "Prizes given this month", 14, 12); put(r, gold(g.spent), 14, 260)
        act(r, "Add a prize", function()
            GuildOS.EKO:TextPopup("Add a prize", "One OutlawOS doesn't know about: the gold, then what for. Like: 2g Trivia night", "", function(t)
                local c = GuildOS.Toolkit.ParseMoney(t)
                if c <= 0 then GuildOS:Print("Start with the gold, like 2g or 50s.") return end
                K:AddSpent(c, strtrim((t:gsub("%d+%s*[gscGSC]%f[%A]", "")))); refresh()
            end)
        end, 100)
        if g.budget then
            local left = g.budget - g.spent
            r = row(); put(r, left >= 0 and "Left" or "Over budget", 14, 12); put(r, gold(math.abs(left)), 14, 260, left >= 0 and GOOD or BAD)
        end
        for _, e in ipairs(g.extra) do
            r = row(); put(r, date("%b %d", e.at), 12, 28, SOFT); put(r, gold(e.g), 13, 100, GOLD); put(r, (e.note or "") .. (e.by and "  -  " .. e.by or ""), 12, 190, nil, 460)
            act(r, "Remove", function() K:DropSpent(e.at); refresh() end, 80)
        end
        head("Still to pay")
        if #g.owedList == 0 then para("Nobody is waiting for a prize.", GOOD) else para("Mail or trade the gold, then press Mark paid.") end
        st.paid = st.paid or {}      -- marked here since the page was made: they can be undone
        local function mark(p, on)
            local ok, why = K:SetPaid(p, on)
            if not ok then GuildOS:Print(why) end
            for i = #st.paid, 1, -1 do if st.paid[i] == p then table.remove(st.paid, i) end end
            if ok and on then table.insert(st.paid, 1, p); while #st.paid > 10 do st.paid[#st.paid] = nil end end
            refresh()
        end
        for i = 1, math.min(40, #g.owedList) do
            local p = g.owedList[i]
            r = row(); put(r, p.who, 13, 12, nil, 200); put(r, gold(p.g), 13, 220, GOLD); put(r, p.what, 12, 310, SOFT); put(r, date("%b %d", p.at), 12, 480, SOFT)
            act(r, "Mark paid", function() mark(p, true) end, 90)
        end
        if #g.owedList > 40 then para("and " .. (#g.owedList - 40) .. " more") end
        if #st.paid > 0 then
            head("Just marked paid")
            for _, p in ipairs(st.paid) do
                r = row(); put(r, p.who, 13, 12, SOFT, 200); put(r, gold(p.g), 13, 220, SOFT); put(r, p.what, 12, 310, SOFT); put(r, "Paid", 12, 480, GOOD)
                act(r, "Undo", function() mark(p, false) end, 90)
            end
        end
        local months, since = K:Months(6)
        head("Gold in and out")
        if #months == 0 then para("Nothing in the bank's gold log yet. It fills when someone with OutlawOS opens the guild bank.") end
        for _, m in ipairs(months) do
            r = row(); put(r, date("%B %Y", m.at), 13, 12); put(r, "+" .. gold(m.inn), 13, 170, GOOD); put(r, "-" .. gold(m.out), 13, 280, BAD)
            local net = m.inn - m.out
            put(r, (net >= 0 and "Up " or "Down ") .. gold(math.abs(net)), 13, 390, net >= 0 and GOOD or BAD)
            put(r, m.repair > 0 and gold(m.repair) .. " of it on repairs" or "", 12, 520, SOFT)
        end
        if since and #months > 0 then para("The log on this computer starts " .. date("%b %d", since) .. ", and can miss lines if nobody opened the bank for a while.") end
        head("Withdrawals worth a look")
        para("5g or more at once, ten or more item withdrawals in a day, or anything taken in the week before leaving. It's a reason to ask, not proof. Paying out prizes shows up here too.")
        local odd = K:Unusual(30)
        if #odd == 0 then para("Nothing in the last 30 days.", GOOD) end
        for i = 1, math.min(30, #odd) do
            local e = odd[i]
            r = row(); put(r, date("%b %d", e.at), 12, 12, SOFT); put(r, e.who, 13, 80, nil, 190); put(r, e.rank, 11, 276, SOFT, 110); put(r, e.why, 13, 392, nil, 320)
            act(r, "Looked at", function() K:Looked(e.sig); refresh() end, 90)
        end
    end
    function draw.person()
        note:SetText("Officers only. Every character of theirs, newest first, from what this computer holds. The guild log goes back 90 days.")
        if not st.who or st.who == "" then para("Type a name above and press Enter, or press History on a member's card.") return end
        if not box:HasFocus() then box:SetText(st.who) end
        local list = K:History(st.who)
        head(st.who)
        if #list == 0 then para("Nothing found. Check the spelling, with the last name.") end
        for i = 1, math.min(150, #list) do
            local e = list[i]
            local r = row(24)
            put(r, date("%b %d, %Y", e.at), 12, 12, SOFT); put(r, K.HISTORY_KINDS[e.kind], 12, 116, KIND[e.kind])
            local t = put(r, e.text, 13, 180); t:SetWidth(math.max(200, (child:GetWidth() or 0) > 1 and child:GetWidth() - 196 or 480))
            local h = math.ceil(t:GetStringHeight() or 14) + 10
            if h > 24 then r:SetHeight(h); y = y + h - 24 end
        end
    end

    refresh = function()
        reuse:Clear()
        y, n = 4, 0
        local role, officer = GuildOS:MyLeaderRole(), GuildOS:IsOfficer()
        tabs.gold:SetShown(officer); tabs.person:SetShown(officer)
        if (st.view == "gold" or st.view == "person") and not officer then st.view = "howto" end
        box:SetShown(st.view == "person")
        for k, b in pairs(tabs) do UI:SetSelected(b, k == st.view) end
        if not role then note:SetText("The Staff Kit is for leadership.") else
            local ok, err = pcall(draw[st.view], role)
            if not ok then GuildOS:RecordError("staff kit page: " .. tostring(err)); para("This page could not be drawn. Please use Report a Bug.", BAD) end
        end
        child:SetHeight(y + 12)
    end
    panel.ShowView = function(view, who)
        if view and tabs[view] then st.view = view end
        if who then st.who = who end
        refresh(); scroll:SetVerticalScroll(0)
    end
    return refresh
end

-- The window: for leaders without Inner Circle, and for a member's history over their card.
local win
function K:Open(view, who)
    if not self:Can() then GuildOS:Print("The Staff Kit is for leadership.") return end
    if not win then
        win = UI:CreatePanel(UIParent, "OutlawOSStaffKit")
        win:SetSize(880, 620); win:SetPoint("CENTER", 0, 10); win:SetFrameStrata("FULLSCREEN_DIALOG"); win:SetToplevel(true)
        win:EnableMouse(true); win:SetMovable(true); win:SetClampedToScreen(true); win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
        UI:StylePopup(win, { shadowSize = 18, closeOnEscape = true })
        UI:CreateTitle(win, "Staff Kit", 18):SetPoint("TOPLEFT", 18, -14)
        local x = UI:CreateButton(win, "Close", 70, 22); x:SetPoint("TOPRIGHT", -14, -12); x:SetScript("OnClick", function() win:Hide() end)
        win.page = CreateFrame("Frame", nil, win); win.page:SetPoint("TOPLEFT", 18, -50); win.page:SetPoint("BOTTOMRIGHT", -18, 16)
        self:BuildSub(win.page)
    end
    win:Show(); win:Raise()
    win.page.ShowView(view, who)
end
