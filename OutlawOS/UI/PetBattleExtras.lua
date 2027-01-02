-- UI/PetBattleExtras.lua: Outlaw Pets, everything around the fight: the choices before it, options, how it works, the battle
-- log, emotes and the 1 to 5 keys. Each panel is made the first time it is opened, and nothing here runs on its own.
local GuildOS = _G.GuildOS
local B = GuildOS and GuildOS.PetBattle
if not B then return end
local P = GuildOS.Pets
local IVORY, GOLD, SOFT = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.72, 0.68, 0.60 }
local floor, min, max = math.floor, math.min, math.max
local function settings() return GuildOS.db and GuildOS.db.settings or {} end
local function now() return GetTime and GetTime() or 0 end
local function label(p, size, col, just, plain) return GuildOS.MarksPanel.txt(p, size, col, just, not plain) end
local function button(p, text, w, h, style, size) return GuildOS.MarksPanel.mkBtn(p, text, w, h, style or "dark", size or 14) end




local SKILLS = { "easy", "normal", "hard" }
local function nextOf(list, cur) for i, v in ipairs(list) do if v == cur then return list[i + 1] end end return list[1] end
local TEAM = { "One pet each", "Two on two", "Teams of three" }
local CHOICE = {
    function(s, st, go) local n = tonumber(st.petTeam) or 1; if go then n = n % 3 + 1; st.petTeam = n > 1 and n or nil end; return "Teams: " .. TEAM[n] end,
    function(s, st, go) if go then st.petBest3 = not st.petBest3 or nil end; return "Rounds: " .. (st.petBest3 and "Best of 3" or "One battle") end,
    function(s, st, go)
        if s.solo then
            if go then st.petSkill = nextOf(SKILLS, st.petSkill or "normal") or "easy" end
            return "Difficulty: " .. B.SKILL[B.SKILL[st.petSkill] and st.petSkill or "normal"][1]
        end
        if go then st.petMatch = not st.petMatch or nil end
        return "Levels: " .. (st.petMatch and "Even for both" or "As they are")
    end,
    function(s, st, go)
        if go then st.petArena = nextOf(B.ARENA_ORDER, st.petArena); B:Backdrop(st.petArena or "hideout") end
        return "Arena: " .. (B.ARENAS[st.petArena] and B.ARENAS[st.petArena].name or "Surprise me")
    end,
    function(s, st, go)
        if s.solo then
            if go and GuildOS.PetWeather then GuildOS.Compat.After(0, function() GuildOS.PetWeather:Lesson() end) end
            return "First time? Play the lesson"
        end
        if go then st.petDraft = not st.petDraft or nil end
        return "Pets: " .. (st.petDraft and "Draft, five to choose from" or "Bring your own")
    end,
}




