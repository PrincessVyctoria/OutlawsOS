-- UI/PetReplay.lua: after a pet battle (3.00.31): the recap, mastery badges, and replays. A replay is the battle's tape, the
-- same few lines a watcher gets (UI/PetBattle.lua, Tape): the pets, the seed and both moves of every turn. The last KEEP
-- battles are kept in the pets' saved data; one that is shared goes to the guild once and is kept there with the last SHARED.
local GuildOS = _G.GuildOS
local P, B, S = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetSolo
if not (P and B and S) then return end
local Q = {}
GuildOS.PetReplay = Q
local KEEP, SHARED, LONGEST, SHARE_GAP = 10, 5, 7000, 60
local floor = math.floor
local function now() return (GetServerTime and GetServerTime()) or time() end
local function clock() return GetTime and GetTime() or 0 end
local function me() return GuildOS.Compat.PlayerName() end

----------------------------------------------------------------------
-- Keeping them
----------------------------------------------------------------------
local function pet(q) return table.concat({ P.Base(q.id), q.lv, q.name, P.OutfitCode(q.w), q.alt and 2 or 1, q.perk or "", q.ti or "", q.q or "", q.g or "" }, ":") end
local begin = B.Begin
function B:Begin(seed)
    local s = self.s
    if not (s.end_ and s.end_.more) then s.rec, s.said = nil, nil end      -- a new battle, not the next round of one
    begin(self, seed)
    s.said = s.said or {}
    if s.practice or s.watch then return end
    s.rec = s.rec or {}
    for i, q in ipairs(s.host and s.mineT or s.hisT) do s.rec[#s.rec + 1] = "P|a|" .. i .. "|" .. pet(q) end
    for i, q in ipairs(s.host and s.hisT or s.mineT) do s.rec[#s.rec + 1] = "P|b|" .. i .. "|" .. pet(q) end
    s.rec[#s.rec + 1] = "S|" .. seed .. "|" .. s.place .. "|" .. (s.n or 1) .. "|" .. (s.match and 1 or 0) .. "|" .. (s.host and s.foe or me())
end
local play = B.Play
function B:Play(log) local s = self.s; if s.said then for _, l in ipairs(log) do s.said[#s.said + 1] = l end end; return play(self, log) end
local finish = B.Finish
function B:Finish()
    local s = self.s
    if s.phase == "over" then return end
    local was = s.mine and not s.watch and P:Mastery(s.mine.id)
    finish(self)
    if not (s.phase == "over" and s.end_ and not s.end_.more) or s.practice or s.replay or s.mode then return end
    local d = P:DB()
    local lines = s.watch and s.reel or s.rec
    if d and lines and #lines > 2 then
        d.replays = type(d.replays) == "table" and d.replays or {}
        local r = { at = now(), r = P.RULES, w = s.b.winner, l = table.concat(lines, "\n") }
        if s.watch then r.a, r.b = s.foe, s.other elseif s.host then r.a, r.b = me(), s.foe else r.a, r.b = s.foe, me() end
        if r.a and r.b and #r.l <= LONGEST then table.insert(d.replays, 1, r); while #d.replays > KEEP do table.remove(d.replays) end end
    end
    if was then
        local m = P:Mastery(s.mine.id)
        if m > was then s.end_.line = s.end_.line .. "   " .. P.MASTERY[m][2] .. " Mastery badge! +" .. S:Treats(5) end
    end
end
function Q:Plays(e) return e.r == P.RULES end
function Q:List()
    local d, out = P:DB(), {}
    if not d then return out end
    for _, e in ipairs(type(d.sreplays) == "table" and d.sreplays or {}) do if #out < 3 then out[#out + 1] = e end end
    for _, e in ipairs(type(d.replays) == "table" and d.replays or {}) do out[#out + 1] = e end
    return out
end

----------------------------------------------------------------------
-- Sharing them
----------------------------------------------------------------------
local lastShare
function Q:Share(e)
    if e.sent then return end
    if lastShare and clock() - lastShare < SHARE_GAP then GuildOS:Print("One replay a minute, please."); return end
    lastShare, e.sent = clock(), true
    if GuildOS.SyncService then pcall(GuildOS.SyncService.Publish, GuildOS.SyncService, "keepsake", "preplay", { a = e.a, b = e.b, w = e.w, r = e.r, at = e.at, l = e.l }, { priority = "BULK" }) end
    GuildOS:Print("Shared! Your guild finds it on Pet Arena > Watch.")
end
local from = {}
local function plain(s) return type(s) == "string" and #s > 0 and #s <= 40 and not s:find("[|%c]") and s or nil end
function Q:Heard(sender, x)
    local who, d = tostring(sender):match("^([^-]+)"), P:DB()
    if not (who and d and type(x) == "table") or who == me() or P.Off() then return end
    if not (plain(x.a) and plain(x.b) and (x.w == "a" or x.w == "b" or x.w == "draw") and type(x.l) == "string" and #x.l <= LONGEST and tonumber(x.at) and tonumber(x.r)) then return end
    if x.l:find("[^\n%w%p \128-\255]") or not x.l:match("^P|a|1|") or (from[who] and clock() - from[who] < SHARE_GAP / 2) then return end
    from[who] = clock()
    d.sreplays = type(d.sreplays) == "table" and d.sreplays or {}
    for _, e in ipairs(d.sreplays) do if e.a == x.a and e.b == x.b and e.at == x.at then return end end
    table.insert(d.sreplays, 1, { a = x.a, b = x.b, w = x.w, r = tonumber(x.r), at = math.min(now(), tonumber(x.at)), l = x.l, from = who })
    while #d.sreplays > SHARED do table.remove(d.sreplays) end
    if not P.Off("petNoFightNews") and not (GuildOS.db.settings or {}).quietMode then GuildOS:Print(who .. " shared a pet battle: " .. x.a .. " against " .. x.b .. ". Watch it on Pet Arena > Watch.") end
    if GuildOS.PetRank and GuildOS.PetRank.onNews then pcall(GuildOS.PetRank.onNews) end
end

----------------------------------------------------------------------
-- Playing one: its lines go in one at a time, each when the last one is over.
----------------------------------------------------------------------
local tick = B.Tick
function B:Tick(el)
    local s = self.s
    if s and s.replay and not s.busy and (s.phase == "watch" or s.phase == "fight" or (s.phase == "over" and s.end_ and s.end_.t > 3)) then
        s.fw = (s.fw or 0) + el
        local l = s.film[s.fi]
        if l and (l:sub(1, 1) ~= "T" or s.fw > 0.7) then
            s.fw = 0; s.fi = s.fi + 1; s.reel[#s.reel + 1] = l
            if not s.b or s.phase == "watch" then self:Reel() end
        elseif not l and s.phase == "fight" and s.fw > 1.2 and s.b and not s.b.over then      -- somebody gave up
            s.b.over, s.b.winner = true, s.replay.w; self:Finish()
        end
        if self.s ~= s then return end
    end
    return tick(self, el)
end

----------------------------------------------------------------------
-- The recap
----------------------------------------------------------------------
local NAME = { strike = "Strike", heavy = "Heavy" }
local TIPS = { "Three moves in a row can make a combo: try Strike, Guard, Strike.", "After a Guard your next hit is a quarter stronger.", "Guard on the turn you expect their Ultimate: it blocks half.",
    "Your special is ready on turn 2, then every third turn.", "Every arena has one small rule. Point at its name to read it.", "A treat makes your pet happy, and a happy pet learns 10% faster.", "Heavy goes last and can miss. It's best when they are nearly out." }
function Q.Recap(s)
    local mine, his, out = s.me, s.me == "a" and "b" or "a", {}
    local dealt, taken, best, crit, spec, miss, blocked, ouch, turns = 0, 0, nil, 0, 0, 0, nil, nil, 0
    local function named(l) local id = l.pid or (l.who == mine and s.mine or s.his).id; return NAME[l.move] or l.move == "ultimate" and P.UltOf(id) or l.move == "special" and P.SpecialOf(id, l.alt) or l.move end
    for _, l in ipairs(s.said or {}) do
        turns = math.max(turns, (l.turn or 0))
        local hit = l.move == "strike" or l.move == "heavy" or l.move == "special" or l.move == "ultimate"
        if hit or l.move == "thorns" then if l.who == mine then dealt = dealt + (l.dmg or 0) else taken = taken + (l.dmg or 0) end
        elseif l.move == "burn" then if l.who == mine then taken = taken + (l.dmg or 0) else dealt = dealt + (l.dmg or 0) end end
        if hit and l.who == mine then
            if l.miss then miss = miss + (l.move == "heavy" and 1 or 0) elseif not best or (l.dmg or 0) > (best.dmg or 0) then best = l end
            if l.crit then crit = crit + 1 end
            if l.move == "special" then spec = spec + 1 end
            if l.guarded and (l.move ~= "strike") and not blocked then blocked = l end
        elseif hit and l.who == his and l.move == "ultimate" and not l.guarded and not l.miss and not ouch then ouch = l end
    end
    out[1] = "|cffffd678Damage|r\nYou dealt " .. dealt .. " and took " .. taken .. "."
    out[2] = "|cffffd678Best hit|r\n" .. (best and named(best) .. " for " .. best.dmg .. (best.crit and ", a critical hit" or "") .. (best.combo and ", with a " .. best.combo .. " combo" or "") .. ", on turn " .. best.turn .. "." or "Nothing landed this time.")
    local ready = s.b and s.b[mine] and s.b[mine].hp <= 0 and P.CanUse({ turn = s.b.turn, a = s.b.a, b = s.b.b, at = s.b.at, used = s.b.used }, mine, "ultimate")
    out[3] = "|cffffd678What to work on|r\n" .. (blocked and "Your " .. named(blocked) .. " on turn " .. blocked.turn .. " went into their Guard. After a big hit, many players guard."
        or ouch and "Their Ultimate hit you for " .. ouch.dmg .. " on turn " .. ouch.turn .. ". When it says their Ultimate is ready, a Guard blocks half."
        or ready and "Your Ultimate was full and you never got to use it. Don't save it for too long."
        or miss >= 2 and "Heavy missed " .. miss .. " times. It lands 3 times out of 4, so don't lean on it when it's close."
        or spec == 0 and turns > 3 and "You didn't use your special. It's ready on turn 2, then every third turn."
        or "Nothing stands out. Well played!")
    local a, d = P.SPECIES[s.mine.id][1], P.SPECIES[s.his.id][1]
    local wins; for k, v in pairs(P.BEATS) do if v == d then wins = k end end
    out[4] = "|cffffd678Tip|r\n" .. (P.BEATS[d] == a and P.TYPE_NAME[d] .. " is strong against " .. P.TYPE_NAME[a] .. ". Against a " .. P.TYPE_NAME[d] .. " pet, bring a " .. P.TYPE_NAME[wins] .. " one if you have it."
        or TIPS[(dealt + taken + turns) % #TIPS + 1])
    return table.concat(out, "\n\n")
end
local panel = B.Panel
function B:Panel(kind)
    panel(self, kind)
    local p = self.f.page
    if p and p.kind == "recap" then p.title:SetText("Battle recap"); p.body:SetText(Q.Recap(self.s)) end
end
local paint = B.PaintHud
function B:PaintHud(...)
    paint(self, ...)
    local f, s = self.f, self.s
    if not (f and s and f.give) then return end
    if not f.bRecap then f.bRecap = GuildOS.MarksPanel.mkBtn(f.hud, "Recap", 80, 24, "gold", 12); f.bRecap:SetPoint("LEFT", f.bEmo, "RIGHT", 6, 0); f.bRecap:SetScript("OnClick", function() B:Panel("recap") end) end
    f.bRecap:SetShown(s.phase == "over" and s.b ~= nil and not s.evo and not s.watch and not s.preview and s.end_ ~= nil and not s.end_.more and s.said ~= nil and #s.said > 0)
end
