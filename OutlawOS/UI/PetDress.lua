-- UI/PetDress.lua: draws what a pet has on. Every pet on screen is placed by one function, B.Put (UI/PetBattle.lua). This wraps
-- it: a picture with an `outfit` gets its hat, its face piece, its aura and its dye, tilted and sized with the head in every pose,
-- with a little shade under them and the pet's own ears in front of the hat. They come and go with the picture. Also the entrances and victory poses, for the battle window and for trying them on.
local GuildOS = _G.GuildOS
local P, B, ART = GuildOS and GuildOS.Pets, GuildOS and GuildOS.PetBattle, GuildOS and GuildOS.PetArt
if not (P and B and ART and ART.head and P.WEAR_BY) then return end
local D = {}
GuildOS.PetDress = D

local MEDIA = "Interface\\AddOns\\OutlawOS\\Media\\Pets\\"
local sin, cos, sqrt, atan2, abs, max, min, floor, pi = math.sin, math.cos, math.sqrt, math.atan2, math.abs, math.max, math.min, math.floor, math.pi
local BITS = 6
local function smooth(x) x = max(0, min(1, x)); return x * x * (3 - 2 * x) end
local function clock() return GetTime and GetTime() or 0 end

local function hideAll(w)
    w.h:Hide(); w.f:Hide(); w.hs:Hide(); w.fs:Hide(); w.e:Hide()
    for _, t in ipairs(w.a) do t:Hide() end
end
-- The pieces follow the picture they sit on: hidden with it, and as see-through as it is.
local function closet(tex)
    local host = tex:GetParent()
    local w = { a = {} }
    tex.worn = w
    w.fs = host:CreateTexture(nil, "ARTWORK", nil, 4); w.f = host:CreateTexture(nil, "ARTWORK", nil, 5)
    w.hs = host:CreateTexture(nil, "ARTWORK", nil, 6); w.h = host:CreateTexture(nil, "ARTWORK", nil, 7)
    w.e = host:CreateTexture(nil, "OVERLAY", nil, 0)
    for _, t in ipairs({ w.f, w.h, w.fs, w.hs }) do t:SetTexture(MEDIA .. "worn") end
    w.e:SetTexture(MEDIA .. "ears"); w.fs:SetVertexColor(0.06, 0.03, 0.06); w.hs:SetVertexColor(0.06, 0.03, 0.06)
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

-- Where a piece goes on the head as it is in the first pose: its own pixels to shares of the pet's square, as six numbers
-- (x = a*px + b*py + c, y = d*px + e*py + f). A hat's band goes on the head's band; glasses go on both eyes.
local function fitted(h, key, isHat)
    local w = ART.worn[key]
    local px, py, qx, qy = w[5], w[6], w[7], w[8]
    local ux, uy, vx, vy, sx, sy, th
    if isHat then
        ux, uy, vx, vy = h[3], h[4], h[5], h[6]
        sx = sqrt((vx - ux) ^ 2 + (vy - uy) ^ 2) / sqrt((qx - px) ^ 2 + (qy - py) ^ 2); sy = sx
        th = atan2(vy - uy, vx - ux) - atan2(py - qy, qx - px)
    else
        ux, uy, vx, vy = h[7], h[8], h[10], h[11]
        sy, th = h[9] * 1.3 / w[9], 0
        sx = sy
        if qx then
            local gap = vx and sqrt((vx - ux) ^ 2 + (vy - uy) ^ 2) or h[9] * 3.4
            sx = max(0.8 * sy, min(1.35 * sy, gap / sqrt((qx - px) ^ 2 + (qy - py) ^ 2))); sy = max(sy, sx * 0.8)
            th = (vx and atan2(vy - uy, vx - ux) or 0) - atan2((py - qy) * sy, (qx - px) * sx)
        elseif vx then th = atan2(vy - uy, vx - ux) end
    end
    local C, S = cos(th), sin(th)
    return C * sx, S * sy, ux - C * sx * px - S * sy * py, S * sx, -C * sy, uy - S * sx * px + C * sy * py
