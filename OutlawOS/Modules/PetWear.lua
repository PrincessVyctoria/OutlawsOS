-- Modules/PetWear.lua: what pets can wear, how each piece is come by, and the pets that are earned instead of found.
-- Everything here is looks: nothing changes a battle. Pieces are bought once with Marks and then every pet can wear them;
-- the dyes only come out of Pet Crates. What is owned comes from the ledger (Modules/Marks.lua, Calc: a.wear), what each
-- pet has on is in its own saved record (own[id].w).
local GuildOS = _G.GuildOS
local P = GuildOS and GuildOS.Pets
if not P then return end
local floor = math.floor
local function now() return (GetServerTime and GetServerTime()) or time() end

-- slot = { label, { id, name, price, art or colour } ... }
P.WEAR_SLOTS = { "h", "f", "a", "r", "c", "e", "v" }
P.WEAR = {
    h = { label = "Hats", { "outlaw", "Outlaw Hat", 100, "hats1_outlaw" }, { "pirate", "Pirate Hat", 100, "hats1_pirate" }, { "winter", "Winter Cap", 100, "hats1_winter" }, { "party", "Party Hat", 100, "hats1_party" },
        { "flowers", "Flower Crown", 120, "hats2_flowers" }, { "top", "Top Hat", 120, "hats2_top" }, { "chef", "Chef's Hat", 120, "hats2_chef" }, { "pumpkin", "Pumpkin Cap", 120, "hats2_pumpkin" },
        { "wizard", "Wizard Hat", 150, "hats1_wizard" }, { "knight", "Knight's Helm", 180, "hats2_knight" }, { "crown", "Golden Crown", 250, "hats1_crown" }, { "halo", "Halo", 250, "hats2_halo" } },
    f = { label = "Face", { "specs", "Reading Glasses", 80, "faces_specs" }, { "patch", "Eyepatch", 80, "faces_patch" }, { "bandana", "Bandit's Bandana", 80, "faces_bandana" },
        { "shades", "Cool Shades", 100, "faces_shades" }, { "monocle", "Monocle", 120, "faces_monocle" }, { "masque", "Masquerade Mask", 150, "faces_masque" }, { "heist", "Heist Mask", nil, "faces_heist", "The Heist" } },
    a = { label = "Aura", { "snow", "Snowfall", 120, "auras_snow" }, { "petal", "Petals", 120, "auras_petal" }, { "redleaf", "Autumn Leaves", 120, "auras_redleaf" }, { "goldleaf", "Golden Leaves", 120, "auras_goldleaf" },
        { "bubble", "Bubbles", 120, "auras_bubble" }, { "feather", "Feathers", 120, "auras_feather" }, { "heart", "Hearts", 150, "auras_heart" }, { "mist", "Mist", 150, "auras_mist" },
        { "sparkle", "Sparkles", 150, "auras_sparkle" }, { "ember", "Embers", 180, "auras_ember" }, { "flame", "Flames", 200, "auras_flame" }, { "star", "Stars", 200, "auras_star" } },
    r = { label = "Frame", { "wood", "Wooden Frame", 40, "frames_wood" }, { "iron", "Iron Frame", 60, "frames_iron" }, { "bronze", "Bronze Frame", 80, "frames_bronze" },
        { "silver", "Silver Frame", 120, "frames_silver" }, { "gold", "Golden Frame", 180, "frames_gold" }, { "royal", "Royal Frame", 300, "frames_royal" } },
    c = { label = "Dye", { "shadow", "Shadow Dye", nil, { 0.52, 0.48, 0.72 } }, { "frost", "Frost Dye", nil, { 0.62, 0.86, 1.00 } }, { "rose", "Rose Dye", nil, { 1.00, 0.64, 0.78 } },
        { "mint", "Mint Dye", nil, { 0.62, 1.00, 0.74 } }, { "ember", "Ember Dye", nil, { 1.00, 0.62, 0.42 } }, { "golden", "Golden Dye", nil, { 1.00, 0.84, 0.36 }, "At 16 pets" } },
    e = { label = "Entrance", { "drop", "Drop In", 100, "ui_i_paw" }, { "dash", "Dash In", 100, "ui_i_heavy" }, { "smoke", "Smoke Bomb", 150, "auras_mist" }, { "stars", "Starlight", 180, "auras_star" }, { "storm", "Thunderclap", 200, "perks_bolt" } },
    v = { label = "Victory", { "bow", "Take a Bow", 100, "ui_i_trophy" }, { "leap", "Big Leaps", 100, "perks_boot" }, { "spin", "Victory Spin", 120, "status_rematch" }, { "moonwalk", "Moonwalk", 180, "perks_moon" } },
}
P.WEAR_BY = {}
for s, l in pairs(P.WEAR) do for _, w in ipairs(l) do P.WEAR_BY[s .. ":" .. w[1]] = { slot = s, id = w[1], name = w[2], price = w[3], art = w[4] } end end
P.DYES = {}
for _, w in ipairs(P.WEAR.c) do if not w[5] then P.DYES[#P.DYES + 1] = w[1] end end      -- a gift is never in a crate
P.NOHAT = P.PerKind { toad = true, phoenix = true, duck3 = true, dillo3 = true }      -- the king and the Empress keep their crowns, the captain and the marshal their hats

function P:WearOwned()
    local M = GuildOS.Marks
    local a = M and M.MyFam and M:MyFam() and M:Calc().fam[M:MyFam()]
    return a and a.wear or {}
end
function P:HasWear(key) return self:WearOwned()[key] ~= nil or (P.Gifted and self:Gifted(key)) or (key == "f:heist" and GuildOS.Heist and GuildOS.Heist:Owns("5")) or false end      -- gifts: Modules/PetSolo.lua
-- What a pet has on: { h = "outlaw", ... }, only pieces that are owned.
function P:Outfit(id)
    local o = self:Own(id)
    if not (o and type(o.w2) == "table" and next(o.w2)) then return nil end
    local out = {}
    for s, v in pairs(o.w2) do if self:HasWear(s .. ":" .. tostring(v)) then out[s] = v end end
    return next(out) and out or nil
end
-- Puts a piece on, or takes it off when it is on.
function P:PutOn(id, slot, v)
    local o = self:Own(id)
    if not (o and P.WEAR[slot]) then return false end
    o.w2 = type(o.w2) == "table" and o.w2 or {}
    if v and not self:HasWear(slot .. ":" .. v) then return false end
    if v == nil or o.w2[slot] == v then o.w2[slot] = nil else o.w2[slot] = v end
    if not next(o.w2) then o.w2 = nil end
    return true
end
-- In a message: "outlaw.shades...": the slots in order, empty where there is none.
local SENT = { "h", "f", "a", "r", "c", "e", "v" }
function P.OutfitCode(w)
    if not w then return "" end
    local t = {}
    for i, s in ipairs(SENT) do t[i] = w[s] or "" end
    return (table.concat(t, "."):gsub("%.+$", ""))
end
function P.ReadOutfit(code)
    if type(code) ~= "string" or code == "" or #code > 80 then return nil end
    local out, i = {}, 0
    for part in (code .. "."):gmatch("([%l]*)%.") do
        i = i + 1
        if SENT[i] and part ~= "" and P.WEAR_BY[SENT[i] .. ":" .. part] then out[SENT[i]] = part end
    end
    return next(out) and out or nil
end
-- A practice opponent dresses up now and then.
function P.RandomOutfit()
    if math.random() < 0.4 then return nil end
    local out = {}
    for s, k in pairs({ h = 0.7, f = 0.4, a = 0.25, c = 0.15, e = 0.5, v = 0.5 }) do if math.random() < k then out[s] = P.WEAR[s][math.random(1, #P.WEAR[s])][1] end end
    return next(out) and out or nil
end

----------------------------------------------------------------------
-- Pets that are earned
--   Festival   five battles won (practice counts) while the festival runs
--   Raids      three guild raids you signed up for early and were in (the Marks claim)
--   Recruits   somebody you brought in is still here after a week (the Marks claim)
--   The secret one has a trail of its own (UI/PetTrail.lua).
----------------------------------------------------------------------
P.FEST_PET = { lunar = "hare", love = "dove", midsummer = "beetle", hallows = "bat" }
P.FEST_WINS, P.RAIDS = 5, 3
local FEST_OF = {}
for k, v in pairs(P.FEST_PET) do FEST_OF[v] = k end
local function festNow() local M = GuildOS.Marks; local w = M and M.FestNow and M:FestNow(); return w, w and P.FEST_PET[w.art] end
local function count(prefix)
    local M, n = GuildOS.Marks, 0
    local a = M and M.MyFam and M:MyFam() and M:Calc().fam[M:MyFam()]
    for k in pairs(a and a.earned or {}) do if k:sub(1, #prefix) == prefix then n = n + 1 end end
    return n
end
function P:Earned(id)
    if not self:Give(id) then return false end
    if GuildOS.PetNews and GuildOS.PetNews.Mine then GuildOS:SafeCall(GuildOS.PetNews.Joined, GuildOS.PetNews, id) end
    if GuildOS.Print then GuildOS:Print("A new pet has joined you: |cffffd070" .. P.NameOf(id, 1) .. "|r! See it on the My Pets tab.") end
    return true
end
-- Called for every battle won.
function P:FestWin()
    local d, w, id = self:DB(), festNow()
    if not (d and id) or d.own[id] then return end
    d.fest = type(d.fest) == "table" and d.fest.k == w.key and d.fest or { k = w.key, n = 0 }
    d.fest.n = d.fest.n + 1
    if d.fest.n >= P.FEST_WINS then self:Earned(id) end
end
function P:CheckEarned()
    local d = self:DB()
    if not d then return end
    if not d.own.phoenix and next(d.own) and P.IsMatriarch() then self:Earned("phoenix") end      -- after her first pet, so that one can still be picked
    if not d.own.golem and count("raid|") >= P.RAIDS then self:Earned("golem") end
    local M, E = GuildOS.Marks, GuildOS.PetEggs
    local n = count("rec|")
    if E and M and M.MyFam and M:MyFam() then E:Recruits(n) end
    if not d.own.badger and n >= 1 then self:Earned("badger") end
end
-- What the collection says about a pet you do not have.
function P:HowText(id)
    local kind = P.SPECIES[id][7]
    if P.Base(id) == "pup" then return "Hatches from raid eggs only. Raid bosses leave one 10% of the time." end
    if kind == "heist" then return "Loot from the Great Heist, January 2027: for jobs on ten days." end
    if kind == "dungeon" then return "Hatches from eggs. Dungeon bosses leave one 3% of the time, raid bosses 10%, and so does every recruit of yours who stays a week." end
    if kind == "festival" then
        local w, now_ = festNow()
        local M, name = GuildOS.Marks, nil
        for _, x in ipairs(M and M.FEST_CRATES or {}) do if x.art == FEST_OF[id] then name = x.name end end
        if now_ == id then
            local d = self:DB()
            local n = d and type(d.fest) == "table" and d.fest.k == w.key and d.fest.n or 0
            return "Win " .. P.FEST_WINS .. " pet battles during " .. (name or "its festival") .. " (practice counts): " .. n .. " of " .. P.FEST_WINS .. "."
        end
        return "Comes out during " .. (name or "its festival") .. ". Win " .. P.FEST_WINS .. " pet battles then, practice included."
    elseif kind == "raid" then return "Sign up for a guild raid a day ahead and be there, " .. P.RAIDS .. " times: " .. math.min(P.RAIDS, count("raid|")) .. " of " .. P.RAIDS .. "."
    elseif kind == "matriarch" then return "Only the Matriarch has one."
    elseif kind == "recruit" then return "Bring somebody into the guild who is still here a week later." end
end
do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:SetScript("OnEvent", function()
        local C = GuildOS.Compat
        if not (C and C.After) then return end
        local function look() GuildOS:SafeCall(P.CheckEarned, P); C.After(900, look) end
        C.After(75, look)
    end)
end