local OPTIONS = {
    { "petNoInvites", "Battle invites", true }, { "petInDungeon", "Invites in dungeons and raids" },
    { "petNoHits", "Hit sounds", true }, { "petNoVoice", "Pet voices", true },
    { "petNoAmb", "Arena sounds", true }, { "petNoMusic", "Battle music", true },
    { "petCalm", "Moving backgrounds", true }, { "petColor", "Colorblind health bars" },
    { "petNoEmotes", "Emotes", true }, { "petNoKeys", "Keys 1 to 5 for moves", true },
    { "petNoEvoNews", "Guildmates' pet news", true }, { "petNoHint", "Warn when their special is ready", true },
    { "petNoWatch", "Guildmates can watch", true }, { "petNoTalk", "Battle chat", true }, { "petNoCrowd", "Cheers from the crowd", true }, { "petNoFightNews", "Pop-up: battles to watch", true }, { "petNoCheer", "Companion cheers for you", true }, { "petNoVisit", "Guildmates' pets visit", true }, { "petNoWander", "Companion wanders around", true },
}
local function H(t) return "|cffffd678" .. t .. "|r\n" end
local function states(good) local out = {}; for _, k in ipairs(P.STATES) do if (k[4] or false) == good then out[#out + 1] = B.IconText("status_" .. k[1], 16) .. " |cffbfe0ff" .. k[2] .. ":|r " .. k[3] end end return table.concat(out, "\n") end
local function goods(price) local out = {}; for _, k in ipairs(P.ITEMS) do if k.price == price then out[#out + 1] = B.IconText("bag_" .. k[1], 16) .. " |cffbfe0ff" .. k[2] .. ":|r " .. k[3] end end return table.concat(out, "\n") end
-- One page each, so that a page never runs out of the window.
local HELP = {
    { "Basics", function() return table.concat({
        H"Taking turns" .. "You both pick a move at the same time. You can change it until the other player locks in. After 30 seconds your pet uses Strike.",
        H"Moves" .. "Strike is steady. Heavy hits harder, but goes last and can miss. Guard blocks half and makes your next hit stronger. Your special is ready on turn 2, then every third turn. Point at a move to see what it can do.",
        H"Ultimate" .. "It charges when you hit, get hit or guard. When it's full it hits about twice as hard as Strike, goes first and never misses. Guard still blocks it. A legendary's own Ultimate also leaves a bad effect.",
        H"Combos" .. "Breaker: Strike, Strike, Heavy (can't miss, 15% harder). Riposte: Strike, Guard, Strike (20% harder). Flurry: Heavy, Strike, special (20% harder)." }, "\n\n") end },
    { "Effects", function() return H"Bad ones" .. states(false) .. "\n\n" .. H"Good ones, from items" .. states(true) .. "\n\nFrom level 5 every pet can learn a second special that leaves a bad effect. The number on a pet is how many turns are left." end },
    { "Items", function() return "One item a battle, instead of a move. What you buy is used up.\n\n" .. H"Free, in every battle" .. goods(nil) .. "\n\n" .. H"10 Marks" .. goods(10) .. "\n\n" .. H"25 Marks" .. goods(25) .. "\n\n" .. H"50 and 100 Marks" .. goods(50) .. "\n" .. goods(100) end },
    { "More", function() return table.concat({
        H"Types" .. "Fang is strong against Feather, Feather against Shell, Shell against Fang.",
        H"Levels" .. "A higher level means more of everything, and it counts in a battle too: five levels ahead wins about two in three, ten ahead about three in four. Beating a pet five or more levels above yours gives extra experience. Even Levels in the setup makes it fair.",
        H"Arenas and weather" .. "Every arena has one small rule, the same for both. Some battles get rain, fog, snow or sun for three turns.",
        H"Teams" .. "Click a pet under your health bar to swap: that takes your turn. When one is knocked out the next steps in.",
        H"Even levels and drafts" .. "Only the three free items can be used there.",
        H"Rewards" .. "Beating a guildmate pays Marks, once a day for each person. After three turns you can give up and still learn a little. After turn 15 it's sudden death." }, "\n\n") end },
}
local MOVE = { strike = "Strike", heavy = "Heavy" }
local function logLine(s, l)
    local q = (l.who == s.me and s.mine or s.his)
    local who = { name = l.nm or q.name, id = l.pid or q.id }
    local n = "|cffb8ad99" .. l.turn .. "|r  " .. (l.who == s.me and "|cff9fd4ff" or "|cffffb0a0") .. who.name .. "|r "
    if l.move == "enters" then return n .. "steps in." elseif l.move == "item" then return n .. "uses " .. B.IconText("bag_" .. l.what, 15) .. " " .. P.ITEM_BY[l.what][2] .. ((l.dmg or 0) > 0 and ": +" .. l.dmg or "") .. "." end
    if l.move == "gets" then local k = P.STATE_BY[l.what]; return n .. "is now " .. (k and k[1] ~= "ember" and k[2]:lower() or "carrying an ember") .. "." elseif l.move == "burn" then return n .. (l.what == "bleed" and "bleeds for " or l.what == "poison" and "loses " or "burns for ") .. l.dmg .. (l.what == "poison" and " to the poison." or ".") end
    if l.move == "mend" then return n .. "heals " .. l.dmg .. "." elseif l.move == "rise" then return n .. "gets back up with " .. l.dmg .. " health!" end
    if l.move == "guard" then return n .. "guards." elseif l.move == "thorns" then return n .. "throws back " .. l.dmg .. "." end
    n = n .. "uses " .. (MOVE[l.move] or l.move == "ultimate" and P.UltOf(who.id) or P.SpecialOf(who.id, l.alt)) .. ": "
    if l.miss then return n .. "missed." end
    return n .. l.dmg .. (l.crit and ", critical" or "") .. (l.combo and ", " .. l.combo .. " combo" or "") .. (l.guarded and ", blocked" or "") .. "."
end
local function panel(f)
    local p = f.page
    if p then return p end
    p = CreateFrame("Frame", nil, f.hud); f.page = p
    p:SetSize(600, 448); p:SetPoint("TOP", 0, -10); p:SetFrameLevel(f.hud:GetFrameLevel() + 10); p:EnableMouse(true)
    local e = p:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = p:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.05, 0.08, 0.15, 0.98)
    p.title = label(p, 24, GOLD, "CENTER"); p.title:SetPoint("TOP", 0, -16); p.title:SetWidth(500)
    p.body = label(p, 13, IVORY, "LEFT", true); p.body:SetPoint("TOPLEFT", 26, -50); p.body:SetWidth(548); p.body:SetWordWrap(true); p.body:SetJustifyV("TOP")
    if p.body.SetSpacing then p.body:SetSpacing(1) end
    p.x = button(p, "Close", 120, 32); p.x:SetPoint("BOTTOM", 0, 8); p.x:SetScript("OnClick", function() p.kind = nil; p:Hide(); B:PaintExtras() end)
    p.opt = {}
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, d) if p.kind == "log" then p.off = max(0, (p.off or 0) + d * 3); B:PaintLog() end end)
    return p
