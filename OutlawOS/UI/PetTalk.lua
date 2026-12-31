-- UI/PetTalk.lua: talk during a pet battle, and the tape for a crowd (3.00.29).
-- The chat is a panel beside the battle window, for the two who fight and everybody who watches. It is not guild chat: it is
-- shown only to who has that battle open. What is said, and the tape that watchers follow, goes out once on the guild's
-- addon channel, whoever listens, with a prefix of its own, so it never waits for or holds up the moves (OOSPET).
--   H|battle|text     said            O|battle     I can read this chat
--   E|battle|n        an emote: over the pet for a fighter, a line in the chat for a watcher (the two fighters also whisper theirs)
--   V|battle|n|line   the tape's nth line, several in one message with a line break between    N|battle   it is over
local GuildOS = _G.GuildOS
local P, B = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle
if not (P and B) then return end
local T = {}
GuildOS.PetTalk = T

local PREFIX = "OOSPETC"
local W, KEEP, LONG = 250, 60, 120
local GAP, BURST, BURST_SEC = 0.8, 6, 10           -- how fast I may talk; and how much is taken from anybody else
local IVORY, GOLD, SOFT = { 0.94, 0.90, 0.80 }, { 1.00, 0.84, 0.47 }, { 0.66, 0.68, 0.74 }
local MINE, THEIRS, SEAT, NOTE = "|cff9fd4ff", "|cffffb0a0", "|cffc9b6ee", "|cffa9a59a"
local max, min, floor = math.max, math.min, math.floor
local lines, unread, heard, lastSaid = {}, 0, {}, 0
local function clock() return GetTime and GetTime() or 0 end
local function settings() return GuildOS.db and GuildOS.db.settings or {} end
local function me() return GuildOS.Compat.PlayerName() end
local function send(msg) pcall(GuildOS.Compat.SendAddonMessage, PREFIX, msg, "GUILD", nil, "NORMAL") end

-- No colours, links or pictures in what is typed, and never half a letter at the end.
function T.Send(kind, rest) if B.s then send(kind .. "|" .. B.s.id .. "|" .. rest) end end
T.on = {}                    -- more kinds of message: [letter] = function(battle, who, rest), UI/PetCrowd.lua
function T.Clean(s)
    s = tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|", ""):gsub("[%c]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    if #s > LONG * 1.5 then s = s:sub(1, floor(LONG * 1.5)):gsub("[\194-\244][\128-\191]*$", "") end
    return s
end
local function open(s) return s and not s.practice and not s.replay and not s.mode and s.phase ~= "setup" and s.phase ~= "asked" and s.phase ~= "wait" and not settings().petNoTalk end

