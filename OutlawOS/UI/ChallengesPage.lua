-- The Challenges tab of the Shop (2.11.00): daily, weekly, monthly and the guild's challenge. The numbers come from
-- Modules/Challenges.lua; the look borrows the Shop's own helpers through P.H (set at the end of UI/MarksPanel.lua).
local GuildOS = _G.GuildOS
local P = GuildOS.MarksPanel
local C = GuildOS.Challenges
local M = GuildOS.Marks

local ROWS = 10
local TABS = { "d", "w", "m", "g" }

local function fmtLeft(sec)
    local d, h, m = math.floor(sec / 86400), math.floor((sec % 86400) / 3600), math.floor((sec % 3600) / 60)
    if d > 0 then return d .. "d " .. h .. "h" end
    if h > 0 then return h .. "h " .. m .. "m" end
    return m .. "m"
end

function P.BuildChal(f)
    local H = P.H
    local v = H.pageFrame(f, "chal")
    v.title = H.txt(v, 30, H.HEAD, "LEFT", true); v.title:SetText("Challenges")
    v.sub = H.txt(v, 14, H.IVORY, "LEFT"); v.sub:SetWordWrap(true)
    v.sub:SetText("Finish them and they pay by themselves. Everyone gets the same ones. Daily and weekly challenges turn over at 7 PM Eastern (Monday for the week).")
    v.tabs = {}
    for i, per in ipairs(TABS) do
        local b = H.mkBtn(v, C.NAMES[per], 150, 34, "dark", 15)
        b:SetScript("OnClick", function() v.per = per; P:Paint() end)
        local ic = b:CreateTexture(nil, "OVERLAY"); ic:SetSize(26, 26); ic:SetPoint("LEFT", 8, 0)
        ic:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\mk_ch_" .. ({ d = "daily", w = "weekly", m = "monthly", g = "guild" })[per] .. ".tga")
        v.tabs[per] = b
    end
    v.card = H.box(v, 0.80)
    v.head = H.txt(v.card, 20, H.HEAD, "LEFT", true); v.head:SetPoint("TOPLEFT", 20, -14)
    v.left = H.txt(v.card, 14, H.SOFT, "RIGHT"); v.left:SetPoint("TOPRIGHT", -20, -18)
    v.rule = v.card:CreateTexture(nil, "ARTWORK"); v.rule:SetColorTexture(0.80, 0.60, 0.25, 0.5); v.rule:SetHeight(1)
    v.rule:SetPoint("TOPLEFT", 16, -46); v.rule:SetPoint("TOPRIGHT", -16, -46)
    v.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, v.card)
        -- the painted plaque: two caps and a stretched middle (Media/mk_cq_row.tga, 1024 x 128 with 128-pixel caps)
        r.bgL = r:CreateTexture(nil, "BACKGROUND"); r.bgM = r:CreateTexture(nil, "BACKGROUND"); r.bgR = r:CreateTexture(nil, "BACKGROUND")
        r.bgL:SetTexCoord(0, 0.125, 0, 1); r.bgM:SetTexCoord(0.125, 0.875, 0, 1); r.bgR:SetTexCoord(0.875, 1, 0, 1)
        r.bgL:SetPoint("TOPLEFT"); r.bgL:SetPoint("BOTTOMLEFT"); r.bgR:SetPoint("TOPRIGHT"); r.bgR:SetPoint("BOTTOMRIGHT")
        r.bgM:SetPoint("TOPLEFT", r.bgL, "TOPRIGHT"); r.bgM:SetPoint("BOTTOMRIGHT", r.bgR, "BOTTOMLEFT")
        r.coin = r:CreateTexture(nil, "OVERLAY"); r.coin:SetSize(20, 20); r.coin:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\cq_coin.tga")
        r.pips = {}
        for k = 1, 5 do r.pips[k] = r:CreateTexture(nil, "OVERLAY"); r.pips[k]:SetSize(14, 14) end
        r.mark = H.txt(r, 20, H.GREEN, "CENTER", true); r.mark:SetPoint("LEFT", 8, 0); r.mark:SetWidth(24)
        r.seal = r:CreateTexture(nil, "OVERLAY"); r.seal:SetSize(30, 30); r.seal:SetPoint("CENTER", r.mark, "CENTER", 0, 0)
        r.seal:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\mk_cq_seal0.tga")
        r.name = H.txt(r, 15, H.IVORY, "LEFT"); r.name:SetPoint("LEFT", 40, 0); r.name:SetWordWrap(false)
        r.reward = H.txt(r, 13, H.GOLD, "RIGHT"); r.reward:SetPoint("RIGHT", -12, 0)
        r.cnt = H.txt(r, 14, H.IVORY, "RIGHT"); r.cnt:SetWidth(60)
        r.barbg = r:CreateTexture(nil, "ARTWORK"); r.barbg:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\cq_track.tga"); r.barbg:SetSize(180, 14)
        r.bar = r:CreateTexture(nil, "OVERLAY"); r.bar:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\cq_fill.tga"); r.bar:SetHeight(14)
        r.bar:SetPoint("LEFT", r.barbg, "LEFT", 0, 0)
        r.rr = H.mkBtn(r, "Re-roll", 104, 26, "dark", 12); r.rr:SetPoint("RIGHT", -8, 0)
        r.rr:SetScript("OnClick", function()
            local per, id, cost = r.per, r.id, r.cost or 0
            if not (per and id) then return end
            local function go()
                local ok, msg = C:Reroll(per, id)
                if GuildOS.Print then GuildOS:Print("|cffffd070Challenges:|r " .. msg) end
                P:Paint()
            end
            if cost > 0 and P.Info then
                P:Info("Re-roll this challenge?", "Swap this one for a fresh challenge.\n\nIt costs " .. cost .. " Marks. You cannot get them back.", "Re-roll for " .. cost, go)
            else go() end
        end)
        v.rows[i] = r
    end
    -- the guild's challenge
    v.g = CreateFrame("Frame", nil, v.card)
    v.g.text = H.txt(v.g, 24, H.HEAD, "LEFT", true); v.g.text:SetPoint("TOPLEFT", 6, -6)
    v.g.barbg = v.g:CreateTexture(nil, "ARTWORK"); v.g.barbg:SetColorTexture(0, 0, 0, 0.6); v.g.barbg:SetHeight(22)
    v.g.barbg:SetPoint("TOPLEFT", 6, -48); v.g.barbg:SetPoint("TOPRIGHT", -6, -48)
    v.g.bar = v.g:CreateTexture(nil, "OVERLAY"); v.g.bar:SetColorTexture(0.80, 0.60, 0.25, 0.95); v.g.bar:SetHeight(22)
    v.g.bar:SetPoint("LEFT", v.g.barbg, "LEFT", 0, 0)
    v.g.num = H.txt(v.g, 16, H.IVORY, "CENTER", true); v.g.num:SetPoint("CENTER", v.g.barbg, "CENTER", 0, 0)
    v.g.info = H.txt(v.g, 15, H.IVORY, "LEFT"); v.g.info:SetPoint("TOPLEFT", 6, -84); v.g.info:SetWordWrap(true); v.g.info:SetJustifyV("TOP")
    v.g.top = H.txt(v.g, 15, H.IVORY, "LEFT"); v.g.top:SetPoint("TOPLEFT", 6, -190); v.g.top:SetWordWrap(true); v.g.top:SetJustifyV("TOP")
    v.foot = H.txt(v, 13, H.SOFT, "LEFT"); v.foot:SetWordWrap(true)
    return v
