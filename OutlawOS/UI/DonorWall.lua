-- UI/DonorWall.lua: the Donor Wall (/donors, the guild bank's activity page, or the badge on a member's card). A plaque for
-- everybody who gave, most first, and one special sign. Officers can click a plaque, or type a name, to add gold that was given
-- before the bank's ledger started and a line for the plaque. Who gave what is in Modules/Donors.lua.
local GuildOS = _G.GuildOS
local D = GuildOS and GuildOS.Donors
if not D then return end
local W = {}
GuildOS.DonorWall = W

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\"
local IVORY, GOLD, SOFT, GREEN, RED, INK = { 0.96, 0.92, 0.82 }, { 1.00, 0.84, 0.47 }, { 0.78, 0.73, 0.64 }, { 0.62, 0.92, 0.62 }, { 0.95, 0.55, 0.45 }, { 0.28, 0.16, 0.06 }
local floor, min, max, ceil = math.floor, math.min, math.max, math.ceil
local FW, FH = 1080, 720
local function txt(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "CENTER", true) end
local function plain(p, size, col, just) return GuildOS.MarksPanel.txt(p, size, col, just or "LEFT") end
local function button(p, t, w, h, style, size) return GuildOS.MarksPanel.mkBtn(p, t, w, h, style or "dark", size or 14) end

-- In Media\donor_plaques (1024 x 1024): y, height; the middle of the socket x, y; where the name starts and how wide it may be.
-- All in the picture's own points; every plaque is 666 wide.
local PLAQUE = { { 0, 187, 118, 94, 120, 209, 376 }, { 191, 181, 118, 92, 120, 209, 376 }, { 376, 190, 118, 96, 120, 209, 376 }, { 570, 196, 128, 96, 120, 255, 298 }, { 770, 240, 131, 114, 120, 266, 286 } }
local PW, PH, K = 372, 108, 372 / 666
function W.BadgeTex(t, i, h)
    t:SetTexture(MEDIA .. "donor_badges"); t:SetTexCoord((i - 1) * 204 / 1024, (i * 204) / 1024, 26 / 256, 230 / 256); t:SetSize(h, h)
end

local function plaque(f, i)
    local b = f.pl[i]
    if b then return b end
    b = CreateFrame("Button", nil, f); f.pl[i] = b
    b:SetSize(PW, PH)
    b.tex = b:CreateTexture(nil, "ARTWORK"); b.badge = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.big = txt(b, 20, IVORY); b.small = txt(b, 15, IVORY); b.l = plain(b, 12, SOFT, "CENTER")
    b:SetScript("OnEnter", function()
        b.tex:SetVertexColor(1.0, 1.0, 1.0); b.badge:SetVertexColor(1, 1, 1)
        local e = b.e
        if e and GameTooltip then
            GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:SetText(e.name, 1, 0.84, 0.47); GameTooltip:AddLine(D.TIERS[e.tier] and D.TIERS[e.tier].name or "No badge yet", 1, 1, 1)
            if e.line then GameTooltip:AddLine("\"" .. e.line .. "\"", 0.85, 0.80, 0.70, true) end
            if GuildOS:IsOfficer() then GameTooltip:AddLine(e.gold .. "g in all" .. (e.extra ~= 0 and (", " .. e.extra .. "g of it added by an officer") or "") .. ". Click to change.", 0.62, 0.92, 0.62, true) end
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function() b.tex:SetVertexColor(0.93, 0.93, 0.93); if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function() if GuildOS:IsOfficer() and b.e then W:Edit(b.e) end end)
    b.tex:SetVertexColor(0.93, 0.93, 0.93)
    return b
