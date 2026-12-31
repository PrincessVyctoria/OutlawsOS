-- UI/PetNews.lua: other people's pets. The showcase each member shares (it travels with their keepsake pins), the pet on a
-- member's card, and the pop-up when somebody's pet evolves or somebody finds one in a Pet Crate.
local GuildOS = _G.GuildOS
local P, B, V = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetsPage
if not (P and B and V) then return end
local N = {}
GuildOS.PetNews = N

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local MAX = P.SHOW_MAX
local floor, min, max = math.floor, math.min, math.max
local function K() return GuildOS.Keepsakes end
local function now() return GetTime and GetTime() or 0 end
local function txt(...) return GuildOS.MarksPanel.txt(...) end




function N:Mine()
    local d, out = P:DB(), {}
    if not d then return out end
    for _, id in ipairs(P:Shown()) do
        local o = d.own[id]
        if o and #out < MAX then out[#out + 1] = table.concat({ P.Base(id), P.LevelOf(o.x), o.f and 1 or 0, P.OutfitCode(P:Outfit(id)), o.n or "" }, ":") end
    end
    return out
end
local function read(list)
    local out, seen = {}, {}
    for i = 1, type(list) == "table" and min(#list, MAX) or 0 do
        local id, lv, f, w, n = tostring(list[i]):match("^(%l+):(%d+):([01]):([%l%.]*):(.*)$")
        lv = tonumber(lv)
        if id and P.SPECIES[id] and (seen[id] or 0) < MAX and lv >= 1 and lv <= P.MAX_LEVEL then seen[id] = (seen[id] or 0) + 1; out[#out + 1] = { id = id, lv = lv, f = f == "1" or nil, w = P.ReadOutfit(w), name = P.CleanName(n) or P.NameOf(id, lv) } end
    end
    return out
end

function N:Clean(list)
    local out = {}
    for i, e in ipairs(read(list)) do out[i] = table.concat({ e.id, e.lv, e.f and 1 or 0, P.OutfitCode(e.w), e.name ~= P.NameOf(e.id, e.lv) and e.name or "" }, ":") end
    return #out > 0 and out or nil
end
function N:Of(name)
    local k = K()
    name = type(name) == "string" and name:match("^([^-]+)") or nil
    if not (k and name) then return {} end
    if name:lower() == (k.me() or ""):lower() then return read(self:Mine()) end
    local seen = k:SeenPins()
    local r = seen[name:lower()]
    if not (r and r.pets) and k.Family then for n in pairs(k:Family(name).shorts) do if seen[n] and seen[n].pets then r = seen[n] break end end end
    local out = read(r and r.pets)
    for i = #out, 1, -1 do if P.SPECIES[out[i].id][7] == "matriarch" and P.IsMatriarch(name) == false then table.remove(out, i) end end
    return out
end
function N:Changed() local k = K(); if k and k.PublishPinsSoon then k:PublishPinsSoon() end end

function N:Hides(who, card)
    if card then return #self:Of(who) > 0 end
    local d = P:DB()
    return d and d.pal and d.own[d.pal] and true or false
end




function N:Card(f, name)
    local list = self:Of(name)
    local b = f.pet
    if #list == 0 then if b then b:Hide() end return end
    if not b then
        b = CreateFrame("Button", nil, f); f.pet = b
        b:SetSize(104, 104); b:SetPoint("BOTTOMLEFT", 426, 172); b:SetFrameLevel(f:GetFrameLevel() + 12)
        b.shadow = b:CreateTexture(nil, "BACKGROUND"); b.shadow:SetTexture(MEDIA .. "bits"); b.shadow:SetTexCoord(0.502, 0.748, 0.504, 0.996); b.shadow:SetSize(76, 18); b.shadow:SetPoint("CENTER", b, "BOTTOM", 0, 7)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b:SetScript("OnEnter", function()
            if not GameTooltip then return end
            GameTooltip:SetOwner(b, "ANCHOR_TOP"); GameTooltip:SetText("Pet Showcase", 1, 0.84, 0.47)
            for _, e in ipairs(b.list) do GameTooltip:AddDoubleLine(e.name, (e.f and "Founder's " or "") .. P.NameOf(e.id, e.lv) .. ", " .. e.lv, 1, 1, 1, 0.75, 0.78, 0.85) end
            GameTooltip:AddLine("Click to visit their pet home.", 0.7, 0.9, 0.7)
            GameTooltip:Show(); B.Put(b.tex, b, b.key, 3, 52, 97, 104, false)
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end; B.Put(b.tex, b, b.key, 1, 52, 97, 104, false) end)
        b:SetScript("OnClick", function() if GuildOS.PetHome and b.who then GuildOS.PetHome:Open(b.who) end end)
        b:SetScript("OnHide", function() b.tex:SetTexture(nil) end)
        b:SetScript("OnShow", function() b.tex:SetTexture(MEDIA .. "pet_" .. b.key) end)
    end
    b.who = name
    b.list, b.key = list, B.Sheet(list[1].id, list[1].lv, list[1].f)
    b.tex.outfit = list[1].w
    if not b.frame then b.frame = b:CreateTexture(nil, "BORDER"); b.frame:SetPoint("CENTER") end
    local fr = list[1].w and list[1].w.r or list[1].f and "founder" or list[1].id == "phoenix" and "phoenix"
    if not b.badge then b.badge = b:CreateTexture(nil, "OVERLAY", nil, 3); b.badge:SetPoint("TOPLEFT", -14, 14) end
    B.Item(b.badge, list[1].f and "ui_founder" or nil, 38)
    B.Item(b.frame, fr and "frames_" .. fr or nil, fr == "phoenix" and 158 or 128); b.frame:SetShown(fr ~= nil)
    if not b.go and GuildOS.PetHome then
        b.go = GuildOS.MarksPanel.mkBtn(b, "Visit Home", 112, 26, "gold", 12); b.go:SetPoint("TOP", b, "BOTTOM", 0, 6); b.go:SetFrameLevel(b:GetFrameLevel() + 3)
        b.go:SetScript("OnClick", function() GuildOS.PetHome:Open(b.who) end)
    end
    b:Show(); b.tex:SetTexture(MEDIA .. "pet_" .. b.key); B.Put(b.tex, b, b.key, 1, 52, 97, 104, false)
end





local GAP, STAY, PER, KEEP = 60, 6, 3600, 600
local wait, last, from = {}, -999, {}
function N:Tell(id, lv)
    local S = GuildOS.SyncService
    if S then pcall(S.Publish, S, "keepsake", "evo", { k = P.Base(id), l = lv }, { priority = "NORMAL" }) end
    self:Changed()
end
local function busy() return (InCombatLockdown and InCombatLockdown()) or (IsInInstance and IsInInstance()) or B.s ~= nil end
-- I found a pet in a Pet Crate: the guild hears it once the lid is up here (UI/PetCrate.lua).
function N:Found(id)
    local S = GuildOS.SyncService
    if S then pcall(S.Publish, S, "keepsake", "pcrate", { k = id }, { priority = "NORMAL" }) end
end
-- Calm on purpose: one pop-up every CRATE_GAP at most and CRATE_HOUR an hour, whatever the guild opens. Finds in between
-- share the next one (a legendary is the one named), old ones are dropped, and each guildmate counts once an hour.
-- Never just after a login, in combat, in an instance or in a pet battle. No sound.
local CRATE_GAP, CRATE_HOUR, CRATE_KEEP, LOGIN_QUIET = 300, 4, 900, 120
local finds, shown, started = {}, {}, now()
local function crateOff() local st = GuildOS.db.settings or {}; return P.Off("petNoEvoNews") or st.marksCratesOff or st.quietMode end
function N:HeardCrate(sender, d)
    local id = type(d) == "table" and d.k
    local ok = false
    for _, k in ipairs(P.CRATE_PETS) do ok = ok or k == id end
    local who, t = tostring(sender):match("^([^-]+)"), now()
    if not ok or not who or crateOff() or t - started < LOGIN_QUIET then return end
    local key = "crate:" .. who
    local lg = P.SPECIES[id][7] == "legendary"
    if from[key] and t - from[key] < PER and not (lg and not from[key .. "!"]) then return end
    from[key] = t
    if lg then from[key .. "!"] = true end
    if #finds < 40 then finds[#finds + 1] = { who = who, id = id, lv = 1, at = t, crate = true, lg = lg } end
    self:NextFind()
end
function N:NextFind()
    if self.findDue then return end
    local t = now()
    for i = #finds, 1, -1 do if t - finds[i].at > CRATE_KEEP then table.remove(finds, i) end end
    for i = #shown, 1, -1 do if t - shown[i] >= 3600 then table.remove(shown, i) end end
    if #finds == 0 or crateOff() then finds = {}; return end
    local d = shown[1] and shown[1] + CRATE_GAP - t or 0
    if #shown >= CRATE_HOUR then d = max(d, shown[#shown] + 3600 - t) end
    d = max(d, last + GAP - t)
    if busy() then d = max(d, 30) end
    if d > 0.2 then self.findDue = true; GuildOS.Compat.After(d, function() self.findDue = nil; self:NextFind() end); return end
    local e = finds[1]
    for _, x in ipairs(finds) do if x.lg then e = x break end end
    local more = #finds - 1
    finds = {}
    table.insert(shown, 1, t); last = t
    self:Pop(e, more)
end
function N:Heard(sender, d)
    if type(d) ~= "table" or not P.SPECIES[d.k] or type(d.l) ~= "number" or d.l > P.MAX_LEVEL or P.Stage(d.k, d.l) < 2 then return end
    if P.Off("petNoEvoNews") then return end
    local who, t = tostring(sender):match("^([^-]+)"), now()
    if not who or (from[who] and t - from[who] < PER) then return end
    from[who] = t
    if #wait < 20 then wait[#wait + 1] = { who = who, id = d.k, lv = d.l, at = t } end
    self:Next()
end
function N:Next()
    if self.due or #wait == 0 then return end
    local t = now()
    local d = max(0.1, last + GAP - t)
    if busy() then d = max(d, 20) end
    if d > 0.2 then self.due = true; GuildOS.Compat.After(d, function() self.due = nil; self:Next() end); return end
    for i = #wait, 1, -1 do if t - wait[i].at > KEEP then table.remove(wait, i) end end
    if #wait == 0 then return end
    last = t
    local e, more = wait[1], #wait - 1
    for i = #wait, 1, -1 do wait[i] = nil end
    self:Pop(e, more)
end
-- The Matriarch's Trial: she calls the guild, and whoever wants to can battle her phoenix. Once an hour at most.
N.TRIAL_EVERY, N.TRIAL_OPEN = 3600, 1800
local function clock() return (GetServerTime and GetServerTime()) or time() end
function N:TrialWait() local d = P:DB(); return max(0, (d and tonumber(d.trialAt) or 0) + N.TRIAL_EVERY - clock()) end
function N:OpenTrial()
    local d, S = P:DB(), GuildOS.SyncService
    if not (d and S and d.own.phoenix and P.IsMatriarch()) then return end
    local w = self:TrialWait()
    if w > 0 then GuildOS:Print("You can call the guild again in " .. math.ceil(w / 60) .. " minutes. Anybody can still challenge you."); return end
    d.trialAt = clock()
    pcall(S.Publish, S, "keepsake", "ptrial", { o = 1 }, { priority = "NORMAL" })
    self:Pop({ trial = true, id = "phoenix", lv = P:Level("phoenix"), who = "", at = now() }, 0)
    GuildOS:Print("Your Trial is open. Pick the phoenix when somebody challenges you.")
end
function N:HeardTrial(sender)
    local who, st = tostring(sender):match("^([^-]+)"), GuildOS.db.settings or {}
    if not who or not P.IsMatriarch(who) or P.IsMatriarch() or P.Off("petNoInvites") or st.quietMode then return end
    if self.trialAt and now() - self.trialAt < N.TRIAL_OPEN then return end
    self.trialAt = now()
    GuildOS:Print("|cffffd070The Matriarch's Trial is open!|r Beat " .. who .. "'s phoenix in a pet battle: right-click her name and pick Invite to Pet Battle.")
    if not busy() then self:Pop({ trial = true, id = "phoenix", lv = P.MAX_LEVEL, who = who, at = now(), go = function() B:Invite(who) end }, 0) end
end
-- Two guildmates started a battle: a banner, and a click sits you down to watch (3.00.29). Calm as well: one every FIGHT_GAP
-- at most, FIGHT_HOUR an hour, and the same two once in FIGHT_PAIR. One that comes too soon is left out: it is on the
-- Watch page of the Pet Arena anyway.
local FIGHT_GAP, FIGHT_HOUR, FIGHT_PAIR = 180, 6, 1800
local fights, pairAt = {}, {}
function N:HeardFight(a, b, id, pet)
    local t, st = now(), GuildOS.db.settings or {}
    if P.Off("petNoFightNews") or st.quietMode or busy() or t - started < LOGIN_QUIET then return end
    for i = #fights, 1, -1 do if t - fights[i] >= 3600 then table.remove(fights, i) end end
    local key = a < b and a .. "/" .. b or b .. "/" .. a
    if (fights[1] and t - fights[1] < FIGHT_GAP) or #fights >= FIGHT_HOUR or (pairAt[key] and t - pairAt[key] < FIGHT_PAIR) or t - last < 15 then return end
    pairAt[key] = t; table.insert(fights, 1, t); last = t
    self:Pop({ fight = true, id = pet or "cat", lv = 1, who = a, foe = b, at = t, go = function() B:Watch(a, id) end }, 0)
    return true
end
-- Somebody wants a battle, whoever comes (Pet Arena > Find a Battle). It stands for LOOK seconds, or until they are in one.
local LOOK, LOOK_GAP = 600, 90
local looking, lookPop, askedAt, mineTill = {}, -999, {}, nil
function N:Looking()
    local out, t = {}, now()
    for who, at in pairs(looking) do if t - at < LOOK then out[#out + 1] = who else looking[who] = nil end end
    table.sort(out)
    return out
end
function N:LookLeft() return mineTill and mineTill > now() and math.ceil((mineTill - now()) / 60) or nil end
function N:Look(on)
    if (self:LookLeft() ~= nil) == on then return end
    mineTill = on and now() + LOOK or nil
    local d = P:DB()
    if GuildOS.SyncService then pcall(GuildOS.SyncService.Publish, GuildOS.SyncService, "keepsake", "plfg", { o = on and 1 or 0, p = d and d.pal and P.Base(d.pal), t = floor(now()) }, { priority = "NORMAL" }) end
    if on then
        GuildOS:Print("Your guild knows you're looking for a pet battle. It stands for 10 minutes.")
        local l = self:Looking(); if l[1] then self:Challenge(l[1]) end      -- somebody is waiting already
    end
end
function N:Challenge(who) if B.s then return end; B:Invite(who); if B.s and B.s.phase == "setup" then B:SendInvite() end end
function N:HeardLook(sender, d)
    local who, t = tostring(sender):match("^([^-]+)"), now()
    if not who or type(d) ~= "table" or who == GuildOS.Compat.PlayerName() then return end
    looking[who] = d.o == 1 and t or nil
    if GuildOS.PetRank and GuildOS.PetRank.onNews then pcall(GuildOS.PetRank.onNews) end
    if d.o ~= 1 or P.Off("petNoFightNews") or P.Off("petNoInvites") or (GuildOS.db.settings or {}).quietMode or busy() or t - started < 20 then return end
    if t - lookPop < LOOK_GAP or (askedAt[who] and t - askedAt[who] < LOOK) then return end
    lookPop, askedAt[who], last = t, t, t
    self:Pop({ fight = true, look = true, id = P.SPECIES[d.p] and d.p or "cat", lv = 1, who = who, foe = "", at = t, go = function() N:Challenge(who) end }, 0)
    return true
end
local begin = B.Begin
function B:Begin(...) local s = self.s; if s and not s.practice and not s.watch and N:LookLeft() then N:Look(false) end; return begin(self, ...) end
-- A pet I earned (Modules/PetWear.lua).
function N:Joined(id) self:Pop({ mine = true, id = id, lv = 1, at = now() }, 0) end
function N:Pop(e, more)
    local f = self.f
    if not f then
        f = CreateFrame("Button", nil, UIParent); self.f = f
        f:SetSize(520, 112); f:SetPoint("TOP", 0, -150); f:SetFrameStrata("HIGH")
        f.face = f:CreateTexture(nil, "BACKGROUND", nil, 1); f.face:SetPoint("CENTER", f, "TOPLEFT", 57, -57)
        f.back = f:CreateTexture(nil, "BACKGROUND"); f.back:SetPoint("CENTER", f.face); f.back:SetSize(84, 84); f.back:SetColorTexture(0.10, 0.08, 0.20, 1)
        if f.CreateMaskTexture then local mk = f:CreateMaskTexture(); mk:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); mk:SetPoint("CENTER", f.face); mk:SetSize(86, 86); if f.face.AddMaskTexture then f.face:AddMaskTexture(mk); f.back:AddMaskTexture(mk); f.round = true end end
        f.art = f:CreateTexture(nil, "ARTWORK"); f.art:SetAllPoints()
        f.t = txt(f, 19, { 1, 0.84, 0.47 }, "CENTER", true); f.t:SetPoint("CENTER", f, "TOPLEFT", 302, -46); f.t:SetWidth(380)
        f.s = txt(f, 14, { 0.90, 0.88, 0.95 }, "CENTER"); f.s:SetPoint("TOP", f.t, "BOTTOM", 0, -4); f.s:SetWidth(380)
        f:SetScript("OnClick", function() local go = f.go; f:Hide(); if go then go() end end)
        f:SetScript("OnHide", function() f.art:SetTexture(nil); f.face:SetTexture(nil); f:SetScript("OnUpdate", nil) end)
    end
    f.art:SetTexture(MEDIA .. "pg_banner")
    local st = P.Stage(e.id, e.lv)
    local new = P.SPECIES[e.id][2][st]
    local own = e.mine and { "A new pet has joined you!", P.NameOf(e.id, 1) }
    V.Face(f.face, e.id .. st, f.round and 86 or 58)
    if e.crate then
        f.t:SetText(e.who .. " opened a Pet Crate")
        f.s:SetText("and found the " .. (e.lg and more == 0 and "legendary " or "") .. P.NameOf(e.id, 1) .. "!" .. (more > 0 and ("  (+" .. more .. " more)") or ""))
    elseif own then f.t:SetText(own[1]); f.s:SetText(own[2]) else f.t:SetText(e.who .. "'s " .. (P.SPECIES[e.id][2][st - 1] or new)) end
    if not own and not e.crate and not e.fight then f.s:SetText("is evolving into " .. new .. "!" .. (more > 0 and ("  (and " .. more .. " more)") or "")) end
    if e.trial then f.t:SetText("The Matriarch's Trial is open!"); f.s:SetText(e.go and "Click to challenge her phoenix and win a title." or "Your guild sees this banner now.") end
    if e.fight then f.t:SetText(e.who .. " and " .. e.foe); f.s:SetText("are having a pet battle! Click here to watch.") end
    if e.look then f.t:SetText(e.who .. " wants a pet battle!"); f.s:SetText("Click here to take the challenge.") end
    f.go = e.go
    local t, STAY = 0, e.trial and 15 or e.fight and 12 or STAY
    f:SetAlpha(0); f:Show()
    f:SetScript("OnUpdate", function(_, el)
        t = t + el
        f:SetAlpha(max(0, min(1, t * 3, (STAY - t) * 2)))
        if t >= STAY then f:Hide() end
    end)
end
