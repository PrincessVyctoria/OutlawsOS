"""Opens every page, sub-page and festival of the addon in the stand-in game, presses every button, and lists each picture
it asked for that is not in the addon (the game draws those bright green).

Names put together while the addon runs ("snb" .. "_" .. "l") are found this way; release_check's reading of the code
only sees the ones written out in full.

Usage: python picture_test.py <addon folder>
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
HOOK = r'''
PICTURES = {}
do
    local M
    for i = 1, 5 do local n, v = debug.getupvalue(getmetatable(UIParent).__index, i); if n == "M" then M = v end end
    local function note(t)
        if type(t) ~= "string" or not t:lower():find("addons\\outlawos\\", 1, true) or PICTURES[t] then return end
        local from = "?"
        for l = 3, 8 do
            local i = debug.getinfo(l, "Sl")
            if i and i.short_src:find("%.lua") then from = (i.short_src:match("([^/\\]+)$") or "?") .. ":" .. i.currentline break end
        end
        PICTURES[t] = from
    end
    for _, k in ipairs({ "SetTexture", "SetNormalTexture", "SetPushedTexture", "SetHighlightTexture", "SetDisabledTexture", "SetStatusBarTexture", "SetMask" }) do
        local old = M[k]
        M[k] = function(s, t, ...) note(t) if old then return old(s, t, ...) end end
    end
    local old = M.SetBackdrop
    M.SetBackdrop = function(s, d, ...)
        if type(d) == "table" then note(d.bgFile) note(d.edgeFile) end
        if old then return old(s, d, ...) end
    end
end
'''
WALK = r'''(function()
    local subs, buttons, seen = 0, 0, {}
    for _, k in ipairs({ "winterveil", "newyear", "lunar", "love", "egg", "childrens", "lunarnewyear", "loveintheair", "egghunt", "childrensweek" }) do
        pcall(function() GuildOS.Festivals:Open(k) end) ADVANCE(1)
    end
    for _ = 1, 3 do
        for _, f in ipairs(FRAMES) do
            if type(rawget(f, "SelectSub")) == "function" and type(rawget(f, "subPanels")) == "table" and not seen[f] then
                seen[f] = true
                for k in pairs(f.subPanels) do pcall(f.SelectSub, k) pcall(f.SelectSub, f, k) subs = subs + 1 ADVANCE(0.3) end
            end
        end
    end
    for _, m in pairs(GuildOS) do
        if type(m) == "table" and type(rawget(m, "GoTab")) == "function" and type(rawget(m, "ui")) == "table" and type(m.ui.tabs) == "table" then
            for k, t in pairs(m.ui.tabs) do
                pcall(m.GoTab, m, type(t) == "table" and (t.id or t.key) or k) pcall(m.GoTab, m, k) subs = subs + 1 ADVANCE(0.3)
            end
        end
    end
    for i = 1, #FRAMES do
        local f = FRAMES[i]
        if f._kind == "Button" and f._scripts and f._scripts.OnClick and f._shown and buttons < 4000 then
            buttons = buttons + 1 pcall(f._scripts.OnClick, f, "LeftButton")
        end
    end
    ADVANCE(1)
    for i = 1, #FRAMES do
        local s = FRAMES[i]._scripts
        if s and s.OnShow then pcall(s.OnShow, FRAMES[i]) end
        if s and s.OnEnter then pcall(s.OnEnter, FRAMES[i]) end
    end
    return subs .. " sub-pages, " .. buttons .. " buttons"
end)()'''


def gate(root):
    """(what is missing, one line about the test)"""
    path = os.path.join(HERE, "perf_test.py")
    src = open(path, encoding="utf-8").read()
    a, b = "    rt.execute(COUNT)\n", "    for v in rt.eval(\"function() local o = {} for _, x in ipairs(GuildOS.State.errors"
    if src.count(a) != 1 or src.count(b) != 1:
        return ["picture test: perf_test.py changed, bring tools/picture_test.py up to date"], ""
    src = src.replace(a, "    rt.execute(PICTURE_HOOK)\n" + a).replace(b, "    KEEP.append((rt.eval(PICTURE_WALK), dict(rt.eval('PICTURES').items())))\n" + b)
    keep = []
    ns = {"__name__": "pictures", "__file__": path, "PICTURE_HOOK": HOOK, "PICTURE_WALK": WALK, "KEEP": keep}
    exec(compile(src, path, "exec"), ns)
    ns["run"](root, 300)
    walked, asked = keep[0]
    have = set()
    for d, _, files in os.walk(root):
        for f in files:
            p = os.path.relpath(os.path.join(d, f), root).replace(os.sep, "/").lower()
            have.add(p)
            have.add(os.path.splitext(p)[0])
    out = []
    for t, where in sorted(asked.items()):
        p = t.replace("\\", "/").lower().split("addons/outlawos/", 1)[1]
        if p not in have:
            out.append("%s asks for %s, which is not in the addon" % (where, p))
    if len(asked) < 400:
        out.append("picture test: only %d pictures were asked for, the walk is not reaching the pages" % len(asked))
    return out, "picture test: %d pictures over %s, none missing" % (len(asked), walked)


if __name__ == "__main__":
    bad, note = gate(sys.argv[1])
    print("\n".join(bad) or note)
    sys.exit(1 if bad else 0)
