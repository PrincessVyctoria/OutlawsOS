#!/usr/bin/env python3
"""OutlawOS speed test: is this version slower than the last one? Run by release_check.py before every release.

Usage: python perf_test.py <addon folder> [--members 1000[,2000,3000]] [--save] [--quick]

Loads the addon in a stand-in for the game (perf_mock.lua) with a made-up guild, logs in as its Guild Master, waits,
and opens every page twice. It counts Lua instructions, not time, so the numbers hardly depend on the computer and a
change in them is a change in the code. The lowest of five runs counts. Each number is compared with perf_baseline.json: a page, the login or the
waiting that takes over 20% more fails the test. When that is meant (a page that does more now), run it with --save and
commit the new baseline. --members with several sizes shows how the cost grows with the guild; only 1,000 is compared.
Not measured: drawing, the game's own functions, other addons. Needs lupa.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(HERE, "perf_baseline.json")
LIMIT, FLOOR_K, FLOOR_KB = 0.20, 40, 60      # over 20% counts, and only when it is also this many thousand instructions / KB

GUILD = r'''
math.randomseed(7)
local A = { "Bar", "Cor", "Dun", "El", "Fen", "Gar", "Hal", "Il", "Jor", "Kel", "Lor", "Mor", "Nar", "Or", "Per", "Quil", "Ral", "Sel", "Tor", "Vel" }
local B = { "adan", "bryn", "cus", "dric", "eth", "fina", "gorn", "hild", "ion", "ka", "lith", "mir" }
local C = { "Stone", "River", "Ash", "Bright", "Cold", "Dawn", "Ember", "Frost", "Gold", "Hawk", "Iron", "Moon" }
local D = { "hand", "song", "blade", "wood", "heart", "fall", "brook", "watch" }
local CLS = { "WARRIOR", "MAGE", "PRIEST", "ROGUE", "DRUID", "HUNTER", "WARLOCK", "PALADIN", "SHAMAN" }
ROSTER = { { name = "Tess Tester", rank = "Guild Master", ri = 0, class = "Druid", cls = "DRUID", level = 60, online = true } }
local GK, NOWS = "Eastern Kingdoms Outlaws-Test Realm", GetServerTime()
local db = { members = {}, trials = {}, altLinks = {}, rosterLog = { migrated = true, events = {} }, ekoDaily = {}, ekoLastOnline = {} }
for i = 2, MEMBERS do
    local j = i * 7
    local name = A[j % 20 + 1] .. B[math.floor(j / 20) % 12 + 1] .. " " .. C[math.floor(i / 9) % 12 + 1] .. D[math.floor(i / 108) % 8 + 1] .. string.char(97 + i % 26)
    local cls = CLS[i % 9 + 1]
    ROSTER[i] = { name = name, rank = i <= 4 and "Officer" or "Member", ri = i <= 4 and 1 or 5 + i % 3, class = cls:sub(1, 1) .. cls:sub(2):lower(), cls = cls, level = 10 + i % 51, online = i % 10 == 0 }
    local key = name .. "-Test Realm"
    if i % 5 < 3 then
        db.members[key] = { name = name, class = cls, level = 10 + i % 51, avgIlvl = 20 + i % 50, lastUpdate = NOWS - i * 60, addonVersion = "2.36.00",
            professions = { { name = "Mining", rank = i % 300, maxRank = 300 }, { name = "Cooking", rank = i % 200, maxRank = 300 } } }
    end
    db.trials[key] = { status = i % 4 == 0 and "trial" or "approved", startDate = NOWS - (i % 40) * 86400, endDate = NOWS + (14 - i % 40) * 86400,
        resolvedDate = i % 4 ~= 0 and NOWS - (i % 20) * 86400 or nil, resolvedBy = i % 4 ~= 0 and "Tess Tester" or nil, sponsor = "Tess Tester", notes = {},
        snapshots = { { timestamp = NOWS - 86400, avgIlvl = 20, attDone = 0, attTotal = 0, level = 10 } } }
    db.ekoLastOnline[name] = { lastOnline = NOWS - (i % 30) * 86400, rank = "Member", rankIndex = 6, level = 10 + i % 51, class = cls }
    if i % 2 == 0 then db.rosterLog.events[#db.rosterLog.events + 1] = { action = "join", id = "join|" .. name .. "||" .. i, target = name, author = "Tess Tester", timestamp = NOWS - i * 600 } end
end
for d = 0, 29 do db.ekoDaily[date("!%Y-%m-%d", NOWS - d * 86400)] = { active = math.floor(MEMBERS * 0.4), shared = math.floor(MEMBERS * 0.42), total = MEMBERS } end
GuildOSDB = { [GK] = db }
'''

SETUP = r'''
IsInGuild = function() return true end
IsGuildLeader = function() return true end
GetInstanceInfo = function() return "", "none", 0, "", 0, 0, false, 0, 0 end
IsInInstance = function() return false, "none" end
GetPhysicalScreenSize = function() return 1920, 1080 end
UnitSex = UnitSex or function() return 3 end
UnitHealthMax = function() return 100 end
FauxScrollFrame_GetOffset = FauxScrollFrame_GetOffset or function() return 0 end
FauxScrollFrame_Update = FauxScrollFrame_Update or function() end
for _, n in ipairs({ "UnitPowerMax", "UnitStat", "UnitArmor", "GetCritChance", "GetSpellBonusDamage", "UnitAttackPower", "GetNumSkillLines", "GetDodgeChance", "GetParryChance", "GetBlockChance" }) do _G[n] = _G[n] or function() return 0, 0, 0, 0 end end
GuildOS.Compat.PlayerName = function() return "Tess Tester" end
GuildOS.Compat.IsGuildLeader = IsGuildLeader
GuildOS.Compat.SendAddonMessage = function() end
GuildOS.Compat.SendAddonMessageNow = function() end
GuildOS.DataCollector.CollectMyData = function() end
GuildOS.UI.SkinScrollBar = function() end   -- the stand-in has no scroll bars
'''

COUNT = r'''
STEPS = 0
local set, make = debug.sethook, coroutine.create
local function hook() STEPS = STEPS + 1 end
set(hook, "", 100)
coroutine.create = function(f) local co = make(f); set(co, hook, "", 100) return co end
coroutine.wrap = function(f) local co = coroutine.create(f) return function(...) local r = { coroutine.resume(co, ...) } if not r[1] then error(r[2], 0) end return unpack(r, 2) end end
-- The addon spreads its work by the clock: here a millisecond is 40,000 instructions, on every computer.
debugprofilestop = function() return STEPS / 400 end
GetTimePreciseSec = function() return STEPS / 400000 end
local gc = collectgarbage
collectgarbage = function(o, ...) if o == nil or o == "count" then return gc("count") end return 0 end
function MEASURE(fn) gc("collect") gc("stop") local s, g = STEPS, gc("count") local ok, e = pcall(fn) s, g = STEPS - s, gc("count") - g gc("restart") return s / 10, g, ok and "" or tostring(e) end
function LIVE() gc("collect") gc("collect") return gc("count") / 1024 end
function RUN(sec) WORST = 0 for _ = 1, sec * 20 do local s = STEPS ADVANCE(0.05, 0.05) if STEPS - s > WORST then WORST = STEPS - s end end return WORST / 10 end
function OPEN(id, sub) GuildOS.UI:OpenWindow(id, sub) for _ = 1, 10 do ADVANCE(0.05, 0.05) end end
function TABS() local o = {} for _, d in ipairs(GuildOS.UI:AllFeatures("tab")) do o[#o + 1] = d.id end table.sort(o) return o end
'''


def run(root, members, quick=False):
    import lupa.lua51 as L
    rt = L.LuaRuntime(unpack_returned_tuples=True, encoding="latin1")
    G = rt.globals()
    rd = lambda p: open(p, encoding="latin1").read()
    G.MEMBERS = members
    rt.execute(rd(os.path.join(HERE, "perf_mock.lua")))
    rt.execute(COUNT)
    load = rt.eval('function(s, n) local f, e = loadstring(s, "@" .. n) if not f then return e end local ok, e2 = pcall(f, "OutlawOS", NS) if not ok then return e2 end end')
    rt.execute("NS = {}")
    out, errors = {}, []

    def files():
        for l in rd(os.path.join(root, "OutlawOS.toc")).splitlines():
            l = l.strip().replace("\\", "/")
            if l.endswith(".lua") and not l.startswith("#"):
                e = load(rd(os.path.join(root, l)), l)
                if e:
                    errors.append("%s: %s" % (l, e))
    G.FILES = files
    k, kb, e = rt.eval("MEASURE")(files)
    out["loading the files"] = [k, kb]
    rt.execute(GUILD)
    rt.execute(SETUP)
    measure = rt.eval("MEASURE")
    boot = rt.eval('''function() FIRE("ADDON_LOADED", "OutlawOS") FIRE("VARIABLES_LOADED") FIRE("PLAYER_LOGIN") FIRE("PLAYER_ENTERING_WORLD", true, false) FIRE("GUILD_ROSTER_UPDATE") RUN(180) end''')
    k, kb, e = measure(boot)
    if e:
        errors.append("login: " + e)
    out["login, 3 minutes"] = [k, kb]
    worst = rt.eval("WORST") / 10
    k, kb, e = measure(rt.eval("function() RUN(120) end"))
    out["waiting, window closed, 2 minutes"] = [k, kb]
    live = rt.eval("LIVE")()
    opener = rt.eval("function(id, sub) return function() OPEN(id, sub) end end")
    pages = [(t, None) for t in rt.eval("TABS")().values()] + [("management", s) for s in ("ready", "circle", "desk", "log", "ban", "reports")]
    for rnd in (1, 2):
        for id_, sub in pages:
            k, kb, e = measure(opener(id_, sub))
            if e:
                errors.append("page %s %s: %s" % (id_, sub or "", e))
            if rnd == 2:
                out["page " + id_ + (" " + sub if sub else "")] = [k, kb]
    for v in rt.eval("function() local o = {} for _, x in ipairs(GuildOS.State.errors or {}) do o[#o + 1] = tostring(x.msg) end return o end")().values():
        if "is not available on this client" not in v:
            errors.append(v[:200])
    return {k: [round(v[0]), round(v[1])] for k, v in out.items()}, worst, live, sorted(set(errors))


def best(root, runs=5):
    """The lowest of several runs, number by number: what a login leaves waiting falls out a little differently each
    time (Lua walks its tables in no fixed order), so one run alone can look slow or fast by chance."""
    out, errors = {}, set()
    for _ in range(runs):
        new, _, _, e = run(root, 1000)
        errors |= set(e)
        for k, v in new.items():
            out[k] = [min(a, b) for a, b in zip(out.get(k, v), v)]
    return out, sorted(errors)


def joined(d):
    """Login and waiting as one number: a piece of work can fall on either side of the line between them."""
    d = dict(d)
    a, b = d.pop("login, 3 minutes", None), d.pop("waiting, window closed, 2 minutes", None)
    if a and b:
        d["login and waiting, 5 minutes"] = [a[0] + b[0], a[1] + b[1]]
    return d


def compare(old, new):
    old, new = joined(old), joined(new)
    bad = []
    for k, (n, kb) in new.items():
        if k not in old:
            continue
        o, okb = old[k]
        if n > o * (1 + LIMIT) and n - o > FLOOR_K:
            bad.append("%s: %d thousand instructions, was %d (+%d%%)" % (k, n, o, round(100 * (n - o) / max(o, 1))))
        if kb > okb * (1 + LIMIT) and kb - okb > FLOOR_KB:
            bad.append("%s: %d KB of garbage, was %d (+%d%%)" % (k, kb, okb, round(100 * (kb - okb) / max(okb, 1))))
    return bad


def gate(root):
    """For release_check: (problems, note)."""
    try:
        import lupa.lua51  # noqa: F401
    except ImportError:
        return ["speed test: needs lupa (pip install lupa)"], ""
    new, errors = best(root)
    fails = ["speed test: " + e for e in errors]
    if not os.path.exists(BASE):
        return fails + ["speed test: no perf_baseline.json (run tools/perf_test.py <addon> --save)"], ""
    slow = compare(json.load(open(BASE)), new)
    fails += ["slower than the last release: " + b + ". If that is meant: tools/perf_test.py <addon> --save" for b in slow]
    return fails, "speed test: %d pages, login and waiting within %d%% of the last release" % (sum(k.startswith("page") for k in new), LIMIT * 100)


def main():
    a = sys.argv[1:]
    if not a or not os.path.exists(os.path.join(a[0], "OutlawOS.toc")):
        raise SystemExit(__doc__)
    root = os.path.abspath(a[0])
    sizes = [int(x) for x in a[a.index("--members") + 1].split(",")] if "--members" in a else [1000]
    res = {n: run(root, n) for n in sizes}
    print("thousand instructions / KB of garbage" + "".join("%18d" % n for n in sizes))
    for k in res[sizes[0]][0]:
        print("%-38s" % k + "".join("%10d /%6d" % tuple(res[n][0].get(k, (0, 0))) for n in sizes))
    print("%-38s" % "worst frame after login (thousand)" + "".join("%18d" % res[n][1] for n in sizes))
    print("%-38s" % "memory held, window never opened (MB)" + "".join("%18.1f" % res[n][2] for n in sizes))
    for n in sizes:
        for e in res[n][3]:
            print("ERROR at %d: %s" % (n, e))
    if 1000 in res:
        if "--save" in a:
            json.dump(best(root)[0], open(BASE, "w"), indent=1, sort_keys=True)
            print("saved as the new baseline")
        elif os.path.exists(BASE):
            bad = compare(json.load(open(BASE)), best(root)[0])
            print("\n".join("SLOWER " + b for b in bad) or "Nothing is over 20% slower than the last release.")
            return 1 if bad or res[1000][3] else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
