-- LoginSync (2.30.02): a client that logs in says what it holds, and officers send only what it lacks.
-- Before, every answered login brought the whole alt list and every leaders' record from an officer, to a guild that
-- had nearly all of it. Now "have" goes out just before the request for everything (CommSystem:RequestAllData):
--   a = { newest, sums }    the alt links: the newest change held, and a sum over each of BUCKETS groups of them
--   m = { kind = rev }      the leaders' records (EKO's "ekomisc"), by revision
--   u = { kind = sum }      who saved it, only for records that merge two saves of one second
--   b = rev                 the Bounty Board
-- and since 2.33.00:
--   n = { sums }            the ban list: a sum over each of FEW groups of entries, by revision
--   l = { [hash] = 1 }      the last lines of the audit log, by id
--   k = { sums }            the thank-you notes, as the ban list (2.34.00)
--   e = { [hash] = sum }    the coming events: what each holds (revision, answers, lock, report)
-- An officer answers after a random wait with what is missing; whoever is first covers it, the others stay quiet.
-- A client before 2.30.02 sends no "have" and still gets everything; an officer before it ignores "have" and still
-- answers the request in full.

local GuildOS = GuildOS
local LoginSync = {}
GuildOS.LoginSync = LoginSync

LoginSync.ASK_GAP = 40       -- a login asks three times in a minute: the list goes with the first and the last
LoginSync.WAIT, LoginSync.SPREAD = 2, 20
LoginSync.HELD_FOR = 900     -- seconds a "have" speaks for its sender's requests
LoginSync.heard = {}         -- [sender] = GetTime() of their last "have"
LoginSync.heardMore = {}     -- [sender] = true when it also told their bans, audit lines and events
LoginSync.FEW = 8

-- A number for a text and a time; the sum over a table does not depend on its order.
local byte = string.byte
local function hash(s, h)
    h = h or 7
    for i = 1, #s do h = (h * 31 + byte(s, i)) % 2147483647 end
    return h
end
LoginSync.Hash = hash

-- The newest time in [key] = time, and a sum over each of BUCKETS groups of keys, of the times up to `upTo` when given.
LoginSync.BUCKETS = 16
function LoginSync.AltDigest(stamps, upTo, buckets)
    buckets = buckets or LoginSync.BUCKETS
    local newest, sums = 0, {}
    for i = 1, buckets do sums[i] = 0 end
    for k, t in pairs(stamps) do
        t = tonumber(t) or 0
        if not upTo or t <= upTo then
            local h = hash(tostring(k))
            local b = h % buckets + 1
            sums[b] = (sums[b] + (h * 31 + t) % 2147483647 + 1) % 2147483647
            if t > newest then newest = t end
        end
    end
    return newest, sums
end

-- What this client holds. Pure reading.
function LoginSync:Mine()
    local newest, sums = self.AltDigest(GuildOS.db.altStamps or {})
    local out = { a = { newest, sums }, m = {} }
    local EKO = GuildOS.EKO
    local db = EKO and EKO.DB and EKO:DB()
    for kind, rec in pairs(db and db.shared or {}) do
        if type(rec) == "table" and tonumber(rec.rev) then
            out.m[kind] = rec.rev
            if EKO.SharedMerge and EKO.SharedMerge[kind] then
                out.u = out.u or {}
                out.u[kind] = hash(tostring(rec.by))
            end
        end
    end
    out.b = db and type(db.bounty) == "table" and db.bounty.rev or nil
    if GuildOS.BanList then out.n = GuildOS.BanList:Digest() end
    if GuildOS.RosterLog and GuildOS.RosterLog.Digest then out.l = GuildOS.RosterLog:Digest() end
    if GuildOS.Calendar then out.e = GuildOS.Calendar:Digest() end
    if GuildOS.ThankYou then out.k = GuildOS.ThankYou:Digest() end
    return out
end

