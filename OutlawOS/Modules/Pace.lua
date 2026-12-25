----------------------------------------------------------------------
-- OutlawOS - Pace (2.33.00): how hard OutlawOS works right now. One answer, four places that ask it.
--
--   "full"  as always.
--   "slow"  frames have dropped, or Low-Power Mode is on: guild messages are read a few milliseconds a frame instead
--           of all at once, and background sending is spaced out.
--   "pvp"   a battleground or arena: background sending waits, and guild messages are read a few milliseconds a frame.
--   "boss"  a boss fight: background sending waits, and guild messages are kept as they came and read afterwards.
--
-- What waits is only background sync: no target, no hurry (CommSystem's default BULK). Whispers, sign-ups, loot and
-- anything a player just did go out as always. Nothing is dropped: it goes in order when the fight ends.
-- Low-Power Mode (Settings > Interface) also stills animations, festival effects and guild pop-ups; the player's own
-- switches are left as they are and count again when it is turned off.
----------------------------------------------------------------------
local Pace = {}
GuildOS.Pace = Pace

Pace.CHECK = 5            -- seconds between two looks at the frame rate
Pace.SLOW_FPS, Pace.LOW_FPS, Pace.LOW_SHARE = 20, 40, 0.5   -- under 20, or under 40 and half of what is usual here
Pace.BOSS_MAX = 20 * 60   -- a fight whose end was never heard is over by then
Pace.READ_MS = 3          -- the most one frame gives to waiting messages
Pace.SEND_GAP = { full = 0.4, slow = 1.5, crowd = 0.55 }
Pace.CROWD = 100          -- guildmates online
Pace.IN_MAX = 3000        -- waiting messages; past it the oldest are read even in a fight

Pace.state = "full"
Pace.inbox, Pace.inFrom, Pace.inTo = {}, 1, 0
Pace.outbox = {}
Pace.stats = { slow = 0, boss = 0, pvp = 0, heldOut = 0, heldIn = 0 }

local function settings() return GuildOS.db and GuildOS.db.settings end
function Pace:Low() local s = settings() return (s and s.lowPower) and true or false end
-- Effects that only decorate: off in Low-Power Mode, and while the game is struggling.
function Pace:Calm() return self.state ~= "full" or self:Low() end

function Pace:SetLow(on)
    local s = settings()
    if not s then return end
    s.lowPower = on and true or nil
    self:Decide()
    -- What is drifting now stops or comes back, by the player's own switches (setting quiet mode to itself repaints).
    local A = GuildOS.Ambience
    if A and A.SetQuiet then GuildOS:SafeCall(A.SetQuiet, A, A:QuietOn()) end
end

----------------------------------------------------------------------
-- The state
----------------------------------------------------------------------
local worker
function Pace:Decide()
    local want = "full"
    if self.boss then want = "boss" elseif self.pvp then want = "pvp" elseif self.dropped or self:Low() then want = "slow" end
    -- With a crowd on, everybody's background sending is spaced a little: it reaches everybody else at once.
    local _, on = (GetNumGuildMembers or function() end)()
    self.crowd = (tonumber(on) or 0) >= self.CROWD
    if want == self.state then return end
    self.state = want
    if want ~= "full" then self.stats[want] = self.stats[want] + 1 end
    if want ~= "boss" and (want ~= "pvp" or self.inTo >= self.inFrom) and (self.inTo >= self.inFrom or #self.outbox > 0) then worker:Show() end
end

function Pace:Boss(on)
    self.boss = on and GetTime() or nil
    self:Decide()
end

-- Every CHECK seconds: the frame rate since the last look, from PerfInfo's own frame count.
function Pace:Look()
    local I = GuildOS.PerfInfo
    if self.boss and (GetTime() - self.boss > self.BOSS_MAX or (IsEncounterInProgress and not IsEncounterInProgress() and GetTime() - self.boss > 15)) then
        self.boss = nil
    end
    if I then
        local n, s = I.frames - (self._n or 0), I.secs - (self._s or 0)
        self._n, self._s = I.frames, I.secs
        if s >= self.CHECK * 0.5 and n >= 0 then
            local fps = n / s
            self.usual = math.max(self.usual or 0, fps)
            local bad = fps < self.SLOW_FPS or (fps < self.LOW_FPS and fps < self.usual * self.LOW_SHARE)
            self.usual = self.usual * 0.995 + fps * 0.005
            -- Twice in a row either way, so one loading hitch changes nothing.
            self.run = (bad == self.wasBad) and (self.run or 1) + 1 or 1
            self.wasBad = bad
            if self.run >= 2 then self.dropped = bad or nil end
        end
    end
    self:Decide()
end

----------------------------------------------------------------------
-- Sending: CommSystem asks before it packs anything
----------------------------------------------------------------------
-- A newer one of these says all the older did.
local LATEST = { MP = true, BC = true, RQ = true, RI = true, LG = true, RE = true, VR = true, WL = true }
function Pace:HoldOut(msgType, data, target, priority, kind, now)
    if self.state == "full" and #self.outbox == 0 and not self.crowd then return false end
    if target or now or (priority and priority ~= "BULK") or self.sending then return false end
    self.stats.heldOut = self.stats.heldOut + 1
    local item = { msgType, data, priority, kind }
    if LATEST[msgType] then
        for i, o in ipairs(self.outbox) do if o[1] == msgType then self.outbox[i] = item return true end end
    end
    self.outbox[#self.outbox + 1] = item
    if self.state ~= "boss" and self.state ~= "pvp" then worker:Show() end
    return true
end

----------------------------------------------------------------------
-- Reading: CommSystem hands a guild message over, or reads it at once in "full"
----------------------------------------------------------------------
function Pace:HoldIn(msg, channel, sender)
    if channel ~= "GUILD" or (self.state == "full" and self.inTo < self.inFrom) then return false end
    self.stats.heldIn = self.stats.heldIn + 1
    self.inTo = self.inTo + 1
    self.inbox[self.inTo] = { msg, sender }
    if self.state ~= "boss" or self.inTo - self.inFrom >= self.IN_MAX then worker:Show() end
    return true
end

worker = CreateFrame("Frame")
worker:Hide()
worker:SetScript("OnUpdate", function(f, e)
    local clock = debugprofilestop
    local t0, any = clock and clock() or 0, false
    local waiting = Pace.inTo - Pace.inFrom + 1
    local floor = Pace.state == "boss" and Pace.IN_MAX or 0
    while waiting > floor do
        local m = Pace.inbox[Pace.inFrom]
        Pace.inbox[Pace.inFrom] = nil
        Pace.inFrom = Pace.inFrom + 1
        waiting = waiting - 1
        if m and GuildOS.CommSystem then GuildOS.CommSystem:Take(m[1], "GUILD", m[2]) end
        any = true
        if not clock or clock() - t0 >= Pace.READ_MS then break end
    end
    if waiting == 0 then Pace.inFrom, Pace.inTo = 1, 0 end
    Pace.acc = (Pace.acc or 0) + e
    local wait = Pace.state == "boss" or Pace.state == "pvp"
    if not wait and Pace.outbox[1] and not any and Pace.acc >= (Pace.SEND_GAP[Pace.crowd and Pace.state == "full" and "crowd" or Pace.state] or 1) then
        Pace.acc = 0
        local o = table.remove(Pace.outbox, 1)
        Pace.sending = true
        GuildOS:SafeCall(GuildOS.CommSystem.SendMessage, GuildOS.CommSystem, o[1], o[2], nil, o[3], o[4])
        Pace.sending = nil
    end
    if waiting <= floor and (wait or not Pace.outbox[1]) then f:Hide() end
end)

do
    local f = CreateFrame("Frame")
    for _, ev in ipairs({ "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD" }) do GuildOS.Compat.RegisterEvent(f, ev) end
    f:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_ENTERING_WORLD" and IsInInstance then
            local inside, kind = IsInInstance()
            Pace.pvp = inside and (kind == "pvp" or kind == "arena") or nil
        end
        Pace:Boss(ev == "ENCOUNTER_START")
    end)
    GuildOS.Compat.NewTicker(Pace.CHECK, function() GuildOS:SafeCall(Pace.Look, Pace) end)
end

-- For /outlawos perf.
function Pace:Line()
    return string.format("OutlawOS pace: %s%s; slowed down %d times, waited for %d boss fights and %d battlegrounds (%d messages held back, %d read later)", self.state,
        self:Low() and " (Low-Power Mode)" or "", self.stats.slow, self.stats.boss, self.stats.pvp, self.stats.heldOut, self.stats.heldIn)
end