end
local function hang(b, e, x, y)
    local p = PLAQUE[max(1, e.tier)]
    b.e = e
    b:ClearAllPoints(); b:SetPoint("CENTER", W.f, "TOPLEFT", x, -y); b:Show()
    b.tex:SetTexture(MEDIA .. "donor_plaques"); b.tex:SetTexCoord(0, 666 / 1024, p[1] / 1024, (p[1] + p[2]) / 1024)
    b.tex:SetSize(666 * K, p[2] * K); b.tex:ClearAllPoints()
    -- the sockets sit on one line, whatever crown or wings a plaque has
    b.tex:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -(PH / 2 - p[4] * K))
    W.BadgeTex(b.badge, max(1, e.tier), p[5] * K); b.badge:ClearAllPoints(); b.badge:SetPoint("CENTER", b, "TOPLEFT", p[3] * K, -PH / 2)
    b.badge:SetShown(e.tier > 0)
    local w, cx = p[7] * K, (p[6] + p[7] / 2) * K
    b.n = (#e.name > (w > 180 and 18 or 15)) and b.small or b.big; b.big:SetText(""); b.small:SetText("")
    b.n:SetText(e.name); b.n:SetWidth(w); b.n:ClearAllPoints(); b.n:SetPoint("CENTER", b, "TOPLEFT", cx, -(PH / 2 - (e.line and 8 or 0)))
    local c = D.TIERS[max(1, e.tier)].rgb; b.n:SetTextColor(c[1], c[2], c[3])
    b.l:SetText(e.line or ""); b.l:SetWidth(w); b.l:SetWordWrap(true); b.l:ClearAllPoints(); b.l:SetPoint("TOP", b, "TOPLEFT", cx, -(PH / 2 + 3))
    b:SetAlpha(e.hidden and 0.45 or 1)
end

local function box(p, w, label, numeric)
    local e = CreateFrame("EditBox", nil, p); e:SetSize(w, 30); e:SetAutoFocus(false); e:SetFont(STANDARD_TEXT_FONT, 14, ""); e:SetTextColor(1, 0.95, 0.85); e:SetTextInsets(8, 8, 0, 0)
    local g = e:CreateTexture(nil, "BACKGROUND"); g:SetAllPoints(); g:SetColorTexture(0.62, 0.46, 0.22, 1)
    local h = e:CreateTexture(nil, "BACKGROUND", nil, 1); h:SetPoint("TOPLEFT", 1, -1); h:SetPoint("BOTTOMRIGHT", -1, 1); h:SetColorTexture(0.06, 0.04, 0.03, 1)
    e.lab = plain(p, 13, SOFT); e.lab:SetPoint("BOTTOMLEFT", e, "TOPLEFT", 0, 4); e.lab:SetText(label)
    e:SetScript("OnEscapePressed", function() e:ClearFocus() end); e:SetScript("OnEnterPressed", function() e:ClearFocus() end)
    return e
end

function W:Build()
    local f = CreateFrame("Frame", "OutlawOSDonorWall", UIParent); self.f = f
    f:SetSize(FW, FH); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local e = f:CreateTexture(nil, "BACKGROUND"); e:SetPoint("TOPLEFT", -3, 3); e:SetPoint("BOTTOMRIGHT", 3, -3); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    f.bg = f:CreateTexture(nil, "BORDER"); f.bg:SetAllPoints()
    f.title = txt(f, 34, GOLD); f.title:SetPoint("TOP", 0, -22); f.title:SetText("The Donor Wall")
    f.sub = txt(f, 15, SOFT); f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -4); f.sub:SetWidth(640); f.sub:SetText("Their gold pays for our events, prizes, vouchers and raid supplies. Thank you!")
    f.pl = {}
    f.sign = f:CreateTexture(nil, "ARTWORK"); f.signT = txt(f, 17, INK); f.signT:SetWordWrap(true); f.signT:SetShadowOffset(0, 0)
    f.empty = txt(f, 20, IVORY); f.empty:SetPoint("CENTER", 0, 40); f.empty:SetWidth(560); f.empty:SetWordWrap(true)
    local x = button(f, "X", 36, 36); x:SetPoint("TOPRIGHT", -14, -14); x:SetScript("OnClick", function() W:Close() end)
    f.prev = button(f, "<", 44, 34, "dark", 18); f.prev:SetPoint("BOTTOM", -92, 26); f.prev:SetScript("OnClick", function() W.page = W.page - 1; W:Paint() end)
    f.next = button(f, ">", 44, 34, "dark", 18); f.next:SetPoint("BOTTOM", 92, 26); f.next:SetScript("OnClick", function() W.page = W.page + 1; W:Paint() end)
    f.pg = txt(f, 16, IVORY); f.pg:SetPoint("BOTTOM", 0, 34)
    f.how = plain(f, 13, IVORY, "CENTER"); f.how:SetPoint("BOTTOM", 0, 66); f.how:SetWidth(620); f.how:SetWordWrap(true)
    f.man = button(f, "Manage", 120, 34, "dark", 14); f.man:SetPoint("TOPLEFT", 14, -14); f.man:SetScript("OnClick", function() if W.ed and W.ed:IsShown() then W.ed:Hide() else W:Edit() end end)
    f:Hide()
    f:SetScript("OnHide", function() W:Drop() end)
    if UISpecialFrames then tinsert(UISpecialFrames, "OutlawOSDonorWall") end