end
-- Lays a piece on the screen: the smallest upright box round it, with the picture turned inside that box.
-- `small`, `drop`: for its shade, a bit smaller round the middle of the head, and lower.
local function lay(t, area, key, h, n, x, foot, size, dir, isHat, small, drop)
    local w = ART.worn[key]
    local a, b, c, d, e, f = fitted(h, key, isHat)
    -- the first pose to this one
    local m, z = h[n + 4] > 0 and 1 or -1, abs(h[n + 4])
    local r = h[n + 1] * pi / 180
    local C, S = cos(r) * z, sin(r) * z
    local cx, cy = h[1], h[2]
    local ox, oy = cx + h[n + 2], cy + h[n + 3]
    c, f = c - cx, f - cy
    a, b, c, d, e, f = C * m * a - S * d, C * m * b - S * e, C * m * c - S * f + ox, S * m * a + C * d, S * m * b + C * e, S * m * c + C * f + oy
    if small then
        local gx, gy = (w[5] + (w[7] or w[5])) / 2, (w[6] + (w[7] and w[8] or w[6])) / 2
        local mx, my = a * gx + b * gy + c, d * gx + e * gy + f
        a, b, c, d, e, f = a * small, b * small, mx + (c - mx) * small, d * small, e * small, my + (f - my) * small - drop
    end
    -- to the screen, y down
    local base = foot + 0.06 * size
    a, b, c, d, e, f = dir * size * a, dir * size * b, x + dir * size * c, -size * d, -size * e, base - size * f
    local W, H = w[3], w[4]
    local x0, x1 = c + min(0, a * W) + min(0, b * H), c + max(0, a * W) + max(0, b * H)
    local y0, y1 = f + min(0, d * W) + min(0, e * H), f + max(0, d * W) + max(0, e * H)
    local det = a * e - b * d
    if abs(det) < 1e-9 then t:Hide(); return end
    local function at(X, Y)
        X, Y = X - c, Y - f
        return (w[1] + (e * X - b * Y) / det) / 1024, (w[2] + (a * Y - d * X) / det) / 1024
    end
    local ulx, uly = at(x0, y0); local llx, lly = at(x0, y1)
    local urx, ury = at(x1, y0); local lrx, lry = at(x1, y1)
    t:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
    t:SetSize(x1 - x0, y1 - y0); t:ClearAllPoints(); t:SetPoint("TOPLEFT", area, "TOPLEFT", x0, -y0)
    t:Show()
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
    local h = ART.head[key]
    if not h or not tex:IsShown() then hideAll(w); return end
    local alpha, dir = tex:GetAlpha() or 1, mirror and -1 or 1
    local n = 11 + (frame - 1) * 4
    local seen = h[n + 4] and h[n + 4] ~= 0
    local hat = o.h and seen and not (P.NOHAT[key:match("^%l+")] or P.NOHAT[key]) and P.WEAR_BY["h:" .. o.h]
    local face = o.f and seen and P.WEAR_BY["f:" .. o.f]
    if face then
        lay(w.fs, area, face.art, h, n, x, foot, size, dir, false, 0.97, 0.014); w.fs:SetAlpha(alpha * 0.3)
        lay(w.f, area, face.art, h, n, x, foot, size, dir, false); w.f:SetAlpha(alpha)
    else w.f:Hide(); w.fs:Hide() end
    if hat then
        if o.h == "halo" then w.hs:Hide()
        else lay(w.hs, area, hat.art, h, n, x, foot, size, dir, true, 0.86, 0.02); w.hs:SetAlpha(alpha * 0.38) end
        lay(w.h, area, hat.art, h, n, x, foot, size, dir, true); w.h:SetAlpha(alpha)
    else w.h:Hide(); w.hs:Hide() end
    local ear = (hat or face) and ART.ears[key]
    ear = ear and ear[frame == 2 and 1 or frame]
    if ear then
        local L, R = (ear[1] + 0.25) / 1024, (ear[1] + ear[3] - 0.25) / 1024
        if mirror then L, R = R, L end
        w.e:SetTexCoord(L, R, (ear[2] + 0.25) / 2048, (ear[2] + ear[4] - 0.25) / 2048)
        w.e:SetSize(ear[7] * size, ear[8] * size); w.e:ClearAllPoints()
        w.e:SetPoint("BOTTOM", area, "TOPLEFT", x + dir * ear[5] * size, -(foot + 0.06 * size) + ear[6] * size)
        w.e:SetAlpha(alpha); w.e:Show()
    else w.e:Hide() end
    local aura = o.a and frame ~= 6 and P.WEAR_BY["a:" .. o.a]
    local t = clock()
    for i, b in ipairs(w.a) do
        if aura then
            local r = piece(b, aura.art, false)
            local u = (t * 0.22 + i / BITS) % 1
            local down = o.a == "snow" or o.a == "petal" or o.a == "redleaf" or o.a == "goldleaf" or o.a == "feather"
            local z = size * (0.085 + 0.025 * (i % 3))
            b:SetSize(z, z * r); b:ClearAllPoints()
            b:SetPoint("CENTER", area, "TOPLEFT", x + size * (i % 2 == 0 and 1 or -1) * (0.42 + 0.08 * sin(i * 2.4 + t * 0.7)), -(foot - size * (0.05 + 0.95 * (down and 1 - u or u))))
            b:SetAlpha(alpha * 0.95 * sin(u * pi)); b:Show()
        else b:Hide() end
    end
    local dye = o.c and P.WEAR_BY["c:" .. o.c]
    if dye then tex.dyed = true; tex:SetVertexColor(dye.art[1], dye.art[2], dye.art[3]); w.e:SetVertexColor(dye.art[1], dye.art[2], dye.art[3])
    elseif tex.dyed then tex.dyed = nil; tex:SetVertexColor(1, 1, 1); w.e:SetVertexColor(1, 1, 1) end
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