----------------------------------------------------------------------
-- The panel
----------------------------------------------------------------------
T.QUICK = { "Good luck!", "Nice hit!", "Ouch!", "So close!", "One more?", "Good game!" }
local function build(f)
    local txt = GuildOS.MarksPanel.txt
    local p = CreateFrame("Frame", nil, f); f.talk = p
    p:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, 0); p:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 4, 0); p:SetWidth(W); p:EnableMouse(true)
    local e = p:CreateTexture(nil, "BACKGROUND"); e:SetAllPoints(); e:SetColorTexture(0.80, 0.62, 0.28, 1)
    local b = p:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetPoint("TOPLEFT", 2, -2); b:SetPoint("BOTTOMRIGHT", -2, 2); b:SetColorTexture(0.05, 0.08, 0.15, 1)
    p.head = txt(p, 17, GOLD, "LEFT", true); p.head:SetPoint("TOPLEFT", 12, -10); p.head:SetText("Battle Chat")
    p.who = txt(p, 12, SOFT, "LEFT"); p.who:SetPoint("TOPLEFT", 12, -32); p.who:SetWidth(W - 24)
    local rule = p:CreateTexture(nil, "ARTWORK"); rule:SetPoint("TOPLEFT", 10, -52); rule:SetPoint("TOPRIGHT", -10, -52); rule:SetHeight(1); rule:SetColorTexture(0.80, 0.62, 0.28, 0.6)
    p.clip = CreateFrame("Frame", nil, p); p.clip:SetPoint("TOPLEFT", 12, -58); p.clip:SetPoint("BOTTOMRIGHT", -10, 100)
    if p.clip.SetClipsChildren then p.clip:SetClipsChildren(true) end
    local inner = CreateFrame("Frame", nil, p.clip); inner:SetPoint("BOTTOMLEFT"); inner:SetSize(W - 22, 10); p.inner = inner
    p.body = txt(inner, 14, IVORY, "LEFT"); p.body:SetPoint("BOTTOMLEFT"); p.body:SetWidth(W - 24); p.body:SetWordWrap(true)
    if p.body.SetNonSpaceWrap then p.body:SetNonSpaceWrap(true) end
    if p.body.SetSpacing then p.body:SetSpacing(3) end
    p.clip:EnableMouseWheel(true)
    p.clip:SetScript("OnMouseWheel", function(_, d)
        p.off = max(0, min((p.off or 0) + d * 40, max(0, (p.body:GetStringHeight() or 0) - (p.clip:GetHeight() or 0))))
        inner:SetPoint("BOTTOMLEFT", 0, -p.off)
    end)
    local eb = CreateFrame("EditBox", nil, p); p.edit = eb
    eb:SetPoint("BOTTOMLEFT", 10, 12); eb:SetPoint("BOTTOMRIGHT", -10, 12); eb:SetHeight(30); eb:SetAutoFocus(false); eb:SetMaxLetters(LONG); eb:SetTextInsets(8, 8, 0, 0)
    local f1, _, f3 = p.who:GetFont(); eb:SetFont(f1 or STANDARD_TEXT_FONT, 14, f3 or ""); eb:SetTextColor(IVORY[1], IVORY[2], IVORY[3])
    local g = eb:CreateTexture(nil, "BACKGROUND"); g:SetAllPoints(); g:SetColorTexture(0.02, 0.03, 0.06, 1)
    local u = eb:CreateTexture(nil, "BORDER"); u:SetPoint("BOTTOMLEFT"); u:SetPoint("BOTTOMRIGHT"); u:SetHeight(1); u:SetColorTexture(0.80, 0.62, 0.28, 1)
    p.hint = txt(eb, 13, SOFT, "LEFT"); p.hint:SetPoint("LEFT", 8, 0); p.hint:SetText("Say something...")
    local function hint() p.hint:SetShown((eb:GetText() or "") == "" and not eb:HasFocus()) end
    eb:SetScript("OnEditFocusGained", hint); eb:SetScript("OnEditFocusLost", hint); eb:SetScript("OnTextChanged", hint)
    eb:SetScript("OnEscapePressed", function() eb:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function() if T:Say(eb:GetText()) then eb:SetText("") end end)
    p:SetScript("OnHide", function() eb:ClearFocus() end)
    for i, t in ipairs(T.QUICK) do
        local q = GuildOS.MarksPanel.mkBtn(p, t, 74, 22, "dark", 11); q:SetPoint("BOTTOMLEFT", 11 + (i - 1) % 3 * 77, 72 - floor((i - 1) / 3) * 25)
        q:SetScript("OnClick", function() T:Say(t) end)
    end
    -- shows and hides it, beside the sound button
    local c = GuildOS.MarksPanel.mkBtn(f.hud, "Chat", 84, 24, "dark", 12); f.bTalk = c; c:SetPoint("RIGHT", f.dnd or f.mute, "LEFT", -8, 0)
    c:SetScript("OnClick", function() local st = settings(); st.petTalkShut = not st.petTalkShut or nil; T:Paint() end)
end
function T:Typing() local f = B.f; local eb = f and f.talk and f.talk.edit; return eb and eb:HasFocus() and true or false end

