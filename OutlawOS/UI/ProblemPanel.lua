----------------------------------------------------------------------
-- OutlawOS - Report a Problem: the window behind the bug icon (2.32.00)
-- Report, My reports, and for the Guild Master and her helper the Inbox. Built the first time it is opened.
-- The records and rules are in Modules/ProblemReports.lua.
----------------------------------------------------------------------
local P = GuildOS.Problems
local UI = GuildOS.UI
local WHITE = "Interface\\Buttons\\WHITE8x8"
local GOLD, IVORY, SOFT = { 0.95, 0.80, 0.50 }, { 0.93, 0.90, 0.83 }, { 0.66, 0.63, 0.57 }
local GREEN, RED, ORANGE = { 0.45, 0.85, 0.45 }, { 1.00, 0.45, 0.40 }, { 1.00, 0.70, 0.28 }
local STATUS_COL = { new = ORANGE, look = GOLD, info = ORANGE, fixed = GREEN, wont = SOFT }
local W, H = 640, 600

local function artOn() return GuildOS.Art and GuildOS.Art.Active and GuildOS.Art.Active() and true or false end
local function fs(parent, s, size, col, kind, justify)
    local f = parent:CreateFontString(nil, "OVERLAY")
    if artOn() then GuildOS.Art.SetSerif(f, (size or 13) + (kind and 2 or 1), "", kind or "serif") else GuildOS:ApplyFont(f, size or 13) end
    local c = col or IVORY
    f:SetTextColor(c[1], c[2], c[3]); f:SetShadowOffset(1, -1); f:SetShadowColor(0, 0, 0, 0.9)
    f:SetJustifyH(justify or "LEFT"); f:SetJustifyV("TOP"); f:SetText(s or "")
    return f
end
local function wide(f, w) f:SetWidth(w); f:SetWordWrap(true); return f end
local function ago(ts) return ts and GuildOS:TimeAgo(ts) or "" end
local function tall(f) return math.ceil(f:GetStringHeight() or 14) end
local function card(parent, y, h, col)
    local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    c:SetPoint("TOPLEFT", 0, -y); c:SetPoint("TOPRIGHT", 0, -y); if h then c:SetHeight(h) end
    c:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    c:SetBackdropColor(0.04, 0.06, 0.11, 0.88)
    col = col or { 0.72, 0.55, 0.25 }
    c:SetBackdropBorderColor(col[1], col[2], col[3], 0.8)
    return c
end
local function button(parent, label, w, fn, danger)
    local b = UI:CreateButton(parent, label, w, 24)
    b:SetScript("OnClick", fn)
    if danger then UI:SetButtonVariant(b, "danger") end
    return b
end
local function clear(child) for _, c in pairs({ child:GetChildren() }) do c:Hide(); c:SetParent(nil) end end
local function typingIn(panel)
    local p = GetCurrentKeyboardFocus and GetCurrentKeyboardFocus()
    while p do if p == panel then return true end p = p.GetParent and p:GetParent() end
    return false
end

local win

local function known(e, parent, y, w, meToo)
    local c = card(parent, y, 40, STATUS_COL[e.s])
    local st = P.STATUS[e.s] or "?"
    if e.s == "fixed" and e.f then st = "Fixed in " .. e.f end
    local s = fs(c, st, 11, STATUS_COL[e.s] or SOFT, nil, "RIGHT"); s:SetPoint("TOPRIGHT", meToo and -90 or -10, -13)
    local t = fs(c, e.t, 12, IVORY); t:SetPoint("LEFT", 10, 0); t:SetWidth(w - (meToo and 250 or 170)); t:SetWordWrap(false)
    if meToo then
        local b = button(c, "Me too", 72, meToo); b:SetPoint("RIGHT", -8, 0)
        UI:AddTooltip(b, "Me too", { "Tells us it happens to you as well. Nothing to type." })
        if e.s == "fixed" then b:Disable(); UI:Why(b, "This one is fixed" .. (e.f and " in " .. e.f or "") .. ". Update OutlawOS if you still see it, and report it again if that does not help.") end
        for _, m in ipairs(P:DB().mine) do if m.tk == e.i then b:Disable(); UI:Why(b, "You already told us about this one.") end end
    end
    return 44
end

