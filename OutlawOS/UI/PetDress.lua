-- UI/PetDress.lua: draws what a pet has on. Every pet on screen is placed by one function, B.Put (UI/PetBattle.lua). This wraps
-- it: a picture with an `outfit` gets its hat, its face piece, its aura and its dye, in the right spot for the pose, and they
-- come and go with the picture. Also the entrances and victory poses, for the battle window and for trying them on.
local GuildOS = _G.GuildOS
local P, B, ART = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetArt
if not (P and B and ART and ART.wear and P.WEAR_BY) then return end
local D = {}
GuildOS.PetDress = D

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local sin, abs, max, min, floor, pi = math.sin, math.abs, math.max, math.min, math.floor, math.pi
local BITS = 6
local function smooth(x) x = max(0, min(1, x)); return x * x * (3 - 2 * x) end
local function clock() return GetTime and GetTime() or 0 end

local function hideAll(w)
    w.h:Hide(); w.f:Hide()
    for _, t in ipairs(w.a) do t:Hide() end
end
-- The pieces follow the picture they sit on: hidden with it, and as see-through as it is.
local function closet(tex)
    local host = tex:GetParent()
    local w = { a = {} }
    tex.worn = w
    w.f = host:CreateTexture(nil, "ARTWORK", nil, 5); w.h = host:CreateTexture(nil, "ARTWORK", nil, 6)
    for i = 1, BITS do w.a[i] = host:CreateTexture(nil, "OVERLAY", nil, 1) end
    hideAll(w)
    local hide, shown, set = tex.Hide, tex.SetShown, tex.SetTexture
    tex.Hide = function(s) hide(s); hideAll(w) end
    tex.SetShown = function(s, v) shown(s, v); if not v then hideAll(w) end end
    tex.SetTexture = function(s, f, ...) set(s, f, ...); if f == nil then hideAll(w) end end
    return w
end
local function piece(t, key, flip)
    local a = ART.items[key]
    if t.key ~= key or t.flip ~= flip then
        t.key, t.flip = key, flip
        t:SetTexture(MEDIA .. a[1])
        local L, R = a[2] / 512, (a[2] + a[4]) / 512
        if flip then L, R = R, L end
        t:SetTexCoord(L, R, a[3] / 512, (a[3] + a[5]) / 512)
    end
    return a[5] / a[4]
end