end

function P.PaintChal(f)
    local H = P.H
    local v = f.chal
    if not v then return end
    local bw, bh = H.pageSize(f)
    H.place0(v, bw, bh)
    v.per = v.per or "d"
    v.title:ClearAllPoints(); v.title:SetPoint("TOPLEFT", 36, -22)
    v.sub:ClearAllPoints(); v.sub:SetPoint("TOPLEFT", 38, -62); v.sub:SetWidth(bw - 80)
    local famKey = M:MyFam()
    -- the tabs, each with how many are done
    local x = 34
    for _, per in ipairs(TABS) do
        local b = v.tabs[per]
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -100); x = x + 158
        local label = C.NAMES[per]
        if per ~= "g" then
            local key = C:Key(per)
            local prog = C:Progress(per, key, famKey)
            local a = famKey and M:Calc().fam[famKey]
            local done = 0
            for _, id in ipairs((C:Eff(per, key, a))) do if (prog[id] or 0) >= (C:Goal(per, id) or 1e9) then done = done + 1 end end
            label = label .. "  " .. done .. "/" .. #C:Eff(per, key, a)
        else
            local gs = C:GuildState()
            label = label .. (gs.met and "  done" or ("  " .. math.floor(100 * math.min(1, gs.total / gs.goal)) .. "%"))
        end
        H.setLabel(b, label)
        if b.SetStyle then b:SetStyle(per == v.per and "gold" or "dark") end
    end
    v.card:ClearAllPoints(); v.card:SetPoint("TOPLEFT", 30, -148); v.card:SetSize(bw - 60, bh - 148 - 56)
    local cw = bw - 60
    local per = v.per
    for _, r in ipairs(v.rows) do r:Hide() end
    v.g:Hide()
    v.left:SetText("Resets in " .. fmtLeft(C:Left(per == "g" and "w" or per)))
    if per ~= "g" then
        local key = C:Key(per)
        local a = famKey and M:Calc().fam[famKey]
        local set, used = C:Eff(per, key, a)
        local prog = C:Progress(per, key, famKey)
        local maxR = C:RerollMax(per, key)
        local nextCost = (used < maxR) and C:RerollCost(per, used) or nil
        local doneMap = (a and a.chDone) or {}
        local done = 0
        v.head:SetText(C.NAMES[per] .. " challenges   -   harder ones pay more: " .. C:RewardText(per))
        local avail = bh - 148 - 56 - 60
        local rh = math.min(46, math.floor(avail / math.max(1, #set)) - 4)
        for i, id in ipairs(set) do
            local r = v.rows[i]
            if r then
                local goal = C:Goal(per, id) or 1
                local have = math.min(prog[id] or 0, goal)
                local fin = (prog[id] or 0) >= goal
                if fin then done = done + 1 end
                r:Show(); r:ClearAllPoints()
                r:SetPoint("TOPLEFT", 14, -56 - (i - 1) * (rh + 4)); r:SetPoint("TOPRIGHT", -14, -56 - (i - 1) * (rh + 4)); r:SetHeight(rh)
                r.name:SetText(C:Text(per, id))
                r.name:SetTextColor(fin and 0.6 or H.IVORY[1], fin and 0.95 or H.IVORY[2], fin and 0.6 or H.IVORY[3])
                local MD = "Interface\\AddOns\\OutlawOS\\Media\\"
                local rowTex = MD .. (fin and "mk_cq_rowd.tga" or "mk_cq_row.tga")
                r.bgL:SetTexture(rowTex); r.bgM:SetTexture(rowTex); r.bgR:SetTexture(rowTex)
                r.bgL:SetWidth(rh); r.bgR:SetWidth(rh)
                r.mark:SetText(""); r.seal:Show(); r.seal:SetTexture(MD .. (fin and "mk_cq_seal.tga" or "mk_cq_seal0.tga")); r.seal:SetAlpha(fin and 1 or 0.55)
                r.coin:ClearAllPoints(); r.coin:SetPoint("RIGHT", -124, 0); r.coin:SetShown(not fin)
                r.reward:SetText(fin and ((doneMap[per .. key .. id]) and "Paid" or "Paying...") or ("+" .. C:PayFor(per, id)))
                r.reward:ClearAllPoints(); r.reward:SetPoint("RIGHT", fin and -124 or -148, 0)
                r.barbg:ClearAllPoints(); r.barbg:SetPoint("RIGHT", -208, 0)
                local frac = have / goal
                r.bar:SetTexture(MD .. ((frac >= 0.75 and frac < 1) and "mk_cq_hot.tga" or "mk_cq_fill.tga"))
                r.bar:SetWidth(math.max(1, math.floor(180 * frac))); r.bar:SetTexCoord(0, math.max(0.01, frac), 0, 1)
                r.bar:SetShown(have > 0)
                local dif = C.DIFF[id] or 3
                r.cnt:ClearAllPoints(); r.cnt:SetPoint("RIGHT", r.barbg, "LEFT", -10, 0)
                for k = 5, 1, -1 do
                    local pp = r.pips[k]
                    pp:SetTexture(MD .. (k <= dif and "mk_cq_pip1.tga" or "mk_cq_pip0.tga")); pp:SetAlpha(k <= dif and 1 or 0.7)
                    pp:ClearAllPoints()
                    if k == 5 then pp:SetPoint("RIGHT", r.cnt, "LEFT", -8, 0) else pp:SetPoint("RIGHT", r.pips[k + 1], "LEFT", -1, 0) end
                    pp:Show()
                end
                r.cnt:SetText(have .. " / " .. goal)
                r.name:SetWidth(math.max(120, cw - 40 - 60 - 180 - 100 - 130 - 112 - 40))
                r.per, r.id, r.cost = per, id, nextCost
                local can = (not fin) and nextCost ~= nil and not (doneMap[per .. key .. id])
                r.rr:SetShown(can)
                if can then H.setLabel(r.rr, nextCost == 0 and "Re-roll (free)" or ("Re-roll " .. nextCost)) end
            end
        end
        v.foot:ClearAllPoints(); v.foot:SetPoint("BOTTOMLEFT", 38, 12); v.foot:SetWidth(bw - 80)
        v.foot:SetText("Done " .. done .. " of " .. #set .. " this " .. C.PAY[per].label .. ". Progress counts what you did since the " .. C.PAY[per].label .. " began. " ..
            (per == "d" and "Dungeon challenges use the clears OutlawOS logs for you. " or "Crates from weekly and monthly challenges wait in Inventory. ") ..
            "Re-rolls left: " .. (maxR - used) .. " of " .. maxR .. (nextCost and (nextCost == 0 and " (the next is free)." or (" (the next costs " .. nextCost .. " Marks).")) or "."))
    else
        local gs = C:GuildState()
        v.head:SetText("The guild's challenge this week   -   everyone who helps gets " .. C.GUILD_PAY.c.text)
        v.g:Show(); v.g:ClearAllPoints()
        v.g:SetPoint("TOPLEFT", 20, -60); v.g:SetPoint("BOTTOMRIGHT", -20, 14)
        v.g.text:SetText(gs.text)
        v.g.barbg:SetWidth(cw - 52)
        local fw = math.max(1, math.floor((cw - 52) * math.min(1, gs.total / gs.goal)))
        v.g.bar:SetWidth(fw); v.g.bar:SetShown(gs.total > 0)
        v.g.num:SetText(gs.total .. " / " .. gs.goal)
        local lines = {}
        lines[#lines + 1] = gs.met and "|cff73e673The guild did it!|r" or "Keep going. It ends when the week does."
        lines[#lines + 1] = "You put in " .. gs.mine .. (gs.rank and ("  (rank " .. gs.rank .. " of " .. #gs.rows .. " helpers)") or "  (you have not helped yet)") .. "."
        lines[#lines + 1] = "Reward for helping at all: " .. C.GUILD_PAY.c.text .. ", paid when the guild reaches the goal. The top three helpers also get " .. C.GUILD_PAY.t.text .. ", paid when the week is over."
        v.g.info:SetWidth(cw - 52); v.g.info:SetText(table.concat(lines, "\n"))
        local top = {}
        for i = 1, math.min(10, #gs.rows) do top[#top + 1] = i .. ".  " .. M:Proper(gs.rows[i].fam) .. "   " .. gs.rows[i].n end
        v.g.top:SetWidth(cw - 52)
        v.g.top:SetText(#top > 0 and ("|cffffd070Top helpers|r\n" .. table.concat(top, "\n")) or "No one has helped yet. Be the first.")
        v.foot:ClearAllPoints(); v.foot:SetPoint("BOTTOMLEFT", 38, 12); v.foot:SetWidth(bw - 80)
        v.foot:SetText("The guild challenge is counted from everyone's Marks records, so it fills as members update and sync.")
    end
    pcall(C.Tick, C)
end