end
function B:PaintLog()
    local p, s = self.f and self.f.page, self.s
    if not (p and p.kind == "log" and s) then return end
    local h, out = s.hist or {}, {}
    p.off = min(p.off or 0, max(0, #h - 15))
    for i = max(1, #h - p.off - 14), #h - p.off do out[#out + 1] = logLine(s, h[i]) end
    p.body:SetText(#out > 0 and table.concat(out, "\n") or "Nothing has happened yet.")
    p.count = #h
end
function B:Panel(kind)
    local f = self.f
    local p = panel(f)
    if p.kind == kind then p.kind = nil; p:Hide(); self:PaintExtras(); return end
    p.kind, p.off = kind, 0
    p:SetHeight((kind == "opt" or kind == "help") and 484 or 448)
    if f.emo then for _, b in ipairs(f.emo) do b:Hide() end end
    p.title:SetText(kind == "help" and "How it works" or kind == "log" and "Battle log" or "Options")
    p.help = p.help or {}
    for i, h in ipairs(HELP) do
        local b = p.help[i]
        if not b then
            b = button(p, h[1], 126, 30, "dark", 14); p.help[i] = b; b:SetPoint("TOPLEFT", 36 + (i - 1) * 134, -50)
            b:SetScript("OnClick", function() p.at = i; p.kind = nil; B:Panel("help") end)
        end
        b:SetShown(kind == "help"); if b.label then local c = i == (p.at or 1) and GOLD or IVORY; b.label:SetTextColor(c[1], c[2], c[3]) end
    end
    p.body:ClearAllPoints(); p.body:SetPoint("TOPLEFT", 26, kind == "help" and -92 or -50)
    p.body:SetText(kind == "help" and HELP[p.at or 1][2]() or "")
    if kind == "help" then p:SetHeight(max(448, 92 + (p.body:GetStringHeight() or 0) + 56)) end      -- as tall as the page needs
    if kind == "opt" then
        for i, o in ipairs(OPTIONS) do
            local b = p.opt[i]
            if not b then
                b = button(p, "", 266, 36, "dark", 13); p.opt[i] = b
                b:SetPoint("TOPLEFT", 27 + ((i - 1) % 2) * 280, -56 - floor((i - 1) / 2) * 42)
                function b.Show_() local on = settings()[o[1]] and true or false; if o[3] then on = not on end
                    b.label:SetText(o[2] .. ": " .. (on and "|cff9fe09fOn|r" or "|cffff9f8fOff|r")) end
                b:SetScript("OnClick", function()
                    local st = settings(); st[o[1]] = not st[o[1]] or nil; b.Show_()
                    if o[1] == "petNoAmb" or o[1] == "petNoMusic" then B:Hush() elseif o[1] == "petCalm" and B.arena then B:SetArena(B.arena) elseif o[1] == "petColor" then B.f.side.L.plate.n = nil end
                    B:Keys()
                end)
            end
            b.Show_()
        end
    end
    for _, b in ipairs(p.opt) do b:SetShown(kind == "opt") end
    p:Show(); self:PaintLog(); self:PaintExtras()
end




B.EMOTES = { { "emotes_laugh", "Laugh" }, { "emotes_taunt", "Tease" }, { "emotes_gg", "Good game" }, { "emotes_shock", "Shocked" }, { "emotes_grump", "Grumpy" }, { "emotes_love", "Love it" } }
function B:Emote(i, theirs)
    local s, f = self.s, self.f
    if not (s and f and B.EMOTES[i] and s.b and (s.phase == "fight" or s.phase == "over")) then return end
    if theirs and settings().petNoEmotes then return end
    local key, t = theirs and "eIn" or "eOut", now()
    if s[key] and t - s[key] < (theirs and 2.5 or 4) then return end
    s[key] = t
    local o = f.side[theirs and "R" or "L"]
    local b = o.say
    if not b then
        b = CreateFrame("Frame", nil, f.hud); o.say = b
        b:SetSize(92, 92); b:SetPoint("CENTER", f.area, "TOPLEFT", theirs and 510 or 304, -140)
        b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetPoint("CENTER")
    end
    local X = GuildOS.PetEmotes
    local pic = X and X.Key(i, X:SetOf(s, theirs)) or B.EMOTES[i][1]
    b.tex.item = nil; B.Item(b.tex, pic, pic == B.EMOTES[i][1] and 88 or 118); if theirs then local c = GuildOS.PetArt.items[pic]; b.tex:SetTexCoord((c[2] + c[4]) / 512, c[2] / 512, c[3] / 512, (c[3] + c[5]) / 512) end
    b.t = 0; b:SetAlpha(1); b:Show()
    if not theirs and f.bEmo and f.bEmo.Look then      -- dim while the next one has to wait
        local e = f.bEmo; e.rest = t; e.Look()
        GuildOS.Compat.After(4, function() if e.rest == t then e.rest = nil; e.Look() end end)
    end
    if not theirs then self:SendEmote(i); if f.emo then for _, x in ipairs(f.emo) do x:Hide() end end end
end
function B:TickEmotes(el)
    for _, o in pairs(self.f.side) do
        local b = o.say
        if b and b.t then b.t = b.t + el; if b.t > 2.6 then b.t = nil; b:Hide(); B.Item(b.tex, nil) elseif b.t > 2.2 then b:SetAlpha((2.6 - b.t) / 0.4) end end
    end
end




function B:Keys()
    local f, s = self.f, self.s
    if not (f and f.EnableKeyboard and f.SetPropagateKeyboardInput) or (InCombatLockdown and InCombatLockdown()) then return end
    local on = f:IsShown() and s and s.phase == "fight" and not settings().petNoKeys
    if on ~= f.keys then
        f.keys = on
        if on then f:SetPropagateKeyboardInput(true) end
        f:EnableKeyboard(on and true or false)
    end
end




function B:Extras(f)
    f.opts = {}
    for i, fn in ipairs(CHOICE) do
        local b = button(f.hud, "", 330, 44, "dark", 16); b:SetPoint("TOP", 0, -130 - (i - 1) * 54); b:Hide()
        b:SetScript("OnClick", function() if B.s and B.s.phase == "setup" then b.label:SetText(fn(B.s, settings(), true)) end end)
        f.opts[i] = b
    end
    local function small(text, w, go) local b = button(f.hud, text, w, 24, "dark", 12); b:SetScript("OnClick", go); return b end
    f.bOpt = small("Options", 82, function() B:Panel("opt") end); f.bOpt:SetPoint("BOTTOMLEFT", 10, 8)
    f.bHelp = small("How it works", 104, function() B:Panel("help") end); f.bHelp:SetPoint("LEFT", f.bOpt, "RIGHT", 6, 0)
    f.bLog = small("Log", 60, function() B:Panel("log") end); f.bLog:SetPoint("LEFT", f.bHelp, "RIGHT", 6, 0)
    -- Emotes: a round button of its own, on the left above the small ones. They open beside it.
    local e = CreateFrame("Button", nil, f.hud); f.bEmo = e
    e:SetSize(58, 58); e:SetPoint("BOTTOMLEFT", 12, 40)
    e.ring = e:CreateTexture(nil, "ARTWORK"); e.ring:SetPoint("CENTER")
    e.tex = e:CreateTexture(nil, "OVERLAY"); e.tex:SetPoint("CENTER")
    function e.Look(down)
        local own = GuildOS.PetArt.items.ui_emote
        local n = (down and 54 or e.over and 62 or 58)
        e.ring.item, e.tex.item = nil, nil      -- the same picture at a new size
        B.Item(e.ring, own and "ui_emote" or "ui_ci_gold", n); B.Item(e.tex, not own and "emotes_laugh" or nil, n * 0.64)
        e:SetAlpha(e.rest and 0.5 or 1)
    end
    e:SetScript("OnEnter", function() e.over = true; e.Look(); if GameTooltip then GameTooltip:SetOwner(e, "ANCHOR_TOP"); GameTooltip:SetText("Emotes", 1, 0.84, 0.47); GameTooltip:AddLine("Your pet says it, and the other player sees it.", 1, 1, 1); GameTooltip:Show() end end)
    e:SetScript("OnLeave", function() e.over = nil; e.Look(); if GameTooltip then GameTooltip:Hide() end end)
    e:SetScript("OnMouseDown", function() e.Look(true) end); e:SetScript("OnMouseUp", function() e.Look() end)
    e:SetScript("OnHide", function() e.over = nil; if f.emo then for _, b in ipairs(f.emo) do b:Hide() end end end)
    -- the row: my six emotes, and the way to the other sets
    local function open() return f.emo and f.emo[1] and f.emo[1]:IsShown() end
    function e.Fill()
        local X, on = GuildOS.PetEmotes, open()
        for i, b in ipairs(f.emo or {}) do
            B.Item(b.ring, on and "ui_ci_plain" or nil, 54)
            B.Item(b.tex, on and (i > #B.EMOTES and "ui_i_pencil" or X and X.Key(i, X:Current()) or B.EMOTES[i][1]) or nil, i > #B.EMOTES and 24 or 42)
        end
    end
    e:SetScript("OnClick", function()
        f.emo = f.emo or {}
        local X, show = GuildOS.PetEmotes, not open()
        for i = 1, #B.EMOTES + (X and #X:List() > 1 and 1 or 0) do
            local b, t = f.emo[i], B.EMOTES[i]
            if not b then
                b = CreateFrame("Button", nil, f.hud); f.emo[i] = b
                b:SetSize(52, 52); b:SetPoint("LEFT", e, "RIGHT", 8 + (i - 1) * 56, 0)
                b.ring = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.ring:SetPoint("CENTER")
                b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetPoint("CENTER")
                b:SetScript("OnClick", function() if t then B:Emote(i) else X:Open() end end)
                b:SetScript("OnEnter", function() B.Item(b.ring, "ui_ci_gold", 54); if GameTooltip then GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:SetText(t and t[2] or "Change your emote set"); GameTooltip:Show() end end)
                b:SetScript("OnLeave", function() B.Item(b.ring, "ui_ci_plain", 54); if GameTooltip then GameTooltip:Hide() end end)
            end
            b:SetShown(show)
        end
        e.Fill()
    end)
    e.Look()
    for i, m in ipairs(P.MOVES) do local b = f.moves[m]; b.key = label(b, 12, { 0.36, 0.22, 0.06 }, "LEFT"); b.key:SetPoint("TOPLEFT", 14, -6); b.key:SetText(i); b.key:SetShadowOffset(0, 0) end
    local NUM = { ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, NUMPAD5 = 5, NUMPAD1 = 1, NUMPAD2 = 2, NUMPAD3 = 3, NUMPAD4 = 4 }
    f:SetScript("OnKeyDown", function(_, key)
        local i, s = NUM[key], B.s
        if GuildOS.PetTalk and GuildOS.PetTalk:Typing() then return end
        if not i or not s or s.phase ~= "fight" or (InCombatLockdown and InCombatLockdown()) or (IsModifierKeyDown and IsModifierKeyDown()) then return end
        f:SetPropagateKeyboardInput(false)
        GuildOS.Compat.After(0, function() if not (InCombatLockdown and InCombatLockdown()) then f:SetPropagateKeyboardInput(true) end end)
        if P.CanUse(s.b, s.me, P.MOVES[i]) then B:Choose(P.MOVES[i]) end
    end)

    f:RegisterEvent("PLAYER_REGEN_DISABLED"); f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_REGEN_ENABLED" then B:Keys(); return end
        if f.keys then f.keys = false; pcall(f.SetPropagateKeyboardInput, f, true); pcall(f.EnableKeyboard, f, false) end
    end)
end
function B:PaintExtras()
    local f, s = self.f, self.s
    if not (f and s) then return end
    local open = f.page and f.page.kind
    for i, b in ipairs(f.opts) do b:SetShown(s.phase == "setup" and not open); if s.phase == "setup" then b.label:SetText(CHOICE[i](s, settings())) end end
    local stage = s.b ~= nil and not s.evo
    f.bLog:SetShown(stage); f.bEmo:SetShown(stage)
    if not stage and f.emo then for _, b in ipairs(f.emo) do b:Hide() end end
    if s.phase == "pick" then for _, c in ipairs(f.cards) do if c.id then c:SetAlpha(open and 0 or 1) end end end
    if stage and s.phase == "fight" then
        f.place:SetText((s.need == 2 and ("Round " .. s.round .. ":  " .. s.won .. " to " .. s.lost) or "") .. (s.b.turn > P.SUDDEN and "  Sudden death" or ""))
    end
    if open == "log" and f.page.count ~= #(s.hist or {}) then self:PaintLog() end
    self:PaintHud()
    self:Keys()
end
function B:HideExtras()
    local f = self.f
    if f.page then f.page.kind = nil; f.page:Hide() end
    for _, o in pairs(f.side) do if o.say then o.say.t = nil; o.say:Hide(); B.Item(o.say.tex, nil) end end
    if f.emo then for _, b in ipairs(f.emo) do b:Hide(); B.Item(b.tex, nil) end end
    self:Keys()
end