function D.Dress(tex, area, key, frame, x, foot, size, mirror)
    local o = tex.outfit
    local w = tex.worn
    if not o then
        if w then hideAll(w) end
        if tex.dyed then tex.dyed = nil; tex:SetVertexColor(1, 1, 1) end
        return
    end
    w = w or closet(tex)
    local at = ART.wear[key]
    if not at or not tex:IsShown() then hideAll(w); return end
    local alpha, dir = tex:GetAlpha() or 1, mirror and -1 or 1
    local n = 2 + (frame - 1) * 4
    local hx, hy, ex, ey = at[n + 1], at[n + 2], at[n + 3], at[n + 4]
    local base = foot + 0.06 * size
    -- drawn facing left, and pets face right: turned round unless the pet is
    local hat = o.h and hx ~= 9 and not P.NOHAT[key:match("^%l+")] and P.WEAR_BY["h:" .. o.h]
    if hat then
        local r, fit = piece(w.h, hat.art, not mirror), ART.fit[hat.art]
        local wd = at[1] * size * fit[1]
        w.h:SetSize(wd, wd * r); w.h:ClearAllPoints()
        w.h:SetPoint("BOTTOM", area, "TOPLEFT", x + dir * (hx * size + fit[3] * wd), -(base - hy * size + wd * r * fit[2]))
        w.h:SetAlpha(alpha); w.h:Show()
    else w.h:Hide() end
    local face = o.f and hx ~= 9 and P.WEAR_BY["f:" .. o.f]
    if face then
        local r, fit = piece(w.f, face.art, not mirror), ART.fit[face.art]
        local wd = at[2] * size * fit[1]
        w.f:SetSize(wd, wd * r); w.f:ClearAllPoints()
        w.f:SetPoint("CENTER", area, "TOPLEFT", x + dir * (ex * size + fit[3] * wd), -(base - ey * size + wd * r * fit[2]))
        w.f:SetAlpha(alpha); w.f:Show()
    else w.f:Hide() end
    local aura = o.a and frame ~= 6 and P.WEAR_BY["a:" .. o.a]
    local t = clock()
    for i, b in ipairs(w.a) do
        if aura then
            local r = piece(b, aura.art, false)
            local u = (t * 0.22 + i / BITS) % 1
            local down = o.a == "snow" or o.a == "petal" or o.a == "redleaf" or o.a == "goldleaf" or o.a == "feather"
            local z = size * (0.085 + 0.025 * (i % 3))
            b:SetSize(z, z * r); b:ClearAllPoints()
            b:SetPoint("CENTER", area, "TOPLEFT", x + size * 0.46 * sin(i * 2.4 + t * 0.7), -(foot - size * (0.05 + 0.95 * (down and 1 - u or u))))
            b:SetAlpha(alpha * 0.95 * sin(u * pi)); b:Show()
        else b:Hide() end
    end
    local dye = o.c and P.WEAR_BY["c:" .. o.c]
    if dye then tex.dyed = true; tex:SetVertexColor(dye.art[1], dye.art[2], dye.art[3])
    elseif tex.dyed then tex.dyed = nil; tex:SetVertexColor(1, 1, 1) end
end

local put = B.Put
B.Put = function(tex, area, key, frame, x, foot, size, mirror)
    put(tex, area, key, frame, x, foot, size, mirror)
    if tex.outfit or tex.worn or tex.dyed then D.Dress(tex, area, key, frame, x, foot, size, mirror) end
end

----------------------------------------------------------------------
-- Entrances and victory poses. u: seconds in. Each returns how far to the side (its own way), how far up, turned round,
-- the pose (nil: as it was) and how solid it is; an entrance also the effect to play, or nil. Nil when it is over.
----------------------------------------------------------------------
D.ENTER = 1.0
function D.Pic(fx, u) local n = floor(#ART.fx[fx] / 8); return max(1, min(n, floor(u / D.ENTER * n) + 1)) end      -- not every effect has six pictures
local PUFF = { smoke = "smoke", stars = "stars", storm = "lightning" }
function D.Entrance(kind, u)
    if not kind or u >= D.ENTER then return nil end
    if kind == "drop" then
        local fall = u / 0.45
        local up = fall < 1 and 420 * (1 - fall * fall) or 46 * abs(sin((u - 0.45) / 0.55 * pi)) * (1 - (u - 0.45) / 0.55)
        return 0, up, false, u < 0.45 and 9 or 1, 1
    elseif kind == "dash" then return -430 * (1 - smooth(u / 0.5)), 0, false, u < 0.45 and 9 or 1, 1
    elseif PUFF[kind] then return 0, 0, false, u > 0.55 and 3 or 1, smooth((u - 0.25) / 0.3), PUFF[kind] end
end
function D.Victory(kind, u)
    if not kind then return nil end
    if kind == "bow" then return 0, 0, false, u % 1.6 < 0.7 and 4 or 3, 1
    elseif kind == "leap" then return 0, 58 * abs(sin(u * 4.2)), false, 3, 1
    elseif kind == "spin" then return 0, u < 2 and 18 * abs(sin(u * 8)) or 0, u < 2 and floor(u / 0.14) % 2 == 1, 3, 1
    elseif kind == "moonwalk" then return -46 * sin(u * 1.3), 0, sin(u * 1.3 + pi / 2) > 0, floor(u * 5) % 2 == 0 and 1 or 2, 1 end
end