function LoginSync:Ask()
    if not (GuildOS.SyncService and GuildOS.db and IsInGuild()) then return end
    local t = GetTime()
    if self._askedAt and t - self._askedAt < self.ASK_GAP then return end
    self._askedAt = t
    local mine = self:Mine()
    mine.to = GuildOS.SyncService:PickOne(true)
    GuildOS.SyncService:Publish("loginsync", "have", mine, { priority = "BULK" })
end

-- Has everybody in this list of askers said what they hold? nil: somebody we cannot name asked.
-- `more`: also the bans, audit lines and events (2.33.00).
function LoginSync:Covers(askers, more)
    if not askers or not next(askers) then return false end
    local t = GetTime()
    for name in pairs(askers) do
        local at = self.heard[name]
        if not at or t - at > self.HELD_FOR or more and not self.heardMore[name] then return false end
    end
    return true
end

-- The alt entries somebody with digest `a` lacks: nil for none, or links and stamps to send. A group whose sum is the
-- same is left out; of one that was the same up to their newest change only the later changes go; else the whole group.
function LoginSync.AltMissing(a, links, stamps)
    local top = type(a) == "table" and tonumber(a[1]) or 0
    local theirs = type(a) == "table" and type(a[2]) == "table" and a[2] or {}
    local _, all = LoginSync.AltDigest(stamps)
    local _, upTo = LoginSync.AltDigest(stamps, top)
    local outL, outS
    for k, t in pairs(stamps) do
        local b = hash(tostring(k)) % LoginSync.BUCKETS + 1
        if all[b] ~= theirs[b] and (upTo[b] ~= theirs[b] or (tonumber(t) or 0) > top) then
            outL, outS = outL or {}, outS or {}
            outL[k], outS[k] = links[k], t
        end
    end
    return outL, outS
end

-- Does the asker lack this record?
function LoginSync.LacksRecord(have, kind, rec, merges)
    local theirs = type(have.m) == "table" and tonumber(have.m[kind]) or 0
    local ours = tonumber(rec.rev) or 0
    if ours ~= theirs then return ours > theirs end
    return merges and type(have.u) == "table" and have.u[kind] ~= hash(tostring(rec.by)) or false
end

function LoginSync:OnHave(sender, have)
    if type(have) ~= "table" then return end
    local t = GetTime()
    self.heard[sender] = t
    self.heardMore[sender] = type(have.e) == "table" and type(have.n) == "table" and type(have.l) == "table" or nil
    if not GuildOS:IsOfficer() then return end
    local officer = GuildOS:IsOfficerByName(sender)
    -- The officer it names sends within a few seconds, a piece at a time; the others wait and send what is still missing.
    local k = 0
    local function wait()
        local w = GuildOS.SyncService:WaitFor(have.to, self.WAIT, self.SPREAD)
        if w < self.WAIT then k = k + 1; w = w + (k - 1) * 0.6 end
        return w
    end
    GuildOS.Compat.After(wait(), function()
        if GuildOS.CommSystem then GuildOS.CommSystem:BroadcastAltLinks(t, have.a or {}) end
    end)
    if self.heardMore[sender] then
        for _, name in ipairs({ "BanList", "RosterLog", "Calendar", "ThankYou" }) do
            local mod = GuildOS[name]
            if mod and mod.Backfill then
                GuildOS.Compat.After(wait(), function() GuildOS:SafeCall(mod.Backfill, mod, t, have) end)
            end
        end
    end
    local EKO = GuildOS.EKO
    if EKO and EKO.SendRecords then
        local at = GetServerTime()
        GuildOS.Compat.After(wait(), function()
            EKO:SendRecords(at, have, officer)
        end)
    end
end

if GuildOS.SyncService then
    GuildOS.SyncService.GUILD_ONLY_DOMAINS.loginsync = true
    GuildOS.SyncService:On("loginsync", function(env, sender)
        if env.act == "have" then LoginSync:OnHave(sender, env.data) end
    end)
end