----------------------------------------------------------------------
-- Report
----------------------------------------------------------------------
local function buildReport(p)
    local st = { page = "" }
    fs(p, "What happened?", 15, GOLD, "serifBold"):SetPoint("TOPLEFT", 0, 0)
    local kinds, x, y = {}, 0, -28
    for i, k in ipairs(P.KINDS) do
        local b = button(p, k.text, 188, function() st.kind = k.key; p:Paint() end)
        if i == 4 then x, y = 0, -58 end
        b:SetPoint("TOPLEFT", x, y); x = x + 196
        kinds[k.key] = b
    end
    p.where = fs(p, "", 12, SOFT); p.where:SetPoint("TOPLEFT", 0, -94)
    p.box = UI:CreateTextArea(p, W - 48, 76, { max = P.TEXT_MAX, counter = true, placeholder = "One or two sentences: what you clicked, and what you saw." })
    p.box:SetPoint("TOPLEFT", 0, -116)
    p.shot = wide(fs(p, "Your words are posted in OutlawOS Feedback on Discord, without your name. Got a screenshot? Post it there.", 11, SOFT), W - 48)
    p.shot:SetPoint("TOPLEFT", 0, -198)

    p.hits = CreateFrame("Frame", nil, p); p.hits:SetPoint("TOPLEFT", 0, -230); p.hits:SetPoint("TOPRIGHT", 0, -230); p.hits:SetHeight(1)

    p.see = button(p, "What gets sent", 130, function() st.open = not st.open; p:Paint() end); p.see:SetPoint("BOTTOMLEFT", 0, 0)
    p.send = button(p, "Send", 130, function()
        local ok, why = P:Submit(st.kind, st.page, p.box.edit:GetText(), st.info)
        p.msg:SetTextColor(unpack(ok and GREEN or RED)); p.msg:SetText(why)
        if ok then p.box.edit:SetText(""); st.kind, st.open = nil, nil; p.sent = true; p:Paint() end
    end)
    p.send:SetPoint("BOTTOMRIGHT", 0, 0)
    UI:Why(p.send, function()
        if not st.kind then return "Pick what kind of problem it is first." end
        return "Add a few words about what happened."
    end)
    p.msg = fs(p, "", 12, GREEN); p.msg:SetPoint("BOTTOMLEFT", 0, 32); wide(p.msg, W - 48)
    p.info = UI:CreateTextArea(p, W - 48, 190, {}); p.info:SetPoint("BOTTOMLEFT", 0, 54); p.info:Hide()
    p.info.edit:HookScript("OnTextChanged", function(self, user) if user then self:SetText(st.info or "") end end)

    -- The details are read again for another kind ("It's laggy" adds the performance report), not on every letter.
    function p:Paint()
        for k, b in pairs(kinds) do UI:SetSelected(b, k == st.kind) end
        if st.kind and st.infoFor ~= st.kind then st.infoFor, st.info = st.kind, P:Info(st.kind, st.page) end
        self.where:SetText("Page: |cffe9d9b0" .. st.page .. "|r" .. (st.kind == "lag" and "     Your performance report is added." or ""))
        local ready = st.kind and #strtrim(self.box.edit:GetText() or "") >= 8
        if ready then self.send:Enable() else self.send:Disable() end
        self.info:SetShown(st.open and st.info ~= nil)
        self.see:SetShown(st.info ~= nil)
        self.see.label:SetText(st.open and "Hide the details" or "What gets sent")
        if st.open then self.info.edit:SetText("To the Guild Master: your words, your name, and this. On Discord: only your words, the page and your version.\n\n" .. (st.info or "")) end
        self:Hits()
    end
    function p:Hits()
        clear(self.hits)
        for _, r in pairs({ self.hits:GetRegions() }) do r:Hide() end
        if st.open then return end
        local hy = 0
        local newer = P:Newer()
        if newer then
            local c = card(self.hits, 0, 50, ORANGE)
            local t = wide(fs(c, "You are on " .. GuildOS.VERSION .. " and " .. newer .. " is out. It may already fix this, so please update first. Still there afterwards? Then tell us.", 12, IVORY), W - 70)
            t:SetPoint("LEFT", 10, 0)
            hy = 56
        end
        local list = P:Matches(st.kind, st.page, self.box.edit:GetText())
        if #list > 0 then
            local h = fs(self.hits, "Already known. Is it one of these?", 13, GOLD, "serifBold"); h:SetPoint("TOPLEFT", 0, -hy); hy = hy + 24
            for i = 1, math.min(newer and 2 or 4, #list) do
                local e = list[i]
                hy = hy + known(e, self.hits, hy, W - 48, function()
                    local kind = P.KIND_TEXT[e.k] and e.k or st.kind or "broken"
                    local ok, why = P:Submit(kind, e.p or st.page, "", P:Info(kind, st.page), e.i)
                    p.msg:SetTextColor(unpack(ok and GREEN or RED)); p.msg:SetText(why); p:Paint()
                end)
            end
        end
    end
    local typed
    p.box.edit:HookScript("OnTextChanged", function(_, user)
        if not user then return end
        p.msg:SetText("")
        local stamp = GetTime(); typed = stamp
        C_Timer.After(0.4, function() if typed == stamp and p:IsVisible() then p:Paint() end end)
    end)
    function p:Open(page) st.page = page; st.infoFor = nil; self.msg:SetText(""); self:Paint() end
    p.refresh = function() p:Hits() end
    p.st = st
end

----------------------------------------------------------------------
-- My reports
----------------------------------------------------------------------
local function list(p)
    local scroll, child = UI:CreateScrollFrame(p, nil)
    scroll:SetPoint("TOPLEFT", 0, p.top or 0); scroll:SetPoint("BOTTOMRIGHT", -20, 0)
    child:SetWidth(W - 70)
    return child, W - 70
end

local function buildMine(p)
    local child, w = list(p)
    p.refresh = function()
        if typingIn(p) then return end
        clear(child)
        local y, mine = 0, P:DB().mine
        if #mine == 0 then
            local c = card(child, 0, 60); y = 60
            fs(c, "Nothing sent yet. When you report something, you can follow it here.", 13, SOFT):SetPoint("LEFT", 12, 0)
        end
        for i = #mine, 1, -1 do
            local m = mine[i]
            local e = P:KnownFor(m)
            local s, col = "Waiting for someone to be online", SOFT
            if m.got then s, col = "They have it", GOLD end
            if e then s, col = P.STATUS[e.s] or s, STATUS_COL[e.s] or col; if e.s == "fixed" and e.f then s = "Fixed in " .. e.f end end
            if m.q and not m.a then s, col = "They asked you something", ORANGE end
            local c = card(child, y, nil, col)
            fs(c, s, 12, col, nil, "RIGHT"):SetPoint("TOPRIGHT", -12, -10)
            fs(c, (P.KIND_TEXT[m.k] or "?") .. ", " .. m.p, 13, GOLD, "serifBold"):SetPoint("TOPLEFT", 12, -8)
            local cy = 32
            local t = wide(fs(c, m.t or (e and "Me too: " .. e.t) or "Me too", 12, IVORY), w - 24); t:SetPoint("TOPLEFT", 12, -cy); cy = cy + tall(t) + 4
            fs(c, ago(m.at), 11, SOFT):SetPoint("TOPLEFT", 12, -cy); cy = cy + 20
            if m.q then
                local q = wide(fs(c, "They asked: " .. m.q, 12, ORANGE), w - 24); q:SetPoint("TOPLEFT", 12, -cy); cy = cy + tall(q) + 6
                if m.a then
                    local a = wide(fs(c, "You said: " .. m.a, 12, IVORY), w - 24); a:SetPoint("TOPLEFT", 12, -cy); cy = cy + tall(a) + 6
                else
                    local box = UI:CreateInput(c, w - 120, 24, { max = P.TEXT_MAX, placeholder = "Your answer" }); box:SetPoint("TOPLEFT", 12, -cy)
                    local function go() local v = box:GetText(); box:ClearFocus(); if P:Answer(m.id, v) then p.refresh() end end
                    box:SetScript("OnEnterPressed", go)
                    button(c, "Send", 76, go):SetPoint("LEFT", box, "RIGHT", 8, 0)
                    cy = cy + 32
                end
            end
            c:SetHeight(cy + 4); y = y + cy + 12
        end
        child:SetHeight(y + 8)
    end
end

----------------------------------------------------------------------
-- Inbox (the Guild Master and her helper)
----------------------------------------------------------------------
local FILTERS = { { "open", "Open" }, { "new", "New" }, { "look", "Looking" }, { "info", "Asked" }, { "fixed", "Fixed" }, { "wont", "Won't fix" }, { "all", "All" } }
local function buildInbox(p)
    local st = { filter = "open", open = {} }
    p.top = -34
    local child, w = list(p)
    local chips, x = {}, 0
    for _, f in ipairs(FILTERS) do
        local b = button(p, f[2], 78, function() st.filter = f[1]; p.refresh(true) end)
        b:SetPoint("TOPLEFT", x, 0); x = x + 84
        chips[f[1]] = b
    end
    p.refresh = function(force)
        if not force and typingIn(p) then return end
        clear(child)
        for k, b in pairs(chips) do UI:SetSelected(b, k == st.filter) end
        local rows, y = P:List(st.filter), 0
        if #rows == 0 then
            local c = card(child, 0, 60); y = 60
            fs(c, st.filter == "open" and "No open problems. Lovely." or "Nothing here.", 13, SOFT):SetPoint("LEFT", 12, 0)
        end
        for i = 1, math.min(40, #rows) do
            local t = rows[i]
            local n = P:People(t)
            local open = st.open[t.id]
            local c = card(child, y, nil, STATUS_COL[t.st])
            local head = CreateFrame("Button", nil, c); head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(48)
            head:SetScript("OnClick", function()
                if st.merge and st.merge ~= t.id then
                    local a = P:Find(st.merge); st.merge = nil
                    if a then P:MergeByHand(a, t) end
                else st.open[t.id] = not open or nil end
                p.refresh(true)
            end)
            local hl = head:CreateTexture(nil, "HIGHLIGHT"); hl:SetColorTexture(1, 0.95, 0.8, 0.05); hl:SetAllPoints()
            local title = fs(head, t.title, 14, IVORY, "serifBold"); title:SetPoint("TOPLEFT", 12, -8); title:SetWidth(w - 170); title:SetWordWrap(false)
            fs(head, P.STATUS[t.st] .. (t.st == "fixed" and t.ver and " " .. t.ver or ""), 12, STATUS_COL[t.st], nil, "RIGHT"):SetPoint("TOPRIGHT", -12, -10)
            fs(head, string.format("%s   %s, %s   %s", n == 1 and "1 person" or "|cffffb347" .. n .. " people|r", P.KIND_TEXT[t.k], t.p, ago(t.last)), 11, SOFT):SetPoint("TOPLEFT", 12, -30)
            local cy = 52
            if st.merge then
                fs(c, st.merge == t.id and "Now click the one it is the same as." or "Click to put them together.", 11, ORANGE):SetPoint("TOPLEFT", 12, -cy); cy = cy + 20
            end
            if open then
                local box = UI:CreateInput(c, w - 120, 24, { max = P.TITLE_MAX }); box:SetPoint("TOPLEFT", 12, -cy); box:SetText(t.title)
                local function save() box:ClearFocus(); local v = P.Clean and P.Clean(box:GetText()) or strtrim(box:GetText()); if v ~= "" then P:Set(t, { title = v }) end; p.refresh(true) end
                box:SetScript("OnEnterPressed", save)
                local b = button(c, "Rename", 76, save); b:SetPoint("LEFT", box, "RIGHT", 8, 0)
                UI:AddTooltip(b, "Rename", { "A short clear name. Members see this name in the list of known problems and on Discord, never who reported it." })
                cy = cy + 34
                local rs = {}
                for _, r in pairs(t.r) do rs[#rs + 1] = r end
                table.sort(rs, function(a, bb) return a.at > bb.at end)
                for j = 1, math.min(8, #rs) do
                    local r = rs[j]
                    local l = wide(fs(c, string.format("|cffe9d9b0%s|r (%s): %s%s", r.n, r.v, r.t ~= "" and r.t or "me too", r.a and "\n|cff8fd07aAnswered:|r " .. r.a or ""), 12, IVORY), w - 24)
                    l:SetPoint("TOPLEFT", 12, -cy); cy = cy + tall(l) + 5
                end
                if #rs > 8 then fs(c, "and " .. (#rs - 8) .. " more (Copy has them all)", 11, SOFT):SetPoint("TOPLEFT", 12, -cy); cy = cy + 18 end
                if t.q then local q = wide(fs(c, "Asked: " .. t.q, 12, ORANGE), w - 24); q:SetPoint("TOPLEFT", 12, -cy); cy = cy + tall(q) + 5 end
                cy = cy + 4
                -- Statuses
                local bx = 12
                local function act(label, bw, fn, tip, danger)
                    if bx + bw > w - 8 then bx = 12; cy = cy + 30 end
                    local a = button(c, label, bw, fn, danger); a:SetPoint("TOPLEFT", bx, -cy); bx = bx + bw + 6
                    if tip then UI:AddTooltip(a, label, { tip }) end
                    return a
                end
                if t.st ~= "look" then act("Looking into it", 116, function() P:Set(t, { st = "look" }); p.refresh(true) end, "Members see it in the list of known problems.") end
                act("Ask them", 86, function()
                    GuildOS:ShowDialog("OUTLAWOS_PROBLEM_ASK", nil, nil, { run = function(q) P:Ask(t, q); p.refresh(true) end })
                end, "Sends a question to everyone who reported it. Their answers appear here.")
                if t.st ~= "fixed" then act("Fixed", 70, function()
                    GuildOS:ShowDialog("OUTLAWOS_PROBLEM_FIXED", nil, nil, { run = function(v) P:Set(t, { st = "fixed", ver = v }); p.refresh(true) end })
                end, "Tells everyone who reported it, and asks them to update if they are behind.") end
                if t.st ~= "wont" then act("Won't fix", 82, function() P:Set(t, { st = "wont" }); p.refresh(true) end) end
                if t.st == "fixed" or t.st == "wont" then act("Reopen", 76, function() P:Set(t, { st = "look" }); p.refresh(true) end) end
                act("Copy", 64, function() GuildOS:ShowExportPopup("Problem report", P:Text(t)) end, "The whole report, ready to paste to whoever fixes it.")
                act("Same as...", 86, function() st.merge = st.merge ~= t.id and t.id or nil; p.refresh(true) end, "Click this, then the other report it is the same as. They become one.")
                if t.st ~= "new" then act(t.pub == false and "Show to members" or "Hide from members", 140, function() P:Set(t, { pub = t.pub == false }); p.refresh(true) end,
                    "Whether its name is in the list of known problems. New reports are never listed.") end
                act("Delete", 70, function() P:Delete(t); p.refresh(true) end, nil, true)
                cy = cy + 34
            end
            c:SetHeight(cy); y = y + cy + 8
        end
        child:SetHeight(y + 8)
    end
end

GuildOS.Dialogs = GuildOS.Dialogs or {}
GuildOS.Dialogs["OUTLAWOS_PROBLEM_ASK"] = {
    text = "What do you want to ask them?", button1 = "Ask", button2 = CANCEL or "Cancel", hasEditBox = true, maxLetters = 200,
    OnAccept = function(self, d) if d and d.run then d.run(self.editBox:GetText()) end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
GuildOS.Dialogs["OUTLAWOS_PROBLEM_FIXED"] = {
    text = "Which version fixes it?", button1 = "Fixed", button2 = CANCEL or "Cancel", hasEditBox = true, maxLetters = 12,
    OnShow = function(self) self.editBox:SetText(tostring(GuildOS.VERSION)); self.editBox:HighlightText() end,
    OnAccept = function(self, d)
        local v = strtrim(self.editBox:GetText() or "")
        if d and d.run then d.run(v:match("^%d+%.%d+[%.%d]*$") or tostring(GuildOS.VERSION)) end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local TABS = { { "report", "Report a problem", buildReport }, { "mine", "My reports", buildMine }, { "inbox", "Inbox", buildInbox } }
local function build()
    local f = CreateFrame("Frame", "OutlawOSProblems", UIParent, "BackdropTemplate")
    f:SetSize(W, H); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true)
    f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if artOn() and GuildOS.Art.Ornate then
        local o = GuildOS.Art.Ornate(f, 24); o:SetAllPoints(); o:SetFrameLevel(f:GetFrameLevel())
    else
        f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        f:SetBackdropColor(0.04, 0.06, 0.11, 0.97); f:SetBackdropBorderColor(0.72, 0.55, 0.25, 1)
    end
    local top = CreateFrame("Frame", nil, f); top:SetAllPoints(); top:SetFrameLevel(f:GetFrameLevel() + 3)   -- over the painted frame
    local ic = top:CreateTexture(nil, "ARTWORK"); ic:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\pr_bug"); ic:SetSize(30, 30); ic:SetPoint("TOPLEFT", 22, -16)
    fs(top, "Report a Problem", 19, GOLD, "serifBold"):SetPoint("TOPLEFT", 60, -20)
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton"); x:SetPoint("TOPRIGHT", -4, -4); x:SetScript("OnClick", function() f:Hide() end)
    f.tabs, f.pages = {}, {}
    local bx = 24
    for _, t in ipairs(TABS) do
        local b = button(f, t[2], t[1] == "report" and 150 or 130, function() f:Go(t[1]) end)
        b:SetPoint("TOPLEFT", bx, -56); bx = bx + b:GetWidth() + 8
        f.tabs[t[1]] = b
    end
    function f:Go(key)
        if key == "inbox" and not P:IsStaff() then key = "report" end
        for _, t in ipairs(TABS) do
            if t[1] == key and not self.pages[key] then
                local p = CreateFrame("Frame", nil, self); p:SetPoint("TOPLEFT", 24, -96); p:SetPoint("BOTTOMRIGHT", -24, 22)
                self.pages[key] = p
                t[3](p)
            end
        end
        self.cur = key
        for k, p in pairs(self.pages) do p:SetShown(k == key) end
        self:Paint(true)
    end
    function f:Paint(force)
        for k, b in pairs(self.tabs) do UI:SetSelected(b, k == self.cur) end
        self.tabs.inbox:SetShown(P:IsStaff())
        local n = P:NewCount()
        self.tabs.inbox.label:SetText(n > 0 and "Inbox (" .. n .. " new)" or "Inbox")
        local q = 0
        for _, m in ipairs(P:DB().mine) do if m.q and not m.a then q = q + 1 end end
        self.tabs.mine.label:SetText(q > 0 and "My reports (" .. q .. ")" or "My reports")
        local p = self.pages[self.cur]
        if p and p.refresh then p.refresh(force) end
    end
    P.onChange.panel = function() if f:IsShown() then f:Paint() end end
    table.insert(UISpecialFrames, "OutlawOSProblems")
    f:Hide()
    return f
end

function P:Open(tab)
    if not GuildOS:InEKO() then GuildOS:Print("Problem reports are for members of Eastern Kingdoms Outlaws.") return end
    if not self:DB() then return end
    win = win or build()
    P.win = win
    local page = self:Page()
    win:Show(); win:Raise()
    win:Go("report")
    win.pages.report:Open(page)
    if tab or self:NewCount() > 0 then win:Go(tab or "inbox") end
end

----------------------------------------------------------------------
-- The bug icon, in the bottom right corner of the window on every page
----------------------------------------------------------------------
function P:AttachIcon(f)
    local b = CreateFrame("Button", nil, f)
    -- The bug and its words are one button (2.43.06): the words stand to the left of it, away from the corner's grip.
    local SIZE, GAP = artOn() and 30 or 24, 5
    b:SetHeight(SIZE); b:SetPoint("BOTTOMRIGHT", -28, 5)
    b:SetFrameLevel(f:GetFrameLevel() + 60)
    local t = b:CreateTexture(nil, "ARTWORK"); t:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\pr_bug"); t:SetSize(SIZE, SIZE); t:SetPoint("RIGHT")
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\pr_bug"); hl:SetAllPoints(t); hl:SetBlendMode("ADD"); hl:SetAlpha(0.4)
    b.words = fs(b, "Report a Bug", 14, GOLD, "serifBold", "RIGHT"); b.words:SetPoint("RIGHT", t, "LEFT", -GAP, 0)
    b.words:SetWordWrap(false); b.words:SetShadowOffset(1, -1); b.words:SetShadowColor(0, 0, 0, 1)
    -- In a window too narrow for them beside the motto's plate, or without the guild's art, the bug stands alone.
    local function fit()
        local w = GAP + math.ceil(math.max(60, b.words:GetStringWidth() or 0))
        local room = artOn() and (f:GetWidth() or 0) / 2 - 294 - 28 - SIZE >= w + 8
        b.words:SetShown(room and true or false)
        b:SetWidth(SIZE + (room and w or 0))
    end
    local foot = f.footer or f
    foot:HookScript("OnSizeChanged", fit)   -- the footer is as wide; the window's own handler is replaced later
    fit()
    b.n = fs(b, "", 11, ORANGE, nil, "CENTER"); b.n:SetPoint("BOTTOMRIGHT", t, "TOPLEFT", 9, -11)
    function b:Count()
        local n = GuildOS:InEKO() and P:NewCount() or 0
        self.n:SetText(n > 0 and n or "")
    end
    b:SetScript("OnClick", function() if P.win and P.win:IsShown() then P.win:Hide() else P:Open() end end)
    b:SetScript("OnEnter", function(self)
        self.words:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine("Report a Bug", 0.98, 0.82, 0.45)
        GameTooltip:AddLine("Something broken, laggy or confusing on this page? Or an idea? Tell us here.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.words:SetTextColor(GOLD[1], GOLD[2], GOLD[3]); GameTooltip:Hide() end)
    P.onChange.icon = function() if f:IsShown() then b:Count() end end
    f:HookScript("OnShow", function() fit(); GuildOS:SafeCall(b.Count, b) end)
    return b
end