function T:Paint()
    local f, s = B.f, B.s
    if not f then return end
    local on = open(s) and f.hudDone
    if not on then
        if f.talk then f.talk:Hide(); f.bTalk:Hide(); f:SetClampRectInsets(0, 0, 0, 0) end
        return
    end
    if not f.talk then build(f) end
    local p = f.talk
    -- another guildmate, another talk
    local key = (s.watch and "w:" or "f:") .. tostring(s.foe)
    if self.key ~= key then self.key = key; lines, unread, p.off = {}, 0, 0; p.edit:SetText(""); p.count = nil end
    if s.talkId ~= s.id then s.talkId, s.talkAt = s.id, clock(); send("O|" .. s.id) end
    local shut = settings().petTalkShut
    if not shut then unread = 0 end
    p:SetShown(not shut); f.bTalk:Show()
    f.bTalk.label:SetText(shut and (unread > 0 and "Chat (" .. min(unread, 99) .. ")" or "Chat") or "Hide chat")
    f:SetClampRectInsets(0, shut and 0 or W + 4, 0, 0)
    if shut then return end
    p.who:SetText(s.watch and s.foe .. (s.other and " and " .. s.other or "") or "With " .. s.foe .. " and who is watching")
    if p.count ~= #lines or p.last ~= lines[#lines] then
        p.count, p.last = #lines, lines[#lines]
        p.body:SetText(#lines > 0 and table.concat(lines, "\n") or NOTE .. "Say hi! Only this battle sees what you type here.|r")
        if (p.off or 0) == 0 then p.inner:SetPoint("BOTTOMLEFT", 0, 0) end
    end
end
-- `who`: nil for a note. `kind`: MINE, THEIRS or SEAT.
function T:Line(who, text, kind)
    lines[#lines + 1] = who and (kind or SEAT) .. who .. ":|r " .. text or NOTE .. text .. "|r"
    while #lines > KEEP do table.remove(lines, 1) end
    if who and kind ~= MINE and settings().petTalkShut then unread = unread + 1 end
    self:Paint()
end

----------------------------------------------------------------------
-- Talking
----------------------------------------------------------------------
function T:Say(text)
    local s = B.s
    text = T.Clean(text)
    if not open(s) or text == "" or clock() - lastSaid < GAP then return text == "" end
    lastSaid = clock()
    send("H|" .. s.id .. "|" .. text)
    self:Line(me(), text, MINE)
    if not s.watch and not s.reads and not s.toldOld and clock() - (s.talkAt or 0) > 5 then s.toldOld = true; self:Line(nil, s.foe .. " can't see this chat until they update OutlawOS.") end
    return true
end
-- Emotes. The two who fight have always seen each other's; this is for the seats.
local SAYS = { "laughs", "teases", "says good game", "is shocked", "grumbles", "loves it" }
local function act(who, i, kind) lines[#lines + 1] = kind .. who .. " " .. SAYS[i] .. "|r"; while #lines > KEEP do table.remove(lines, 1) end; T:Paint() end
local emote, tell = B.Emote, B.SendEmote
function B:SendEmote(i) if self.s and self.s.shown_ then return end; tell(self, i); if self.s and not self.s.practice then send("E|" .. self.s.id .. "|" .. i) end end
function B:Emote(i, theirs)
    local s = self.s
    if not (s and s.watch) or theirs then return emote(self, i, theirs) end
    if not SAYS[i] or (s.eAt and clock() - s.eAt < 4) then return end
    s.eAt = clock()
    if self.f and self.f.emo then for _, b in ipairs(self.f.emo) do b:Hide() end end
    send("E|" .. s.id .. "|" .. i)
    if open(s) then act(me(), i, MINE) end
end
local function heardEmote(s, who, i)
    if not SAYS[i] or settings().petNoEmotes or GuildOS.Compat.IsIgnored(who) then return end
    if who == s.foe or who == s.other then
        if not s.watch then return end                    -- it came as a whisper as well
        s.shown_ = true; emote(B, i, who == s.other); s.shown_ = nil      -- the host stands on the left
        return
    end
    local t = clock()
    if not open(s) or (heard["e:" .. who] and t - heard["e:" .. who] < 2.5) then return end
    heard["e:" .. who] = t
    act(who, i, SEAT)
end
function T:Heard(msg, sender)
    local kind, id, rest = msg:match("^(%u)|(%x+)|?(.*)$")
    local who = tostring(sender or ""):match("^([^-]+)")
    local s = B.s
    if not (kind and who and s and s.id == id and not s.practice) or who == me() then return end
    if kind == "O" then
        if who == s.foe then if not s.reads and s.talkId == id then send("O|" .. id) end; s.reads = true end
        return
    end
    if T.on[kind] then T.on[kind](s, who, rest); return end
    if kind == "E" then heardEmote(s, who, tonumber(rest)); return end
    if kind == "V" or kind == "N" then
        if not (s.watch and who == s.foe) then return end
        if kind == "N" then B:OnMessage(msg, sender); return end
        for l in rest:gmatch("[^\n]+") do if B.s == s then B:OnMessage("V|" .. id .. "|" .. l, sender) end end
        return
    end
    if kind ~= "H" or not open(s) or GuildOS.Compat.IsIgnored(who) then return end
    local t, h = clock(), heard[who]
    if not h or t - h.t > BURST_SEC then h = { t = t, n = 0 }; heard[who] = h end
    h.n = h.n + 1
    if h.n > BURST then return end
    rest = T.Clean(rest)
    if rest == "" then return end
    if who == s.foe then s.reads = true end
    self:Line(who, rest, (who == s.foe or who == s.other) and THEIRS or SEAT)
end

----------------------------------------------------------------------
-- The tape for a crowd: said once, for however many watch.
----------------------------------------------------------------------
local function air(s, from)
    local buf = "V|" .. s.id .. "|"
    local head = #buf
    for i = from, #(s.tape or {}) do
        local l = i .. "|" .. s.tape[i]
        if #buf > head and #buf + #l + 1 > 240 then send(buf); buf = "V|" .. s.id .. "|" end
        buf = buf .. (#buf > head and "\n" or "") .. l
    end
    if #buf > head then send(buf) end
end
-- Somebody sat down: everything so far, a moment later so that all who came at once share it.
function T:Serve(s)
    if s.serving then return end
    s.serving = true
    GuildOS.Compat.After(max(1, (s.served or -9) + 4 - clock()), function()
        s.serving, s.served = nil, clock()
        if B.s == s then air(s, 1) end
    end)
end
function T:Tape(s, i) if not s.serving then air(s, i) end end      -- what is about to be served has this one too
function T:Over(s) send("N|" .. s.id) end

local paint = B.PaintHud
function B:PaintHud(...) paint(self, ...); T:Paint() end

do
    local C = GuildOS.Compat
    if C and C.RegisterAddonMessagePrefix then pcall(C.RegisterAddonMessagePrefix, PREFIX) end
    local ev = CreateFrame("Frame")
    if C and C.RegisterEvent then C.RegisterEvent(ev, "CHAT_MSG_ADDON") end
    ev:SetScript("OnEvent", function(_, _, prefix, msg, channel, sender)
        if not B.s or C.IsSecret(prefix, msg, channel, sender) or prefix ~= PREFIX or channel ~= "GUILD" or type(msg) ~= "string" or #msg > 255 then return end
        GuildOS:SafeCall(T.Heard, T, msg, sender)
    end)
end