end
function W:Drop()
    local f = self.f
    f.bg:SetTexture(nil); f.sign:SetTexture(nil)
    for _, b in ipairs(f.pl) do b.tex:SetTexture(nil); b.badge:SetTexture(nil); b:Hide() end
    if self.ed then self.ed:Hide() end
end
function W:Close() if self.f then self.f:Hide() end end
function W:Open()
    if not self.f then self:Build() end
    local f = self.f
    if f:IsShown() then f:Hide(); return end
    self.page = 1
    if GuildOS:IsOfficer() then D:Share() end
    f.bg:SetTexture(MEDIA .. "donor_wall")
    f:Show(); f:Raise(); self:Paint()
end

function W:Paint()
    local f = self.f
    if not (f and f:IsShown()) then return end
    local list, sign = D:List(), D:Sign()
    -- the sign takes the first row of the first page
    local first, per = sign and 6 or 8, 8
    local pages = max(1, #list <= first and 1 or 1 + ceil((#list - first) / per))
    self.page = max(1, min(pages, self.page or 1))
    local on1 = self.page == 1
    f.sign:SetShown(sign ~= nil and on1); f.signT:SetShown(sign ~= nil and on1)
    local top = 158
    if sign and on1 then
        f.sign:SetTexture(MEDIA .. "donor_sign"); f.sign:SetSize(400, 200); f.sign:ClearAllPoints(); f.sign:SetPoint("CENTER", f, "TOPLEFT", FW / 2, -186)
        f.signT:SetText(sign); f.signT:SetWidth(212); f.signT:ClearAllPoints(); f.signT:SetPoint("CENTER", f, "TOPLEFT", FW / 2 - 8, -219)
        top = 336
    end
    local n = on1 and first or per
    local from = on1 and 0 or first + (self.page - 2) * per
    for i = 1, max(n, #f.pl) do
        local e = i <= n and list[from + i]
        if e then
            local alone = i == #list - from and i % 2 == 1
            hang(plaque(f, i), e, alone and FW / 2 or FW / 2 + (i % 2 == 1 and -193 or 193), top + floor((i - 1) / 2) * 112)
        elseif f.pl[i] then f.pl[i]:Hide() end
    end
    f.empty:SetText(#list == 0 and "No plaques yet. The first one could be yours!" or "")
    f.prev:SetShown(pages > 1); f.next:SetShown(pages > 1); f.pg:SetText(pages > 1 and (self.page .. " / " .. pages) or "")
    f.prev:SetEnabled(self.page > 1); f.next:SetEnabled(self.page < pages)
    local t = {}
    for i, k in ipairs(D.TIERS) do t[i] = string.format("|cff%02x%02x%02x%s %dg|r", k.rgb[1] * 255, k.rgb[2] * 255, k.rgb[3] * 255, (k.name:gsub(" Donor", "")), k.gold) end
    f.how:SetText("Put gold in the guild bank to earn a badge and a plaque.\n" .. table.concat(t, "   "))
    f.man:SetShown(GuildOS:IsOfficer() and true or false)
end

----------------------------------------------------------------------
-- Officers: gold from before the ledger, a line, the sign
----------------------------------------------------------------------
function W:Edit(e)
    if not GuildOS:IsOfficer() then return end
    local p = self.ed
    if not p then
        p = CreateFrame("Frame", nil, self.f); self.ed = p
        p:SetSize(430, 486); p:SetPoint("CENTER", 0, 0); p:SetFrameLevel(self.f:GetFrameLevel() + 20); p:EnableMouse(true)
        local g = p:CreateTexture(nil, "BACKGROUND"); g:SetAllPoints(); g:SetColorTexture(0.80, 0.62, 0.28, 1)
        local h = p:CreateTexture(nil, "BACKGROUND", nil, 1); h:SetPoint("TOPLEFT", 2, -2); h:SetPoint("BOTTOMRIGHT", -2, 2); h:SetColorTexture(0.10, 0.06, 0.04, 1)
        local t = txt(p, 22, GOLD); t:SetPoint("TOP", 0, -14); t:SetText("Manage the Donor Wall")
        p.since = plain(p, 12, SOFT, "CENTER"); p.since:SetPoint("TOP", 0, -44); p.since:SetWidth(396); p.since:SetWordWrap(true)
        p.name = box(p, 390, "Name"); p.name:SetPoint("TOPLEFT", 20, -112)
        p.gold = box(p, 390, "Gold given before that (replaces the old number)"); p.gold:SetPoint("TOPLEFT", 20, -168); p.gold:SetMaxLetters(8)
        p.line = box(p, 390, "A line on the plaque (optional, up to " .. D.LINE .. " letters)"); p.line:SetPoint("TOPLEFT", 20, -224); p.line:SetMaxLetters(D.LINE)
        p.hide = button(p, "", 190, 34, "dark", 13); p.hide:SetPoint("TOPLEFT", 20, -266); p.hide:SetScript("OnClick", function() p.hidden = not p.hidden or nil; W:EditPaint() end)
        p.save = button(p, "Save", 190, 34, "gold", 15); p.save:SetPoint("TOPRIGHT", -20, -266)
        p.save:SetScript("OnClick", function()
            local ok, why = D:Set(p.name:GetText() or "", p.gold:GetText(), p.line:GetText(), p.hidden)
            p.msg:SetText(ok and "Saved. Everybody online sees it now." or why); local c = ok and GREEN or RED; p.msg:SetTextColor(c[1], c[2], c[3])
            if ok then p.name:ClearFocus(); p.gold:ClearFocus(); p.line:ClearFocus(); W:Paint() end
        end)
        p.msg = plain(p, 13, GREEN, "CENTER"); p.msg:SetPoint("TOP", 0, -310); p.msg:SetWidth(390)
        p.signB = box(p, 390, "The special sign at the top (empty: no sign)"); p.signB:SetPoint("TOPLEFT", 20, -358); p.signB:SetMaxLetters(D.SIGN)
        local s = button(p, "Save sign", 190, 34, "gold", 15); s:SetPoint("TOPLEFT", 20, -400); s:SetScript("OnClick", function() D:SetSign(p.signB:GetText()); p.signB:ClearFocus(); W.page = 1; W:Paint() end)
        local x = button(p, "Close", 190, 34, "dark", 14); x:SetPoint("TOPRIGHT", -20, -400); x:SetScript("OnClick", function() p:Hide() end)
        local i = plain(p, 12, SOFT, "CENTER"); i:SetPoint("BOTTOM", 0, 14); i:SetWidth(396); i:SetWordWrap(true); i:SetText("A number below 0 takes gold off, for deposits that were the guild's own.")
    end
    p.name:SetText(e and e.name or ""); p.gold:SetText(e and e.extra ~= 0 and tostring(e.extra) or ""); p.line:SetText(e and e.line or ""); p.hidden = e and e.hidden or nil
    p.signB:SetText(D:Sign() or ""); p.msg:SetText("")
    local since = D:Since()
    p.since:SetText(since and ("Gold in the bank's ledger counts by itself, since " .. date("%d %b %Y", since) .. ". Add only what was given before that, or by mail or trade.") or "The bank's ledger is still empty here: open the guild bank once. Until then, add gold by hand.")
    self:EditPaint(); p:Show()
end
function W:EditPaint() local p = self.ed; p.hide.label:SetText(p.hidden and "Plaque: hidden" or "Plaque: shown") end

-- On a member's card, beside the portrait.
function W:Card(f, name)
    local t, d, line = D:Badge(name)
    local b = f.donor
    if not t then if b then b:Hide() end return end
    if not b then
        b = CreateFrame("Button", nil, f); f.donor = b
        b:SetSize(48, 48); b:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", 14, -14); b:SetFrameLevel(f:GetFrameLevel() + 14)
        b.tex = b:CreateTexture(nil, "OVERLAY"); b.tex:SetPoint("CENTER")
        b:SetScript("OnEnter", function() if GameTooltip and b.d then GameTooltip:SetOwner(b, "ANCHOR_RIGHT"); GameTooltip:SetText(b.d.name, b.d.rgb[1], b.d.rgb[2], b.d.rgb[3]); GameTooltip:AddLine("Gave at least " .. b.d.gold .. "g to the guild bank.", 1, 1, 1); if b.line then GameTooltip:AddLine("\"" .. b.line .. "\"", 0.85, 0.80, 0.70, true) end GameTooltip:AddLine("Click for the Donor Wall.", 0.7, 0.9, 0.7); GameTooltip:Show() end end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        b:SetScript("OnClick", function() if not (W.f and W.f:IsShown()) then W:Open() end end)
    end
    b.d, b.line = d, line
    W.BadgeTex(b.tex, t, 54); b:Show()
end
SLASH_OUTLAWOSDONORS1, SLASH_OUTLAWOSDONORS2 = "/donors", "/donorwall"
SlashCmdList["OUTLAWOSDONORS"] = function() W:Open() end
