----------------------------------------------------------------------
-- OutlawOS - Marks (Dec 2026): a spendable balance that grows with Notoriety.
--
--   Notoriety is the rank and never goes down. Marks are what you do with it: you earn 3 for every Notoriety point,
--   plus a few extras (mentor graduations, streak milestones, event attendance, officer grants, gifts), and spend them
--   in the shop (keepsakes, Showcase slots, flair), on gifts, group gifts, bounties and shout-outs.
--
--   Nothing is stored as a balance. Every member keeps a ledger of what they did (bought, gave, claimed), sends it to
--   the guild, and every client works the same total out of the same records:
--       balance = Notoriety + extras + grants + gifts received + boost bonuses - what was spent
--   Officers can void any ledger entry (a refund) and grant Marks, in two small shared records.
--   Everything here is cosmetic, so a member who edits their own saved data only fools their own screen.
----------------------------------------------------------------------
local M = {}
GuildOS.Marks = M

local SYNC = "marks"
local DAY, WEEK = 86400, 7 * 86400

M.RATE = 5                      -- Marks per Notoriety point (an active member earns about 15 to 45 Notoriety a month, so 5 puts a common keepsake about a week away)
M.ALLOWANCE = 10                -- free thank-you Marks a week, to give away only
M.GIFT_MAX, M.PAID_PER_DAY = 100, 100
M.STAFF_GIFT_MAX = 2000      -- officers, Co-GM and the Guildmaster are not held to the usual limits (up to this much in one gift)
M.NOTE_MAX = 80              -- longest gift note
M.CRATE_DISC = 0.10          -- off your next crate after you gift one
-- Tavern table games (UI/MarksTable.lua). The loser's own client writes one "gamble" entry paying the winner.
M.GAMBLE = { stakes = { 5, 10, 25, 50, 100, 250, 500 }, lossWeek = 1000,
    games = { dice = "Dice", coin = "Coin flip", rps = "Blades and Cloaks", guess = "Hidden Number", highroll = "High Roll", wolf = "Lone Wolf", team = "Team Dice" } }
M.MENTOR_BONUS = 250          -- the mentor's Marks for each mentee who graduates (the mentee's own bonus is M.EARN.gradMentee)
-- A one-time thank-you gift for everyone who updates to the Marks release. Paid once per family, claimed automatically at login.
M.WELCOME = { c = "welcome1", amt = 500 }
-- The Great Heist (Modules/Heist.lua): each once, between these times. The title comes with the five days.
M.HEIST_CLAIMS = { heist1 = { 25 }, heist6 = { 100, from = 1800151200 }, heistd5 = { 50, from = 1799388000, opt = "ti:safecracker" }, heistcut = { 20, 40, 60, from = 1800338400 } }
M.HEIST_FROM, M.HEIST_TO = 1799042400, 1800943200
M.STREAK_CLAIMS = { streak4 = { weeks = 4, amt = 30 }, streak8 = { weeks = 8, amt = 60 }, streak12 = { weeks = 12, amt = 100 } }
M.EVENT_MARKS, M.EVENT_WEEK_MAX = 5, 15
M.RAID_MARKS, M.RAID_WEEK, M.RAID_FROM = 25, 3, 1798088400   -- 2.30.00: signed up a day ahead and was there; at most 3 raids a week, from 24 Dec 2026

-- More ways to earn Marks. Each one is a "claim" entry the client makes by itself when the thing really happened; the ledger
-- only counts it when the amount, the once-only key and the cap all match, so a forged one pays nothing.
M.SPIN_HOURS = 12                                 -- the Lucky Draw: one free spin this often (2.08.01: was every 7 days)
-- A Bounty Board clear pays one random crate (2.08.02), once per dungeon per Marks week, from the Monday 21 Dec board on.
-- The tier is rolled from the entry itself, so nobody picks it. Weights are out of 100: Plain, Fine, Gilded, Grand, Kingpin.
M.BBC_FROM = 1797811200
M.BBC_TIERS = { 50, 30, 14, 5, 1 }
function M:BoardTier(e, f)
    local h = ((tonumber(e.id) or 0) * 69621 + ((tonumber(e.at) or 0) % 2147483647) * 40692 + 98765) % 2147483647
    f = tostring(f or "")
    for i = 1, #f do h = (h * 31 + f:byte(i)) % 2147483647 end
    h = (h * 48271 + 11) % 2147483647
    h = (h * 16807 + 7) % 2147483647
    local r = h % 100
    for t, wgt in ipairs(M.BBC_TIERS) do
        if r < wgt then return t end
        r = r - wgt
    end
    return 1
end
M.BOOST_GIFTS, M.BOOST_BONUS = 5, 10            -- Thank-you boost: this many gifts each carry this many extra Marks (2.08.01: was 3 and 5)
M.SPIN_TABLE = { { 50, 6000 }, { 100, 2000 }, { 150, 900 }, { 200, 450 }, { 250, 280 }, { 300, 180 }, { 500, 120 }, { 1000, 60 }, { 2500, 10 } }   -- { Marks, weight of 10000 }
M.SK_MS = { sk3 = { 3, 15 }, sk7 = { 7, 40 }, sk14 = { 14, 80 }, sk30 = { 30, 200 } }     -- Streak Keeper: claim id = { days in a row, Marks }
M.SK_ORDER = { "sk3", "sk7", "sk14", "sk30" }
M.BACK_AWAY_DAYS, M.BACK_MARKS, M.BACK_COOLDOWN_DAYS = 30, 100, 45   -- comeback bonus after this many days away
M.EARN = { rec = 50, recWait = 7, recWeek = 3, gradMentee = 40, craft = 20, craftWeek = 5, bankMax = 50, bankGoldPer = 10, ladder = { 300, 200, 100 }, ladderDays = 3, setBonus = 150,
    cheer = 1, cheerDay = 3 }
-- New earning rates (2.05.00): from M.ODDS2_FROM on, with the new crate rules. Older entries are checked against the older amounts above.
M.EARN2 = { rec = 100, recWeek = 3, gradMentee = 125, craft = 50, craftWeek = 5, bankMax = 1000, bankPer = 100, bankGoldPer = 10, ladder = { 500, 250, 100 }, cheer = 10, cheerDay = 3 }
M.SK_MS2 = { sk3 = { 3, 50 }, sk7 = { 7, 125 }, sk14 = { 14, 250 }, sk30 = { 30, 500 } }
M.BACK_MARKS2, M.DAILY_MARKS = 500, 25
M.EARN_PRE = { xmas = true, raid = true, chd = true, chw = true, chm = true, chg = true, rfc = true, bday = true, bbc = true, day = true, spin = true, spinx = true, dgn = true, sk = true, back = true, rec = true, grad = true, craft = true, bank = true, lad = true, pet = true }
M.PET_MARKS, M.PET_DAY = 10, 3
M.BOUNTY_PAY, M.BOUNTY_SLOTS = 10, 10      -- the first ten members to clear it get M.BOUNTY_PAY Marks each (the older amount; see M.BountyPay)
M.BOUNTY_PAY2 = 100                        -- ... and 100 each from M.ODDS2_FROM on
M.BOUNTY_PAY3, M.BOUNTY_PAY3_FROM = 25, 1797563100      -- ... and 25 each from 17 Dec 22:05 ET (the price of posting stays 100); earlier claims keep what they paid
function M.BountyPay(at) at = at or 0; if at >= M.BOUNTY_PAY3_FROM then return M.BOUNTY_PAY3 end return (at >= M.ODDS2_FROM) and M.BOUNTY_PAY2 or M.BOUNTY_PAY end
-- Guild goal: the Guild Master's own early spending (test money) before this moment never counts; later test spends carry the tf flag.
M.GOAL_FIX_AT = 1797491700
M.BOUNTY_DAYS = 7
M.POOL_DAYS = 21
-- 2.12.07: 4,000 entries a family (it was 500, and a full ledger could not claim, gift or open anything). A client before
-- that keeps the first 500 of each family only, so M.LEDGER_OLD is what is sent to one.
M.LEDGER_OLD = 500
M.LEDGER_MAX = 4000

M.FRAMES = {
    { "gilded", "Gilded", { 0.98, 0.80, 0.42 } }, { "frost", "Frost", { 0.55, 0.80, 1.00 } },
    { "ember", "Ember", { 1.00, 0.45, 0.20 } }, { "moss", "Moss", { 0.45, 0.85, 0.45 } },
    { "royal", "Royal", { 0.70, 0.45, 1.00 } }, { "shadow", "Shadow", { 0.55, 0.55, 0.62 } },
    { "thorn", "Thorn", { 0.85, 0.40, 0.25 } }, { "feather", "Feather", { 0.95, 0.78, 0.45 } },
    { "sun", "Sunburst", { 1.00, 0.75, 0.25 } }, { "rune", "Rune", { 0.30, 0.85, 0.90 } },
    { "crystal", "Amethyst", { 0.75, 0.50, 1.00 } }, { "timber", "Timber", { 0.72, 0.50, 0.30 } },
    { "amber", "Amber", { 0.95, 0.60, 0.25 } }, { "dove", "Dove", { 0.95, 0.90, 0.80 } },
}
M.FRAME_BY = {}
for _, f in ipairs(M.FRAMES) do M.FRAME_BY[f[1]] = f end

M.KEEP_PRICE = { common = 40, uncommon = 80, rare = 180, epic = 450 }

-- Keepsakes made only for the Shop. They are the only keepsakes you can buy: nothing from a festival, raffle or event is sold.
-- tex is a game icon, so this needs no new art. id, name, rarity, tex, flavor.
local SHOP_KEEPS = {
    { "scopper",  "Lucky Copper",          "common",   "Interface\\Icons\\INV_Misc_Coin_01",         "Heads you lose, tails you pay the tab." },
    { "sdice",    "Tavern Dice",           "common",   "Interface\\Icons\\INV_Misc_Dice_01",         "Loaded on one side. Nobody has proved which." },
    { "scandle",  "Pocket Candle",         "common",   "Interface\\Icons\\INV_Misc_Candle_01",       "For reading maps in the dark." },
    { "skey",     "Brass Key",             "common",   "Interface\\Icons\\INV_Misc_Key_01",          "Opens something. Nobody remembers what." },
    { "snote",    "Folded Note",           "common",   "Interface\\Icons\\INV_Misc_Note_01",         "Meet at the usual place. Bring snacks." },
    { "sbell",    "Hideout Bell",          "common",   "Interface\\Icons\\INV_Misc_Bell_01",         "Rings once when the guild is home." },
    { "sglass",   "Lookout's Spyglass",    "common",   "Interface\\Icons\\INV_Misc_Spyglass_01",     "Sees the guards before they see you." },
    { "smap",     "Smuggler's Map",        "common",   "Interface\\Icons\\INV_Misc_Map_01",          "Half the routes are real." },
    { "swatch",   "Pocket Watch",          "uncommon", "Interface\\Icons\\INV_Misc_Pocketwatch_01",  "Always five minutes late, on purpose." },
    { "shorn",    "Outlaw's Horn",         "uncommon", "Interface\\Icons\\INV_Misc_Horn_01",         "One long blast means supper." },
    { "sflute",   "Bandit's Flute",        "uncommon", "Interface\\Icons\\INV_Misc_Flute_01",        "Plays one song, very loudly." },
    { "sledger",  "Ledger of Debts",       "uncommon", "Interface\\Icons\\INV_Misc_Book_09",         "Everyone owes someone. Mostly you." },
    { "spearl",   "Pearl Button",          "uncommon", "Interface\\Icons\\INV_Misc_Gem_Pearl_01",    "Torn off a very fine coat." },
    { "sbag",     "Swag Sack",             "uncommon", "Interface\\Icons\\INV_Misc_Bag_08",          "Bigger on the inside, according to its owner." },
    { "ssaph",    "Blue Heist Gem",        "rare",     "Interface\\Icons\\INV_Misc_Gem_Sapphire_01", "Lifted from a vault that has since been renamed." },
    { "semer",    "Greenwood Emerald",     "rare",     "Interface\\Icons\\INV_Misc_Gem_Emerald_01",  "Green as a forest at midnight." },
    { "sruby",    "Crimson Cut",           "rare",     "Interface\\Icons\\INV_Misc_Gem_Ruby_01",     "Cut by someone who did not ask permission." },
    { "sskull",   "Jolly Skull",           "rare",     "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", "Grins at every raid wipe." },
    { "ssmoke",   "Smoke Orb",             "rare",     "Interface\\Icons\\INV_Misc_Orb_03",          "Break it, and you were never here." },
    { "srune",    "Getaway Rune",          "rare",     "Interface\\Icons\\INV_Misc_Rune_01",         "Warm to the touch just before things go wrong." },
    { "sdiam",    "Vault Diamond",         "epic",     "Interface\\Icons\\INV_Misc_Gem_Diamond_01",  "The one that got away, and then came back." },
    { "sameth",   "Kingpin's Amethyst",    "epic",     "Interface\\Icons\\INV_Misc_Gem_Amethyst_01", "Worn by whoever runs the room." },
    { "sheart",   "Heart of the Hideout",  "epic",     "Interface\\Icons\\INV_Misc_Orb_05",          "It beats a little faster when the guild is together." },
    { "scrown",   "Outlaw Crown",          "epic",     "Interface\\Icons\\INV_Crown_01",             "Not stolen. Earned. Mostly." },
}
M.SHOP_KEEPS = SHOP_KEEPS
M.SHOP_KEEP_BY = {}      -- [id] = { id, name, rarity, ... }: there from the start, before the collection knows them
for _, r in ipairs(SHOP_KEEPS) do M.SHOP_KEEP_BY[r[1]] = r end
local function shopCatalog()
    local out = {}
    for _, r in ipairs(SHOP_KEEPS) do
        out[#out + 1] = { id = r[1], name = r[2], cat = "shop", rarity = r[3], tex = r[4], src = "Marks Shop", shop = true,
            flavor = r[5], how = "Buy it in the Marks Shop when it is on the shelf (the shelf changes every week)." }
    end
    for i, r in ipairs(M.LIMITED) do
        out[#out + 1] = { id = r[1], name = r[2], cat = "shop", rarity = "epic", tex = "Interface\\AddOns\\OutlawOS\\Media\\mk_lm_" .. r[1], src = "Limited drop", limited = true,
            flavor = r[4], how = "A limited drop: on sale in the Marks Shop for a short time only (drop " .. i .. "), never again." }
    end
    out[#out + 1] = { id = "tbhigh", name = "High Roller's Gilded Die", cat = "milestones", rarity = "legendary", icon = "ks_dice", src = "Marks table",
        flavor = "Five hundred on the table, and the table blinked first.", how = "Win a game at the Marks table with a 500 Marks stake." }
    out[#out + 1] = { id = "tblow", name = "Gambler's Bent Horseshoe", cat = "milestones", rarity = "epic", icon = "ks_horseshoe", src = "Marks table",
        flavor = "Lost five hundred and kept the horseshoe. It is somehow lucky.", how = "Lose a game at the Marks table with a 500 Marks stake." }
    for _, sn in pairs(M.SEASONS) do
        out[#out + 1] = { id = sn.keepId, name = sn.keepName, cat = "shop", rarity = "epic", tex = "Interface\\AddOns\\OutlawOS\\Media\\mk_sd_" .. sn.key:sub(5, 6), src = "Season Pass",
            flavor = "Earned in the " .. sn.name .. ".", how = "Reach the last reward of the " .. sn.name .. " Pass (80 Notoriety that month)." }
    end
    return out
end

-- Fixed-price items: name, price, what it is, and a limit.
M.ITEMS = {
    pin4   = { name = "4th Showcase slot",   price = 150, kind = "once",  info = "A fourth pedestal in your Keepsakes Showcase." },
    pin5   = { name = "5th Showcase slot",   price = 300, kind = "once",  info = "A fifth pedestal. Needs the 4th first." },
    frame  = { name = "Showcase frame",      price = 120, kind = "multi", info = "A coloured frame for your Showcase and profile. Pick it again any time." },
    line   = { name = "Line under your name", price = 100, kind = "once", info = "A short line (40 characters) shown under your name on your profile and in the roster tooltip." },
    tag    = { name = "Roster tag",          price = 150, kind = "once",  info = "A tag of up to 8 characters shown beside your name in the roster tooltip." },
    wish   = { name = "Wishlist slot",       price = 50,  kind = "multi", info = "You start with 3 wishlist slots; this adds one, up to 5." },
    shout  = { name = "Newsroom shout-out",  price = 75,  kind = "week",  info = "One line the whole guild sees. One a week." },
    bounty = { name = "Post a bounty",       price = 100, kind = "week",  info = "Pick a dungeon: the first ten members to clear it this week get 25 Marks each. One a week." },
    boost  = { name = "Thank-you boost",     price = 50,  kind = "multi", info = "Your next 5 gifts of 5 Marks or more each carry 10 extra Marks from the guild pot." },
    swap   = { name = "Keepsake swap",       price = 50,  kind = "multi", info = "Trade a keepsake you bought here for another of the same rarity." },
    xspin  = { name = "Extra Lucky Draw spin", price = 50, kind = "multi", info = "One more Lucky Draw spin. You can buy one a day." },
    rollup = { name = "Extra re-roll",       price = 200, kind = "multi", info = "Permanently adds one more shop re-roll every week. You can buy up to 3." },
}
M.ITEMS.ctitle = { name = "Custom title",        price = 300,  kind = "once", info = "Write your own title (20 characters) shown after your name." }
M.ITEMS.nplate = { name = "Keepsake nameplates", price = 120,  kind = "once", info = "A small brass plate under each pinned keepsake saying when you got it." }
M.ITEMS.cap    = { name = "Showcase caption",    price = 80,   kind = "once", info = "A line of up to 40 characters under your Showcase." }
M.ITEMS.login  = { name = "Login line",          price = 1000, kind = "once", info = "A line of up to 60 characters every guildmate with OutlawOS sees in chat when you log in." }
M.ITEMS.shelf2 = { name = "Second shelf", price = 500, kind = "once", info = "A second Showcase shelf with five more pedestals (6 to 10). Needs the 5th slot first. Your profile card and My Toon show the first five." }
M.ITEMS.petcrate = { name = "Pet Crate", price = 150, kind = "multi", info = "Three treats for your pets, and a chance of a new pet, something to wear or something for their home. Never one you have. Once you have the three rare ones, legendaries are harder to find." }
M.ONCE = { shelf2 = true, pin4 = true, pin5 = true, line = true, tag = true, ctitle = true, nplate = true, cap = true, login = true }
M.REROLL_PRICE, M.CHEER_PRICE, M.WRAP_FEE = 40, 20, 10   -- REROLL_PRICE is only the old one-a-week price, kept so old entries still count
-- Shop re-rolls: 4 a week (the 1st is free), each dearer than the last. "Extra re-roll" items add more, up to ROLL_UP_MAX.
M.SALE_PCT = 25   -- the weekly shelf is this much cheaper than the normal price
function M.SalePrice(p, pct) return math.floor(p * (100 - (pct or M.SALE_PCT)) / 100 + 0.5) end
-- Each shelf item gets its own discount, 5% to 50% in steps of 5. Small ones are common, 50% is very rare.
M.SALE_WEIGHTS = { 30, 22, 16, 11, 8, 5, 3, 2, 2, 1 }   -- out of 100: 5%, 10%, ... 50%
function M.SalePct(r100)
    local acc = 0
    for i, w in ipairs(M.SALE_WEIGHTS) do acc = acc + w; if r100 <= acc then return i * 5 end end
    return 5
end
-- Style slots that cannot be bought for now (what people already own keeps working).
M.OPT_OFF = { ts = true, pg = true }
M.PITY = 5                    -- a crate after this many without a rare or better is guaranteed one
M.BONUS = { every = 20, marks = 15, old = 10, max = 10 }   -- Premium: past the last pass reward, 15 Marks per 20 more Notoriety this month
M.GOAL_TARGET = 5000          -- Marks the whole guild spends in a week to light the guild goal glow
M.SOW_BONUS, M.SOW_MIN = 25, 3  -- Showcase of the week: most cheers in a finished week (at least 3)
M.DUO_PCT = 10
function M.DuoPrice(p) return math.floor(p * (100 - M.DUO_PCT) / 100 + 0.5) end
M.ROLL_BASE, M.ROLL_UP_MAX = 4, 3
M.ROLL_PRICE = { 0, 25, 50, 100, 150, 200, 250 }
function M:RollPrice(n) return M.ROLL_PRICE[n] or M.ROLL_PRICE[#M.ROLL_PRICE] end

-- Mystery crates: one thing you do not own yet, picked from a pool, never a repeat.
-- Gold vouchers: a crate can also pay a voucher for Guild Bank gold. The voucher is an IOU shown to an officer, who pays it
-- and marks it paid. All amounts are in silver. The odds are per crate; the amount table is the same for every crate.
-- Pictures for each crate (Media\\<name>.tga): closed, and open for the opening show.
M.CRATE_ICON = { "mk_pk_c1", "mk_pk_c2", "mk_pk_c3", "mk_pk_c4", "mk_pk_c5" }
M.CRATE_OPEN = { "mk_pko_1", "mk_pko_2", "mk_pko_3", "mk_pko_4", "mk_pko_5" }
M.GOLD_CHANCE = { 4, 5, 7, 10, 16, 12 }               -- percent, by crate tier (6 is the Festival crate); crates opened before GOLD2_FROM used the older numbers below
M.GOLD_CHANCE_OLD, M.GOLD2_FROM = { 5, 6, 8, 12, 20, 15 }, 1797564000   -- 17 Dec 22:20 ET
M.GOLD_TABLE = { { 50, 55000 }, { 100, 30000 }, { 500, 12000 }, { 1000, 2500 }, { 2500, 400 }, { 5000, 80 }, { 10000, 20 } }  -- { silver, weight of 100000 }
M.GOLD_CAP_WEEK = 2500                        -- silver the whole guild can win per Marks week (25g)
function M:GoldText(silver)
    silver = tonumber(silver) or 0
    local g, sv = math.floor(silver / 100), silver % 100
    if g > 0 and sv > 0 then return g .. "g " .. sv .. "s" end
    if g > 0 then return g .. "g" end
    return sv .. "s"
end
function M:GoldRoll(e, tier)
    local h = (e.id * 69621 + (e.at % 2147483647) * 40692 + 12345) % 2147483647
    h = (h * 48271 + 11) % 2147483647
    local ch = ((e.at or 0) >= M.GOLD2_FROM and M.GOLD_CHANCE or M.GOLD_CHANCE_OLD)[tier] or 0
    if (h % 10000) >= ch * 100 then return nil end
    local h2 = (h * 16807 + 7) % 2147483647
    local r = h2 % 100000
    for _, row in ipairs(M.GOLD_TABLE) do
        if r < row[2] then return row[1] end
        r = r - row[2]
    end
    return M.GOLD_TABLE[1][1]
end

-- The Lucky Draw result belongs to the entry (its id, time and family), so nobody can pick a number.
function M:SpinRoll(e, f)
    local h = ((tonumber(e.id) or 0) * 69621 + ((tonumber(e.at) or 0) % 2147483647) * 40692 + 54321) % 2147483647
    f = tostring(f or "")
    for i = 1, #f do h = (h * 31 + f:byte(i)) % 2147483647 end
    h = (h * 48271 + 11) % 2147483647
    h = (h * 16807 + 7) % 2147483647
    local r = h % 10000
    for _, row in ipairs(M.SPIN_TABLE) do
        if r < row[2] then return row[1] end
        r = r - row[2]
    end
    return M.SPIN_TABLE[1][1]
end

M.CRATES = {
    { name = "Plain crate",   price = 50,  what = "Mostly common finds. Any rarity can drop." },
    { name = "Fine crate",    price = 100, what = "Likely uncommon or common. Rare and better are in reach." },
    { name = "Gilded crate",  price = 150, what = "Likely rare or uncommon. Epic and Legendary can drop." },
    { name = "Grand crate",   price = 200, what = "Likely rare, epic or uncommon. Real Legendary chance." },
    { name = "Kingpin crate", price = 250, what = "Best odds of Epic, Legendary and gold." },
}
-- Tier 6, the Festival crate: on sale only while a festival runs (M.FEST_CRATES), with that festival's art, and everyone gets three
-- free per festival. It is looked up like the others (M.CRATES[6]) but kept out of the five-crate lists and loops (ipairs and # ignore
-- it), so the Shop adds its card only while it is on sale. The GM sets the price and odds here and in M.CRATE_ODDS[6].
M.NTIERS = 6
-- In the Guild Master's and officers' gifts, 7 is a Pet Crate (3.00.14). It is no Marks crate: it has its own list (PetInbox) and window.
M.PET_TIER = 7
function M.GiftName(t) return t == M.PET_TIER and "Pet Crate" or M.CRATES[t] and M.CRATES[t].name or nil end
-- The Festival crate cost 250 until this moment (17 Dec 21:55 ET); crates bought at 250 before then stay valid in the ledger.
M.FEST_PRICE_FROM = 1797562500
-- Before 3.00.05 (Dec 31 2026) the crates cost this. A crate paid at the old price stays good, also one bought later from an
-- OutlawOS that has not been updated, and pays the Shards of its price.
M.CRATE_WAS, M.CRATE_NEW_FROM = { 70, 120, 200, 380, 500, 100 }, 1798696800
function M.CratePriceOk(tier, cr, amt, at)
    if amt == cr.price or amt == M.CRATE_WAS[tier] then return true end
    if tier == 6 and amt == 250 and (at or 0) < M.FEST_PRICE_FROM then return true end
    return tier == 5 and amt == 800 and (at or 0) < M.FEST_PRICE_FROM   -- the Kingpin crate cost 800 before it
end
-- Officers may give crates to one member at a time: this many in a Marks week in all, and this many to any one member.
M.OFFICER_DROP_WEEK, M.OFFICER_DROP_PER = 10, 3
-- The Guild Master sends this many at once at most; one ledger entry holds ten, so more go out as several (3.00.16).
M.DROP_MAX, M.DROP_ENTRY = 50, 10
M.FEST_CRATE = { price = 75, fest = true,
    what = "Only while a festival runs. Rare or better only. Everyone gets three free." }
setmetatable(M.FEST_CRATE, { __index = function(_, k)
    if k == "name" then local w = M:FestArt(); return (w and w.name or "Festival") .. " crate" end
end })
setmetatable(M.CRATES, { __index = function(_, k) if k == 6 then return M.FEST_CRATE end end })

-- Rival wagers: two members stake Marks on who gains more Notoriety over seven days. The winner takes the pot
-- minus 10%. Each side reports its own Notoriety at the start and the end; a side that does not report forfeits.
M.STAKES = { [10] = true, [25] = true, [50] = true, [100] = true }
M.STAKE_LIST = { 10, 25, 50, 100 }
M.WAGER_CUT = 0.10
M.WAGER_ACCEPT_DAYS, M.WAGER_DAYS, M.WAGER_GRACE_DAYS = 3, 7, 12

-- Limited drops: one keepsake each week that is never on sale again. Add to the end of the list for later weeks.
M.LIMITED_PRICE = 600
M.LIMITED_PRICES = { limfrost = 500 }   -- a drop that is priced below the usual 600
M.PRICE_BY_ID = { sameth = 400 }         -- a keepsake priced below its rarity
M.LIMITED_W0 = 2972      -- the Marks week of the first one (the week of Dec 14, 2026)
-- A drop that stays longer than one week: how many weeks it holds the slot, and the exact moment it ends (Central midnight).
M.LIM_HOLD = { limfrost = { weeks = 3, endsAt = 1798783200 } }   -- Frostfire Locket: last day Thu Dec 31, 2026
M.LIMITED = {
    { "limfrost",  "Frostfire Locket",     "Interface\\Icons\\Spell_Frost_FrostNova",     "Cold on the outside, a little furnace inside." },
    { "limhour",   "Midnight Hourglass",   "Interface\\Icons\\INV_Misc_Pocketwatch_02",   "The last grain never falls until the bells ring." },
    { "limcon",    "Confetti Orb",         "Interface\\Icons\\INV_Misc_Orb_02",           "Shake it on New Year's Eve and nobody asks why." },
    { "limcomp",   "Snowbound Compass",    "Interface\\Icons\\INV_Misc_Spyglass_02",      "Points at wherever the guild is gathering." },
    { "limheart",  "Sweetheart Ledger",    "Interface\\Icons\\INV_Valentineschocolate02", "Every favour owed, written in pink ink." },
    { "limlamp",   "Lunar Lantern",        "Interface\\Icons\\INV_Misc_Orb_01",           "Lit by a wish, carried by the whole guild." },
    { "limbloom",  "Spring Blossom Crest", "Interface\\Icons\\INV_Misc_Flower_02",        "The first flower through the snow." },
    { "limegg",    "Golden Egg Charm",     "Interface\\Icons\\INV_Egg_01",                "Found, once, behind a very large barrel." },
    { "limkite",   "Dragonwing Kite",      "Interface\\Icons\\INV_Misc_Rune_02",          "Flew higher than the dragon it was named after." },
    { "limspark",  "Midsummer Spark",      "Interface\\Icons\\Spell_Fire_SelfDestruct",   "Still warm from the bonfire." },
    { "limsun",    "Sunstone Brooch",      "Interface\\Icons\\INV_Misc_Gem_Topaz_01",     "Catches the last light of summer." },
    { "limmoon",   "Harvest Moon Token",   "Interface\\Icons\\INV_Misc_Coin_16",          "Good for one drink and one tall tale." },
}
M.LIM_BY = {}
for i, r in ipairs(M.LIMITED) do M.LIM_BY[r[1]] = i end

-- The Season Pass: pay once a month, and Notoriety you gain that month unlocks five rewards.
M.PASS = { price = 250,
    -- `old` is an amount an earlier version paid for the same step: claims already in the ledger keep counting
    free = { { gain = 5, marks = 15, old = 10 }, { gain = 12, marks = 25, old = 15 }, { gain = 24, marks = 35, old = 20 }, { gain = 40, marks = 50, old = 25 }, { gain = 60, marks = 75, old = 30, opt = "ng" } },   -- the free track: no pass needed
    tiers = {
    { gain = 5, marks = 40, old = 25 }, { gain = 12, opt = "ti" }, { gain = 24, marks = 100, old = 60 }, { gain = 40, opt = "nc" }, { gain = 60, marks = 200, old = 100, keep = true, kb = "vwinter" } } }
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local MONTH_RGB = { { 0.65, 0.85, 1.00 }, { 1.00, 0.60, 0.78 }, { 0.50, 0.90, 0.50 }, { 0.95, 0.80, 0.95 }, { 0.80, 0.65, 1.00 }, { 1.00, 0.85, 0.35 },
    { 1.00, 0.45, 0.45 }, { 1.00, 0.65, 0.30 }, { 0.95, 0.75, 0.30 }, { 1.00, 0.55, 0.20 }, { 0.80, 0.60, 0.40 }, { 0.55, 0.85, 1.00 } }
M.SEASONS = {}
for i = 0, 12 do
    local y, m = 2026 + math.floor((11 + i) / 12), ((11 + i) % 12) + 1
    local mk = string.format("%d%02d", y, m)
    local winter = (mk == "202612")
    M.SEASONS[mk] = { key = mk, name = (winter and "Winter Veil" or MONTHS[m]) .. " Season", month = MONTHS[m], year = y,
        title = winter and "the Frostbitten" or ("the " .. MONTHS[m] .. " Outlaw"), rgb = MONTH_RGB[m],
        keepName = (winter and "Frostbitten Seal" or (MONTHS[m] .. " Season Seal")), keepId = "pass" .. mk }
end
M.CHEERS = { gg = "Good game!", thanks = "Thank you!", legend = "Absolute legend", carry = "Thanks for the carry", welcome = "Welcome aboard!", grats = "Congratulations!", bday = "Happy birthday!" }
M.CHEER_ORDER = { "gg", "thanks", "legend", "carry", "welcome", "grats", "bday" }
M.OCCASIONS = { bday = "Happy birthday!", anniv = "Happy anniversary!", grats = "Congratulations!", thanks = "Thank you!", cheer = "Hang in there!" }
M.OCC_ORDER = { "bday", "anniv", "grats", "thanks", "cheer" }

-- Style options you buy one at a time and then wear for free: slot key (= the flair key), label, price each, options.
-- Each option: id, name, and colours (one for most, top and bottom for backdrops).
M.OPT_SLOTS = {
    { key = "nc", label = "Name colour", price = 80, what = "Your name in this colour on your profile.", list = {
        { "crimson", "Crimson", { 0.95, 0.30, 0.30 } }, { "gold", "Gold", { 1.00, 0.82, 0.30 } }, { "emerald", "Emerald", { 0.30, 0.85, 0.50 } },
        { "azure", "Azure", { 0.35, 0.65, 1.00 } }, { "violet", "Violet", { 0.75, 0.50, 1.00 } }, { "rose", "Rose", { 1.00, 0.55, 0.75 } },
        { "ice", "Ice", { 0.70, 0.92, 1.00 } }, { "ember", "Ember", { 1.00, 0.55, 0.20 } },
        { "teal", "Teal", { 0.25, 0.88, 0.80 } }, { "silver", "Silver", { 0.84, 0.86, 0.92 } }, { "lime", "Lime", { 0.72, 0.96, 0.30 } }, { "orchid", "Orchid", { 0.88, 0.42, 0.92 } } } },
    { key = "ng", label = "Name glow", price = 120, what = "A soft glow behind your name.", list = {
        { "gold", "Gold", { 1.00, 0.80, 0.30 } }, { "frost", "Frost", { 0.55, 0.80, 1.00 } }, { "ember", "Ember", { 1.00, 0.45, 0.20 } },
        { "jade", "Jade", { 0.35, 0.90, 0.55 } }, { "violet", "Violet", { 0.70, 0.45, 1.00 } }, { "rose", "Rose", { 1.00, 0.50, 0.70 } },
        { "aurora", "Aurora", { 0.30, 0.95, 0.78 } }, { "blood", "Bloodmoon", { 0.90, 0.12, 0.22 } } } },
    { key = "ti", label = "Title", price = 60, what = "A title after your name.", list = {
        { "unlucky", "the Unlucky" }, { "lucky", "the Lucky" }, { "reliable", "the Reliable" }, { "late", "the Fashionably Late" },
        { "goblin", "the Loot Goblin" }, { "wipes", "the Wipe Collector" }, { "tank", "the Tank Whisperer" }, { "quiet", "the Quiet One" },
        { "bard", "the Bard" }, { "path", "the Pathfinder" }, { "owl", "the Night Owl" }, { "hunter", "the Bounty Hunter" },
        { "sleepy", "the Sleepy" }, { "snacks", "the Snack Bringer" }, { "weekend", "the Weekend Warrior" }, { "befuddled", "the Befuddled" }, { "cheery", "the Enthusiast" },
        { "regular", "the Dungeon Regular" }, { "stalwart", "the Stalwart" }, { "cheerful", "the Cheerful" }, { "wander", "the Wanderer" }, { "silver", "the Silver-Tongued" },
        { "safecracker", "the Safecracker" }, { "unbroken", "the Unbroken" }, { "shadow", "the Shadow Walker" }, { "blade", "the Gilded Blade" }, { "storm", "the Stormcaller" }, { "keeper", "the Secret Keeper" },
        { "legend", "the Legend" }, { "eternal", "the Eternal" }, { "dragon", "the Dragonbane" }, { "kingmaker", "the Kingmaker" }, { "undying", "the Undying" } } },
    { key = "bd", label = "Portrait backdrop", price = 150, what = "A scene behind your portrait.", list = {
        { "tavern", "Tavern", { { 0.40, 0.22, 0.08 }, { 0.12, 0.07, 0.03 } } }, { "harbor", "Harbor", { { 0.10, 0.38, 0.48 }, { 0.04, 0.12, 0.20 } } },
        { "snow", "Snowfall", { { 0.78, 0.88, 0.97 }, { 0.30, 0.40, 0.55 } } }, { "ember", "Embers", { { 0.62, 0.20, 0.05 }, { 0.20, 0.05, 0.02 } } },
        { "night", "Night Sky", { { 0.08, 0.08, 0.28 }, { 0.02, 0.02, 0.08 } } }, { "forest", "Forest", { { 0.16, 0.42, 0.20 }, { 0.04, 0.14, 0.07 } } },
        { "ruins", "Moonlit Ruins", { { 0.12, 0.18, 0.30 }, { 0.04, 0.06, 0.10 } } }, { "crystal", "Crystal Cavern", { { 0.35, 0.25, 0.65 }, { 0.08, 0.06, 0.20 } } },
        { "dunes", "Desert Dunes", { { 0.85, 0.50, 0.15 }, { 0.30, 0.15, 0.05 } } }, { "meadow", "Meadow", { { 0.30, 0.55, 0.25 }, { 0.10, 0.20, 0.10 } } } } },
    { key = "bn", label = "Profile banner", price = 100, what = "A coloured band across the top of your profile card.", list = {
        { "crimson", "Crimson", { 0.72, 0.12, 0.14 } }, { "navy", "Navy", { 0.12, 0.25, 0.55 } }, { "forest", "Forest", { 0.14, 0.45, 0.22 } },
        { "gold", "Gold", { 0.85, 0.65, 0.18 } }, { "violet", "Violet", { 0.45, 0.22, 0.70 } }, { "black", "Midnight", { 0.10, 0.10, 0.14 } },
        { "scales", "Dragonscale", { 0.80, 0.25, 0.10 } }, { "stars", "Starmap", { 0.10, 0.15, 0.40 } },
        { "rose", "Rose Flourish", { 0.90, 0.55, 0.60 } }, { "ice", "Frostwork", { 0.60, 0.80, 0.95 } } } },
    { key = "fa", label = "Frame animation", price = 200, what = "Makes your profile frame move. Needs a frame.", list = {
        { "shimmer", "Shimmer" }, { "glow", "Glow pulse" }, { "flicker", "Flicker" } } },
    { key = "sb", label = "Showcase backdrop", price = 150, what = "What stands behind your pedestals.", list = {
        { "oak", "Oak shelf", { { 0.38, 0.24, 0.10 }, { 0.16, 0.09, 0.04 } } }, { "velvet", "Velvet", { { 0.45, 0.08, 0.14 }, { 0.16, 0.03, 0.06 } } },
        { "frost", "Frosted glass", { { 0.55, 0.75, 0.90 }, { 0.20, 0.32, 0.45 } } }, { "stone", "Stone", { { 0.40, 0.40, 0.42 }, { 0.15, 0.15, 0.17 } } },
        { "midnight", "Midnight", { { 0.10, 0.10, 0.30 }, { 0.03, 0.03, 0.10 } } },
        { "library", "Library", { { 0.30, 0.18, 0.08 }, { 0.08, 0.05, 0.02 } } }, { "cavern", "Crystal Cave", { { 0.25, 0.15, 0.50 }, { 0.05, 0.03, 0.14 } } },
        { "forge", "Forge", { { 0.45, 0.15, 0.05 }, { 0.10, 0.04, 0.02 } } }, { "mossy", "Mossy Ruins", { { 0.15, 0.30, 0.12 }, { 0.04, 0.09, 0.04 } } },
        { "observ", "Observatory", { { 0.08, 0.12, 0.32 }, { 0.02, 0.03, 0.10 } } } } },
    { key = "ps", label = "Pedestal skin", price = 120, what = "The colour of your pedestals.", list = {
        { "silver", "Silver", { 0.80, 0.84, 0.92 } }, { "frost", "Frost", { 0.55, 0.80, 1.00 } }, { "ember", "Ember", { 1.00, 0.55, 0.35 } },
        { "jade", "Jade", { 0.45, 0.95, 0.60 } }, { "violet", "Violet", { 0.78, 0.55, 1.00 } },
        { "obsidian", "Obsidian", { 0.30, 0.28, 0.30 } }, { "gold", "Gold", { 0.95, 0.78, 0.30 } }, { "quartz", "Rose Quartz", { 0.95, 0.60, 0.65 } },
        { "bone", "Bone", { 0.92, 0.88, 0.75 } }, { "sapphire", "Sapphire", { 0.35, 0.55, 0.95 } } } },
    { key = "pg", label = "Pedestal glow", price = 100, what = "A coloured light under a pinned keepsake.", list = {
        { "gold", "Gold", { 1.00, 0.80, 0.30 } }, { "frost", "Frost", { 0.55, 0.80, 1.00 } }, { "ember", "Ember", { 1.00, 0.45, 0.20 } },
        { "jade", "Jade", { 0.35, 0.90, 0.55 } }, { "violet", "Violet", { 0.70, 0.45, 1.00 } } } },
    { key = "st", label = "Collection stand", price = 130, what = "A plate under your Showcase that shows how much you have collected.", list = {
        { "oak", "Oak", { 0.55, 0.36, 0.16 } }, { "bronze", "Bronze", { 0.80, 0.52, 0.25 } }, { "marble", "Marble", { 0.88, 0.88, 0.92 } },
        { "iron", "Iron", { 0.45, 0.45, 0.50 } }, { "silver", "Silver", { 0.85, 0.85, 0.90 } }, { "gilded", "Gilded", { 0.95, 0.78, 0.25 } },
        { "ebony", "Ebony", { 0.20, 0.18, 0.18 } }, { "jade", "Jade", { 0.30, 0.65, 0.30 } }, { "ice", "Ice", { 0.65, 0.85, 0.95 } },
        { "crimson", "Crimson", { 0.70, 0.12, 0.12 } } } },
    { key = "wr", label = "Keepsake wrapping", price = 80, what = "Your first pedestal shows a wrapped gift until a guildmate clicks it.", list = {
        { "red", "Red bow", { 0.95, 0.25, 0.25 } }, { "green", "Green bow", { 0.30, 0.80, 0.40 } }, { "blue", "Blue bow", { 0.35, 0.60, 1.00 } },
        { "gold", "Gold bow", { 0.95, 0.78, 0.30 } }, { "violet", "Violet bow", { 0.65, 0.40, 0.90 } } } },
    { key = "fo", label = "Name font", price = 90, what = "The lettering of your name on your profile card.", list = {
        { "morph", "Calligraphy", "Fonts\\MORPHEUS.TTF" }, { "skurri", "Gothic", "Fonts\\SKURRI.TTF" },
        { "plain", "Plain", "Fonts\\ARIALN.TTF" }, { "classic", "Classic", "Fonts\\FRIZQT__.TTF" },
        { "engraved", "Engraved", "Interface\\AddOns\\OutlawOS\\Media\\Fonts\\Cinzel-Bold.ttf" }, { "storybook", "Storybook", "Interface\\AddOns\\OutlawOS\\Media\\Fonts\\EBGaramond-SemiBold.ttf" },
        { "scribe", "Scribe", "Interface\\AddOns\\OutlawOS\\Media\\Fonts\\EBGaramond-MediumItalic.ttf" }, { "typewriter", "Typewriter", "Interface\\AddOns\\OutlawOS\\Media\\Fonts\\IBMPlexMono-Medium.ttf" } } },
    { key = "sn", label = "Profile sound", price = 60, what = "A short sound when a guildmate opens your profile card. They can turn it off with /outlawos marks sounds off.", list = {
        { "chime", "Chime", (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 878 }, { "fanfare", "Fanfare", (SOUNDKIT and SOUNDKIT.LEVELUP) or 888 },
        { "coins", "Coin purse", (SOUNDKIT and SOUNDKIT.IG_BACKPACK_COIN_SELECT) or 120 }, { "bell", "Market bell", (SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN) or 5274 } } },
    { key = "kb", label = "Collection backdrop", price = 80, what = "The picture behind your Keepsakes Collection, in place of the wooden shelves.", list = {
        { "hideout", "Outlaw Hideout" }, { "wanted", "Wanted Wall" },
        { "maproom", "War Room" }, { "cove", "Smuggler's Cove" },
        { "keep", "Moonlit Keep" }, { "archive", "Arcane Archive" },
        { "throne", "Outlaw Throne" }, { "sanctum", "Crystal Sanctum" },
        { "hall", "Hall of Legends" }, { "vwinter", "Winter Veil Great Hall" } } },
    { key = "sl", label = "Shelf lighting", price = 110, what = "A glow across your Showcase shelves.", list = {
        { "candle", "Candlelight", { 1.00, 0.72, 0.35 } }, { "moon", "Moonlight", { 0.60, 0.75, 1.00 } },
        { "lava", "Forge glow", { 1.00, 0.40, 0.15 } }, { "aurora", "Aurora", { 0.45, 1.00, 0.70 } } } },
    { key = "pf", label = "Portrait effect", price = 150, what = "Drifting snow, embers, petals and more around your portrait, on My Toon and on your Member Details card.", list = {
        { "snow", "Snowfall" }, { "embers", "Embers" }, { "feathers", "Feathers" }, { "blossoms", "Blossoms" }, { "leaves", "Falling leaves" }, { "fireflies", "Fireflies" },
        { "stars", "Sparkles" }, { "bubbles", "Bubbles" }, { "bats", "Bats" }, { "coins", "Gold coins" }, { "hearts", "Hearts" }, { "roses", "Rose petals" } } },
    { key = "nb", label = "Notoriety bar skin", price = 110, what = "Your Notoriety bar, dressed as flame, lightning, gold coins or ice.", list = {
        { "flame", "Flame" }, { "lightning", "Lightning" }, { "coin", "Gold coins" }, { "ice", "Ice" } } },
    { key = "en", label = "Card entrance", price = 200, what = "How your profile card arrives when someone opens it: a puff of smoke, a sparkle burst and more.", list = {
        { "smoke", "Puff of smoke" }, { "burst", "Sparkle burst" }, { "embers", "Ember rush" }, { "leaves", "Leaf swirl" } } },
    { key = "gb", label = "Gold-edged bio", price = 80, what = "A fine gold edge around the line under your name.", list = { { "gold", "Gold edge" } } },
    { key = "pt", label = "Parting gift", price = 200, what = "What you leave behind when your card closes.", list = {
        { "fireflies", "Fireflies drift off" }, { "smoke", "Puff of smoke" }, { "stars", "Sparkle trail" }, { "hearts", "Little hearts" } } },
    { key = "eg", label = "Card edge glow", price = 110, what = "A soft glow around your whole card. The pulsing ones cost 150.", list = {
        { "gold", "Gold" }, { "frost", "Frost" }, { "ember", "Ember" }, { "jade", "Jade" }, { "violet", "Violet" }, { "rose", "Rose" },
        { "pgold", "Gold, pulsing" }, { "pfrost", "Frost, pulsing" }, { "pember", "Ember, pulsing" }, { "pviolet", "Violet, pulsing" } } },
    { key = "sf", label = "Streak flame", price = 110, what = "A small flame by your name. It shows how many days in a row you have logged in.", list = {
        { "ember", "Ember" }, { "candle", "Candle" }, { "campfire", "Campfire" }, { "blaze", "Blaze" } } },
    { key = "cd", label = "Currently doing", price = 110, what = "Shows where you are right now on your card. Remove it any time to hide it.", list = { { "on", "Show my location" } } },
    { key = "wp", label = "Wanted poster", price = 200, what = "A joke WANTED poster pinned beside your card, with a bounty the Guild Master set for you.", list = {
        { "w1", "Wanted: 500g, for wiping on trash" }, { "w2", "Wanted: 1000g, for needing on everything" }, { "w3", "Wanted: 250g, for being AFK" },
        { "w4", "Wanted: 5000g, dead or alive" }, { "w5", "Wanted: 100g, for stealing the last bandage" }, { "w6", "Wanted: 750g, for pulling early" } } },
    { key = "ct", label = "Card texture", price = 80, what = "Leather, parchment, stone or velvet behind your card.", list = {
        { "leather", "Leather" }, { "parchment", "Parchment" }, { "stone", "Slate" }, { "velvet", "Velvet" } } },
    { key = "cm", label = "Card ambient music", price = 150, what = "A very quiet tune while your card is open. Off for anyone who has profile sounds turned off.", list = {
        { "tavern", "The Lute's Quiet Song" }, { "tavern2", "The Lute's Secret" }, { "harbour", "Moonlight on Still Water" }, { "forest", "Whispers of the Ancient Woods" },
        { "passage", "The Quiet Passage" }, { "night", "Celestial City" }, { "night2", "Celestial City II" } } },
    { key = "ns", label = "Name sparkle", price = 150, what = "A glint that passes over your name now and then.", list = {
        { "gold", "Gold" }, { "white", "Silver" }, { "rose", "Rose" }, { "ice", "Ice" } } },
    { key = "sh", label = "Secret handshake", price = 150, what = "Click your portrait on your card and a small gesture pops up.", list = {
        { "1", "Wave" }, { "2", "Hat tip" }, { "3", "Salute" }, { "4", "Bow" }, { "5", "Raise a mug" }, { "6", "Heart" } } },
    { key = "pb", label = "Page scene", price = 200, what = "A painted scene behind your My Toon page and your card.", list = {
        { "tavern", "Tavern" }, { "harbour", "Harbour" }, { "forest", "Forest" }, { "night", "Night rooftops" } } },
    { key = "mc", label = "Mascot", price = 200, what = "A small companion on your card that blinks, perks up when you hover and waves when clicked.", list = {
        { "cat", "Rogue cat" }, { "turtle", "Turtle" }, { "crow", "Crow" } } },
    { key = "ts", label = "Chat colour", price = 100, what = "The chat colour guildmates see on your shout-outs, cheers and login line.", list = {
        { "gold", "Gold", { 1.00, 0.82, 0.30 } }, { "frost", "Frost", { 0.55, 0.80, 1.00 } }, { "ember", "Ember", { 1.00, 0.45, 0.20 } }, { "violet", "Violet", { 0.75, 0.50, 1.00 } } } },
}
M.OPT_SLOT, M.OPT_BY = {}, {}
for _, sl in ipairs(M.OPT_SLOTS) do
    M.OPT_SLOT[sl.key] = sl
    for _, o in ipairs(sl.list) do M.OPT_BY[sl.key .. ":" .. o[1]] = { slot = sl.key, id = o[1], name = o[2], c = o[3] } end
end

-- Titles come in four rarities, each priced on its own. The first twelve are all common (60).
M.KB_RARITY = { hideout = "common", wanted = "common", maproom = "uncommon", cove = "uncommon", keep = "rare", archive = "rare", throne = "epic", sanctum = "epic",
    hall = "legendary", vwinter = "legendary" }
M.OPT_NOBUY = { ["kb:vwinter"] = true, ["ti:safecracker"] = true }   -- earned only: the last Premium tier of the Winter Veil pass
M.TITLE_PRICE = { common = 60, uncommon = 90, rare = 140, epic = 220 }
M.TITLE_RARITY = {}
for rar, ids in pairs({ uncommon = { "regular", "stalwart", "cheerful", "wander", "silver" }, rare = { "unbroken", "shadow", "blade", "storm", "keeper" },
    epic = { "legend", "eternal", "dragon", "kingmaker", "undying" } }) do
    for _, id in ipairs(ids) do M.TITLE_RARITY[id] = rar end
end
-- What one Style option costs in Marks (a slot has one price, except Titles, which are priced by rarity).
function M.OptPrice(key)
    local o = M.OPT_BY[key]; local sd = o and M.OPT_SLOT[o.slot]
    if not sd then return nil end
    if o.slot == "ti" then local r = M.TITLE_RARITY[o.id]; return M.TITLE_PRICE[r or "common"] or sd.price end
    if o.slot == "eg" and o.id:sub(1, 1) == "p" then return 150 end
    if o.slot == "kb" then return ({ common = 80, uncommon = 110, rare = 150, epic = 200, legendary = 500 })[M.KB_RARITY[o.id] or "common"] end
    return sd.price
end
for mk, sn in pairs(M.SEASONS) do
    M.OPT_BY["ti:s" .. mk] = { slot = "ti", id = "s" .. mk, name = sn.title }
    M.OPT_BY["nc:s" .. mk] = { slot = "nc", id = "s" .. mk, name = sn.month .. " colour", c = sn.rgb }
    M.OPT_BY["ng:s" .. mk] = { slot = "ng", id = "s" .. mk, name = sn.month .. " glow", c = sn.rgb }
end

----------------------------------------------------------------------
-- Collection sets, Shards, "new" ribbons, rarity colours, the 60-second undo
----------------------------------------------------------------------
M.SHARD_PCT = 0.20      -- every crate opened pays this share of its price in Shards
M.UNDO_SECS = 60        -- a Style item or frame bought (or picked with Shards) can be undone this long
M.NEW_UNTIL = 1801353600   -- 31 Jan 2027: the "NEW" ribbon on the 2.00.00 art
M.NEW = {}
for _, k in ipairs({ "frame:thorn", "frame:feather", "frame:sun", "frame:rune", "frame:crystal", "frame:timber", "frame:amber", "frame:dove",
    "bd:ruins", "bd:crystal", "bd:dunes", "bd:meadow", "bn:scales", "bn:stars", "bn:rose", "bn:ice",
    "sb:library", "sb:cavern", "sb:forge", "sb:mossy", "sb:observ", "ps:obsidian", "ps:gold", "ps:quartz", "ps:bone", "ps:sapphire",
    "st:iron", "st:silver", "st:gilded", "st:ebony", "st:jade", "st:ice", "st:crimson", "wr:gold", "wr:violet" }) do M.NEW[k] = true end
for _, sk in ipairs({ "pf", "nb", "en", "gb", "pt", "eg", "sf", "cd", "wp", "ct", "cm", "ns", "sh", "pb", "mc" }) do   -- 2.05.00 toon flair
    for _, o in ipairs(M.OPT_SLOT[sk].list) do M.NEW[sk .. ":" .. o[1]] = true end
end

-- Sets of six: own every piece and a title for the set unlocks. Keys are "slot:id", or "frame:id".
M.SETS = {
    { id = "frost",   name = "Frostbound",  title = "of the Frost",     items = { "frame:frost", "bd:snow", "bn:ice", "ps:frost", "st:ice", "sb:frost" } },
    { id = "ember",   name = "Emberforge",  title = "the Forgeborn",    items = { "frame:ember", "bd:ember", "bn:scales", "ps:ember", "st:crimson", "sb:forge" } },
    { id = "wood",    name = "Greenwood",   title = "the Greenwood",    items = { "frame:moss", "bd:forest", "bn:forest", "ps:jade", "st:jade", "sb:mossy" } },
    { id = "crystal", name = "Crystal Deep", title = "Deep Delver",     items = { "frame:crystal", "bd:crystal", "ps:sapphire", "sb:cavern", "wr:violet", "bn:violet" } },
    { id = "court",   name = "Golden Court", title = "the Gilded",      items = { "frame:gilded", "wr:gold", "ps:gold", "st:gilded", "bn:gold", "sb:library" } },
    { id = "watch",   name = "Night Watch",  title = "the Night Watch", items = { "frame:rune", "bd:ruins", "bn:black", "ps:obsidian", "st:ebony", "sb:observ" } },
}
M.SET_BY = {}
for _, st in ipairs(M.SETS) do
    M.SET_BY[st.id] = st
    M.OPT_BY["ti:set" .. st.id] = { slot = "ti", id = "set" .. st.id, name = st.title }
end

local function ownsKey(a, k)
    local kind, id = k:match("^(%a+):(.+)$")
    if kind == "frame" then return a.frames[id] ~= nil end
    return a.opts[k] ~= nil
end
-- Marks an owner's finished sets (and their titles) in a.sets and a.opts.
local function grantSets(a)
    for _, st in ipairs(M.SETS) do
        if not a.sets[st.id] then
            local all = true
            for _, k in ipairs(st.items) do if not ownsKey(a, k) then all = false; break end end
            if all then a.sets[st.id] = true; a.opts["ti:set" .. st.id] = 1; a.claims = a.claims + M.EARN.setBonus; a.setPay = (a.setPay or 0) + M.EARN.setBonus end
        end
    end
end
function M.KeyName(k)
    local kind, id = k:match("^(%a+):(.+)$")
    if kind == "frame" then local fr = M.FRAME_BY[id]; return (fr and fr[2] or id) .. " frame" end
    local o = M.OPT_BY[k]; return o and (o.name .. " (" .. M.OPT_SLOT[o.slot].label .. ")") or k
end
-- Rarity colour of a Style item or frame, the same ladder the crate reveal uses.
function M.KeyRarity(k)
    if k:match("^frame:") then return "rare" end
    local o = M.OPT_BY[k]; local sd = o and M.OPT_SLOT[o.slot]
    if not sd then return "common" end
    if o.slot == "ti" and not o.id:match("^set") then return M.TITLE_RARITY[o.id] or "common" end
    if o.slot == "kb" then return M.KB_RARITY[o.id] or "common" end
    return sd.price <= 100 and "uncommon" or (sd.price <= 150 and "rare" or "epic")
end
-- e: the purchase in the ledger, for what a crate paid when it was opened; without it, what one pays now.
function M:ShardsFor(tier, e)
    local cr = M.CRATES[tier or 0]
    if not cr then return 0 end
    local p = cr.price
    if e then
        local amt = tonumber(e.amt) or 0
        if amt == 0 then if (e.at or 0) < M.CRATE_NEW_FROM then p = M.CRATE_WAS[tier] end
        elseif amt ~= p and amt ~= self:DiscPrice(p) then p = M.CRATE_WAS[tier] end
    end
    return math.floor(p * M.SHARD_PCT)
end
-- What a Style item or frame costs in Shards (its Marks price), or nil when Shards cannot buy it.
function M:ShardCost(arg)
    local kind, id = tostring(arg or ""):match("^(%a+):(.+)$")
    if kind == "frame" then return M.FRAME_BY[id] and M.ITEMS.frame.price or nil end
    if kind == "opt" then
        local o = M.OPT_BY[id]; local sd = o and M.OPT_SLOT[o.slot]
        if sd and not M.OPT_OFF[o.slot] and not M.OPT_NOBUY[id] and not (o.slot == "ti" and id:match("^ti:set")) then return M.OptPrice(id) end
    end
    return nil
end

M.BADGES = { { 5000, "Gold Mark Collector", "gold" }, { 2000, "Silver Mark Collector", "silver" }, { 500, "Bronze Mark Collector", "bronze" } }

M.ITEM_ORDER = { "pin4", "pin5", "frame", "line", "tag", "wish", "boost", "swap", "rollup", "shout", "bounty" }

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function short(n) return type(n) == "string" and (n:match("^([^-]+)") or n) or nil end
local function low(n) local s = short(n); return s and s:lower() or nil end
local function me() return short(GuildOS.Compat and GuildOS.Compat.PlayerName and GuildOS.Compat.PlayerName() or UnitName("player")) end
local function E() return GuildOS.EKO end
local function now() return (GetServerTime and GetServerTime()) or time() end
local function wk(t) return math.floor(((t or now()) + 3 * DAY) / WEEK) end
local function dy(t) return math.floor((t or now()) / DAY) end
-- Which drop holds Marks week w: { id, price, week, first = its first week, last = its last week, endsAt = exact end or nil }.
function M:Limited(w, allWeek)      -- allWeek: whether the week has one, also after its last day
    w = w or wk()
    if w < M.LIMITED_W0 then return nil end
    local k, start = 1, M.LIMITED_W0
    while M.LIMITED[k] do
        local hold = M.LIM_HOLD[M.LIMITED[k][1]]
        local len = hold and hold.weeks or 1
        if w < start + len then
            local r = M.LIMITED[k]
            if hold and hold.endsAt and not allWeek and now() >= hold.endsAt then return nil end   -- past its last day
            return { id = r[1], price = M.LIMITED_PRICES[r[1]] or M.LIMITED_PRICE, week = w, first = start, last = start + len - 1, endsAt = hold and hold.endsAt }
        end
        start = start + len; k = k + 1
    end
end
-- The moment the current Limited drop goes away.
function M:LimitedEnds()
    local L = self:Limited()
    if not L then return self:RotationEnds() end
    return L.endsAt or self:RotationEnds(L.last)
end
local function clip(s, n) if type(s) ~= "string" then return nil end s = s:gsub("[|%c]", ""):gsub("^%s+", ""):gsub("%s+$", ""); if s == "" then return nil end return s:sub(1, n) end
local function int(v, lo, hi) v = tonumber(v); if not v then return nil end v = math.floor(v); if v < lo or v > hi then return nil end return v end
M.short, M.me = short, me

-- A whole alt family shares one balance, filed under the main's lower-case name.
function M:Fam(name)
    local s = short(name); if not s then return nil end
    local e = E()
    local main = e and e.MainOf and e:MainOf(s) or s
    return low(main) or s:lower()
end
function M:MyFam() return self:Fam(me()) end

-- The family a lower-case key belongs to now, by the alt links (Fam needs the name as the roster spells it).
function M:FamOfKey(key)
    for alt in pairs(GuildOS.db and GuildOS.db.altLinks or {}) do
        local s = short(alt)
        if s and low(s) == key then return self:Fam(s) end
    end
    return key
end

function M:Member(name)
    local Mt = GuildOS.Mentorship
    return Mt and Mt.Member and Mt:Member(name) or nil
end
function M:Proper(famKey)
    local m = self:Member(famKey)
    return (m and m.name) or (famKey and (famKey:gsub("^%l", string.upper))) or "?"
end

function M:DB()
    local e = E()
    local db = e and e.DB and e:DB()
    if not db then return nil end
    db.marks = type(db.marks) == "table" and db.marks or {}
    local d = db.marks
    d.led = type(d.led) == "table" and d.led or {}     -- [fam] = { [id] = entry }
    d.seen = type(d.seen) == "table" and d.seen or {}  -- what I have already told the player about
    return d
end

function M:Voids() local e = E(); local r = e and e.GetShared and e:GetShared("marksvoid"); return type(r) == "table" and r or {} end
function M:Paid() local e = E(); local r = e and e.GetShared and e:GetShared("marksvpaid"); return type(r) == "table" and r or {} end
function M:Grants() local e = E(); local r = e and e.GetShared and e:GetShared("marksgrant"); return type(r) == "table" and r or {} end

----------------------------------------------------------------------
-- The shop's rotating keepsakes
----------------------------------------------------------------------
local function eligible()
    local K = GuildOS.Keepsakes
    local out = {}
    for _, c in ipairs(K and K.CATALOG or {}) do
        if c.shop and M.KEEP_PRICE[c.rarity] then out[#out + 1] = c end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

-- A small seeded generator (every client gets the same shelf). Products stay under 2^53, so the maths is exact.
local function lcg(seed)
    local x = (seed * 2654435761) % 2147483647
    if x < 1 then x = 1 end
    local function step() x = (x * 48271) % 2147483647; return x end
    step(); step(); step()
    return function(n) return (math.floor(step() / 2147483647 * n) % n) + 1 end
end

-- The keepsakes on sale in week w: { { id, price }, ... }, the same on every client.
function M:Rotation(w, again, legacy)
    w = w or wk()
    if again == true then again = 1 end
    if again == 0 then again = nil end
    self._rot = self._rot or {}
    if not legacy then return self:Shelf(w, again) end
    local ck = again and (w .. "r" .. again) or w
    local cached = self._rot[ck]
    if cached and cached.n == #((GuildOS.Keepsakes or {}).CATALOG or {}) then return cached.list end
    local rnd = lcg(again and (w * 31 + 17 + (again - 1) * 7919) or w)
    local by = { common = {}, uncommon = {}, rare = {}, epic = {} }
    for _, c in ipairs(eligible()) do by[c.rarity][#by[c.rarity] + 1] = c end
    local list, taken = {}, {}
    local function pick(bucket, n)
        local pool = {}
        for _, c in ipairs(by[bucket]) do if not taken[c.id] then pool[#pool + 1] = c end end
        for _ = 1, n do
            if #pool == 0 then break end
            local i = rnd(#pool)
            local c = table.remove(pool, i)
            taken[c.id] = true
            list[#list + 1] = { id = c.id, price = M.KEEP_PRICE[c.rarity] }
        end
    end
    pick("epic", 1); pick("rare", 2); pick("uncommon", 2); pick("common", 1)
    self._rot[ck] = { n = #((GuildOS.Keepsakes or {}).CATALOG or {}), list = list }
    return list
end
-- The weekly shelf as people see it now: 3 keepsakes and 3 Style items from Marks week 2973 (Mon 21 Dec 2026), each on sale.
-- Earlier weeks keep the old 4 + 2 shelf, so what was bought from them still checks out. Same on every client.
M.SHELF3_WEEK = 2973
-- (The old keepsake-only shelf above stays as "legacy" so earlier purchases still count.)
-- From Marks week 2974 (3.11.00) the six are: one to three pet things, at most two keepsakes (the limited drop counts as one,
-- and it is a seventh card), and Style items for the rest. Week 2974 had already begun: there one pet thing took a keepsake's
-- place and nothing else moved. Never change this list: what was bought on sale is checked
-- against it. For new pieces, add a second list with the week it starts.
M.PETSALE_WEEK, M.KEEP_MAX = 2974, 2
M.PETSALE = "a:bubble a:ember a:feather a:flame a:goldleaf a:heart a:mist a:petal a:redleaf a:snow a:sparkle a:star d:banner d:books d:candles d:chest d:cushion d:fire d:gold d:owl " ..
    "d:rack d:tomb e:dash e:drop e:smoke e:stars e:storm f:bandana f:masque f:monocle f:patch f:shades f:specs g:canyon g:clearing g:deck g:forge g:grave g:hideout g:snow " ..
    "g:vault h:chef h:crown h:flowers h:halo h:knight h:outlaw h:party h:pirate h:pumpkin h:top h:winter h:wizard r:bronze r:gold r:iron r:royal r:silver r:wood v:bow v:leap " ..
    "v:moonwalk v:spin"
M.PETSALE_ITEMS = { "herbs", "tonic", "vial", "drum", "ember", "feast" }      -- battle items: those of 25 Marks and up
M.PETSALE_COUNT = { 45, 35, 20 }      -- out of 100: one, two, three
-- plain: the six without the pet things, as an older OutlawOS still shows them. What was bought from those counts as well.
function M:PetSale(w, seed0)
    local Pt = GuildOS.Pets
    if not (Pt and Pt.WEAR_BY and Pt.ITEM_BY) then return nil end
    local rnd, out, keys = lcg(seed0 + 4242), {}, {}
    for k in M.PETSALE:gmatch("%S+") do keys[#keys + 1] = k end
    local r100, n = rnd(100), 1
    if r100 > M.PETSALE_COUNT[1] then n = 2 end
    if r100 > M.PETSALE_COUNT[1] + M.PETSALE_COUNT[2] then n = 3 end
    if w == M.PETSALE_WEEK then n = 1 end
    local battle = false
    for _ = 1, n do
        local id, full
        if not battle and rnd(100) <= 30 then
            battle = true
            local k = M.PETSALE_ITEMS[rnd(#M.PETSALE_ITEMS)]
            id, full = "item:" .. k, Pt.ITEM_BY[k] and Pt.ITEM_BY[k].price
        else
            id = table.remove(keys, rnd(#keys))
            full = Pt.WEAR_BY[id] and Pt.WEAR_BY[id].price
        end
        local pct = M.SalePct(rnd(100))
        if full then out[#out + 1] = { id = id, pet = true, price = M.SalePrice(full, pct), was = full, pct = pct } end
    end
    return out
end
function M:Shelf(w, again, plain)
    self._shelf = self._shelf or {}
    local ck = w .. (plain and "p" or "s") .. tostring(again or 0)
    local nK = #((GuildOS.Keepsakes or {}).CATALOG or {})
    local cached = self._shelf[ck]
    if cached and cached.n == nK then return cached.list end
    local seed0 = (again and (w * 31 + 17 + (again - 1) * 7919) or w) + 1000003
    local rnd, prnd = lcg(seed0), lcg(seed0 + 777)
    local by = { common = {}, uncommon = {}, rare = {}, epic = {} }
    for _, c in ipairs(eligible()) do by[c.rarity][#by[c.rarity] + 1] = c end
    local list, taken = {}, {}
    local function pick(bucket, n)
        local pool = {}
        for _, c in ipairs(by[bucket]) do if not taken[c.id] then pool[#pool + 1] = c end end
        for _ = 1, n do
            if #pool == 0 then break end
            local c = table.remove(pool, rnd(#pool))
            taken[c.id] = true
            local full = M.PRICE_BY_ID[c.id] or M.KEEP_PRICE[c.rarity]
            local pct = M.SalePct(prnd(100))
            list[#list + 1] = { id = c.id, price = M.SalePrice(full, pct), was = full, pct = pct }
        end
    end
    local three = w >= M.SHELF3_WEEK
    pick("epic", 1); pick("rare", 1); pick("uncommon", 1); if not three then pick("common", 1) end
    local slots = {}
    for _, sl in ipairs(M.OPT_SLOTS) do if not M.OPT_OFF[sl.key] then slots[#slots + 1] = sl end end
    local used = {}
    local function style()
        local pool = {}
        for _, sl in ipairs(slots) do if not used[sl.key] then pool[#pool + 1] = sl end end
        if #pool == 0 then return nil end
        local sl = pool[rnd(#pool)]
        used[sl.key] = true
        local bl = {}
        for _, oo in ipairs(sl.list) do if not M.OPT_NOBUY[sl.key .. ":" .. oo[1]] then bl[#bl + 1] = oo end end
        local o = bl[rnd(#bl)]
        local pct = M.SalePct(prnd(100))
        local op = M.OptPrice(sl.key .. ":" .. o[1]) or sl.price
        return { id = sl.key .. ":" .. o[1], opt = true, price = M.SalePrice(op, pct), was = op, pct = pct }
    end
    for _ = 1, (three and 3 or 2) do
        local r = style(); if not r then break end
        list[#list + 1] = r
    end
    if w >= M.PETSALE_WEEK and not plain then
        local ps = self:PetSale(w, seed0)
        if not ps then return list end      -- the pets are not loaded yet: do not remember it
        local keeps, styles, mix = {}, {}, lcg(seed0 + 8080)
        for _, r in ipairs(list) do local t = r.opt and styles or keeps; t[#t + 1] = r end
        local most = w > M.PETSALE_WEEK and self:Limited(w, true) and M.KEEP_MAX - 1 or M.KEEP_MAX
        while #keeps > most do table.remove(keeps, mix(#keeps)) end
        local want = 6 - most - #ps
        while #styles < want do local r = style(); if not r then break end styles[#styles + 1] = r end
        while #styles > want do table.remove(styles) end
        list = {}
        for _, t in ipairs({ keeps, styles, ps }) do for _, r in ipairs(t) do list[#list + 1] = r end end
    end
    self._shelf[ck] = { n = nK, list = list }
    return list
end
-- The shop's list for me: the second roll of the week if I bought one.
function M:MyRotation()
    local a = self:Calc().fam[self:MyFam() or ""]
    local n = a and a.reroll and a.reroll[wk()]
    if n then return self:Shelf(wk(), n == true and 1 or n) end
    return self:Shelf(wk())
end
function M:RotationEnds(w) return ((w or wk()) + 1) * WEEK - 3 * DAY end
local function inRotation(id, price, at, a)
    local w = wk(at)
    local function hit(list)
        for _, r in ipairs(list) do if r.id == id and (r.price == price or (r.was and r.was == price) or (r.was and M.SalePrice(r.was) == price) or (r.opt and M.DuoPrice(r.price) == price)) then return true end end
    end
    for _, ww in ipairs({ w, w - 1 }) do
        if hit(M:Rotation(ww, nil, true)) or hit(M:Shelf(ww)) or hit(M:Shelf(ww, nil, true)) then return true end
        local n = a and a.reroll and a.reroll[ww]
        if n then
            for k = 1, (n == true and 1 or n) do
                if hit(M:Rotation(ww, k, true)) or hit(M:Shelf(ww, k)) or hit(M:Shelf(ww, k, true)) then return true end
            end
        end
        local L = M:Limited(ww)
        if L and L.id == id and (L.price == price or price == M.LIMITED_PRICE) then return true end
    end
    return false
end

-- A pet thing at the sale price: exactly what a shelf of this week or the last showed, nothing looser.
local function petSale(id, price, at, a)
    local w = wk(at)
    for _, ww in ipairs({ w, w - 1 }) do
        local n = a and a.reroll and a.reroll[ww]
        for k = 0, (n == true and 1 or n or 0) do
            for _, r in ipairs(M:Shelf(ww, k > 0 and k or nil)) do if r.pet and r.id == id and r.price == price then return true end end
        end
    end
    return false
end

----------------------------------------------------------------------
-- Entries
----------------------------------------------------------------------
local KINDS = { gamble = true, wager = true, waccept = true, wsnap = true, buy = true, gift = true, claim = true, shout = true, bounty = true, bclaim = true, poolnew = true, set = true, wish = true, swap = true, cheer = true, kgift = true, pooldel = true, wcancel = true, cgift = true, cdrop = true, undo = true, chroll = true }
local FXMAX = { kb = 12, fo = 12, sn = 12, sl = 12, frame = 24, line = 40, tag = 8, nc = 12, ng = 12, ti = 12, bd = 12, bn = 12, fa = 12, sb = 12, ps = 12, pg = 12, st = 12, wr = 12, ts = 12, pf = 12, nb = 12, en = 12, gb = 12, pt = 12, eg = 12, sf = 12, cd = 12, wp = 12, ct = 12, cm = 12, ns = 12, sh = 12, pb = 12, mc = 12, tc = 20, cp = 40, ll = 60, np = 2 }

-- A clean copy of an entry from the wire or the saved data, or nil.
local function clean(e)
    if type(e) ~= "table" then return nil end
    local id, at, k = int(e.id, 1, 1000000), tonumber(e.at), e.k
    if not (id and at and type(k) == "string" and KINDS[k]) then return nil end
    local t = now()
    if at < t - 400 * DAY or at > t + ((k == "cdrop") and 60 * DAY or DAY) then return nil end   -- only a crate drop can be dated ahead (scheduled)
    local o = { id = id, at = math.floor(at), k = k, amt = int(e.amt, 0, 5000) or 0 }
    if e.tf == true or e.tf == 1 then o.tf = true end
    o.it, o.arg = clip(e.it, 24), clip(e.arg, 40)
    o.to, o.note, o.pool = clip(e.to, 24), clip(e.note, M.NOTE_MAX), clip(e.pool, 40)
    o.c, o.dg, o.text, o.b = clip(e.c, 48), clip(e.dg, 40), clip(e.text, 60), clip(e.b, 48)
    o.pid, o.fr, o.from, o.sw = clip(e.pid, 40), clip(e.fr, 24), clip(e.from, 24), clip(e.sw, 24)
    o.tgt = int(e.tgt, 1, 5000)
    if e.al then o.al = true end
    if e.gm then o.gm = true end
    if type(e.list) == "table" then
        o.list = {}
        for i = 1, 5 do local s = clip(e.list[i], 24); if s then o.list[#o.list + 1] = s end end
    end
    if type(e.fx) == "table" then
        o.fx = {}
        for key, n in pairs(FXMAX) do local s = clip(e.fx[key], n); if s then o.fx[key] = s end end
    end
    return o
end

----------------------------------------------------------------------
-- Working everything out: the same answer on every client
----------------------------------------------------------------------
-- A crate that was opened on the phone (3.17.00): the app's server drew the prize and showed it there, so the entry carries it, with
-- the time it was opened: b = "app:<time>:<prize>", and for a Pet Crate text = "app/<time>/<pet>/<treats>/<dye>/<look>/<more>".
-- Older versions keep both fields and count the same Marks; they only draw a prize of their own for it.
local SEAL_MAX = 60 * DAY
local function sealTime(t, at) t = tonumber(t); return t and t <= at + 600 and t >= at - SEAL_MAX and t or nil end
function M.CrateSeal(e, tier)
    local t, prize = tostring(e.b or ""):match("^app:(%d+):(%a+:%w+:?%w*)$")
    t = sealTime(t, e.at)
    if not t then return nil end
    local kind, p1, p2 = prize:match("^(%a+):(%w+):?(%w*)$")
    local there = kind == "shards" and M.DUPE_SHARDS[p1] or kind == "opt" and M.OPT_BY[p1 .. ":" .. p2] and not M.OPT_NOBUY[p1 .. ":" .. p2]
        or kind == "frame" and M.FRAME_BY[p1] or kind == "keep" and M.SHOP_KEEP_BY[p1]
    if not there then return { at = t } end
    local rar = kind == "keep" and M.SHOP_KEEP_BY[p1][3] or M:PrizeRarity(prize)
    if (M.OddsFor(tier, t)[rar] or 0) <= 0 then return { at = t } end
    return { at = t, prize = prize, rar = rar, kind = kind, key = kind == "opt" and p1 .. ":" .. p2 or p1 }
end
function M.PetSeal(e)
    local Pt = GuildOS.Pets
    local t, pet, tr, dye, look, more = tostring(e.text or ""):match("^app/(%d+)/(%l*)/(%d+)/(%l*)/([%l:]*)/([01])$")
    t = sealTime(t, e.at)
    if not (Pt and t) or #tr ~= #Pt.TREATS then return nil end
    local treats = {}
    for i, k in ipairs(Pt.TREATS) do for _ = 1, math.min(6, tonumber(tr:sub(i, i))) do if #treats < 9 then treats[#treats + 1] = k end end end
    local ok = false
    for _, k in ipairs(Pt.CRATE_PETS) do ok = ok or k == pet end
    return { at = t, pet = ok and pet or nil, treats = treats, dye = Pt.WEAR_BY["c:" .. dye] and dye or nil, look = Pt.WEAR_BY[look] and look or nil, more = more == "1" }
end

local function mentorGrads(fam)
    local Mt = GuildOS.Mentorship
    if not (Mt and Mt.DB and Mt.MainOf and Mt.key) then return 0 end
    local ok, n = pcall(function()
        local d, c = Mt:DB(), 0
        for _, p in pairs(d and d.pairs or {}) do
            if p.st == "graduated" and p.mentor and low(Mt:MainOf(p.mentor)) == fam then c = c + 1 end
        end
        return c
    end)
    return ok and n or 0
end

local function notoriety(fam)
    local e = E()
    if not (e and e.Notoriety) then return 0 end
    local m = M:Member(fam)
    local ok, score = pcall(e.Notoriety, e, (m and m.name) or fam, (m and m.level) or 0)
    return ok and tonumber(score) or 0
end

local function sortedEntries(map)
    local list = {}
    for _, e in pairs(map) do list[#list + 1] = e end
    table.sort(list, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.id < b.id end)
    return list
end

local function blank()
    return { spent = 0, gifts = 0, bonus = 0, claims = 0, owned = {}, keep = {}, slots = 0, wishSlots = 0, boost = 0, fx = {}, wish = {},
        hasLine = false, hasTag = false, frames = {}, boughtItems = {}, allowUsed = {}, paidUsed = {}, shoutUsed = {}, bountyUsed = {}, evUsed = {},
        history = {}, given = 0, wishAt = 0, incoming = {}, grantList = {},
        opts = {}, reroll = {}, rollUp = 0, pity = 0, crateWk = {}, bundleUsed = {}, cheersIn = {}, cheerDay = {}, cheerTo = {}, gotKeep = {}, crates = {}, pass = {}, passGot = {}, passUnlock = {}, wagerWeek = {}, shards = 0, shardSpent = 0, sets = {}, earned = {}, earnWk = {}, gLost = {}, spinAt = 0, spinN = 0, spinWon = 0, backAt = 0, cheerPay = {}, cheerEarn = 0, setPay = 0, xTok = 0, xUsed = 0, xBuyDay = {}, gWon500 = 0, gLost500 = 0 }
end

-- Ledgers left under a character that has since become an alt: { [its key] = the main's key }. A family is filed under its
-- main, so when the main changes the new one starts an empty ledger and everything bought before stays behind (3.00.10).
-- Often it is only a copy: the player's own client had the right main all along and sent the same entries under both. A
-- ledger whose every entry the main has too is left out; the second table names those that share some of them.
local function sameEntry(x, e) return x and x.at == e.at and x.k == e.k and x.arg == e.arg or false end
function M:OldLedgers()
    local d, out, some = self:DB(), {}, {}
    local led, links = d and d.led, GuildOS.db and GuildOS.db.altLinks
    if not led or type(links) ~= "table" then return out, some end
    for alt in pairs(links) do
        local s = short(alt)
        local f = s and low(s)
        if f and led[f] then
            local main = self:Fam(s)
            if main and main ~= f then
                local there, alone, both = led[main] or {}, false, false
                for id, e in pairs(led[f]) do if sameEntry(there[id], e) then both = true else alone = true end end
                if alone then out[f] = main; some[f] = both or nil end
            end
        end
    end
    return out, some
end
-- What one account owns, added to another. Nothing the other one has changes, and nobody's Marks go down: Marks left over
-- come along, a debt does not (the Notoriety that paid it counts for the new main already).
local FOLD_SETS = { "boughtItems", "frames", "opts", "keep", "gotKeep", "pass", "passGot", "passUnlock", "earned", "xBuyDay", "cinUsed", "wear", "petFree", "petGot", "bbc" }
local FOLD_SUMS = { "boost", "xTok", "xUsed", "shards", "shardSpent" }
local function fold(from, to, shared)   -- `shared`: some of it is counted there already, so only what is owned comes along
    local left = from.claims + from.gifts + from.bonus + (from.granted or 0) - from.spent
    if from.c_welcome1 and to.c_welcome1 then left = left - M.WELCOME.amt end
    for _, k in ipairs(FOLD_SETS) do
        if from[k] then
            local t = to[k] or {}
            to[k] = t
            for id, v in pairs(from[k]) do if rawget(t, id) == nil then t[id] = v end end
        end
    end
    to.slots = (to.boughtItems.pin4 and 1 or 0) + (to.boughtItems.pin5 and 1 or 0)
    if shared then return end
    if left > 0 then to.bonus = to.bonus + left end
    for _, k in ipairs(FOLD_SUMS) do to[k] = (to[k] or 0) + (from[k] or 0) end
    for k, v in pairs(from) do if type(k) == "string" and k:sub(1, 2) == "c_" then to[k] = to[k] or v end end
    to.wishSlots, to.rollUp = math.max(to.wishSlots, from.wishSlots), math.max(to.rollUp, from.rollUp)
    for _, k in ipairs({ "crates", "vouchers" }) do
        if from[k] and #from[k] > 0 then
            local l = {}
            for _, x in ipairs(from[k]) do l[#l + 1] = x end
            for _, x in ipairs(to[k] or {}) do l[#l + 1] = x end
            table.sort(l, function(x, y) return x.at < y.at end)
            to[k] = l
        end
    end
    if from.petc then
        local t = to.petc or { got = {}, miss = 0, treats = {}, n = 0 }
        to.petc = t
        for id, at in pairs(from.petc.got) do t.got[id] = t.got[id] or at end
        for id, n in pairs(from.petc.treats) do t.treats[id] = (t.treats[id] or 0) + n end
        t.n = t.n + from.petc.n
    end
end

-- Everything derived from every ledger. Rebuilt when something changed (at most once a second).
-- 2.12.07: worked out at once only when there is nothing to show yet or this player just did something. Everything else (a
-- guildmate's entries, figures a minute and a half old) is worked out in the background, a few milliseconds a frame,
-- and the last figures stand until it is done. Long ledgers would otherwise stop the game for a moment each time.
M.SLICE_MS = 3
local POOL_KINDS = { "opts", "frames", "keep" }
function M:Calc()
    if self._calc and not self._dirty then
        if now() - (self._calcAt or 0) >= 90 and not self._job then self:Rebuild() end
        return self._calc
    end
    self._job = nil   -- a background pass is overtaken by this one
    local t0 = now()
    local A = self:_Build()
    self._calc, self._calcAt, self._dirty = A, t0, false
    self:_RebuildDone()
    return A
end

function M:_RebuildDone()
    local cbs = self._jobCbs
    self._jobCbs = nil
    if not cbs then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() for _, cb in ipairs(cbs) do pcall(cb) end end)
    else for _, cb in ipairs(cbs) do pcall(cb) end end
end

-- `cb` once the figures are up to date: at once when they are, else after a background pass. For the checks on a timer, which
-- would otherwise stop the game for the whole of a direct pass.
function M:WhenReady(cb)
    if self._calc and not self._dirty then return cb() end
    self:Rebuild(cb)
end

-- Works the figures out again in the background; `cb` runs once figures that include everything held right now stand.
function M:Rebuild(cb)
    if cb then
        self._jobCbs = self._jobCbs or {}
        self._jobCbs[#self._jobCbs + 1] = cb
    end
    if self._job then self._job.again = self._job.again or cb ~= nil; return end
    if not (C_Timer and C_Timer.After) then self:Dirty(); self:Calc(); return end
    local job = { rev = self._rev or 0, at = now() }
    self._job = job
    local co = coroutine.create(function() return self:_Build(true) end)
    local function step()
        if self._job ~= job then return end
        local ok, A = coroutine.resume(co)
        if not ok then
            self._job = nil
            if GuildOS.Logger and GuildOS.Logger.Warn then GuildOS.Logger.Warn("Marks: " .. tostring(A)) end
            self:Dirty()   -- the next look works it out the direct way
            self:_RebuildDone()
            return
        end
        if coroutine.status(co) ~= "dead" then C_Timer.After(0, step) return end
        self._job = nil
        self._calc, self._calcAt, self._bal = A, job.at, nil
        if (self._rev or 0) == job.rev then self._dirty = false end   -- else this player did something meanwhile
        if job.again then self:Rebuild() else self:_RebuildDone() end
    end
    C_Timer.After(0, step)
end

-- `sliced`: called from a coroutine, which rests whenever SLICE_MS have gone.
function M:_Build(sliced)
    local d = self:DB()
    local clock = sliced and debugprofilestop or nil
    local since = clock and clock() or 0
    local function rest()
        if clock and clock() - since >= M.SLICE_MS then
            coroutine.yield()
            since = clock()
        end
    end
    -- the families as they stand now: a new one can appear while this rests
    local fams = {}
    for f, map in pairs(d and d.led or {}) do fams[#fams + 1] = { f, map } end
    self:PoolCheck()
    local A = { fam = {}, pools = {}, bounties = {}, feed = {}, vraw = {}, vouchers = {} }
    local voids = self:Voids()
    local function get(f) local a = A.fam[f]; if not a then a = blank(); A.fam[f] = a end return a end
    local t0 = now()
    local famCache = {}
    local function famOf(name) local s = low(name); if not s then return nil end if famCache[s] == nil then famCache[s] = M:Fam(s) or false end return famCache[s] or nil end

    -- ledgers from before a change of main are read first, on their own (a crate's prize depends on what the account owned then)
    local olds, some = self:OldLedgers()
    local prior = {}
    A.olds = olds
    if next(olds) then
        local first, rest2 = {}, {}
        for _, fm in ipairs(fams) do local t = olds[fm[1]] and first or rest2; t[#t + 1] = fm end
        for _, fm in ipairs(rest2) do first[#first + 1] = fm end
        fams = first
        for f in pairs(olds) do prior[olds[f]] = prior[olds[f]] or {} end
    end

    -- who is an officer / the Guildmaster, by the guild roster (looked up only when a gift needs it)
    local staffS, gmS
    local function staffSets()
        if staffS then return staffS, gmS end
        staffS, gmS = {}, {}
        local ok, RS = pcall(function() return GuildOS.RosterSnapshot and GuildOS:RosterSnapshot() end)
        if ok and type(RS) == "table" and RS.rows then
            local mx = (GuildOS.db and GuildOS.db.settings and GuildOS.db.settings.officerMaxRank) or 1
            local best = {}
            for i = 1, (RS.n or #RS.rows) do
                local row = RS.rows[i]
                local fm = row and row.name and row.rankIndex and famOf(row.name)
                if fm and (best[fm] == nil or row.rankIndex < best[fm]) then best[fm] = row.rankIndex end
            end
            for fm, r in pairs(best) do if r <= mx then staffS[fm] = true end; if r == 0 then gmS[fm] = true end end
        end
        return staffS, gmS
    end
    A.staffSets = staffSets
    A.cin, A.pgifts, A.pmeta, A.pdel, A.wcan, A.drops, A.pending = {}, {}, {}, {}, {}, {}, {}
    A.cdropUse, A.cdropOk, A.petDrops = {}, {}, {}

    -- a Style item or frame bought (or taken with Shards) can be undone for a minute: the undo entry names the purchase,
    -- and the purchase is then read as if it had never been made
    A.undone = {}
    -- each family's entries in time order, sorted once for the four passes below (2.12.06)
    local sortedOf = {}
    local function sorted(f, map)
        local l = sortedOf[f]
        if not l then l = sortedEntries(map); sortedOf[f] = l end
        return l
    end
    for _, fm in ipairs(fams) do
        local f, map = fm[1], fm[2]
        rest()
        for _, e in pairs(map) do
            if e.k == "undo" and not voids[f .. ":" .. e.id] then
                local tid = tonumber(e.arg)
                local tg = tid and map[tid]
                if tg and tg.k == "buy" and (tg.it == "opt" or tg.it == "frame" or tg.it == "spick") and e.at >= tg.at and e.at - tg.at <= M.UNDO_SECS then
                    A.undone[f .. ":" .. tid] = true
                end
            end
        end
    end

    -- gifted crates land first, so the person they are for can open them whatever order the families are read in
    for _, fm in ipairs(fams) do
        local f, map = fm[1], fm[2]
        rest()
        for _, e in ipairs(sorted(f, map)) do
            if e.k == "cgift" and not voids[f .. ":" .. e.id] then
                local tier = tonumber(e.arg)
                local cr, rf = tier and M.CRATES[tier], famOf(e.to)
                if cr and rf and rf ~= f and M.CratePriceOk(tier, cr, e.amt, e.at) and (tier ~= 6 or M:FestAt(e.at)) then
                    local box = A.cin[rf]; if not box then box = {}; A.cin[rf] = box end
                    box[f .. ":" .. e.id] = { key = f .. ":" .. e.id, from = f, tier = tier, at = e.at, note = e.note }
                end
            end
        end
    end

    -- Guildmaster crate drops: free crates for everyone ("*") or one member. Only the Guildmaster's entries count (by the
    -- guild roster), so nobody else can write one. Each crate in the entry is its own key.
    for _, fm in ipairs(fams) do
        local f, map = fm[1], fm[2]
        rest()
        for _, e in ipairs(sorted(f, map)) do
            if e.k == "cdrop" and not voids[f .. ":" .. e.id] then
                local S, G = staffSets()
                local rf = G[f] and ((e.to == "*") and "*" or famOf(e.to))
                local nOff
                if not rf and S[f] and e.to ~= "*" and not e.sched then
                    -- an officer's gift: one member, now, and inside the weekly allowance
                    local fm = famOf(e.to)
                    if fm and fm ~= f and e.at <= t0 then
                        local uk = f .. ":" .. wk(e.at)
                        local u = A.cdropUse[uk] or { total = 0, to = {} }
                        A.cdropUse[uk] = u
                        local want = math.min(#tostring(e.arg or ""), 10)
                        nOff = math.min(want, M.OFFICER_DROP_WEEK - u.total, M.OFFICER_DROP_PER - (u.to[fm] or 0))
                        if nOff > 0 then u.total = u.total + nOff; u.to[fm] = (u.to[fm] or 0) + nOff; rf = fm; A.cdropOk[f .. ":" .. e.id] = true else nOff = nil end
                    end
                end
                if rf and e.at > t0 then
                    A.pending[#A.pending + 1] = { fam = f, id = e.id, at = e.at, to = e.to, arg = e.arg, note = e.note }
                elseif rf then
                    local list = tostring(e.arg or "")
                    for i = 1, math.min(#list, nOff or 10) do
                        local tier = tonumber(list:sub(i, i))
                        if tier == M.PET_TIER then
                            local key = "drop:" .. f .. ":" .. e.id .. ":" .. i
                            A.petDrops[key] = { key = key, from = f, tier = tier, pet = true, at = e.at, note = e.note, to = rf }
                        elseif tier and M.CRATES[tier] then
                            local key = "drop:" .. f .. ":" .. e.id .. ":" .. i
                            A.drops[key] = { key = key, from = f, tier = tier, at = e.at, note = e.note, to = rf }
                        end
                    end
                end
            end
        end
    end

    -- wrapped Style gifts land first, so every client agrees whatever order the families are read in
    local LOOSE = { reroll = setmetatable({}, { __index = function() return M.ROLL_BASE + M.ROLL_UP_MAX end }) }
    for _, fm in ipairs(fams) do
        local f, map = fm[1], fm[2]
        rest()
        for _, e in ipairs(sorted(f, map)) do
            if e.k == "kgift" and not voids[f .. ":" .. e.id] and (e.arg or ""):find(":", 1, true) then
                local rf = famOf(e.to)
                if rf and rf ~= f and M.OPT_BY[e.arg] and e.amt > M.WRAP_FEE and inRotation(e.arg, e.amt - M.WRAP_FEE, e.at, LOOSE) then
                    local ra = get(rf)
                    if not ra.opts[e.arg] then ra.opts[e.arg] = e.at end
                end
            end
        end
    end
    for _, fm in ipairs(fams) do
        local f, map = fm[1], fm[2]
        rest()
        local a = get(f)
        local main, was = olds[f], prior[f]
        if main then prior[main][#prior[main] + 1] = a; a.shared = some[f] end
        -- the current main may build on what was bought before: the 5th slot on an old 4th, a claim on an old Season Pass
        if was then
            for _, k in ipairs({ "boughtItems", "pass" }) do
                setmetatable(a[k], { __index = function(_, id) for _, b in ipairs(was) do if b[k][id] then return b[k][id] end end end })
            end
        end
        local function hasOld(k, id)
            for _, b in ipairs(was or {}) do if b[k][id] then return true end end
        end
        -- `trail`: a number made of what the family owned beforehand and of every entry so far, in order (see `hit` below)
        local trail = 0
        for _, kind in ipairs(POOL_KINDS) do
            for id, at in pairs(a[kind]) do
                local x = tonumber(at) or 1
                for i = 1, #id do x = (x * 31 + id:byte(i)) % 2147483647 end
                trail = (trail + x) % 2147483647
            end
        end
        for _, e in ipairs(sorted(f, map)) do
            rest()
            if not voids[f .. ":" .. e.id] and not A.undone[f .. ":" .. e.id] then
                trail = (trail * 48271 + (tonumber(e.id) or 0) * 16807 + (e.at or 0) + (e.amt or 0) * 7919) % 2147483647
                local w, day = wk(e.at), dy(e.at)
                local ok, kind = true, e.k
                if kind == "buy" then
                    local it = e.it
                    if it == "keep" then
                        local c = GuildOS.Keepsakes and GuildOS.Keepsakes.BY_ID[e.arg or ""]
                        if c and inRotation(e.arg, e.amt, e.at, a) and not a.keep[e.arg] then
                            a.spent = a.spent + e.amt; a.keep[e.arg] = e.at
                            a.history[#a.history + 1] = e
                            A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "bought [Keepsake: " .. c.name .. "]", rare = c.rarity == "epic" or c.rarity == "rare" }
                        end
                    elseif it == "ptier" then
                        -- a Season Pass tier unlocked early with Marks (free or Premium track); the claim itself is a separate entry
                        local tr, mk, n = tostring(e.arg or ""):match("^([fp]):(%d+):(%d)$")
                        n = tonumber(n)
                        local T = n and ((tr == "f" and M.PASS.free[n]) or (tr == "p" and M.PASS.tiers[n]))
                        local key = T and ((tr == "f" and ("f" .. mk .. ":" .. n)) or (mk .. ":" .. n))
                        if T and M.SEASONS[mk] and date("%Y%m", e.at) == mk and e.amt == M:TierPrice(T.gain)
                            and (tr == "f" or a.pass[mk]) and not a.passGot[key] and not a.passUnlock[key] then
                            a.passUnlock[key] = true; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        end
                    elseif M.ONCE[it] then
                        local def = M.ITEMS[it]
                        if def and e.amt == def.price and not a.boughtItems[it] and (it ~= "pin5" or a.boughtItems.pin4) and (it ~= "shelf2" or a.boughtItems.pin5) then
                            a.boughtItems[it] = e.at; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                            if it == "pin4" or it == "pin5" then a.slots = a.slots + 1 end
                        end
                    elseif it == "frame" then
                        if e.amt == M.ITEMS.frame.price and M.FRAME_BY[e.arg or ""] and not a.frames[e.arg] then
                            a.frames[e.arg] = e.at; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        end
                    elseif it == "opt" then
                        local sd = M.OPT_SLOT[(e.arg or ""):match("^(%a+):") or ""]
                        if sd and M.OPT_BY[e.arg] and not M.OPT_NOBUY[e.arg] and (e.amt == M.OptPrice(e.arg) or inRotation(e.arg, e.amt, e.at, a)) and not a.opts[e.arg] then
                            a.opts[e.arg] = e.at; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        end
                    elseif it == "crate" then
                        local tier = tonumber(e.arg)
                        local cr = tier and M.CRATES[tier]
                        local free = cr and tier ~= 6 and e.c == "bundle" and e.amt == 0 and (a.crateWk[w .. ":" .. tier] or 0) >= 4 and not a.bundleUsed[w]
                        local seal = cr and M.CrateSeal(e, tier)      -- opened on the phone: what counts is when
                        local vt = seal and seal.at or e.at
                        local gk = e.c and e.c:match("^g:(.+)$")
                        local gc = gk and ((A.cin[f] and A.cin[f][gk]) or (main and A.cin[main] and A.cin[main][gk]) or M:GrantCrate(gk) or (M:FestGiftValid(gk, vt) and M:FestGift(gk)) or (M:DailyGiftValid(gk, vt) and M:DailyGift(gk)) or (a.bbc and a.bbc[gk]) or nil)
                        if gk and not gc then local dr = A.drops[gk]; if dr and (dr.to == "*" or dr.to == f or dr.to == main) then gc = dr end end
                        a.cinUsed = a.cinUsed or {}
                        local gifted = cr and gc and e.amt == 0 and gc.tier == tier and not a.cinUsed[gk]
                        local disc = cr and tier ~= 6 and e.c == "disc" and a.crateDisc and (e.amt == M:DiscPrice(cr.price) or e.amt == M:DiscPrice(M.CRATE_WAS[tier]))
                        -- the Festival crate is bought only while a festival is on sale (a gift can be opened in its grace time)
                        local on6 = tier ~= 6 or gifted or (not e.c and M:FestAt(vt) ~= nil)
                        if cr and on6 and (M.CratePriceOk(tier, cr, e.amt, vt) or free or gifted or disc) then
                            local v2 = e.at >= M.ODDS2_FROM
                            -- 2.12.06: under the current rules only the number of items left and those of the rolled rarity matter,
                            -- so the whole list (several hundred items, gone through four times) is not made for every crate
                            -- A crate's prize follows from everything this family did before it. The same place in the same
                            -- history as last time: the same prize, and it need not be rolled again.
                            local was2 = self._opened[e]
                            local hit = v2 and was2 and was2.trail == trail and was2.hist == #a.history and was2.spent == a.spent and was2.shards == (a.shards or 0)
                                and was2.pity == ((a.pityT or {})[tier] or 0) and was2 or nil
                            local key0 = v2 and not hit and { trail = trail, hist = #a.history, spent = a.spent, shards = a.shards or 0, pity = (a.pityT or {})[tier] or 0 } or nil
                            local pool = v2 and not hit and M:PoolView(a) or nil
                            local list = not v2 and M:CratePool(tier, a, e.at) or nil
                            if v2 or #list > 0 then
                                -- a good result is rare or better, or the best this crate can give (old rules only)
                                local need
                                if not v2 then
                                    local top = 0
                                    for _, pz in ipairs(list) do local rk = M:PrizeRank(pz); if rk > top then top = rk end end
                                    need = math.min(2, top)
                                end
                                local prize, h, rar2, pityOn
                                if hit then
                                    a.pityT = a.pityT or {}
                                    prize, rar2, pityOn = hit.prize, hit.rar, hit.pityOn
                                elseif v2 then
                                    a.pityT = a.pityT or {}
                                    h = (e.id * 48271 + (e.at % 2147483647) * 16807 + pool.n * 7919) % 2147483647
                                    for _ = 1, 3 do h = (h * 48271 + 12345) % 2147483647; h = (h * 16807 + 7) % 2147483647 end   -- mix well: the rarity roll uses the low digits
                                    pityOn = (a.pityT[tier] or 0) >= M:PityNeed(tier)
                                    if seal and seal.prize then
                                        prize, rar2 = seal.prize, seal.rar
                                        -- found somewhere else in the meantime: Shards, like any double
                                        local own = seal.kind == "opt" and a.opts or seal.kind == "frame" and a.frames or seal.kind == "keep" and a.keep or {}
                                        if own[seal.key] then prize = "shards:" .. rar2 end
                                    else prize, rar2 = M:RollCrate(tier, list, h, pityOn, e.at, pool) end
                                else
                                    if (a.pity or 0) >= M.PITY then
                                        local hi = {}
                                        for _, pz in ipairs(list) do if M:PrizeRank(pz) >= need then hi[#hi + 1] = pz end end
                                        if #hi > 0 then list = hi end
                                    end
                                    h = (e.id * 48271 + (e.at % 2147483647) * 16807 + #list * 7919) % 2147483647
                                    prize = (e.at >= M.ODDS_FROM) and M:PickPrize(tier, list, h) or list[(h % #list) + 1]
                                end
                                if free then a.bundleUsed[w] = true
                                elseif gifted then a.cinUsed[gk] = true
                                else a.crateWk[w .. ":" .. tier] = (a.crateWk[w .. ":" .. tier] or 0) + 1 end
                                if disc then a.crateDisc = nil end
                                if v2 then a.pityT[tier] = (M.RARITY_RANK[rar2] >= 3) and 0 or ((a.pityT[tier] or 0) + 1)
                                else
                                    a.pity = (M:PrizeRank(prize) >= need) and 0 or ((a.pity or 0) + 1)
                                    -- the bar on each crate counts these too (it only changes what you roll from the new rules on)
                                    a.pityT = a.pityT or {}
                                    a.pityT[tier] = (M:PrizeRank(prize) >= 2) and 0 or ((a.pityT[tier] or 0) + 1)
                                end
                                a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                                a.shards = (a.shards or 0) + M:ShardsFor(tier, e)
                                local kind, p1, p2 = prize:match("^(%a+):(%w+):?(%w*)$")
                                if kind == "shards" then a.shards = a.shards + (M.DUPE_SHARDS[p1] or 0)
                                elseif kind == "opt" then a.opts[p1 .. ":" .. p2] = e.at
                                elseif kind == "keep" then a.keep[p1] = e.at
                                elseif kind == "frame" then a.frames[p1] = e.at end
                                local rec = { at = e.at, tier = tier, prize = prize, from = gifted and gc.from or nil, pity = pityOn or nil, src = gifted and tostring(gk):match("^(%a+)") or nil }
                                local gs = M:GoldRoll(e, tier)
                                if gs then
                                    rec.gold = gs
                                    A.vraw[#A.vraw + 1] = { fam = f, at = e.at, id = e.id, tier = tier, amt = gs, rec = rec }
                                end
                                a.crates[#a.crates + 1] = rec
                                local text
                                if hit then text = hit.text
                                else
                                    local pc1, pc2, pc3 = M:PrizeChance(tier, list, prize, pityOn, e.at, pool)
                                    text = "opened a " .. cr.name .. " and found " .. M.RarityColored(M:PrizeRarity(prize), M:PrizeNameRaw(prize)) .. M.PctText(pc1, pc2, M:PrizeRarity(prize), pc3)
                                    if key0 then key0.prize, key0.rar, key0.pityOn, key0.text = prize, rar2, pityOn, text; self._opened[e] = key0 end
                                end
                                A.feed[#A.feed + 1] = { at = e.at, fam = f, text = text, rare = tier >= 2 }
                            end
                        end
                    elseif it == "spick" then
                        local cost = M:ShardCost(e.arg)
                        local kind2, id2 = tostring(e.arg or ""):match("^(%a+):(.+)$")
                        if cost and e.amt == 0 and (a.shards or 0) - (a.shardSpent or 0) >= cost then
                            if kind2 == "frame" and not a.frames[id2] then
                                a.frames[id2] = e.at; a.shardSpent = (a.shardSpent or 0) + cost; a.history[#a.history + 1] = e
                            elseif kind2 == "opt" and not a.opts[id2] then
                                a.opts[id2] = e.at; a.shardSpent = (a.shardSpent or 0) + cost; a.history[#a.history + 1] = e
                            end
                        end
                    elseif it == "pass" then
                        local sn = M.SEASONS[e.arg or ""]
                        if sn and e.amt == M.PASS.price and date("%Y%m", e.at) == e.arg and not a.pass[e.arg] then
                            a.pass[e.arg] = e.at; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        end
                    elseif it == "reroll" then
                        local n = (tonumber(a.reroll[w]) or 0) + 1
                        local legacy = (e.arg == nil or e.arg == "") and e.amt == M.REROLL_PRICE and n == 1
                        if (legacy or (e.arg == tostring(n) and e.amt == M:RollPrice(n))) and n <= M.ROLL_BASE + a.rollUp then
                            a.reroll[w] = n; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        end
                    elseif it == "rollup" then
                        if e.amt == M.ITEMS.rollup.price and a.rollUp < M.ROLL_UP_MAX then a.rollUp = a.rollUp + 1; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e end
                    elseif it == "wish" then
                        if (e.amt == M.ITEMS.wish.price or e.amt == 60) and a.wishSlots < 2 then a.wishSlots = a.wishSlots + 1; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e end
                    elseif it == "xspin" then
                        if e.amt == M.ITEMS.xspin.price and not a.xBuyDay[day] then a.xBuyDay[day] = true; a.xTok = a.xTok + 1; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e end
                    elseif it == "petitem" then
                        -- a battle item (3.00.43): how many were bought; the bag counts what was used (Modules/Pets.lua, P:Stock)
                        local w1 = GuildOS.Pets and GuildOS.Pets.ITEM_BY and GuildOS.Pets.ITEM_BY[e.arg or ""]
                        if w1 and w1.price and (e.amt == w1.price or petSale("item:" .. e.arg, e.amt, e.at, a)) then
                            a.petBag = a.petBag or {}; a.petBag[e.arg] = (a.petBag[e.arg] or 0) + 1
                            a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        end
                    elseif it == "petwear" then
                        -- a piece for the pets (Modules/PetWear.lua); dyes only come out of crates and have no price
                        local w1 = GuildOS.Pets and GuildOS.Pets.WEAR_BY and GuildOS.Pets.WEAR_BY[e.arg or ""]
                        if w1 and w1.price and (e.amt == w1.price or petSale(e.arg, e.amt, e.at, a)) and not (a.wear and a.wear[e.arg]) then
                            a.wear = a.wear or {}; a.wear[e.arg] = e.at
                            a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        end
                    elseif it == "petcrate" then
                        -- Modules/Pets.lua, CrateRoll: what is inside belongs to the entry
                        local Pt = GuildOS.Pets
                        local pc = a.petc or { got = {}, miss = 0, treats = {}, n = 0 }
                        local pet, treats, dye, look, more
                        -- two free ones a week: "w" for the weekly pet goals, "p" for all three puzzles (3.00.20)
                        local fk = tostring(e.arg) == "w" .. w and w or tostring(e.arg) == "p" .. w and "p" .. w or nil
                        -- five for whoever updates, "u1" to "u5", once each (3.00.31)
                        if not fk and Pt and e.at <= Pt.THANKS.till and tostring(e.arg):match("^u[1-" .. Pt.THANKS.n .. "]$") then fk = e.arg end
                        -- two from the Great Heist: behind the fourth door and in the vault
                        if not fk and (e.arg == "h4" or e.arg == "h6") and e.at >= M.HEIST_FROM and e.at < M.HEIST_TO + 30 * DAY then fk = e.arg end
                        local free = Pt and e.amt == 0 and fk and not (a.petFree and a.petFree[fk])
                        if free then a.petFree = a.petFree or {}; a.petFree[fk] = true end
                        -- one that was sent as a gift, each once
                        local gk = Pt and e.amt == 0 and tostring(e.c or ""):match("^g:(.+)$")
                        local gd = gk and A.petDrops[gk]
                        if gd and (gd.to == "*" or gd.to == f or gd.to == main) and not (a.petGot and a.petGot[gk]) then
                            a.petGot = a.petGot or {}; a.petGot[gk] = true; free = true
                        end
                        if Pt and (free or e.amt == M.ITEMS.petcrate.price) then
                            local seal = M.PetSeal(e)
                            if seal then
                                pet, treats, dye, look, more = seal.pet, seal.treats, seal.dye, seal.look, seal.more or nil
                                if pet and pc.got[pet] then pet = nil; for i = 1, 3 do treats[#treats + 1] = Pt.TREATS[(e.id + i) % #Pt.TREATS + 1] end end      -- found in the meantime
                            else pet, treats, dye, look, more = Pt.CrateRoll(e.id, e.at, pc.got, pc.miss, a.wear, e.b, pc.dry) end
                        end
                        if treats then
                            a.petc = pc
                            pc.n = pc.n + 1
                            if pet then pc.got[pet] = e.at; pc.dry = 0 elseif more then pc.dry = (pc.dry or 0) + 1 end
                            pc.miss = (pet or more) and 0 or pc.miss + 1
                            for _, t in ipairs(treats) do pc.treats[t] = (pc.treats[t] or 0) + 1 end
                            if dye then a.wear = a.wear or {}; a.wear["c:" .. dye] = e.at end
                            if look then a.wear = a.wear or {}; a.wear[look] = e.at end
                            pc.last = { id = e.id, at = e.at, pet = pet, treats = treats, dye = dye, look = look, more = more }
                            a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                            if pet then A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "opened a Pet Crate and found a " .. Pt.NameOf(pet, 1) .. "!", rare = Pt.SPECIES[pet][7] == "legendary", pet = pet } end
                        end
                    elseif it == "boost" then
                        if e.amt == M.ITEMS.boost.price then a.boost = a.boost + M.BOOST_GIFTS; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e end
                    elseif it == "swap" then
                        local c1, c2 = GuildOS.Keepsakes and GuildOS.Keepsakes.BY_ID[e.arg or ""], GuildOS.Keepsakes and GuildOS.Keepsakes.BY_ID[e.sw or ""]
                        if e.amt == M.ITEMS.swap.price and c1 and c2 and a.keep[e.arg] and not a.keep[e.sw] and c1.rarity == c2.rarity and M.KEEP_PRICE[c2.rarity]
                           and c2.shop then
                            a.keep[e.arg] = nil; a.keep[e.sw] = e.at; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        end
                    end
                elseif kind == "gift" then
                    local rf = famOf(e.to)
                    local amt = e.amt
                    local st, gm = false, false
                    if e.gm or amt > M.GIFT_MAX then local S, G = staffSets(); st, gm = S[f] or false, G[f] or false end
                    local function land(extra)
                        get(rf).gifts = get(rf).gifts + amt; a.given = a.given + amt
                        local inc = get(rf).incoming
                        local rec = { at = e.at, from = f, amt = amt, note = e.note, oc = M.OCCASIONS[e.c or ""] and e.c or nil }
                        inc[#inc + 1] = rec
                        a.history[#a.history + 1] = e
                        if e.pool then
                            A.pools[e.pool] = (A.pools[e.pool] or 0) + amt
                            local pg = A.pgifts[e.pool]; if not pg then pg = {}; A.pgifts[e.pool] = pg end
                            local r2 = { f = f, rf = rf, amt = amt, at = e.at, w = w, rec = rec }
                            if extra then for k2, v2 in pairs(extra) do r2[k2] = v2 end end
                            pg[#pg + 1] = r2
                        end
                        return rec
                    end
                    if rf and rf ~= f and amt >= 1 and (amt <= M.GIFT_MAX or (st and amt <= M.STAFF_GIFT_MAX)) and (not e.gm or gm) then
                        if e.gm then
                            land({ free = true })            -- the Guildmaster's own: nothing leaves anyone's balance
                        elseif e.al then
                            local used = a.allowUsed[w] or 0
                            if used + amt <= M.ALLOWANCE then
                                a.allowUsed[w] = used + amt
                                land({ al = true })
                            end
                        else
                            local used = a.paidUsed[day] or 0
                            if used + amt <= M.PAID_PER_DAY or (staffSets())[f] then
                                a.paidUsed[day] = used + amt; a.spent = a.spent + amt
                                local b5 = false
                                if a.boost > 0 and amt >= 5 then a.boost = a.boost - 1; get(rf).bonus = get(rf).bonus + M.BOOST_BONUS; b5 = true end
                                land({ b5 = b5 })
                            end
                        end
                    end
                elseif kind == "gamble" then
                    -- Lost a table game: the entry pays the winner. Once per table, stakes from the list, capped per week.
                    local rf = famOf(e.to)
                    local key = "gm|" .. tostring(e.c) .. "|"
                    local okst = false
                    for _, sv in ipairs(M.GAMBLE.stakes) do if sv == e.amt then okst = true end end
                    if rf and rf ~= f and okst and M.GAMBLE.games[e.arg or ""] and e.c and not a.earned[key]
                       and (a.gLost[w] or 0) + e.amt <= M.GAMBLE.lossWeek then
                        a.earned[key] = true
                        a.gLost[w] = (a.gLost[w] or 0) + e.amt; a.spent = a.spent + e.amt
                        local ra = get(rf)
                        ra.claims = ra.claims + e.amt
                        if e.amt >= 500 then a.gLost500 = e.at; ra.gWon500 = e.at end
                        ra.incoming[#ra.incoming + 1] = { at = e.at, from = f, amt = e.amt, gam = e.arg, noadd = true }
                        a.history[#a.history + 1] = e
                        A.feed[#A.feed + 1] = { at = e.at, fam = rf, text = "won " .. e.amt .. " Marks at " .. M.GAMBLE.games[e.arg] .. " from " .. tostring(f) }
                    end
                elseif kind == "cgift" then
                    local tier = tonumber(e.arg)
                    local cr, rf = tier and M.CRATES[tier], famOf(e.to)
                    if cr and rf and rf ~= f and M.CratePriceOk(tier, cr, e.amt, e.at) and (tier ~= 6 or M:FestAt(e.at)) then
                        a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        a.crateDisc = true
                        A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "sent a " .. cr.name .. " to " .. tostring(e.to) }
                    end
                elseif kind == "cdrop" then
                    local _, G = staffSets()
                    if G[f] or A.cdropOk[f .. ":" .. e.id] then
                        a.history[#a.history + 1] = e
                        A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "sent free crates to " .. (e.to == "*" and "the whole guild" or tostring(e.to)) }
                    end
                elseif kind == "pooldel" then
                    A.pdel[#A.pdel + 1] = { f = f, e = e }
                elseif kind == "wcancel" then
                    A.wcan[#A.wcan + 1] = { f = f, e = e }
                elseif kind == "claim" and tostring(e.c or ""):match("^free:") then
                    local mk, tier = tostring(e.c):match("^free:(%d+):(%d)$")
                    tier = tonumber(tier)
                    local T = tier and M.PASS.free[tier]
                    local key = mk and ("f" .. mk .. ":" .. tier)
                    if T and M.SEASONS[mk] and not a.passGot[key] and (e.amt == T.marks or e.amt == T.old) and date("%Y%m", e.at) == mk then
                        a.passGot[key] = e.at
                        a.claims = a.claims + e.amt
                        if T.opt then a.opts[T.opt .. ":s" .. mk] = e.at end
                        a.history[#a.history + 1] = e
                    end
                elseif kind == "claim" and tostring(e.c or ""):match("^bonus:") then
                    local mk, n = tostring(e.c):match("^bonus:(%d+):(%d+)$")
                    n = tonumber(n)
                    local key = mk and n and ("b" .. mk .. ":" .. n)
                    if n and n >= 1 and n <= M.BONUS.max and M.SEASONS[mk] and a.pass[mk] and not a.passGot[key] and (e.amt == M.BONUS.marks or e.amt == M.BONUS.old) and date("%Y%m", e.at) == mk then
                        a.passGot[key] = e.at; a.claims = a.claims + e.amt; a.history[#a.history + 1] = e
                    end
                elseif kind == "claim" and tostring(e.c or ""):match("^pass:") then
                    local mk, tier = tostring(e.c):match("^pass:(%d+):(%d)$")
                    tier = tonumber(tier)
                    local T = tier and M.PASS.tiers[tier]
                    local sn = mk and M.SEASONS[mk]
                    if T and sn and a.pass[mk] and not a.passGot[mk .. ":" .. tier] and (e.amt == (T.marks or 0) or e.amt == T.old) and date("%Y%m", e.at) == mk then
                        a.passGot[mk .. ":" .. tier] = e.at
                        a.claims = a.claims + e.amt
                        if T.opt then a.opts[T.opt .. ":s" .. mk] = e.at end
                        if T.keep then a.keep[sn.keepId] = e.at end
                        if T.kb and mk == "202612" then a.opts["kb:" .. T.kb] = e.at end
                        a.history[#a.history + 1] = e
                    end
                elseif kind == "wager" then
                    local rf = famOf(e.to)
                    if rf and rf ~= f and M.STAKES[e.amt] and (a.wagerWeek[w] or 0) < 3 then
                        a.wagerWeek[w] = (a.wagerWeek[w] or 0) + 1
                        a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        local wid = f .. ":" .. e.id
                        A.wagersBy = A.wagersBy or {}
                        A.wagersBy[wid] = { id = wid, a = f, b = rf, stake = e.amt, at = e.at, sn = {} }
                        A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "challenged " .. tostring(e.to) .. " to a " .. e.amt .. "-Mark wager" }
                    end
                elseif kind == "waccept" then
                    A.wacc = A.wacc or {}; A.wacc[#A.wacc + 1] = { f = f, e = e }
                elseif kind == "wsnap" then
                    A.wsn = A.wsn or {}; A.wsn[#A.wsn + 1] = { f = f, e = e }
                elseif kind == "claim" and M.EARN_PRE[tostring(e.c or ""):match("^(%a+)") or ""] then
                    local pre = tostring(e.c):match("^(%a+)")
                    local rf = e.to and famOf(e.to) or nil
                    local key = e.c .. "|" .. tostring(e.arg or "") .. "|" .. tostring(rf or "")
                    local okc = false
                    if pre == "spin" then
                        if e.c == "spin" and e.amt == M:SpinRoll(e, f) and e.at >= a.spinAt + M.SPIN_HOURS * 3600 - 3600 then
                            okc = true; a.spinAt = e.at; a.spinN = a.spinN + 1; a.spinWon = a.spinWon + e.amt
                            if e.amt >= 500 then A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "spun the Lucky Draw and won " .. e.amt .. " Marks!", rare = true } end
                        end
                    elseif pre == "spinx" then
                        if e.c == "spinx" and e.amt == M:SpinRoll(e, f) and (a.xTok - a.xUsed) > 0 then
                            okc = true; a.xUsed = a.xUsed + 1; a.spinN = a.spinN + 1; a.spinWon = a.spinWon + e.amt
                            if e.amt >= 500 then A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "used an extra Lucky Draw spin and won " .. e.amt .. " Marks!", rare = true } end
                        end
                    elseif pre == "back" then
                        if e.c == "back" and e.amt == (e.at >= M.ODDS2_FROM and M.BACK_MARKS2 or M.BACK_MARKS) and e.at >= a.backAt + M.BACK_COOLDOWN_DAYS * DAY then okc = true; a.backAt = e.at end
                    elseif not a.earned[key] then
                        local EV = (e.at >= M.ODDS2_FROM) and M.EARN2 or M.EARN
                        if pre == "day" then
                            okc = (e.c == "day" and e.at >= M.ODDS2_FROM and e.amt == M.DAILY_MARKS and e.arg == tostring(day)) and true or false
                        elseif pre == "bbc" then
                            local bw, bd = tostring(e.arg or ""):match("^(%d+):(.+)$")
                            okc = (e.c == "bbc" and e.amt == 0 and bw and #bd <= 40 and tonumber(bw) == w and e.at >= M.BBC_FROM) and true or false
                            if okc then
                                a.bbc = a.bbc or {}
                                local gk2 = "bb:" .. e.arg
                                a.bbc[gk2] = { key = gk2, from = "the Bounty Board", tier = M:BoardTier(e, f), at = e.at, bb = true,
                                    note = "You cleared " .. bd:gsub("^%l", string.upper) .. " on the Bounty Board. Here is a crate." }
                            end
                        elseif pre == "chd" or pre == "chw" or pre == "chm" or pre == "chg" then
                            okc = GuildOS.Challenges and GuildOS.Challenges:ValidClaim(e, a, w, f) or false
                        elseif pre == "rfc" then
                            local rw = tonumber(e.arg)
                            okc = (e.c == "rfc" and e.amt == 0 and rw and rw <= w and rw >= w - 1 and e.at >= M.RFC_FROM) and true or false
                            if okc then
                                a.bbc = a.bbc or {}
                                local gk2 = "rf:" .. e.arg
                                a.bbc[gk2] = { key = gk2, from = "the Sunday Raffle", tier = 1, at = e.at,
                                    note = "Thanks for entering the raffle. A Plain crate for your trouble. Better luck next Sunday." }
                            end
                        elseif pre == "bday" then
                            okc = (e.c == "bday" and e.amt == 0 and e.arg == date("!%Y", e.at) and e.at >= M.RFC_FROM) and true or false
                            if okc then
                                a.bbc = a.bbc or {}
                                local gk2 = "bd:" .. e.arg
                                a.bbc[gk2] = { key = gk2, from = "the Outlaws", tier = 4, at = e.at,
                                    note = "Happy guild anniversary! Another year riding with the Outlaws." }
                            end
                        elseif pre == "xmas" then
                            local X = M.XMAS
                            okc = (e.c == "xmas" and e.amt == X.marks and e.arg == X.arg and e.at >= X.from and e.at < X.to + X.late) and true or false
                            if okc then
                                a.bbc = a.bbc or {}
                                for i = 1, X.crates do
                                    local gk2 = "xm:" .. X.arg .. ":" .. i
                                    a.bbc[gk2] = { key = gk2, from = "the Guildmaster", tier = 6, at = e.at,
                                        note = "Merry Christmas! Thank you for spending part of it with the Outlaws." }
                                end
                            end
                        elseif pre == "dgn" then
                            okc = (e.c == "dgn" and e.amt == 0 and e.arg == tostring(day)) and true or false
                            if okc then a.xTok = a.xTok + 1 end
                        elseif pre == "raid" then
                            local n = a.earnWk[w .. ":raid"] or 0
                            if e.c == "raid" and e.amt == M.RAID_MARKS and e.arg and e.at >= M.RAID_FROM and n < M.RAID_WEEK then okc = true; a.earnWk[w .. ":raid"] = n + 1 end
                        elseif pre == "sk" then
                            local ms = ((e.at >= M.ODDS2_FROM) and M.SK_MS2 or M.SK_MS)[e.c]
                            okc = (ms and e.amt == ms[2] and e.arg ~= nil) and true or false
                        elseif pre == "rec" then
                            local n = a.earnWk[w .. ":rec"] or 0
                            if e.c == "rec" and e.amt == EV.rec and rf and rf ~= f and n < EV.recWeek then okc = true; a.earnWk[w .. ":rec"] = n + 1 end
                        elseif pre == "pet" then
                            local n = a.earnWk["d" .. day .. ":pet"] or 0
                            if e.c == "pet" and e.amt == M.PET_MARKS and e.arg == tostring(day) and rf and rf ~= f and n < M.PET_DAY then okc = true; a.earnWk["d" .. day .. ":pet"] = n + 1 end
                        elseif pre == "grad" then
                            okc = (e.c == "grad" and e.arg == "mentee" and e.amt == EV.gradMentee and rf and rf ~= f) and true or false
                        elseif pre == "craft" then
                            local n = a.earnWk[w .. ":craft"] or 0
                            if e.c == "craft" and e.amt == EV.craft and e.arg and rf and rf ~= f and n < EV.craftWeek then okc = true; a.earnWk[w .. ":craft"] = n + 1 end
                        elseif pre == "bank" then
                            okc = (e.c == "bank" and e.amt >= 1 and e.amt <= EV.bankMax and e.arg == tostring(w)) and true or false
                        elseif pre == "lad" then
                            local ym = date("%Y%m", e.at)
                            local prize = false
                            for _, v in ipairs(EV.ladder) do if v == e.amt then prize = true end end
                            okc = (e.c == "lad" and prize and e.arg == ym and date("%Y%m", e.at + M.EARN.ladderDays * DAY) ~= ym) and true or false
                        end
                    end
                    if okc then a.earned[key] = true; a.claims = a.claims + e.amt; a.history[#a.history + 1] = e end
                elseif kind == "claim" then
                    local cl = M.STREAK_CLAIMS[e.c or ""]
                    if e.c == M.WELCOME.c then
                        if e.amt == M.WELCOME.amt and not a.c_welcome1 then a.c_welcome1 = true; a.claims = a.claims + e.amt; a.history[#a.history + 1] = e end
                    elseif M.HEIST_CLAIMS[e.c or ""] then
                        local hc, fits = M.HEIST_CLAIMS[e.c], false
                        for _, v in ipairs(hc) do if v == e.amt then fits = true end end
                        if fits and e.at >= (hc.from or M.HEIST_FROM) and e.at < M.HEIST_TO and not a["c_" .. e.c] then
                            a["c_" .. e.c] = true; a.claims = a.claims + e.amt; a.history[#a.history + 1] = e
                            if hc.opt then a.opts[hc.opt] = a.opts[hc.opt] or e.at end
                        end
                    elseif cl and e.amt == cl.amt and not a["c_" .. e.c] then a["c_" .. e.c] = true; a.claims = a.claims + cl.amt; a.history[#a.history + 1] = e
                    elseif e.c and e.c:match("^ev:") and e.amt == M.EVENT_MARKS and not a["c_" .. e.c] then
                        local used = a.evUsed[w] or 0
                        if used + e.amt <= M.EVENT_WEEK_MAX then a.evUsed[w] = used + e.amt; a["c_" .. e.c] = true; a.claims = a.claims + e.amt; a.history[#a.history + 1] = e end
                    end
                elseif kind == "chroll" then
                    if GuildOS.Challenges and GuildOS.Challenges:ValidReroll(e, a) then a.spent = a.spent + e.amt; a.history[#a.history + 1] = e end
                elseif kind == "shout" then
                    if e.amt == M.ITEMS.shout.price and e.text and not a.shoutUsed[w] then
                        a.shoutUsed[w] = true; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "shouts: " .. e.text, shout = true }
                    end
                elseif kind == "bounty" then
                    if e.amt == M.ITEMS.bounty.price and e.dg and not a.bountyUsed[w] then
                        a.bountyUsed[w] = true; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        A.bounties[f .. ":" .. e.id] = { poster = f, id = e.id, at = e.at, dg = e.dg, claims = {} }
                        A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "posted a bounty on " .. e.dg }
                    end
                elseif kind == "cheer" then
                    local rf = famOf(e.to)
                    if rf and rf ~= f and M.CHEERS[e.c or ""] and e.amt == M.CHEER_PRICE then
                        local n, key = a.cheerDay[day] or 0, day .. ":" .. rf
                        if n < 3 and not a.cheerTo[key] then
                            a.cheerDay[day] = n + 1; a.cheerTo[key] = true; a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                            local ci = get(rf).cheersIn; ci[#ci + 1] = { at = e.at, from = f, c = e.c }
                            local ra = get(rf); local cp = ra.cheerPay[day] or 0
                            local CE = (e.at >= M.ODDS2_FROM) and M.EARN2 or M.EARN
                            if cp < CE.cheerDay then ra.cheerPay[day] = cp + 1; ra.claims = ra.claims + CE.cheer; ra.cheerEarn = ra.cheerEarn + CE.cheer end
                        end
                    end
                elseif kind == "kgift" then
                    local rf, c = famOf(e.to), GuildOS.Keepsakes and GuildOS.Keepsakes.BY_ID[e.arg or ""]
                    local go = M.OPT_BY[e.arg or ""]
                    if rf and rf ~= f and go and e.amt > M.WRAP_FEE and inRotation(e.arg, e.amt - M.WRAP_FEE, e.at, LOOSE) then
                        a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "gift-wrapped " .. go.name .. " (" .. M.OPT_SLOT[go.slot].label .. ") for " .. tostring(e.to) }
                    elseif rf and rf ~= f and c and e.amt > M.WRAP_FEE and inRotation(e.arg, e.amt - M.WRAP_FEE, e.at, a) then
                        a.spent = a.spent + e.amt; a.history[#a.history + 1] = e
                        get(rf).gotKeep[e.arg] = { at = e.at, from = f, note = e.note }
                        A.feed[#A.feed + 1] = { at = e.at, fam = f, text = "gift-wrapped [Keepsake: " .. c.name .. "] for " .. tostring(e.to) }
                    end
                elseif kind == "poolnew" then
                    if e.to and e.tgt and famOf(e.to) and famOf(e.to) ~= f then
                        A.pools[f .. ":" .. e.id] = A.pools[f .. ":" .. e.id] or 0
                        a.pool = a.pool or {}
                        a.pool[#a.pool + 1] = { pid = f .. ":" .. e.id, to = e.to, tgt = e.tgt, note = e.note, at = e.at }
                        A.pmeta[f .. ":" .. e.id] = { f = f, to = famOf(e.to), at = e.at }
                    end
                elseif kind == "set" then
                    if e.fx then
                        local fx = e.fx
                        if fx.ti and fx.ti:match("^set") then grantSets(a) end
                        if fx.frame and (a.frames[fx.frame] or hasOld("frames", fx.frame)) then a.fx.frame = fx.frame end
                        if fx.line and a.boughtItems.line then a.fx.line = fx.line end
                        if fx.tag and a.boughtItems.tag then a.fx.tag = fx.tag end
                        if fx.frame == "none" then a.fx.frame = nil end
                        for key in pairs(M.OPT_SLOT) do
                            local v = fx[key]
                            if v == "none" then a.fx[key] = nil
                            elseif v and (a.opts[key .. ":" .. v] or hasOld("opts", key .. ":" .. v) or (key == "ti" and v == "custom" and a.boughtItems.ctitle)) then a.fx[key] = v end
                        end
                        if fx.tc and a.boughtItems.ctitle then a.fx.tc = (fx.tc ~= "none") and fx.tc or nil end
                        if fx.cp and a.boughtItems.cap then a.fx.cp = (fx.cp ~= "none") and fx.cp or nil end
                        if fx.ll and a.boughtItems.login then a.fx.ll = (fx.ll ~= "none") and fx.ll or nil end
                        if fx.np and a.boughtItems.nplate then a.fx.np = (fx.np == "1") and "1" or nil end
                    end
                elseif kind == "wish" then
                    if e.list and e.at >= a.wishAt then
                        local cap = 3 + a.wishSlots
                        local list = {}
                        for _, id in ipairs(e.list) do if GuildOS.Keepsakes and GuildOS.Keepsakes.BY_ID[id] and #list < cap then list[#list + 1] = id end end
                        a.wish, a.wishAt = list, e.at
                    end
                end
            end
        end
    end
    -- wagers: accepted, reported, settled
    A.wagersBy = A.wagersBy or {}
    local WSEC = M.WAGER_DAYS * DAY
    table.sort(A.wcan, function(x, y) if x.e.at ~= y.e.at then return x.e.at < y.e.at end return x.f < y.f end)
    for _, x in ipairs(A.wcan) do
        local wg = A.wagersBy[x.e.b or ""]
        if wg and x.f == wg.a and not wg.canc and x.e.at >= wg.at then wg.canc = x.e.at end
    end
    table.sort(A.wacc or {}, function(x, y) if x.e.at ~= y.e.at then return x.e.at < y.e.at end return x.f < y.f end)
    for _, x in ipairs(A.wacc or {}) do
        local wg = A.wagersBy[x.e.b or ""]
        if wg and not wg.acc and not (wg.canc and x.e.at >= wg.canc) and x.f == wg.b and x.e.at >= wg.at and x.e.at <= wg.at + M.WAGER_ACCEPT_DAYS * DAY and x.e.amt == wg.stake then
            wg.acc = x.e.at
            local ab = get(wg.b); ab.spent = ab.spent + wg.stake
        end
    end
    table.sort(A.wsn or {}, function(x, y) if x.e.at ~= y.e.at then return x.e.at < y.e.at end return x.f < y.f end)
    for _, x in ipairs(A.wsn or {}) do
        local wg = A.wagersBy[x.e.b or ""]
        if wg and wg.acc and (x.f == wg.a or x.f == wg.b) then
            local sn = wg.sn[x.f]; if not sn then sn = {}; wg.sn[x.f] = sn end
            if x.e.it == "s" and not sn.s and x.e.at >= wg.acc - 120 and x.e.at <= wg.acc + 2 * DAY then sn.s = { amt = x.e.amt, at = x.e.at }
            elseif x.e.it == "e" and sn.s and not sn.e and x.e.at >= wg.acc + WSEC - 6 * 3600 and x.e.at <= wg.acc + M.WAGER_GRACE_DAYS * DAY then sn.e = { amt = x.e.amt, at = x.e.at } end
        end
    end
    A.wagers = {}
    for _, wg in pairs(A.wagersBy) do
        local t = now()
        local pot = math.floor(wg.stake * 2 * (1 - M.WAGER_CUT))
        local function rate(fm) local sn = wg.sn[fm]; if sn and sn.s and sn.e and sn.e.at > sn.s.at then return (sn.e.amt - sn.s.amt) * WSEC / (sn.e.at - sn.s.at) end end
        if not wg.acc then
            if wg.canc then wg.state = "canceled"; get(wg.a).bonus = get(wg.a).bonus + wg.stake
            elseif t > wg.at + M.WAGER_ACCEPT_DAYS * DAY then wg.state = "expired"; get(wg.a).bonus = get(wg.a).bonus + wg.stake else wg.state = "open" end
        else
            wg.ends = wg.acc + WSEC
            local ra, rb = rate(wg.a), rate(wg.b)
            wg.ra, wg.rb = ra, rb
            local winner, draw
            if ra and rb then
                if math.abs(ra - rb) < 0.5 then draw = true elseif ra > rb then winner = wg.a else winner = wg.b end
            elseif t > wg.acc + M.WAGER_GRACE_DAYS * DAY then
                if ra then winner = wg.a elseif rb then winner = wg.b else draw = true end
                wg.forfeit = true
            end
            if draw then wg.state = "draw"; get(wg.a).bonus = get(wg.a).bonus + wg.stake; get(wg.b).bonus = get(wg.b).bonus + wg.stake
            elseif winner then wg.state = "done"; wg.winner = winner; get(winner).bonus = get(winner).bonus + pot
                A.feed[#A.feed + 1] = { at = (wg.sn[winner] and wg.sn[winner].e and wg.sn[winner].e.at) or t, fam = winner, text = "won a " .. wg.stake .. "-Mark wager (" .. pot .. " Marks)", rare = true }
            else wg.state = (t < wg.ends) and "active" or "waiting" end
        end
        A.wagers[#A.wagers + 1] = wg
    end
    table.sort(A.wagers, function(x, y) return x.at > y.at end)
    -- group gifts: a deleted one gives every chip-in back and the person it was for never sees it
    A.pdead, A.preq = {}, {}
    table.sort(A.pdel, function(x, y) if x.e.at ~= y.e.at then return x.e.at < y.e.at end return x.f < y.f end)
    for _, x in ipairs(A.pdel) do
        local pid, meta = x.e.b, A.pmeta[x.e.b or ""]
        if meta and not A.pdead[pid] then
            if x.e.it == "req" then
                if x.f == meta.f then A.preq[pid] = x.e.at end
            elseif x.e.it == "do" then
                local before = 0
                for _, g in ipairs(A.pgifts[pid] or {}) do if g.at <= x.e.at then before = before + 1 end end
                if (x.f == meta.f and before == 0) or (staffSets())[x.f] then A.pdead[pid] = x.e.at end
            end
        end
    end
    for pid in pairs(A.pdead) do
        for _, g in ipairs(A.pgifts[pid] or {}) do
            local from, to = get(g.f), get(g.rf)
            to.gifts = to.gifts - g.amt; from.given = from.given - g.amt
            if g.rec then g.rec.dead = true end
            if g.free then
            elseif g.al then from.allowUsed[g.w] = math.max(0, (from.allowUsed[g.w] or 0) - g.amt)
            else from.spent = from.spent - g.amt end
            if g.b5 then to.bonus = to.bonus - M.BOOST_BONUS; from.boost = from.boost + 1 end
        end
        A.pools[pid] = nil
    end
    for _, a2 in pairs(A.fam) do
        local keep, any = {}, false
        for _, r in ipairs(a2.incoming) do if r.dead then any = true else keep[#keep + 1] = r end end
        if any then a2.incoming = keep end
    end
    -- collection sets: all six pieces owned unlocks the set's title
    for _, a2 in pairs(A.fam) do grantSets(a2) end
    -- bounty claims: the first ten members to claim, in order, each once
    local claims = {}
    for _, fm in ipairs(fams) do
        local f, map = fm[1], fm[2]
        rest()
        for _, e in pairs(map) do
            if e.k == "bclaim" and e.b and not voids[f .. ":" .. e.id] then claims[#claims + 1] = { fam = f, e = e } end
        end
    end
    table.sort(claims, function(x, y) if x.e.at ~= y.e.at then return x.e.at < y.e.at end if x.fam ~= y.fam then return x.fam < y.fam end return x.e.id < y.e.id end)
    for _, c in ipairs(claims) do
        local b = A.bounties[c.e.b]
        if b and c.fam ~= b.poster and c.e.at >= b.at and c.e.at <= b.at + M.BOUNTY_DAYS * DAY and #b.claims < M.BOUNTY_SLOTS and not b.claims[c.fam] then
            b.claims[c.fam] = true; b.claims[#b.claims + 1] = c.fam
            get(c.fam).bonus = get(c.fam).bonus + M.BountyPay(c.e.at)
        end
    end
    -- gold vouchers: in order, each Marks week can only pay out so much; the rest win nothing
    do
        local paid = self:Paid()
        table.sort(A.vraw, function(x, y) if x.at ~= y.at then return x.at < y.at end if x.id ~= y.id then return x.id < y.id end return x.fam < y.fam end)
        local used = {}
        for _, v in ipairs(A.vraw) do
            local wkn = wk(v.at)
            if (used[wkn] or 0) + v.amt <= M.GOLD_CAP_WEEK then
                used[wkn] = (used[wkn] or 0) + v.amt
                local key = v.fam .. ":" .. v.id
                local vo = { key = key, fam = v.fam, at = v.at, id = v.id, tier = v.tier, amt = v.amt, paid = paid[key] and true or false, by = type(paid[key]) == "string" and paid[key] or nil }
                A.vouchers[#A.vouchers + 1] = vo
                get(v.fam).vouchers = get(v.fam).vouchers or {}
                local fl = get(v.fam).vouchers; fl[#fl + 1] = vo
                A.feed[#A.feed + 1] = { at = v.at, fam = v.fam, text = "won a " .. M:GoldText(v.amt) .. " Guild Bank voucher", rare = v.amt >= 500 }
            else
                v.rec.gold = nil; v.rec.capped = v.amt
            end
        end
        A.vweek = used
    end
    -- guild goal: what the whole guild spent each Marks week
    A.goal = {}
    for fam0, a in pairs(A.fam) do
        local gmFam = tostring(fam0):find("^vyctoria") ~= nil
        for _, e in ipairs(a.history) do
            if (e.k == "buy" or e.k == "kgift" or e.k == "cheer" or e.k == "shout" or e.k == "bounty") and not e.tf and not (gmFam and e.at < M.GOAL_FIX_AT) then
                local ww = wk(e.at); A.goal[ww] = (A.goal[ww] or 0) + (e.amt or 0)
            end
        end
    end
    -- showcase of the week: most cheers in a finished week
    A.sow, A.sowCur = {}, nil
    do
        local cnt = {}
        for f, a in pairs(A.fam) do
            for _, ci in ipairs(a.cheersIn) do
                local ww = wk(ci.at); cnt[ww] = cnt[ww] or {}; cnt[ww][f] = (cnt[ww][f] or 0) + 1
            end
        end
        local cur = wk()
        for ww, per in pairs(cnt) do
            local best, bn
            for f, n in pairs(per) do if n >= M.SOW_MIN and (not bn or n > bn or (n == bn and f < best)) then best, bn = f, n end end
            if best then
                if ww < cur then
                    A.sow[ww] = { fam = best, n = bn }
                    get(best).bonus = get(best).bonus + M.SOW_BONUS
                    A.feed[#A.feed + 1] = { at = M:RotationEnds(ww), fam = best, text = "was the Showcase of the week (+" .. M.SOW_BONUS .. " Marks)", rare = true }
                elseif ww == cur then A.sowCur = { fam = best, n = bn } end
            end
        end
    end
    -- officer grants
    for f, list in pairs(self:Grants()) do
        if type(list) == "table" then
            local g = 0
            for _, x in ipairs(list) do
                if type(x) == "table" and not voids["grant:" .. tostring(x.id)] then
                    g = g + (int(x.amt, 1, 500) or 0)
                    local gl = get(f).grantList; gl[#gl + 1] = { at = tonumber(x.at) or 0, amt = int(x.amt, 1, 500) or 0, why = x.why }
                end
            end
            get(f).granted = g
        end
    end
    for main, list in pairs(prior) do
        local a = get(main)
        setmetatable(a.boughtItems, nil); setmetatable(a.pass, nil)
        for _, b in ipairs(list) do fold(b, a, b.shared) end
        if not next(a.fx) and list[1] then a.fx = list[1].fx end   -- the style worn before, until a new one is picked
    end
    table.sort(A.feed, function(x, y) return x.at > y.at end)
    return A
end
-- (these need now() and blank(), which are defined above)
function M:IsNew(k) return M.NEW[k] and now() < M.NEW_UNTIL or false end
-- Every set I could be working on, with how far along: { id, name, title, have, total, done, missing = { names }, items }
function M:SetList()
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local out = {}
    for _, st in ipairs(M.SETS) do
        local have, missing = 0, {}
        for _, k in ipairs(st.items) do if ownsKey(a, k) then have = have + 1 else missing[#missing + 1] = k end end
        out[#out + 1] = { id = st.id, name = st.name, title = st.title, have = have, total = #st.items, done = have == #st.items, missing = missing, items = st.items }
    end
    return out
end
-- The set an item belongs to, with my progress: { name, have, total } or nil.
function M:SetOf(k)
    for _, s2 in ipairs(self:SetList()) do
        for _, ik in ipairs(s2.items) do if ik == k then return s2 end end
    end
end
function M:Shards() local a = self:Calc().fam[self:MyFam() or ""] or blank(); return (a.shards or 0) - (a.shardSpent or 0) end

-- What the crates can hold and how rare it is only changes with the catalogue of keepsakes, which fills up while the addon
-- starts. Until 3.00.18 both were made anew for every rebuild, and every crate ever opened was rolled again in each.
function M:PoolCheck()
    local K = GuildOS.Keepsakes
    local n = K and K.CATALOG and #K.CATALOG or 0
    if self._poolN == n then return end
    self._poolN = n
    self._poolBase, self._rarMemo, self._rankMemo = nil, nil, nil
    self._opened = setmetatable({}, { __mode = "k" })      -- [entry] = what it held (see _Build)
end
-- The figures again soon, in the background; the ones there stay up until then. For a window that opens: nothing has changed
-- by looking. Whatever writes an entry says so itself (Dirty).
function M:Freshen() if self._calc then self:DirtyLater(true) else self:Dirty() end end
function M:Dirty() self._dirty = true; self._rev = (self._rev or 0) + 1; self._bal = nil; self:PoolCheck() end
-- Marks the figures stale in a few seconds, once, however many entries arrive meanwhile (M.onChange fires then too).
function M:DirtyLater(notify)
    if notify then self._dlNotify = true end
    if self._dl then return end
    self._dl = true
    local function go()
        self._dl = nil
        local tell = self._dlNotify
        self._dlNotify = nil
        if not self._calc then self:Dirty() end
        self:Rebuild(function() if tell and M.onChange then pcall(M.onChange) end end)
    end
    if C_Timer and C_Timer.After then C_Timer.After(4, go) else go() end
end

-- What a family has earned by itself (Notoriety and the extras that come from the guild's own records).
-- Marks earned from Notoriety get a boost: +25% for everyone, +50% with this month's Premium pass.
M.BOOST_FREE, M.BOOST_PREMIUM = 1.25, 1.5
function M:EarnMult(fam)
    local sn = self:SeasonNow()
    local a = fam and self:Calc().fam[fam]
    if sn and a and a.pass and a.pass[sn.key] then return M.BOOST_PREMIUM end
    return M.BOOST_FREE
end
function M:Earned(fam)
    local m = self:EarnMult(fam)
    return math.floor(notoriety(fam) * M.RATE * m) + math.floor(mentorGrads(fam) * M.MENTOR_BONUS * m)
end

-- A test balance that lives only on this computer (never synced, never in the shared ledger). It is only added
-- for my own family, and only on a Guild Master's client; /outlawos marks testfund <amount|off> sets it.
function M:TestFund(f)
    local db = GuildOS.db
    if not (db and f and f == self:MyFam()) then return 0 end
    if db.marksTestFund == nil and IsGuildLeader and IsGuildLeader() then db.marksTestFund = 10000 end
    local v = tonumber(db.marksTestFund) or 0
    if v <= 0 or not (IsGuildLeader and IsGuildLeader()) then return 0 end
    return math.min(v, 1000000)
end

function M:Breakdown(name)
    local f = self:Fam(name)
    local a = self:Calc().fam[f] or blank()
    local earned = self:Earned(f)
    local test = self:TestFund(f)
    local total = earned + test + (a.granted or 0) + a.claims + a.gifts + a.bonus - a.spent
    local mm = self:EarnMult(f)
    return { fam = f, test = test, mult = mm, notoriety = math.floor(notoriety(f) * M.RATE * mm), mentor = math.floor(mentorGrads(f) * M.MENTOR_BONUS * mm), claims = a.claims, granted = a.granted or 0,
        gifts = a.gifts, bonus = a.bonus, spent = a.spent, balance = math.max(0, total), given = a.given, a = a }
end
function M:Balance(name)
    self._bal = self._bal or {}
    local f = self:Fam(name)
    local t = GetTime and GetTime() or 0
    local c = self._bal[f or ""]
    if c and t - c.t < 5 then return c.v end
    local v = self:Breakdown(name).balance
    self._bal[f or ""] = { v = v, t = t }
    return v
end

function M:DiscPrice(price) return math.floor(price * (1 - M.CRATE_DISC) + 0.5) end
function M:IsGM()
    if IsGuildLeader and IsGuildLeader() then return true end
    local ok, _, _, ri = pcall(GetGuildInfo, "player")
    return ok and ri == 0
end

function M:AllowanceLeft()
    local a = self:Calc().fam[self:MyFam() or ""]
    return math.max(0, M.ALLOWANCE - ((a and a.allowUsed[wk()]) or 0))
end

-- Showcase slots: 3 free, one more for each slot bought (up to 5).
function M:PinLimit(name)
    local a = self:Calc().fam[self:Fam(name or me()) or ""]
    return math.min(10, 3 + (a and a.slots or 0) + ((a and a.boughtItems.shelf2) and 5 or 0))
end
function M:FlairOf(name)
    local a = self:Calc().fam[self:Fam(name) or ""]
    local fx = a and a.fx or {}
    local g = self:GoalState()
    local pv = self._prev
    if pv and now() >= pv.untl then self._prev = nil; pv = nil end
    if pv and self:Fam(name) ~= self:MyFam() then pv = nil end
    if not ((g.met and not fx.ng) or pv) then return fx end
    local o = {}
    for k, v in pairs(fx) do o[k] = v end
    if g.met and not o.ng then o.ng = "goal" end
    if pv then o[pv.slot] = pv.id end
    return o
end
M.OPT_BY["ng:goal"] = { slot = "ng", id = "goal", name = "Guild goal glow", c = { 1.00, 0.85, 0.35 } }
-- the guild's spending this Marks week against the goal; the glow lasts the rest of this week and all of the next
function M:GoalState()
    local A = self:Calc()
    local w = wk()
    local spent = (A.goal or {})[w] or 0
    local now0 = spent >= M.GOAL_TARGET
    return { spent = spent, target = M.GOAL_TARGET, now = now0, met = now0 or ((A.goal or {})[w - 1] or 0) >= M.GOAL_TARGET }
end
function M:ShowcaseWeek()
    local A = self:Calc()
    return (A.sow or {})[wk() - 1], A.sowCur
end
-- Try a Style item on myself for 20 seconds (nothing is bought).
function M:Preview(slot, id)
    if slot == "frame" then if not M.FRAME_BY[tostring(id)] then return false end
    elseif not M.OPT_BY[tostring(slot) .. ":" .. tostring(id)] then return false end
    self._prev = { slot = slot, id = id, untl = now() + 20 }
    return true
end
function M:Received(name) local a = self:Calc().fam[self:Fam(name) or ""]; return a and a.gotKeep or {} end
function M:OptOwned(slot, id) local a = self:Calc().fam[self:MyFam() or ""]; return a and a.opts[slot .. ":" .. id] ~= nil or false end
function M:Bought(name) local a = self:Calc().fam[self:Fam(name) or ""]; return a and a.keep or {} end
function M:Wishlist(name) local a = self:Calc().fam[self:Fam(name) or ""]; return a and a.wish or {} end
function M:Owns(item, arg)
    local a = self:Calc().fam[self:MyFam() or ""]
    if not a then return false end
    if item == "frame" then return a.frames[arg] ~= nil end
    return a.boughtItems[item] ~= nil
end

----------------------------------------------------------------------
-- Writing my own entries
----------------------------------------------------------------------
function M:Append(e)
    local d, f = self:DB(), self:MyFam()
    if not (d and f) then return false, "Not ready yet." end
    local map = d.led[f]
    if not map then map = {}; d.led[f] = map end
    local top, n = 0, 0
    for id in pairs(map) do n = n + 1; if id > top then top = id end end
    if n >= M.LEDGER_MAX then return false, "Your ledger is full." end
    local t0 = now()
    if (tonumber(e.amt) or 0) > 0 and self:TestFund(f) > 0 and e.k ~= "claim" then e.tf = true end   -- spent while test money is on: never counts toward the guild goal
    e.id = top + 1
    e.at = (tonumber(e.at) and math.abs(e.at - t0) <= 5) and math.floor(e.at) or t0
    if e.k == "cdrop" and e.sched and tonumber(e.sched) and e.sched > t0 and e.sched <= t0 + 60 * DAY then e.at = math.floor(e.sched) end
    e.sched = nil
    local c = clean(e)
    if not c then return false, "That entry was not valid." end
    map[c.id] = c
    self:Dirty()
    -- a crate opening goes out at once (not queued behind other addon traffic), so guildmates see the show as it starts
    if c.k == "buy" and c.it == "crate" then self:Publish("e", { e = c }, "ALERT", true) else self:Publish("e", { e = c }) end
    return true, c
end

function M:Publish(act, data, prio, immediate, to)
    local S = GuildOS.SyncService
    if S and S.Publish then pcall(S.Publish, S, SYNC, act, data, { priority = prio or "NORMAL", now = immediate or nil, target = to }) end
end

-- 2.12.06: what this client holds of every family's ledger, in one line: "family=entries:highest id:sum of ids;". It goes with
-- the login's "send me your ledgers" (and alone once an hour, act "have"), so a guildmate whose ledger is all here stays quiet
-- and the others send only what is missing. Everyone used to send everything at every login.
local function digestOf(map)
    local n, top, sum = 0, 0, 0
    for id in pairs(map) do n = n + 1; sum = sum + id; if id > top then top = id end end
    return n, top, sum
end
function M:LedgerDigest()
    local d, out = self:DB(), {}
    for f, map in pairs(d and d.led or {}) do
        local n, top, sum = digestOf(map)
        if n > 0 then out[#out + 1] = f .. "=" .. n .. ":" .. top .. ":" .. sum end
    end
    return ";" .. table.concat(out, ";") .. ";"
end
-- What somebody with this digest still needs of my family's ledger: nil nothing, else every entry with a higher id (0: all).
-- `cap`: the most entries they can keep of one family. Also returns true when it is all because of a gap, and then what
-- they would need without it.
function M:LedgerNeed(h, cap)
    local d, f = self:DB(), self:MyFam()
    local map = d and f and d.led[f]
    if not map or next(map) == nil then return nil end
    if type(h) ~= "string" then return 0 end                        -- a client before 2.12.06 does not say
    local _, at = h:find(";" .. f .. "=", 1, true)
    if not at then return 0 end
    local n, top, sum = h:match("^(%d+):(%d+):(%d+);", at + 1)
    n, top, sum = tonumber(n), tonumber(top), tonumber(sum)
    if not (n and top and sum) then return 0 end
    local n2, sum2, more = 0, 0, false
    for id in pairs(map) do if id <= top then n2 = n2 + 1; sum2 = sum2 + id else more = true end end
    if n >= (cap or M.LEDGER_OLD) then return nil end                -- they can hold no more of it
    if n2 ~= n or sum2 ~= sum then return 0, true, more and top or nil end   -- a gap somewhere: all of it
    return more and top or nil
end
-- Answers a request, 5 to 45 seconds later and at most once every two minutes. Requests that come while one waits share its
-- answer: it carries what the one missing most needs.
M.GAP_AGAIN = 6 * 3600   -- a gap that stays (an entry their version refuses) brings the whole ledger again only this often
function M:AnswerLedger(h, cap, who, to)   -- `to` (2.46.01): the asker, whispered to
    local need, gap, tail = self:LedgerNeed(h, cap)
    if gap then
        self._gapAt = self._gapAt or {}
        local t = GetTime and GetTime() or 0
        if self._gapAt[who or "?"] and t - self._gapAt[who or "?"] < M.GAP_AGAIN then need = tail
        else self._gapAt[who or "?"] = t end
    end
    if not need then return end
    if to then
        -- Each asker on their own, once at a time: two requests of one asker share the fuller answer.
        self._toNeed = self._toNeed or {}
        local waiting = self._toNeed[to]
        self._toNeed[to] = waiting and math.min(waiting, need) or need
        if waiting then return end
        C_Timer.After(2 + math.random() * 20, function()
            local from = self._toNeed[to]
            self._toNeed[to] = nil
            pcall(self.PublishLedger, self, from, nil, to)
        end)
        return
    end
    -- a client before 2.12.07 keeps 500 entries of a family: it is sent the first 500, unless somebody else waits for all
    local lim = (tonumber(cap) or 0) < M.LEDGER_MAX and M.LEDGER_OLD or nil
    if self._ansNeed == nil then self._ansLim = lim elseif not lim then self._ansLim = nil end
    if self._ansNeed then self._ansNeed = math.min(self._ansNeed, need) return end
    self._ansNeed = need
    local t = GetTime and GetTime() or 0
    local wait = math.max(5 + math.random() * 40, self._ansAt and (self._ansAt + 120 - t) or 0)
    if C_Timer and C_Timer.After then
        C_Timer.After(wait, function()
            local from, limit = self._ansNeed, self._ansLim
            self._ansNeed, self._ansLim, self._ansAt = nil, nil, GetTime and GetTime() or 0
            pcall(self.PublishLedger, self, from, limit)
        end)
    end
end

-- At login, in place of the last two weeks for everybody (2.46.01): one line that says how much there is.
function M:PublishOwnLine()
    local d, f = self:DB(), self:MyFam()
    local map = d and f and d.led[f]
    if not map then return end
    local n, top, sum = digestOf(map)
    if n > 0 then self:Publish("own", { n = n, top = top, sum = sum }, "BULK") end
end

-- My ledgers from before my main changed (3.00.10). They no longer grow, so whoever has all of one is never sent it again.
-- One line each at login; a guildmate whose own list says they have less gets the rest whispered.
function M:PublishOldLines()
    local d, mine = self:DB(), self:MyFam()
    for old, main in pairs(self:OldLedgers()) do
        if main == mine then
            local n, _, sum = digestOf(d.led[old])
            if n > 0 then self:Publish("ownold", { f = old, n = n, sum = sum }, "BULK") end
        end
    end
end
function M:AnswerOld(h, to)
    if type(h) ~= "string" or not to then return end
    local d, mine = self:DB(), self:MyFam()
    self._oldSent = self._oldSent or {}
    for old, main in pairs(self:OldLedgers()) do
        if main == mine then
            local n, _, sum = digestOf(d.led[old])
            local _, at = h:find(";" .. old .. "=", 1, true)
            local n2, sum2
            if at then n2, sum2 = h:match("^(%d+):%d+:(%d+);", at + 1) end
            n2, sum2 = tonumber(n2) or 0, tonumber(sum2) or 0
            local mark = to .. "|" .. old
            if n > 0 and n2 <= n and sum2 ~= sum and not self._oldSent[mark] then
                self._oldSent[mark] = true
                C_Timer.After(5 + math.random() * 40, function() pcall(self.PublishLedger, self, nil, nil, to, old) end)
            end
        end
    end
end

-- At login: what is new lately (two weeks, and at least the last hundred entries). Whoever misses more says so.
function M:PublishRecent()
    local d, f = self:DB(), self:MyFam()
    local map = d and f and d.led[f]
    if not map then return end
    local list, cut = sortedEntries(map), now() - 14 * DAY
    local from
    for i, e in ipairs(list) do
        if e.at >= cut or i > #list - 100 then from = math.min(from or e.id, e.id) end
    end
    if from then self:PublishLedger(from - 1) end
end

-- My family's ledger, twelve entries a message. `from`: only the entries with a higher id. `limit`: at most so many.
function M:PublishLedger(from, limit, to, old)
    local d, f = self:DB(), old or self:MyFam()
    local map = d and f and d.led[f]
    if not map then return end
    local list = {}
    for _, e in ipairs(sortedEntries(map)) do
        if limit and #list >= limit then break end
        if e.id > (from or 0) then list[#list + 1] = e end
    end
    if #list == 0 then return end
    local i, step = 1, 12
    local function sendNext()
        local chunk = {}
        for j = i, math.min(#list, i + step - 1) do chunk[#chunk + 1] = list[j] end
        if #chunk == 0 then return end
        self:Publish(old and "oled" or "led", { list = chunk, first = i == 1, f = old }, "BULK", nil, to)
        i = i + step
        if i <= #list and C_Timer and C_Timer.After then C_Timer.After(3, sendNext) end
    end
    sendNext()
end

function M:Spend(price)
    if self:Balance(me()) < price then return false, "Not enough Marks (" .. self:Balance(me()) .. ", needs " .. price .. ")." end
    return true
end

local function enough(price)
    local ok, why = M:Spend(price)
    return ok, why
end

function M:BuyKeepsake(id)
    local K = GuildOS.Keepsakes
    local c = K and K.BY_ID[id]
    local price
    for _, r in ipairs(self:MyRotation()) do if r.id == id then price = r.price end end
    local L = self:Limited()
    if L and L.id == id then price = L.price end
    if not (c and price) then return false, "That one is not on sale this week." end
    if K:Owned(me())[id] then return false, "You already have that one." end
    local ok, why = enough(price); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = "keep", arg = id, amt = price })
    if not done then return false, res end
    K:Forget()
    return true, c.name
end

-- Take a Style item or a frame with Shards instead of Marks. key: "opt:slot:id" or "frame:id".
function M:BuyWithShards(key)
    local cost = self:ShardCost(key)
    if not cost then return false, "Shards cannot buy that." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local kind, id = tostring(key):match("^(%a+):(.+)$")
    if (kind == "frame" and a.frames[id]) or (kind == "opt" and a.opts[id]) then return false, "You already own that." end
    if self:Shards() < cost then return false, "Not enough Shards (" .. self:Shards() .. ", needs " .. cost .. ")." end
    local done, res = self:Append({ k = "buy", it = "spick", arg = key, amt = 0 })
    if not done then return false, res end
    return true, M.KeyName(kind == "frame" and key or id)
end

-- My most recent Style purchase that can still be undone: { id, left, name } or nil.
function M:UndoOpen()
    local d, f = self:DB(), self:MyFam()
    local map = d and f and d.led[f]
    if not map then return nil end
    local A = self:Calc()
    local best
    for id, e in pairs(map) do
        if e.k == "buy" and (e.it == "opt" or e.it == "frame" or e.it == "spick") and not A.undone[f .. ":" .. id] and (not best or id > best.id) then best = e end
    end
    if not best then return nil end
    local left = M.UNDO_SECS - (now() - best.at)
    if left <= 0 then return nil end
    local key = best.it == "frame" and ("frame:" .. tostring(best.arg)) or (best.it == "opt" and tostring(best.arg))
    if best.it == "spick" then key = tostring(best.arg):match("^frame:") and tostring(best.arg) or tostring(best.arg):gsub("^opt:", "") end
    return { id = best.id, left = left, name = M.KeyName(key), shards = best.it == "spick" }
end
function M:UndoLast()
    local u = self:UndoOpen()
    if not u then return false, "Nothing to undo. Only a Style item or frame bought in the last minute can be undone." end
    local done, res = self:Append({ k = "undo", arg = tostring(u.id) })
    if not done then return false, res end
    return true, u.name
end

function M:BuyItem(it, arg)
    local def = M.ITEMS[it]
    if not def then return false, "Unknown item." end
    if def.kind == "week" or it == "swap" then return false, "That one has its own button." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if it == "pin5" and not a.boughtItems.pin4 then return false, "Buy the 4th slot first." end
    if it == "shelf2" and not a.boughtItems.pin5 then return false, "Buy the 5th slot first." end
    if def.kind == "once" and a.boughtItems[it] then return false, "You already have that." end
    if it == "frame" then
        if not (arg and M.FRAME_BY[arg]) then return false, "Pick a frame." end
        if a.frames[arg] then return false, "You already own that frame." end
    end
    if it == "xspin" and a.xBuyDay[dy(now())] then return false, "You already bought today's extra spin. Come back tomorrow." end
    if it == "wish" and a.wishSlots >= 2 then return false, "You already have all five wishlist slots." end
    if it == "rollup" and a.rollUp >= M.ROLL_UP_MAX then return false, "You already have all the extra re-rolls." end
    local ok, why = enough(def.price); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = it, arg = arg, amt = def.price, b = it == "petcrate" and GuildOS.Pets and GuildOS.Pets.CRATE_RULE or nil })
    if not done then return false, res end
    if it == "pin4" or it == "pin5" then
        local K = GuildOS.Keepsakes
        if K and K.PublishPinsSoon then K:PublishPinsSoon() end
    end
    return true, def.name
end

-- What a pet thing costs me now: the sale price while it is on my shelf. key: "h:outlaw" and so on, or "item:drum".
-- Returns the price and, when it is on sale, the usual one.
function M:PetPrice(key)
    local Pt = GuildOS.Pets
    local b = tostring(key or ""):match("^item:(.+)$")
    local w = Pt and (b and Pt.ITEM_BY[b] or not b and Pt.WEAR_BY[key or ""]) or nil
    if not (w and w.price) then return nil end
    for _, r in ipairs(self:MyRotation()) do if r.pet and r.id == key then return r.price, r.was end end
    return w.price
end
-- A hat, an aura or the like for the pets, once (Modules/PetWear.lua).
function M:BuyPetWear(key)
    local w = GuildOS.Pets and GuildOS.Pets.WEAR_BY[key or ""]
    if not (w and w.price) then return false, "That one is not for sale." end
    if GuildOS.Pets:HasWear(key) then return false, "You already have that." end
    local price = self:PetPrice(key)
    local ok, why = enough(price); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = "petwear", arg = key, amt = price })
    if done and M.onChange then pcall(M.onChange) end      -- an open Shop shows what is left
    return done, res
end

function M:ClaimHeist(c, amt)
    local f = self:MyFam()
    if not f then return false, "Your Marks are still loading. Try again in a moment." end
    local a = self:Calc().fam[f]
    if a and a["c_" .. c] then return true end      -- this account has it already, maybe from the other computer
    local done, res = self:Append({ k = "claim", c = c, amt = amt })
    if done and M.onChange then pcall(M.onChange) end
    return done, res
end
function M:BuyPetItem(key)
    local w = GuildOS.Pets and GuildOS.Pets.ITEM_BY[key or ""]
    if not (w and w.price) then return false, "That one is not for sale." end
    local price = self:PetPrice("item:" .. key)
    local ok, why = enough(price); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = "petitem", arg = key, amt = price })
    if done and M.onChange then pcall(M.onChange) end
    return done, res
end

-- Returns what was inside: { pet = id or nil, treats = { ... } }
-- Is this week's free one still there? `kind`: "w" for the weekly goals, "p" for the puzzles. (It has to be earned: Modules/PetSolo.lua, FreeCrate.)
function M:PetCrateFree(kind)
    local Pt, f = GuildOS.Pets, self:MyFam()
    if not (Pt and f) or Pt:CrateEmpty() then return false end
    local a = self:Calc().fam[f]
    if kind == "u" then      -- how many of the thank-you ones are left, or false
        local n = 0
        for i = 1, Pt.THANKS.n do if not (a and a.petFree and a.petFree["u" .. i]) then n = n + 1 end end
        return n > 0 and now() <= Pt.THANKS.till and n or false
    end
    if kind == "h4" or kind == "h6" then return not (a and a.petFree and a.petFree[kind]) and now() < M.HEIST_TO + 30 * DAY end
    return not (a and a.petFree and a.petFree[kind == "p" and "p" .. wk(now()) or wk(now())])
end
-- Pet Crates sent to me that I have not opened, oldest first. None once there is nothing left to find: they could not be opened.
function M:PetInbox()
    local Pt, f, out = GuildOS.Pets, self:MyFam(), {}
    if not (Pt and f) or Pt:CrateEmpty() then return out end
    local A = self:Calc()
    local got = A.fam[f] and A.fam[f].petGot or {}
    for key, g in pairs(A.petDrops or {}) do if (g.to == "*" or g.to == f) and not got[key] then out[#out + 1] = g end end
    table.sort(out, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.key < y.key end)
    return out
end
function M:Waiting() return #self:CrateInbox() + #self:PetInbox() end
function M:BuyPetCrate(free, gift)   -- `free`: "w" or "p" (PetCrateFree). `gift`: the key of one in PetInbox
    local Pt = GuildOS.Pets
    if not Pt then return nil, "Pets are not loaded." end
    if Pt:CrateEmpty() then return nil, "You have found everything the crates hold." end
    local done, res
    if gift then
        local here = false
        for _, g in ipairs(self:PetInbox()) do if g.key == gift then here = true end end
        if not here then return nil, "That crate is already open." end
        done, res = self:Append({ k = "buy", it = "petcrate", amt = 0, c = "g:" .. gift, b = Pt.CRATE_RULE })
    elseif free then
        if not self:PetCrateFree(free) then return nil, "You already opened that free crate." end
        local u = free == "u" and "u" .. (Pt.THANKS.n + 1 - self:PetCrateFree("u"))
        done, res = self:Append({ k = "buy", it = "petcrate", arg = u or (free == "h4" or free == "h6") and free or (free == "p" and "p" or "w") .. wk(now()), amt = 0, b = Pt.CRATE_RULE })
    else done, res = self:BuyItem("petcrate") end
    if not done then return nil, res end
    local r = Pt:Crates().last
    if not r then return nil, "The crate did not open. Nothing was paid." end
    Pt:Sync()
    return r
end

function M:SwapKeepsake(fromId, toId)
    local K = GuildOS.Keepsakes
    local c1, c2 = K and K.BY_ID[fromId or ""], K and K.BY_ID[toId or ""]
    if not (c1 and c2) then return false, "Pick two keepsakes." end
    if not self:Bought(me())[fromId] then return false, "You can only swap a keepsake you bought here." end
    if c1.rarity ~= c2.rarity then return false, "A swap needs the same rarity." end
    if not c2.shop or not M.KEEP_PRICE[c2.rarity] then return false, "That one cannot be swapped for." end
    if K:Owned(me())[toId] then return false, "You already have that one." end
    local ok, why = enough(M.ITEMS.swap.price); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = "swap", arg = fromId, sw = toId, amt = M.ITEMS.swap.price })
    if not done then return false, res end
    K:Forget()
    return true
end

-- Set what shows: frame ("none" to remove), line, tag. Free once bought.
function M:SetFlair(fx)
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local out = {}
    if fx.frame and (fx.frame == "none" or a.frames[fx.frame]) then out.frame = fx.frame end
    if fx.line and a.boughtItems.line then out.line = clip(fx.line, 40) end
    if fx.tag and a.boughtItems.tag then out.tag = clip(fx.tag, 8) end
    if not next(out) then return false, "Nothing to change." end
    return self:Append({ k = "set", fx = out })
end

function M:SetWishlist(list)
    local ok, res = self:Append({ k = "wish", list = list })
    return ok, res
end

function M:Shout(text)
    text = clip(text, 60)
    if not text then return false, "Write a line first." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if a.shoutUsed[wk()] then return false, "You already used this week's shout-out." end
    local ok, why = enough(M.ITEMS.shout.price); if not ok then return false, why end
    return self:Append({ k = "shout", text = text, amt = M.ITEMS.shout.price })
end

function M:PostBounty(dungeon)
    dungeon = clip(dungeon, 40)
    if not dungeon then return false, "Pick a dungeon." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if a.bountyUsed[wk()] then return false, "You already posted a bounty this week." end
    local ok, why = enough(M.ITEMS.bounty.price); if not ok then return false, why end
    return self:Append({ k = "bounty", dg = dungeon, amt = M.ITEMS.bounty.price })
end

-- Style options: buy one, wear it for free.
function M:BuyOpt(slot, id)
    local sd, key = M.OPT_SLOT[slot or ""], tostring(slot) .. ":" .. tostring(id)
    if not (sd and M.OPT_BY[key]) then return false, "Unknown option." end
    if M.OPT_OFF[slot] then return false, sd.label .. " is not for sale right now." end
    if M.OPT_NOBUY[key] then return false, "That one is a Season Pass reward. It is not for sale." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if a.opts[key] then return false, "You already own that." end
    local op = M.OptPrice(key)
    local ok, why = enough(op); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = "opt", arg = key, amt = op })
    if not done then return false, res end
    return true, M.OPT_BY[key].name .. " (" .. sd.label .. ")"
end

-- Buy a Style item from this week's shelf, at the shelf price.
function M:BuyShelfOpt(key)
    local o = M.OPT_BY[key or ""]
    local price
    for _, r in ipairs(self:MyRotation()) do if r.opt and r.id == key then price = r.price end end
    if not (o and price) then return false, "That one is not on sale this week." end
    if M.OPT_OFF[o.slot] then return false, M.OPT_SLOT[o.slot].label .. " is not for sale right now." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if a.opts[key] then return false, "You already own that." end
    local ok, why = enough(price); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = "opt", arg = key, amt = price })
    if not done then return false, res end
    return true, o.name .. " (" .. M.OPT_SLOT[o.slot].label .. ")"
end

-- Wear options and write the text ones. fx keys as in the set entry; "none" clears one.
function M:SetStyle(fx)
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local out = {}
    for key in pairs(M.OPT_SLOT) do
        local v = fx[key]
        if v == "none" or (v and (a.opts[key .. ":" .. v] or (key == "ti" and v == "custom" and a.boughtItems.ctitle))) then out[key] = v end
    end
    if fx.tc and a.boughtItems.ctitle then out.tc = (fx.tc == "none") and "none" or clip(fx.tc, 20) end
    if fx.cp and a.boughtItems.cap then out.cp = (fx.cp == "none") and "none" or clip(fx.cp, 40) end
    if fx.ll and a.boughtItems.login then out.ll = (fx.ll == "none") and "none" or clip(fx.ll, 60) end
    if fx.np and a.boughtItems.nplate then out.np = fx.np end
    if not next(out) then return false, "Nothing to change." end
    return self:Append({ k = "set", fx = out })
end

-- How many re-rolls I used this week, how many I have, and what the next one costs (nil when none are left).
function M:RollInfo()
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local used = tonumber(a.reroll[wk()]) or (a.reroll[wk()] and 1) or 0
    local max = M.ROLL_BASE + (a.rollUp or 0)
    return used, max, (used < max) and M:RollPrice(used + 1) or nil
end
function M:Reroll()
    local used, max, price = self:RollInfo()
    if not price then return false, "You are out of re-rolls this week." end
    local ok, why = enough(price); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = "reroll", arg = tostring(used + 1), amt = price })
    if not done then return false, res end
    return true, res
end

function M:Cheer(to, cid)
    local m = self:Member(to)
    if not m then return false, "Not on the guild roster." end
    if not M.CHEERS[cid or ""] then return false, "Pick a cheer." end
    local rf = self:Fam(m.name)
    if rf == self:MyFam() then return false, "Cheer someone else." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if (a.cheerDay[dy()] or 0) >= 3 then return false, "Three cheers a day is the limit." end
    if a.cheerTo[dy() .. ":" .. rf] then return false, "You already cheered them today." end
    local ok, why = enough(M.CHEER_PRICE); if not ok then return false, why end
    local done, res = self:Append({ k = "cheer", to = m.name, c = cid, amt = M.CHEER_PRICE })
    if not done then return false, res end
    return true, m.name
end

-- Cheers a member got in the last day, newest first: { { from, text }, ... }
function M:CheersFor(name)
    local a = self:Calc().fam[self:Fam(name) or ""]
    local out, t = {}, now()
    for _, c in ipairs(a and a.cheersIn or {}) do
        if t - c.at < DAY and M.CHEERS[c.c] then out[#out + 1] = { at = c.at, from = self:Proper(c.from), text = M.CHEERS[c.c] } end
    end
    table.sort(out, function(x, y) return x.at > y.at end)
    return out
end

-- Buy a keepsake from this week's shop for a guildmate, wrapped, with a note.
function M:GiftKeepsake(to, id, note)
    local K = GuildOS.Keepsakes
    local c = K and K.BY_ID[id or ""]
    local go = (not c) and M.OPT_BY[id or ""]
    local m = self:Member(to)
    if not ((c or go) and m) then return false, "Pick a guildmate and an item." end
    local rf = self:Fam(m.name)
    if rf == self:MyFam() then return false, "Wrap one for someone else." end
    local price
    for _, r in ipairs(self:MyRotation()) do if r.id == id then price = r.price end end
    do local L = self:Limited(); if L and L.id == id then price = L.price end end
    if not price then return false, "That one is not on sale this week." end
    if go then
        local ra = self:Calc().fam[rf or ""]
        if ra and ra.opts[id] then return false, m.name .. " already has that one." end
    elseif self:Bought(m.name)[id] or self:Received(m.name)[id] then return false, m.name .. " already has that one." end
    local ok, why = enough(price + M.WRAP_FEE); if not ok then return false, why end
    local done, res = self:Append({ k = "kgift", to = m.name, arg = id, amt = price + M.WRAP_FEE, note = note })
    if not done then return false, res end
    return true, m.name, c and c.name or go.name
end

function M:ToastHex(name)
    local ok, c = pcall(function() return self:OptRGB(name, "ts") end)
    if ok and c then return string.format("%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) end
    return "FFD700"
end
function M:Badge(name)
    local spent = self:Breakdown(name).spent
    for _, b in ipairs(M.BADGES) do if spent >= b[1] then return b[2], b[3], b[1] end end
    return nil
end
function M:TitleOf(name)
    local fx = self:FlairOf(name)
    if fx.ti == "custom" then return fx.tc end
    local o = fx.ti and M.OPT_BY["ti:" .. fx.ti]
    return o and o.name or nil
end
function M:NameRGB(name)
    local fx = self:FlairOf(name)
    local o = fx.nc and M.OPT_BY["nc:" .. fx.nc]
    if o and o.c then return o.c[1], o.c[2], o.c[3] end
end
-- The colour of one worn option, or nil: M:OptRGB(name, "pg"). Backdrops give { top, bottom }.
function M:OptRGB(name, slot)
    local v = self:FlairOf(name)[slot]
    local o = v and M.OPT_BY[slot .. ":" .. v]
    return o and o.c or nil, v
end

function M:PetPays(foe)
    local f, rf = self:MyFam(), self:Fam(foe)
    if not (f and rf) or f == rf then return false end
    local a, day = self:Calc().fam[f], tostring(dy(now()))
    if not a then return true end
    return (a.earnWk["d" .. day .. ":pet"] or 0) < M.PET_DAY and not a.earned["pet|" .. day .. "|" .. tostring(rf)]
end
function M:PetWin(foe)
    if not self:PetPays(foe) then return false end
    return self:Append({ k = "claim", c = "pet", amt = M.PET_MARKS, arg = tostring(dy(now())), to = foe }) and true or false
end

function M.GrantText(amt, why)
    why = type(why) == "string" and why:gsub("^%s+", ""):gsub("[%s%.]+$", "") or ""
    return "[OutlawOS] Marks received: +" .. amt .. "." .. (why ~= "" and (" Reason: " .. why .. (why:match("[!%?]$") and "" or ".")) or "") .. " (Automated message)"
end

-- Table games: how much more I can lose this Marks week, and the payment when I lose.
function M:GambleLeft()
    local f = self:MyFam()
    local a = f and self:Calc().fam[f]
    return math.max(0, M.GAMBLE.lossWeek - ((a and a.gLost[wk(now())]) or 0))
end
function M:GambleLose(winner, game, tid, stake)
    return self:Append({ k = "gamble", to = winner, arg = game, c = tid, amt = stake })
end

-- A gift. `useAllowance` spends the free thank-you Marks first.
function M:Gift(to, amt, note, poolId, occ)
    if not M.OCCASIONS[occ or ""] then occ = nil end
    local staff = GuildOS:IsOfficer()
    local cap = staff and M.STAFF_GIFT_MAX or M.GIFT_MAX
    amt = int(amt, 1, cap)
    if not amt then return false, "Give between 1 and " .. cap .. " Marks." end
    local m = self:Member(to)
    if not m then return false, "Not on the guild roster." end
    local rf = self:Fam(m.name)
    if rf == self:MyFam() then return false, "You can't send Marks to your own characters." end
    if self:IsGM() then
        -- the Guildmaster's gifts are free: nothing comes off the balance
        local ok, res = self:Append({ k = "gift", to = m.name, amt = amt, gm = true, note = note, pool = poolId, c = occ })
        if not ok then return false, res end
        return true, m.name, amt, 0, true
    end
    local left = self:AllowanceLeft()
    local fromAllow = math.min(amt, left)
    local paid = amt - fromAllow
    if paid > 0 then
        local ok, why = enough(paid); if not ok then return false, why end
    end
    local gave = 0
    if fromAllow > 0 then
        local ok, res = self:Append({ k = "gift", to = m.name, amt = fromAllow, al = true, note = note, pool = poolId, c = occ })
        if not ok then return false, res end
        gave = gave + fromAllow
    end
    if paid > 0 then
        local ok, res = self:Append({ k = "gift", to = m.name, amt = paid, note = note, pool = poolId, c = occ })
        if not ok then return gave > 0, res end
        gave = gave + paid
    end
    return true, m.name, gave, fromAllow
end

function M:StartPool(to, target, why)
    local m = self:Member(to)
    if not m then return false, "Not on the guild roster." end
    if self:Fam(m.name) == self:MyFam() then return false, "Pick a guildmate." end
    target = int(target, 10, 1000)
    if not target then return false, "Set a goal between 10 and 1000 Marks." end
    return self:Append({ k = "poolnew", to = m.name, tgt = target, note = clip(why, M.NOTE_MAX) })
end

function M:Pools()
    local A, out = self:Calc(), {}
    local t = now()
    local mine = self:MyFam()
    for _, a in pairs(A.fam) do
        for _, p in ipairs(a.pool or {}) do
            -- not shown once deleted, and never to the person it is for (it is a surprise)
            if t - p.at <= M.POOL_DAYS * DAY and not A.pdead[p.pid] and self:Fam(p.to) ~= mine then
                out[#out + 1] = { pid = p.pid, to = p.to, target = p.tgt, note = p.note, got = A.pools[p.pid] or 0, at = p.at, by = p.pid:match("^([^:]+)"),
                    n = #(A.pgifts[p.pid] or {}), req = A.preq[p.pid] }
            end
        end
    end
    table.sort(out, function(x, y) return x.at > y.at end)
    return out
end

function M:Bounties()
    local A, out, t = self:Calc(), {}, now()
    for key, b in pairs(A.bounties) do
        if t - b.at <= M.BOUNTY_DAYS * DAY then out[#out + 1] = { key = key, poster = b.poster, dg = b.dg, at = b.at, left = M.BOUNTY_SLOTS - #b.claims, mine = b.claims[self:MyFam() or ""] } end
    end
    table.sort(out, function(x, y) return x.at > y.at end)
    return out
end

-- I cleared the bounty's dungeon since it was posted: claim my 10 Marks.
function M:ClaimBounty(key)
    local A = self:Calc()
    local b = A.bounties[key]
    if not b then return false, "That bounty has ended." end
    if b.poster == self:MyFam() then return false, "You can't claim your own bounty." end
    if b.claims[self:MyFam() or ""] then return false, "You already claimed it." end
    if #b.claims >= M.BOUNTY_SLOTS then return false, "All ten rewards are taken." end
    local found = false
    local j = GuildOS.db and GuildOS.db.journal and GuildOS.db.journal.entries
    for _, e in ipairs(j or {}) do
        if e.type == "dungeon.clear" and (tonumber(e.at) or 0) >= b.at then
            local nm = e.dungeonName or (e.data and e.data.dungeonName) or (e.payload and e.payload.dungeonName)
            if type(nm) == "string" and nm:lower() == b.dg:lower() then found = true; break end
        end
    end
    if not found then return false, "OutlawOS has not logged a clear of " .. b.dg .. " from you since it was posted." end
    return self:Append({ k = "bclaim", b = key })
end

-- Free Marks that come from what I did: streak milestones and events I said yes to.
function M:AutoClaims()
    local e, f = E(), self:MyFam()
    if not (e and f) then return end
    local a = self:Calc().fam[f] or blank()
    local stats = e.MemberStats and e:MemberStats() or {}
    local m = self:Member(f)
    local s = stats[m and m.name or f] or stats[f] or {}
    local weeks = tonumber(s.streakWeeks) or 0
    if not a["c_" .. M.WELCOME.c] then
        local ok = self:Append({ k = "claim", c = M.WELCOME.c, amt = M.WELCOME.amt })
        if ok then
            a["c_" .. M.WELCOME.c] = true
            GuildOS:Print("Welcome gift: " .. M.WELCOME.amt .. " Marks added for updating OutlawOS. Spend them in the Marks Shop.")
        end
    end
    -- once a week: tell me when something on my wishlist is on the shelf
    do
        local st = GuildOS.db and GuildOS.db.settings
        if st and st.wishAlertWk ~= wk() then
            local list = self:WishOnShelf()
            if #list > 0 then
                st.wishAlertWk = wk()
                local K = GuildOS.Keepsakes
                local names = {}
                for _, id in ipairs(list) do local c = K and K.BY_ID[id]; names[#names + 1] = c and c.name or id end
                GuildOS:Print("Marks: this week's shop has " .. table.concat(names, ", ") .. " from your wishlist.")
            end
        end
    end
    for key, cl in pairs(M.STREAK_CLAIMS) do
        if weeks >= cl.weeks and not a["c_" .. key] then self:Append({ k = "claim", c = key, amt = cl.amt }) end
    end
    local Cal = GuildOS.Calendar
    local pk = GuildOS.GetPlayerKey and GuildOS:GetPlayerKey(me())
    local events = Cal and Cal.GetEvents and Cal:GetEvents()
    if type(events) == "table" and pk then
        local t = now()
        local made = 0
        for id, ev in pairs(events) do
            local when = tonumber(ev and ev.when)
            if when and when < t and t - when < 14 * DAY and type(ev.rsvps) == "table" then
                local r = ev.rsvps[pk] or ev.rsvps[pk and pk:lower()]
                local key = "ev:" .. tostring(id):sub(1, 20)
                if r and r.status == "yes" and not a["c_" .. key] and made < 3 then
                    made = made + 1
                    self:Append({ k = "claim", c = key, amt = M.EVENT_MARKS, note = type(ev.title) == "string" and ev.title or (type(ev.name) == "string" and ev.name or nil) })
                    a["c_" .. key] = true
                end
            end
        end
    end
end

----------------------------------------------------------------------
-- Officers: grants and voids
----------------------------------------------------------------------
function M:Grant(name, amt, why)
    if not GuildOS:IsOfficer() then return false, "Officers only." end
    local m = self:Member(name)
    if not m then return false, "Not on the guild roster." end
    amt = int(amt, 1, 500)
    if not amt then return false, "Grant between 1 and 500 Marks." end
    local f = self:Fam(m.name)
    local all = {}
    for k, v in pairs(self:Grants()) do all[k] = v end
    local list = {}
    for _, x in ipairs(all[f] or {}) do list[#list + 1] = x end
    local top = 0
    for _, v in pairs(all) do for _, x in ipairs(type(v) == "table" and v or {}) do if (tonumber(x.id) or 0) > top then top = tonumber(x.id) end end end
    list[#list + 1] = { id = top + 1, at = now(), amt = amt, why = clip(why, 40) or "Officer grant", by = me() }
    all[f] = list
    local e = E()
    if not (e and e:SetShared("marksgrant", all, "ALERT")) then return false, "Could not save." end
    self:Dirty()
    self:AdminLog("Granted " .. amt .. " Marks to " .. m.name .. (why and why ~= "" and (": " .. why) or ""))
    pcall(SendChatMessage, M.GrantText( amt , why) , "WHISPER", nil, m.name)
    return true, m.name
end

-- Void one ledger entry (a refund and an undo): "fam:id" for ledger entries, "grant:id" for grants.
function M:Void(name, id)
    if not GuildOS:IsOfficer() then return false, "Officers only." end
    local m = self:Member(name)
    local f = m and self:Fam(m.name)
    id = tonumber(id)
    if not (f and id) then return false, "Use a member name and an entry number." end
    local all = {}
    for k, v in pairs(self:Voids()) do all[k] = v end
    all[f .. ":" .. id] = true
    local e = E()
    if not (e and e:SetShared("marksvoid", all)) then return false, "Could not save." end
    self:Dirty()
    self:AdminLog("Voided entry " .. id .. " of " .. m.name)
    if GuildOS.Keepsakes then GuildOS.Keepsakes:Forget() end
    return true, m.name
end

----------------------------------------------------------------------
-- What the guild is doing
----------------------------------------------------------------------
function M:Feed(limit)
    local A, out = self:Calc(), {}
    local t = now()
    for _, x in ipairs(A.feed) do
        if t - x.at <= 14 * DAY and #out < (limit or 12) then out[#out + 1] = x end
    end
    return out
end

-- Most generous Outlaws this month: { { name, given }, ... }
function M:Generous(n)
    local A, out = self:Calc(), {}
    local cut = now() - 30 * DAY
    for f, a in pairs(A.fam) do
        local g = 0
        for _, e in ipairs(a.history) do if e.k == "gift" and e.at >= cut then g = g + e.amt end end
        if g > 0 then out[#out + 1] = { name = self:Proper(f), given = g } end
    end
    table.sort(out, function(x, y) if x.given ~= y.given then return x.given > y.given end return x.name < y.name end)
    local r = {}
    for i = 1, math.min(n or 5, #out) do r[i] = out[i] end
    return r
end

-- Every entry of one member, newest first, for the history window.
function M:History(name)
    local f = self:Fam(name)
    local d = self:DB()
    local map = d and d.led[f or ""] or {}
    local voids, list = self:Voids(), {}
    for _, e in pairs(map) do list[#list + 1] = { e = e, void = voids[f .. ":" .. e.id] and true or false } end
    for old, main in pairs(self:OldLedgers()) do
        if main == f then for id, e in pairs(d.led[old]) do if not sameEntry(map[id], e) then list[#list + 1] = { e = e, void = voids[old .. ":" .. e.id] and true or false } end end end
    end
    table.sort(list, function(x, y) return x.e.at > y.e.at end)
    return list, f
end

local function describe(e)
    local K = GuildOS.Keepsakes
    if e.k == "buy" then
        local what = M.ITEMS[e.it] and M.ITEMS[e.it].name or e.it
        if e.it == "keep" then local c = K and K.BY_ID[e.arg or ""]; what = "keepsake " .. (c and c.name or tostring(e.arg)) end
        if e.it == "frame" then what = "frame " .. tostring(e.arg) end
        if e.it == "opt" then local o = M.OPT_BY[e.arg or ""]; what = o and (o.name .. " (" .. M.OPT_SLOT[o.slot].label .. ")") or tostring(e.arg) end
        if e.it == "reroll" then what = "shop re-roll " .. tostring(e.arg or "1") end
        if e.it == "petitem" then local w1 = GuildOS.Pets and GuildOS.Pets.ITEM_BY[e.arg or ""]; what = (w1 and w1[2] or "a battle item") .. " for pet battles" end
        if e.it == "petwear" then local w1 = GuildOS.Pets and GuildOS.Pets.WEAR_BY[e.arg or ""]; what = (w1 and w1.name or "something") .. " for the pets" end
        if e.it == "crate" then what = (M.CRATES[tonumber(e.arg) or 0] or { name = "crate" }).name end
        if e.it == "pass" then what = "Season Pass " .. tostring(e.arg) end
        if e.it == "ptier" then what = "an early Season Pass tier" end
        if e.it == "spick" then local ka = tostring(e.arg); return "Took " .. M.KeyName(ka:match("^frame:") and ka or (ka:gsub("^opt:", ""))) .. " with Shards" end
        if e.it == "swap" then what = "swap " .. tostring(e.arg) .. " for " .. tostring(e.sw) end
        return "Bought " .. tostring(what) .. " (" .. e.amt .. ")"
    elseif e.k == "cdrop" then return "Sent " .. #tostring(e.arg or "") .. " free crate" .. (#tostring(e.arg or "") == 1 and "" or "s") .. " to " .. (e.to == "*" and "everyone" or tostring(e.to))
    elseif e.k == "gift" then return "Gave " .. e.amt .. " to " .. tostring(e.to) .. (e.gm and " (Guildmaster gift)" or "") .. (e.al and " (thank-you Marks)" or "") .. (e.pool and " (group gift)" or "")
    elseif e.k == "claim" then
        local wk = tostring(e.c or ""):match("^streak(%d+)$")
        if wk then return "Reward: " .. wk .. "-week streak (+" .. e.amt .. ")" end
        if M.HEIST_CLAIMS[e.c or ""] then return "The Great Heist: " .. (e.c == "heistcut" and "your cut" or "loot") .. " (+" .. e.amt .. ")" end
        if e.c == M.WELCOME.c then return "Welcome gift: thanks for updating (+" .. e.amt .. ")" end
        if tostring(e.c or ""):match("^free:") then return "Reward: free season track (+" .. e.amt .. ")" end
        if tostring(e.c or ""):match("^pass:") then return "Reward: season pass (+" .. e.amt .. ")" end
        if tostring(e.c or ""):match("^ev:") then return "Reward: event sign-up" .. (e.note and (" - " .. e.note) or "") .. " (+" .. e.amt .. ")" end
        local pre = tostring(e.c or ""):match("^(%a+)")
        if pre == "spin" then return "Lucky Draw: won " .. e.amt .. " (+" .. e.amt .. ")" end
        if pre == "spinx" then return "Lucky Draw extra spin: won " .. e.amt .. " (+" .. e.amt .. ")" end
        if pre == "raid" then return "Raid: signed up early and was there" .. (e.note and (" - " .. e.note) or "") .. " (+" .. e.amt .. ")" end
        if pre == "pet" then return "Pet battle won" .. (e.to and (" against " .. tostring(e.to)) or "") .. " (+" .. e.amt .. ")" end
        if pre == "dgn" then return "Free extra spin: a dungeon with guildmates" end
        if pre == "bbc" then return "Bounty Board clear: a free crate" end
        if pre == "rfc" then return "Raffle entry: a free Plain crate" end
        if pre == "chd" or pre == "chw" or pre == "chm" then return "Challenges done: +" .. e.amt .. " Marks" end
        if pre == "chg" then return "Guild challenge: a free crate" end
        if pre == "xmas" then return "Christmas gift: 5 Winter Veil crates (+" .. e.amt .. ")" end
        if pre == "bday" then return "Guild anniversary: a free Grand crate" end
        if pre == "sk" then local ms = M.SK_MS[e.c]; return "Streak Keeper: " .. (ms and ms[1] or "?") .. " days in a row (+" .. e.amt .. ")" end
        if pre == "back" then return "Welcome back bonus (+" .. e.amt .. ")" end
        if pre == "rec" then return "Recruit stayed: " .. tostring(e.to) .. " (+" .. e.amt .. ")" end
        if pre == "grad" then return "Mentorship finished with " .. tostring(e.to) .. " (+" .. e.amt .. ")" end
        if pre == "craft" then return "Crafted for " .. tostring(e.to) .. " (+" .. e.amt .. ")" end
        if pre == "bank" then return "Guild Bank deposits this week (+" .. e.amt .. ")" end
        if pre == "lad" then return "Season ladder prize (+" .. e.amt .. ")" end
        return "Reward: " .. tostring(e.c) .. " (+" .. e.amt .. ")"
    elseif e.k == "chroll" then return "Challenge re-roll (" .. tostring(e.c) .. ")" .. (e.amt > 0 and (" (-" .. e.amt .. ")") or " (free)")
    elseif e.k == "shout" then return "Shout-out: " .. tostring(e.text) .. " (" .. e.amt .. ")"
    elseif e.k == "bounty" then return "Posted a bounty on " .. tostring(e.dg) .. " (" .. e.amt .. ")"
    elseif e.k == "bclaim" then return "Claimed a bounty reward"
    elseif e.k == "poolnew" then return "Started a group gift for " .. tostring(e.to) .. " (goal " .. tostring(e.tgt) .. ")"
    elseif e.k == "cheer" then return "Cheered " .. tostring(e.to) .. " (" .. e.amt .. ")"
    elseif e.k == "kgift" then local c = K and K.BY_ID[e.arg or ""]; return "Wrapped " .. (c and c.name or tostring(e.arg)) .. " for " .. tostring(e.to) .. " (" .. e.amt .. ")"
    elseif e.k == "wager" then return "Challenged " .. tostring(e.to) .. " to a wager (" .. e.amt .. ")"
    elseif e.k == "waccept" then return "Accepted a wager (" .. e.amt .. ")"
    elseif e.k == "wsnap" then return "Wager report"
    elseif e.k == "undo" then return "Undid a purchase"
    elseif e.k == "set" then return "Changed flair"
    elseif e.k == "wish" then return "Updated wishlist" end
    return e.k
end
M.Describe = describe

-- The history as table rows, newest first: { id, at, text, delta, void, kind }. Entries I sent, Marks that came to me
-- (gifts, grants), and what I claimed.
function M:HistoryRows(name)
    local f = self:Fam(name)
    local A = self:Calc()
    local a = A.fam[f or ""] or blank()
    local list = self:History(name)
    local K = GuildOS.Keepsakes
    local rows = {}
    local function itemName(e)
        if e.it == "keep" then local c = K and K.BY_ID[e.arg or ""]; return c and c.name or tostring(e.arg) end
        if e.it == "frame" then local fr = M.FRAME_BY[e.arg or ""]; return (fr and fr[2] or tostring(e.arg)) .. " frame" end
        if e.it == "opt" then local o = M.OPT_BY[e.arg or ""]; return o and (o.name .. " (" .. M.OPT_SLOT[o.slot].label .. ")") or tostring(e.arg) end
        if e.it == "reroll" then return "Shop re-roll " .. tostring(e.arg or "1") end
        if e.it == "petitem" then local w1 = GuildOS.Pets and GuildOS.Pets.ITEM_BY[e.arg or ""]; return "Pet item: " .. (w1 and w1[2] or tostring(e.arg)) end
        if e.it == "petwear" then local w1 = GuildOS.Pets and GuildOS.Pets.WEAR_BY[e.arg or ""]; return "Pet: " .. (w1 and w1.name or tostring(e.arg)) end
        if e.it == "crate" then return (M.CRATES[tonumber(e.arg) or 0] or { name = "Crate" }).name end
        if e.it == "pass" then local sn = M.SEASONS[e.arg or ""]; return (sn and sn.name or "Season") .. " Pass" end
        return M.ITEMS[e.it] and M.ITEMS[e.it].name or tostring(e.it)
    end
    for _, x in ipairs(list) do
        local e = x.e
        local delta, text = 0, nil
        if e.k == "buy" then
            delta = -e.amt
            if e.it == "swap" then
                local c1, c2 = K and K.BY_ID[e.arg or ""], K and K.BY_ID[e.sw or ""]
                text = "Swapped: " .. (c1 and c1.name or tostring(e.arg)) .. " for " .. (c2 and c2.name or tostring(e.sw))
            elseif e.it == "spick" then
                local ka = tostring(e.arg)
                text = "Shard pick: " .. M.KeyName(ka:match("^frame:") and ka or (ka:gsub("^opt:", ""))) .. " (Shards)"
            else text = "Purchased: " .. itemName(e) end
        elseif e.k == "undo" then text = "Undid a purchase (refunded)"
        elseif e.k == "gift" then
            delta = e.al and 0 or -e.amt
            text = "Gift sent" .. (M.OCCASIONS[e.c or ""] and (" (" .. M.OCCASIONS[e.c]:gsub("[!.]$", "") .. ")") or "") .. ": " .. self:Proper(e.to or "?") .. (e.pool and " (group gift)" or "") .. (e.al and " (thank-you Marks)" or "") .. ((e.note and not e.pool) and (" - " .. e.note) or "")
        elseif e.k == "claim" then delta = e.amt; text = (describe(e):gsub("%s*%([+%-]?%d+%)$", ""))
        elseif e.k == "cheer" then delta = -e.amt; text = "Cheer sent: " .. self:Proper(e.to or "?") .. " - " .. tostring(M.CHEERS[e.c or ""] or "")
        elseif e.k == "kgift" then
            delta = -e.amt; local c = K and K.BY_ID[e.arg or ""]
            text = "Wrapped gift: " .. (c and c.name or tostring(e.arg)) .. " for " .. self:Proper(e.to or "?")
        elseif e.k == "chroll" then delta = -e.amt; text = "Challenge re-roll"
        elseif e.k == "shout" then delta = -e.amt; text = "Shout-out: " .. tostring(e.text)
        elseif e.k == "wager" then delta = -e.amt; text = "Wager stake: challenged " .. self:Proper(e.to or "?")
        elseif e.k == "waccept" then delta = -e.amt; text = "Wager stake: accepted a challenge"
        elseif e.k == "bounty" then delta = -e.amt; text = "Bounty posted: " .. tostring(e.dg)
        elseif e.k == "bclaim" then delta = M.BountyPay(e.at); text = "Reward: bounty cleared"
        elseif e.k == "cdrop" then delta = 0; text = "Sent " .. #tostring(e.arg or "") .. " free crate" .. (#tostring(e.arg or "") == 1 and "" or "s") .. " to " .. (e.to == "*" and "everyone" or tostring(e.to))
        elseif e.k == "cgift" then delta = -e.amt; text = "Gifted a " .. (M.CRATES[tonumber(e.arg) or 0] and M.CRATES[tonumber(e.arg)].name or "crate") .. " to " .. self:Proper(e.to or "?")
        elseif e.k == "gamble" then delta = -e.amt; text = "Lost at " .. tostring(M.GAMBLE.games[e.arg or ""] or "the table") .. " to " .. self:Proper(e.to or "?")
        elseif e.k == "poolnew" then text = "Group gift started: " .. self:Proper(e.to or "?") .. " (goal " .. tostring(e.tgt) .. ")" end
        if text and e.k == "buy" and A.undone[(f or "") .. ":" .. e.id] then delta = 0; text = text .. " - undone" end
        if text then rows[#rows + 1] = { id = e.id, at = e.at, text = text, delta = delta, void = x.void, kind = e.k, free = e.k == "gift" and e.al } end
    end
    -- A gift can arrive as two entries (thank-you Marks, then paid): show it once.
    local merged = {}
    for _, g in ipairs(a.incoming or {}) do
        local key = tostring(g.from) .. "|" .. tostring(g.at) .. "|" .. tostring(g.note)
        local m = merged[key]
        if m then m.delta = m.delta + g.amt
        else
            m = g.gam and { at = g.at, text = "Won at " .. tostring(M.GAMBLE.games[g.gam] or "the table") .. " against " .. self:Proper(g.from), delta = g.amt, kind = "in" } or { at = g.at, text = "Received: " .. (g.oc and (M.OCCASIONS[g.oc]:gsub("[!.]$", "") .. " ") or "") .. "gift from " .. self:Proper(g.from) .. (g.note and g.note ~= "group gift" and (" - " .. g.note) or ""), delta = g.amt, kind = "in" }
            merged[key] = m; rows[#rows + 1] = m
        end
    end
    for _, g in ipairs(a.grantList or {}) do
        rows[#rows + 1] = { at = g.at, text = "Received: " .. (g.why or "Officer grant"), delta = g.amt, kind = "grant" }
    end
    for id, g in pairs(a.gotKeep or {}) do
        local c = K and K.BY_ID[id]
        rows[#rows + 1] = { at = g.at, text = "Received: " .. (c and c.name or id) .. " from " .. self:Proper(g.from) .. (g.note and (" - " .. g.note) or ""), delta = 0, kind = "kgift", free = true }
    end
    table.sort(rows, function(x, y)
        if x.at ~= y.at then return x.at > y.at end
        return (x.id or 1e9) > (y.id or 1e9)
    end)
    return rows, f
end

function M:HistoryLines(name)
    local list, f = self:History(name)
    local out = {}
    for _, x in ipairs(list) do
        out[#out + 1] = string.format("#%d  %s  %s%s", x.e.id, date("%b %d", x.e.at), describe(x.e), x.void and "  [VOIDED]" or "")
    end
    return out, f
end

----------------------------------------------------------------------
-- Keepsakes I bought are mine: they join the collection like any other
----------------------------------------------------------------------
local function wireKeepsakes()
    local K = GuildOS.Keepsakes
    if not (K and K.Extend) or M._wired then return end
    M._wired = true
    K:Extend(shopCatalog(), function(fam, out)
        local f = fam and fam.main and low(fam.main) or nil
        local bought = f and M:Bought(f)
        for id, at in pairs(bought or {}) do
            if K.BY_ID[id] and not out[id] then out[id] = { from = "Marks shop", at = at, bought = true } end
        end
        local ca = f and M:Calc().fam[f]
        if ca and (ca.gWon500 or 0) > 0 and K.BY_ID.tbhigh and not out.tbhigh then out.tbhigh = { from = "Marks table", at = ca.gWon500, bought = true } end
        if ca and (ca.gLost500 or 0) > 0 and K.BY_ID.tblow and not out.tblow then out.tblow = { from = "Marks table", at = ca.gLost500, bought = true } end
        for id, g in pairs(f and M:Received(f) or {}) do
            if K.BY_ID[id] and not out[id] then out[id] = { from = "Gift from " .. M:Proper(g.from), at = g.at, bought = true } end
        end
    end)
    -- the Showcase holds as many as I have slots for
    local limit = K.TogglePin
    function K:TogglePin(id)
        local pins = self:Pins()
        local on = true
        for i, p in ipairs(pins) do if p == id then table.remove(pins, i); on = false; break end end
        if on then
            local cap = M:PinLimit(me())
            while #pins >= cap do table.remove(pins, 1) end
            pins[#pins + 1] = id
        end
        self:PublishPinsSoon()
        return on
    end
end

----------------------------------------------------------------------
-- Sync
----------------------------------------------------------------------
function M:Take(sender, e, live, old)   -- `old`: the key of the sender's ledger from before their main changed
    local f = old or self:Fam(sender)
    local d = self:DB()
    -- Most entries in a ledger batch are ones we already hold: look the id up first, before the costly clean-up.
    if f and d and type(e) == "table" then
        local m0 = d.led[f]
        local id0 = int(e.id, 1, 1000000)
        if m0 and id0 and m0[id0] then return false end
    end
    local c = clean(e)
    if not (f and c and d) then return false end
    local map = d.led[f]
    if not map then map = {}; d.led[f] = map end
    if map[c.id] then return false end
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    if n >= M.LEDGER_MAX then return false end
    map[c.id] = c
    -- Rebuilding every balance from the whole ledger is the costly part, so a batch of other people's entries
    -- is folded in once, a few seconds later. Only what is announced right away needs the fresh figures now.
    if live and c.k == "cdrop" then self:Dirty() else self:DirtyLater() end
    if live and now() - c.at < 180 then self:Announce(f, c) end
    if live and c.k == "wager" and now() - c.at < 600 and self:Fam(c.to) and self:Fam(c.to) == self:MyFam() then
        GuildOS:Print(self:Proper(f) .. " challenged you to a " .. c.amt .. "-Mark wager on who gains more Notoriety this week. Open the Shop's Perks page to answer (3 days).")
    end
    return true
end

-- A line in chat about something that just happened (never about my own doing).
function M:Announce(f, c)
    local who = self:Proper(f)
    -- the colour needs the figures (a rebuild if they are stale), so it is worked out only for a line that prints
    local hx0
    local function HXf() if not hx0 then hx0 = self:ToastHex(f) end return hx0 end
    if c.k == "gift" and c.to and self:Fam(c.to) == self:MyFam() and not c.pool then
        GuildOS:Print("|cff" .. HXf() .. "Marks:|r " .. who .. " sent you " .. c.amt .. " Marks" .. (M.OCCASIONS[c.c or ""] and (" - " .. M.OCCASIONS[c.c]) or "") .. (c.note and (": " .. c.note) or "") .. ".")
    elseif c.k == "cheer" and c.to and self:Fam(c.to) == self:MyFam() and M.CHEERS[c.c or ""] then
        GuildOS:Print("|cff" .. HXf() .. "Cheer from " .. who .. ":|r " .. M.CHEERS[c.c])
    elseif c.k == "kgift" and c.to and self:Fam(c.to) == self:MyFam() then
        local K = GuildOS.Keepsakes; local kc = K and K.BY_ID[c.arg or ""]
        GuildOS:Print("|cff" .. HXf() .. "Marks:|r " .. who .. " wrapped a keepsake for you" .. (kc and (": " .. kc.name) or "") .. (c.note and (" - " .. c.note) or "") .. ". It is in your collection.")
    elseif c.k == "cdrop" and c.at <= now() + 1 and f ~= self:MyFam() and (c.to == "*" or self:Fam(c.to) == self:MyFam()) then
        local S2, G = self:Calc().staffSets()
        if G[f] or S2[f] then GuildOS:Print("|cff" .. HXf() .. "Marks:|r " .. who .. " sent you " .. #tostring(c.arg or "") .. " free crate" .. (#tostring(c.arg or "") == 1 and "" or "s") .. (c.note and (": " .. c.note) or "") .. "! Open " .. (#tostring(c.arg or "") == 1 and "it" or "them") .. " in Shop > Inventory.") end
    elseif c.k == "shout" and c.text then
        GuildOS:Print("|cff" .. HXf() .. "Marks shout-out from " .. who .. ":|r " .. c.text)
    elseif c.k == "bounty" and c.dg then
        GuildOS:Print("|cff" .. HXf() .. "Marks bounty:|r " .. who .. " posted a bounty on " .. c.dg .. ". The first ten members to clear it get " .. M.BOUNTY_PAY3 .. " Marks. (/outlawos marks)")
    elseif c.k == "buy" and c.it == "crate" and f ~= self:MyFam() then
        self:CrateHeard(f, c)
    end
end

-- A guildmate opened a crate. Its result needs the whole guild's figures worked out again, so openings are
-- gathered and looked at together, at most once every CRATE_LOOK seconds (a busy evening brings dozens a minute),
-- and not at all while no pop-up could show and none of them can hold a voucher big enough for the chat line.
-- Only openings from the last minute count: nothing from while this player was away.
M.CRATE_LOOK, M.CRATE_FRESH = 10, 60
function M:CrateHeard(f, c)
    if now() - c.at > M.CRATE_FRESH then return end
    local q = self._crateQ or {}
    self._crateQ = q
    q[#q + 1] = { f = f, c = c }
    if self._crateWait then return end
    self._crateWait = true
    local t = GetTime and GetTime() or 0
    local wait = math.max(0.5, M.CRATE_LOOK - (t - (self._crateAt or -M.CRATE_LOOK)))
    local function go() self:CrateLook() end
    if C_Timer and C_Timer.After then C_Timer.After(wait, go) else go() end
end

function M:CrateLook()
    local q = self._crateQ or {}
    self._crateQ, self._crateWait = nil, nil
    self._crateAt = GetTime and GetTime() or 0
    local CO = GuildOS.CrateOpen
    local pop = CO and CO.CanWatch and CO:CanWatch()
    local need = pop and #q > 0
    if not need then
        for _, o in ipairs(q) do
            for tier = 1, #M.GOLD_CHANCE do
                if (self:GoldRoll(o.c, tier) or 0) >= 1000 then need = true end
            end
        end
    end
    if not need then return end
    self:Rebuild(function() self:CrateTell(q) end)
end

function M:CrateTell(q)
    local CO = GuildOS.CrateOpen
    for _, o in ipairs(q) do
        local got = self:CrateResult(o.f, o.c.at)
        if got then
            local who = self:Proper(o.f)
            if CO and now() - o.c.at <= M.CRATE_FRESH + M.CRATE_LOOK then CO:Watch(who, got.tier, got.prize, got.gold) end
            if got.gold and got.gold >= 1000 then
                GuildOS:Print("|cff" .. self:ToastHex(o.f) .. "Marks:|r " .. who .. " just won a " .. M:GoldText(got.gold) .. " Guild Bank voucher from a crate!")
            end
        end
    end
end

-- The crate opened by family f at time `at`, as worked out from the ledger: { at, tier, prize } or nil.
function M:CrateResult(f, at)
    local a = self:Calc().fam[f or ""]
    if not (a and a.crates) then return nil end
    for i = #a.crates, 1, -1 do if a.crates[i].at == at then return a.crates[i] end end
    return nil
end

function M:OnSync(env, sender)
    local who = low(sender)
    if not who or type(env) ~= "table" then return end
    if env.act == "pull" or env.act == "have" then
        if who == low(me()) then return end
        local q = type(env.data) == "table" and env.data or {}
        local LS = GuildOS.LoginSync
        self:AnswerLedger(q.h, tonumber(q.cap), who, q.w == 1 and LS and LS:CanDirect() and sender or nil)
        if q.o == 1 and LS and LS:CanDirect() then self:AnswerOld(q.h, sender) end
        return
    end
    if who == low(me()) then return end
    local d = env.data
    if type(d) ~= "table" then return end
    -- 2.46.01: somebody logged in and says in one line how long their ledger is. Whoever has less of it asks them.
    if env.act == "own" then
        local f, db = self:Fam(sender), self:DB()
        local n, top, sum = tonumber(d.n), tonumber(d.top), tonumber(d.sum)
        if not (f and db and n and top and sum) then return end
        local n2, top2, sum2 = 0, 0, 0
        if db.led[f] then n2, top2, sum2 = digestOf(db.led[f]) end
        if (n2 == n and sum2 == sum) or n2 > n or n2 >= M.LEDGER_MAX then return end
        self._ownAsked = self._ownAsked or {}
        local mark = n .. ":" .. sum
        if self._ownAsked[f] == mark then return end   -- asked for this very ledger already
        self._ownAsked[f] = mark
        C_Timer.After(1 + math.random() * 20, function()
            self:Publish("pull", { h = n2 > 0 and (";" .. f .. "=" .. n2 .. ":" .. top2 .. ":" .. sum2 .. ";") or ";", cap = M.LEDGER_MAX, w = 1 }, "BULK", nil, sender)
        end)
        return
    end
    if env.act == "ownold" then
        local db, old, n, sum = self:DB(), low(d.f), tonumber(d.n), tonumber(d.sum)
        -- only the sender's own: a character of theirs that is an alt now
        if not (db and old and n and sum and old ~= self:Fam(sender) and self:FamOfKey(old) == self:Fam(sender)) then return end
        local n2, top2, sum2 = digestOf(db.led[old] or {})
        if n2 >= n or sum2 == sum then return end
        self._ownAsked = self._ownAsked or {}
        local mark = n .. ":" .. sum
        if self._ownAsked[old] == mark then return end
        self._ownAsked[old] = mark
        C_Timer.After(1 + math.random() * 20, function()
            local mine = self:Fam(sender)
            local n3, top3, sum3 = digestOf(db.led[mine or ""] or {})
            self:Publish("pull", { h = ";" .. mine .. "=" .. n3 .. ":" .. top3 .. ":" .. sum3 .. ";" .. old .. "=" .. n2 .. ":" .. top2 .. ":" .. sum2 .. ";", cap = M.LEDGER_MAX, w = 1, o = 1 }, "BULK", nil, sender)
        end)
        return
    end
    if env.act == "sk" then
        local n, day = tonumber(d.n), tonumber(d.day)
        local f = self:Fam(sender); local db = self:DB()
        if n and day and f and db and n >= 1 and n <= 400 and day <= dy(now()) + 1 then
            db.streaks = type(db.streaks) == "table" and db.streaks or {}
            db.streaks[f] = { n = math.floor(n), day = math.floor(day) }
            if M.onChange then pcall(M.onChange) end
        end
        return
    end
    local any = false
    if env.act == "e" then
        any = self:Take(sender, d.e, true)
    elseif env.act == "led" and type(d.list) == "table" then
        for i, e in ipairs(d.list) do
            if i > 40 then break end
            any = self:Take(sender, e, false) or any
        end
    end
    if env.act == "oled" and type(d.list) == "table" then
        local old = low(d.f)
        if old and old ~= self:Fam(sender) and self:FamOfKey(old) == self:Fam(sender) then
            for i, e in ipairs(d.list) do
                if i > 40 then break end
                any = self:Take(sender, e, false, old) or any
            end
        end
    end
    if any then
        if GuildOS.Keepsakes then GuildOS.Keepsakes:Forget() end
        self:DirtyLater(true)
    end
end

----------------------------------------------------------------------
-- Perks: crates, the Season Pass, rival wagers, tips, profile sounds
----------------------------------------------------------------------
-- What a crate of this tier can hold that family `a` does not own yet, in a fixed order (so every client picks alike).
-- Only what the family bought itself counts as owned; gifts from others are ignored so the order of ledgers never matters.
function M:CratePool(tier, a, at)
    -- from M.ODDS_FROM every crate draws from everything (the rarity table decides what is likely); earlier crates keep their old pools
    if tier ~= 5 and (at or now()) >= M.ODDS_FROM then tier = 5 end
    -- The full sorted list of a tier is built once per rebuild of the figures; what the family owns is dropped per call.
    local pb = self._poolBase
    if not pb then pb = {}; self._poolBase = pb end
    local base = pb[tier]
    if not base then
        base = {}
        local function slotWanted(price)
            if tier == 1 then return price <= 80 end
            if tier == 2 then return price > 80 and price <= 120 end
            if tier == 3 then return price > 120 and price <= 150 end
            if tier == 4 then return price > 150 and price < 400 end
            return tier == 5
        end
        for _, sl in ipairs(M.OPT_SLOTS) do
            for _, o in ipairs(sl.list) do
                local key = sl.key .. ":" .. o[1]
                if slotWanted(M.OptPrice(key) or sl.price) and not M.OPT_NOBUY[key] then base[#base + 1] = { "opt:" .. key, "opts", key } end
            end
        end
        if tier == 4 or tier == 5 then
            for _, fr in ipairs(M.FRAMES) do base[#base + 1] = { "frame:" .. fr[1], "frames", fr[1] } end
        end
        for _, r in ipairs(SHOP_KEEPS) do
            local rar = r[3]
            local want = (tier == 1 and rar == "common") or (tier == 2 and rar == "uncommon") or (tier == 3 and rar == "rare") or (tier == 4 and rar == "epic") or tier == 5
            if want then base[#base + 1] = { "keep:" .. r[1], "keep", r[1] } end
        end
        table.sort(base, function(x, y) return x[1] < y[1] end)
        pb[tier] = base
    end
    local out = {}
    for i = 1, #base do
        local b = base[i]
        if not (a and a[b[2]] and a[b[2]][b[3]]) then out[#out + 1] = b[1] end
    end
    return out
end

function M:PoolKeys()      -- everything a crate can hold: { prize, where it is kept, its key there }
    if not (self._poolBase and self._poolBase[5]) then self:CratePool(5, nil) end
    return self._poolBase[5]
end
-- What family `a` could still get from the whole pool, without making the list: `n`, how many items, and Of(rarity), those of one
-- rarity in the pool's order. The same items in the same order as CratePool(5, a), taken when the view is made: Of() keeps
-- its answer, so a prize handed to the family afterwards still counts as one it could get.
local PoolView = {}
PoolView.__index = PoolView
function PoolView:Of(rar)
    local got = self.lists[rar]
    if got then return got end
    got = {}
    local a = self.a
    for _, b in ipairs(self.ix.by[rar] or {}) do
        if not (a[b[2]] and a[b[2]][b[3]]) then got[#got + 1] = b[1] end
    end
    self.lists[rar] = got
    return got
end
function M:PoolView(a)
    if not (self._poolBase and self._poolBase[5]) then self:CratePool(5, nil) end
    local base = self._poolBase[5]
    local ix = self._poolBase.ix
    if not ix then
        ix = { by = {}, has = { opts = {}, frames = {}, keep = {} } }
        for _, b in ipairs(base) do
            local r = self:PrizeRarity(b[1])
            ix.by[r] = ix.by[r] or {}
            ix.by[r][#ix.by[r] + 1] = b
            ix.has[b[2]][b[3]] = (ix.has[b[2]][b[3]] or 0) + 1
        end
        self._poolBase.ix = ix
    end
    local n = #base
    for _, kind in ipairs(POOL_KINDS) do
        local has = ix.has[kind]
        for k, v in pairs(a[kind] or {}) do if v and has[k] then n = n - has[k] end end
    end
    return setmetatable({ a = a, ix = ix, n = n, lists = {} }, PoolView)
end

local RARITY_LETTER = { common = "C", uncommon = "U", rare = "R", epic = "E", legendary = "L" }
-- Settings > "Rarity letters": a letter after an item's name ([C] to [L]) for players who cannot tell the colours apart.
function M:RarityTag(r)
    local st = GuildOS.db and GuildOS.db.settings
    if st and st.rarityMarks and RARITY_LETTER[r] then return " [" .. RARITY_LETTER[r] .. "]" end
    return ""
end
function M:PrizeName(prize)
    return self:PrizeNameRaw(prize) .. self:RarityTag(self:PrizeRarity(prize))
end
function M:PrizeNameRaw(prize)
    local kind, p1, p2 = tostring(prize or ""):match("^(%a+):(%w+):?(%w*)$")
    if kind == "opt" then local o = M.OPT_BY[p1 .. ":" .. p2]; return o and (o.name .. " (" .. M.OPT_SLOT[o.slot].label .. ")") or prize end
    if kind == "frame" then local fr = M.FRAME_BY[p1]; return (fr and fr[2] or p1) .. " frame" end
    if kind == "keep" then local K = GuildOS.Keepsakes; local c = K and K.BY_ID[p1]; return c and c.name or p1 end
    if kind == "shards" then return (M.DUPE_SHARDS[p1] or 0) .. " Shards (you own every " .. p1:gsub("^%l", string.upper) .. ")" end
    return tostring(prize)
end

-- Fixed chance of each rarity in each crate (percent, by tier 1 Plain to 5 Kingpin). Every crate can give every rarity: it first
-- rolls a rarity from this table, then picks one item you do not own yet of that rarity from the whole pool. If you own everything of a rarity, the rest share its
-- chance in the same proportions. Crates opened before M.ODDS_FROM keep the old pick (every item in the pool equally likely).
M.CRATE_ODDS = {
    { common = 70, uncommon = 22, rare = 6, epic = 1.5, legendary = 0.5 },
    { common = 45, uncommon = 33, rare = 16, epic = 5, legendary = 1 },
    { common = 25, uncommon = 35, rare = 28, epic = 10, legendary = 2 },
    { common = 10, uncommon = 25, rare = 38, epic = 23, legendary = 4 },
    { common = 5, uncommon = 18, rare = 40, epic = 30, legendary = 7 },
    { common = 15, uncommon = 30, rare = 33, epic = 17, legendary = 5 },   -- 6: the Festival crate sits between Gilded and Grand
}
M.ODDS_FROM = 1797402700
-- From M.ODDS3_FROM (17 Dec 2026 08:30 UTC): no Commons in the Grand crate, and no Commons or Uncommons in the Kingpin and Festival
-- crates. Crates opened before then keep the table above. GM: change the numbers here (each row is a percentage, any total works).
M.ODDS3_FROM = 1797496200
M.CRATE_ODDS3 = {
    M.CRATE_ODDS[1], M.CRATE_ODDS[2], M.CRATE_ODDS[3],
    { common = 0, uncommon = 28, rare = 41, epic = 26, legendary = 5 },
    { common = 0, uncommon = 0, rare = 52, epic = 39, legendary = 9 },
    { common = 0, uncommon = 0, rare = 62, epic = 31, legendary = 7 },
}
function M.OddsFor(tier, at)
    if (at or now()) >= M.ODDS3_FROM then return M.CRATE_ODDS3[tier] or M.CRATE_ODDS[tier] or {} end
    return M.CRATE_ODDS[tier] or {}
end
M.RARITIES = { "common", "uncommon", "rare", "epic", "legendary" }
-- "Crimson (Collection stand), Rare" in the colour of its rarity (the Recent Doings feed).
M.RARITY_HEX = { common = "a6a6b3", uncommon = "59cc66", rare = "5999ff", epic = "b86bff", legendary = "ff9926" }
function M.RarityColored(rar, text)
    rar = M.RARITY_HEX[rar] and rar or "common"
    return "|cff" .. M.RARITY_HEX[rar] .. tostring(text) .. ", " .. rar:sub(1, 1):upper() .. rar:sub(2) .. "|r"
end
function M:PrizeRarity(prize)
    local memo = self._rarMemo
    if not memo then memo = {}; self._rarMemo = memo end
    local hit = memo[prize]
    if hit then return hit end
    local kind, p1, p2 = tostring(prize or ""):match("^(%a+):(%w+):?(%w*)$")
    local r, keep = "common", true
    if kind == "opt" then r = M.KeyRarity(p1 .. ":" .. p2)
    elseif kind == "frame" then r = "rare"
    elseif kind == "keep" then
        local K = GuildOS.Keepsakes; local c = K and K.BY_ID[p1]
        r = c and c.rarity or "common"
        keep = c ~= nil
    elseif kind == "shards" then r = M.RARITY_RANK[p1] and p1 or "common"
    end
    if keep and prize ~= nil then memo[prize] = r end
    return r
end
-- The chance of each rarity for a pool: { { rarity, percent, items }, ... } from common up.
function M:RarityOdds(tier, list)
    local cnt = {}
    for _, pz in ipairs(list) do local r = self:PrizeRarity(pz); cnt[r] = (cnt[r] or 0) + 1 end
    local odds, w, tot = M.CRATE_ODDS[tier] or {}, {}, 0
    for _, r in ipairs(M.RARITIES) do if cnt[r] then w[r] = odds[r] or 1; tot = tot + w[r] end end
    local out = {}
    for _, r in ipairs(M.RARITIES) do if cnt[r] and tot > 0 then out[#out + 1] = { r, 100 * w[r] / tot, cnt[r] } end end
    return out
end
-- h picks the rarity first, then the item of that rarity (the same on every client).
function M:PickPrize(tier, list, h)
    local odds = self:RarityOdds(tier, list)
    if #odds == 0 then return list[(h % #list) + 1] end
    local roll, acc, pick = (h % 100000) / 1000, 0, odds[#odds][1]
    for _, o in ipairs(odds) do acc = acc + o[2]; if roll < acc then pick = o[1]; break end end
    local bucket = {}
    for _, pz in ipairs(list) do if self:PrizeRarity(pz) == pick then bucket[#bucket + 1] = pz end end
    local h2 = (h * 16807 + 7) % 2147483647
    return bucket[(h2 % #bucket) + 1]
end

-- Crate rules from M.ODDS2_FROM on:
--  * the rarity is always rolled from M.CRATE_ODDS over all five rarities (it no longer shifts when you own a lot);
--  * if you own every item of the rolled rarity, the crate pays Shards instead (M.DUPE_SHARDS), a "shards:<rarity>" prize;
--  * pity counts per crate: after M.PITY_BY[tier] crates of that kind without a Rare or better, the next one rolls only Rare or better.
M.ODDS2_FROM = 1797491700
M.PITY_BY = { 10, 8, 6, 5, 4, 5 }
M.DUPE_SHARDS = { common = 30, uncommon = 60, rare = 110, epic = 200, legendary = 400 }
M.RARITY_RANK = { common = 1, uncommon = 2, rare = 3, epic = 4, legendary = 5 }
function M:PityNeed(tier) return M.PITY_BY[tier] or M.PITY end

-- Festival crate windows (UTC seconds, server midnights), in date order and not overlapping. A window never starts before the crate
-- rules above (M.ODDS2_FROM), so every client is on the same rules when it opens. `art` names the pictures Media\mk_hol_<art>_c/_o/_b.tga.
-- Add next year's windows to the end (new keys).
M.FEST_CRATES = {
    { key = "wv26", art = "winterveil",  name = "Winter Veil",        from = 1797400800, to = 1798956000 },   -- Dec 16 2026 to Jan 3 2027
    { key = "lv27", art = "love",        name = "Love is in the Air", from = 1801461600, to = 1802671200 },   -- Feb 1 to Feb 15
    { key = "ln27", art = "lunar",       name = "Lunar Festival",     from = 1802671200, to = 1803276000 },   -- Feb 15 to Feb 22
    { key = "ng27", art = "noblegarden", name = "Noblegarden",        from = 1805518800, to = 1806987600 },   -- Mar 20 to Apr 6
    { key = "ms27", art = "midsummer",   name = "Midsummer",          from = 1813554000, to = 1814850000 },   -- Jun 21 to Jul 6
    { key = "he27", art = "hallows",     name = "Hallow's End",       from = 1823835600, to = 1825045200 },   -- Oct 18 to Nov 1 2027
}
M.FEST_GIFT_COUNT = 3
M.FEST_GIFT_GRACE = 7 * DAY      -- a free festival crate can still be opened this long after its festival ends
local function festStart(w) return math.max(w.from, M.ODDS2_FROM) end
-- The window on sale at time t, or nil.
function M:FestAt(t)
    t = t or now()
    for _, w in ipairs(M.FEST_CRATES) do if t >= festStart(w) and t < w.to then return w end end
    return nil
end
function M:FestNow() return self:FestAt(now()) end
local function span(s)
    s = math.max(0, math.floor(s))
    local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
    if d > 0 then return d .. "d " .. h .. "h" end
    if h > 0 then return h .. "h " .. m .. "m" end
    return m .. "m"
end
-- One line for the Crates page: what is on sale and for how long, or when the next festival crate starts.
function M:FestCountdown()
    local t = now()
    local cur = self:FestAt(t)
    if cur then return cur.name .. " crate on sale: ends in " .. span(cur.to - t) .. ". Everyone gets three free (check your Inventory)." end
    for _, w in ipairs(M.FEST_CRATES) do
        local st = festStart(w)
        if st > t then return "Next festival crate: " .. w.name .. ", in " .. span(st - t) .. "." end
    end
    return nil
end
-- The window whose art a tier-6 crate shows: the one on sale, else the one that ended last, else the next one.
function M:FestArt()
    local t, best = now(), nil
    local cur = self:FestAt(t)
    if cur then return cur end
    for _, w in ipairs(M.FEST_CRATES) do if w.from <= t then best = w end end
    return best or M.FEST_CRATES[1]
end
function M:FestByKey(key)
    for _, w in ipairs(M.FEST_CRATES) do if w.key == key then return w end end
    return nil
end
-- The free crate for a festival is the fixed key "fest:<window key>". It is good from the window start to its end plus the grace.
function M:FestGiftValid(key, at)
    local w = M:FestByKey(tostring(key or ""):match("^fest:(%w+)") or "")
    return w and at and at >= festStart(w) and at < w.to + M.FEST_GIFT_GRACE or false
end
-- One free Plain crate a day (2.07.06). Key "daily:<day>"; it can be opened only on that UTC day (the same day the daily
-- Marks use), so missed ones never stack up.
function M:DailyGiftValid(key, at)
    local d = tonumber(tostring(key or ""):match("^daily:(%d+)$"))
    return d and at and at >= M.ODDS2_FROM and math.floor(at / DAY) == d or false
end
function M:DailyGift(key)
    local d = tonumber(tostring(key or ""):match("^daily:(%d+)$"))
    if not d then return nil end
    return { key = key, from = "the Guildmaster", tier = 1, at = d * DAY, daily = true,
        note = "Your free Plain crate for today. It does not keep, so open it before the day ends." }
end
function M:FestGift(key)
    local w = M:FestByKey(tostring(key or ""):match("^fest:(%w+)") or "")
    if not w then return nil end
    return { key = key, from = "the Guildmaster", tier = 6, at = festStart(w), fest = w.key,
        note = "A free " .. w.name .. " crate for everyone (three each). Happy " .. w.name .. "!" }
end
-- Picture names: the five normal crates use M.CRATE_ICON / M.CRATE_OPEN; tier 6 takes the festival's art.
function M:CrateIcon(tier)
    if tier == 6 then local w = self:FestArt(); return "mk_hol_" .. (w and w.art or "winterveil") .. "_c" end
    return M.CRATE_ICON[tier] or "mk_pk_c1"
end
function M:CrateOpenIcon(tier)
    if tier == 6 then local w = self:FestArt(); return "mk_hol_" .. (w and w.art or "winterveil") .. "_o" end
    return M.CRATE_OPEN[tier] or "mk_pko_1"
end
function M:CrateBadge()
    local w = self:FestArt(); return "mk_hol_" .. (w and w.art or "winterveil") .. "_b"
end
-- A rarity roll for a crate. pityOn limits it to Rare or better (the table keeps its proportions).
function M:RollRarity(tier, h, pityOn, at)
    local odds, tot, w = M.OddsFor(tier, at), 0, {}
    for _, r in ipairs(M.RARITIES) do
        local x = odds[r] or 0
        if pityOn and M.RARITY_RANK[r] < 3 then x = 0 end
        w[r] = x; tot = tot + x
    end
    if tot <= 0 then return "common" end
    local roll, acc = (h % 100000) / 1000 * tot / 100, 0
    for _, r in ipairs(M.RARITIES) do
        acc = acc + w[r]
        if w[r] > 0 and roll < acc then return r end
    end
    for i = #M.RARITIES, 1, -1 do if w[M.RARITIES[i]] > 0 then return M.RARITIES[i] end end
    return "common"
end
-- The chance (in percent) that this crate gave this prize: its rarity's share, split over the items of that rarity you did not own
-- (the week's Featured item counts extra). Nil for crates opened before the current rules.
function M:PrizeChance(tier, list, prize, pityOn, at, pool)
    if not (at and at >= M.ODDS2_FROM) then return nil end
    local odds, tot = M.OddsFor(tier, at), 0
    for _, r in ipairs(M.RARITIES) do
        local x = odds[r] or 0
        if pityOn and M.RARITY_RANK[r] < 3 then x = 0 end
        tot = tot + x
    end
    if tot <= 0 then return nil end
    local rar = self:PrizeRarity(prize)
    local share = 100 * ((pityOn and M.RARITY_RANK[rar] < 3) and 0 or (odds[rar] or 0)) / tot
    local n, feat, hasFeat = 0, self:FeaturedPrize(at), false
    for _, pz in ipairs(pool and pool:Of(rar) or list) do
        if self:PrizeRarity(pz) == rar then n = n + 1; if pz == feat then hasFeat = true end end
    end
    if n == 0 then return share, share, 0 end          -- shards: the whole rarity share
    local w = n + (hasFeat and (M.FEATURED_MULT - 1) or 0)
    local mine = (prize == feat) and M.FEATURED_MULT or 1
    return share * mine / w, share, n
end
-- "(Rare 16%, this item 0.1%)": the chance of the rarity first, then of that one item among those of its rarity you could still get.
-- (The item alone looks wrong: a Common from a Plain crate is likely, yet each of the 27 Commons is only about 2.6%.)
local function pctNum(x) return string.format(x < 0.1 and "%.2f%%" or (x < 10 and "%.1f%%" or "%.0f%%"), x) end
function M.PctText(p, share, rar, n)
    if not p then return "" end
    if not (share and rar) then return " (" .. pctNum(p) .. ")" end
    local rn = rar:sub(1, 1):upper() .. rar:sub(2)
    if not n or n <= 0 then return " (" .. rn .. " " .. pctNum(share) .. ")" end
    return " (" .. rn .. " " .. pctNum(share) .. ", this item " .. pctNum(p) .. ")"
end
-- The prize for a crate: an item you do not own of the rolled rarity, or Shards when you own them all. Returns prize, rarity.
-- `pool` (M:PoolView) stands for `list` when given.
function M:RollCrate(tier, list, h, pityOn, at, pool)
    local rar = self:RollRarity(tier, h, pityOn, at)
    local bucket = pool and pool:Of(rar) or {}
    if not pool then
        for _, pz in ipairs(list) do if self:PrizeRarity(pz) == rar then bucket[#bucket + 1] = pz end end
    end
    if #bucket == 0 then return "shards:" .. rar, rar end
    local h2 = (h * 16807 + 7) % 2147483647
    -- the week's featured item (if you do not own it and it is of the rolled rarity) counts M.FEATURED_MULT times in the pick
    local feat = at and self:FeaturedPrize(at)
    if feat then
        for _, pz in ipairs(bucket) do
            if pz == feat then
                local pick = h2 % (#bucket + M.FEATURED_MULT - 1)
                if pick >= #bucket then return feat, rar end
                return bucket[pick + 1], rar
            end
        end
    end
    return bucket[(h2 % #bucket) + 1], rar
end

-- The Featured prize: one Rare, Epic or Legendary item per Marks week, the same on every client. Its chance inside its rarity is
-- multiplied by M.FEATURED_MULT (GM: change it here; 1 turns it off). Crates opened before M.ODDS2_FROM are not affected.
M.FEATURED_MULT = 2
local featCache = {}
function M:FeaturedPrize(at)
    at = at or now()
    if at < M.ODDS2_FROM or M.FEATURED_MULT <= 1 then return nil end
    local w = wk(at)
    if featCache[w] ~= nil then return featCache[w] or nil end
    local pool = {}
    for _, pz in ipairs(self:CratePool(5, nil, at)) do
        if (M.RARITY_RANK[self:PrizeRarity(pz)] or 1) >= 3 then pool[#pool + 1] = pz end
    end
    local pick = false
    if #pool > 0 then
        local h = (w * 48271 + 12345) % 2147483647
        h = (h * 16807 + 7) % 2147483647
        pick = pool[(h % #pool) + 1]
    end
    featCache[w] = pick
    return pick or nil
end
-- The fixed table for display: { { rarity, percent, itemsLeft, dupeShards }, ... } for crate `tier` and what family `a` owns.
function M:CrateTable(tier, a)
    local cnt = {}
    for _, pz in ipairs(self:CratePool(tier, a)) do local r = self:PrizeRarity(pz); cnt[r] = (cnt[r] or 0) + 1 end
    local out, odds = {}, M.OddsFor(tier)
    for _, r in ipairs(M.RARITIES) do out[#out + 1] = { r, odds[r] or 0, cnt[r] or 0, M.DUPE_SHARDS[r] } end
    return out
end

function M:PrizeRank(prize)
    local memo = self._rankMemo
    if not memo then memo = {}; self._rankMemo = memo end
    local hit = memo[prize]
    if hit then return hit end
    local kind, p1, p2 = tostring(prize or ""):match("^(%a+):(%w+):?(%w*)$")
    local rk, keep = 0, true
    if kind == "opt" then
        local op = M.OptPrice(p1 .. ":" .. p2) or 0
        rk = (op > 150) and 3 or ((op > 100) and 2 or 1)
    elseif kind == "frame" then rk = 2
    elseif kind == "keep" then
        local K = GuildOS.Keepsakes; local c = K and K.BY_ID[p1]
        local r = c and c.rarity
        rk = r == "epic" and 3 or (r == "rare" and 2 or (r == "uncommon" and 1 or 0))
        keep = c ~= nil
    end
    if keep and prize ~= nil then memo[prize] = rk end
    return rk
end

-- 5 crates of one kind for the price of 4, once a Marks week. Returns true, { { name, prize, gold }, ... }.
function M:BuyBundle(tier)
    local cr = M.CRATES[tier or 0]
    if not cr or tier == 6 then return false, "Pick a crate." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if a.bundleUsed[wk()] then return false, "You already used this week's bundle." end
    if #self:CratePool(tier, a) < 5 and now() < M.ODDS2_FROM then return false, "A bundle needs at least 5 items you do not own yet in that crate." end
    local ok, why = enough(cr.price * 4); if not ok then return false, why end
    local out = {}
    for i = 1, 4 do
        local ok2, name, prize, gold = self:BuyCrate(tier)
        if not ok2 then return #out > 0 and true or false, #out > 0 and out or name end
        out[#out + 1] = { name = name, prize = prize, gold = gold }
    end
    local ok3, name, prize, gold = self:BuyCrate(tier, true)
    if ok3 then out[#out + 1] = { name = name, prize = prize, gold = gold } end
    return true, out
end

function M:BuyCrate(tier, free, giftKey)
    local cr = M.CRATES[tier or 0]
    if not cr then return false, "Pick a crate." end
    if tier == 6 and not giftKey and not self:FestNow() then return false, "The Festival crate is on sale only while a festival runs." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if #self:CratePool(tier, a) == 0 and now() < M.ODDS2_FROM then return false, "You already own everything this crate can hold." end
    local price, tag = cr.price, nil
    if giftKey then price, tag = 0, "g:" .. giftKey
    elseif free then price, tag = 0, "bundle"
    elseif a.crateDisc and tier ~= 6 then price, tag = self:DiscPrice(cr.price), "disc" end
    local ok, why = enough(price); if not ok then return false, why end
    local before = #a.crates
    local done, res = self:Append({ k = "buy", it = "crate", arg = tostring(tier), amt = price, c = tag })
    if not done then return false, res end
    local a2 = self:Calc().fam[self:MyFam() or ""] or blank()
    local got = a2.crates[#a2.crates]
    if not (got and #a2.crates > before) then return false, "The crate did not open." end
    local K = GuildOS.Keepsakes; if K and K.Forget then K:Forget() end
    return true, self:PrizeName(got.prize), got.prize, got.gold
end

-- Release gift (2.00.01): every member gets one crate of each tier to open free. Nothing is stored in the ledger until
-- they open one, so every client agrees without a sync. Keys are fixed, so each can be opened once per family.
M.GRANT_ID = "grant2.00.01"
M.GRANT_AT = 1797000000
function M:GrantCrate(key)
    local t = tostring(key or ""):match("^" .. M.GRANT_ID:gsub("%.", "%%.") .. ":([1-5])$")
    t = tonumber(t)
    if not t then return nil end
    return { key = key, from = "the Guildmaster", tier = t, at = M.GRANT_AT + t, note = "Thank you for playing. Enjoy the new shop!" }
end

-- How many crates I may send now: the Guild Master up to DROP_MAX, an officer what is left of the week and of that member.
function M:DropLeft(to)
    if self:IsGM() then return M.DROP_MAX end
    local mf, tf = self:MyFam(), self:Fam(to)
    local u = mf and self:Calc().cdropUse[mf .. ":" .. wk(now())] or { total = 0, to = {} }
    return math.max(0, math.min(M.OFFICER_DROP_WEEK - u.total, M.OFFICER_DROP_PER - (u.to[tf or ""] or 0)))
end
-- Guildmaster only: free crates for everyone (to = nil or "*") or for one member. tiers = { 1, 2, ... } (1 Plain to 5 Kingpin,
-- 6 the Festival crate, 7 a Pet Crate).
function M:SendCrates(to, tiers, note, at)
    local gm = self:IsGM()
    if not gm then
        if not (GuildOS.IsOfficer and GuildOS:IsOfficer()) then return false, "Officers only." end
        if at or not to or to == "" or to == "*" then return false, "Officers can gift crates to one member at a time, right away." end
        local mf, tf = self:MyFam(), self:Fam(to)
        if not tf then return false, "Not on the guild roster." end
        if mf and tf == mf then return false, "Pick another member." end
        local u = mf and self:Calc().cdropUse[mf .. ":" .. wk(now())] or { total = 0, to = {} }
        local left = math.min(M.OFFICER_DROP_WEEK - u.total, M.OFFICER_DROP_PER - (u.to[tf] or 0))
        if left <= 0 then
            return false, (M.OFFICER_DROP_WEEK - u.total <= 0) and ("You have used all " .. M.OFFICER_DROP_WEEK .. " crate gifts this week.") or ("You have already given " .. M.OFFICER_DROP_PER .. " crates to " .. tostring(to) .. " this week.")
        end
        if #(tiers or {}) > left then return false, "You can give " .. tostring(to) .. " " .. left .. " more crate" .. (left == 1 and "" or "s") .. " this week." end
    end
    if at and not (at > now() and at <= now() + 60 * DAY) then return false, "Pick a date between now and 60 days ahead." end
    local s = ""
    for _, t in ipairs(tiers or {}) do t = tonumber(t); if t and M.GiftName(t) and #s < M.DROP_MAX then s = s .. t end end
    if s == "" then return false, "Pick a crate." end
    local who = "*"
    if to and to ~= "" and to ~= "*" then
        local m = self:Member(to)
        if not m then return false, "Not on the guild roster." end
        who = m.name
    end
    local sent = 0
    while sent < #s do
        local part = s:sub(sent + 1, sent + M.DROP_ENTRY)
        local done, res = self:Append({ k = "cdrop", to = who, arg = part, note = note, sched = at })
        if not done then
            if sent == 0 then return false, res end
            s = s:sub(1, sent)      -- the ledger is full: say what did go out
            break
        end
        sent = sent + #part
    end
    self:AdminLog((at and "Scheduled " or "Sent ") .. #s .. " crate" .. (#s == 1 and "" or "s") .. " (" .. s .. ") to " .. (who == "*" and "everyone" or who) .. (at and (" for " .. date("%Y-%m-%d %H:%M", at)) or "") .. (note and (": " .. note) or ""))
    return true, (who == "*" and "everyone" or who), #s
end

-- Crates other members sent me that I have not opened yet, oldest first: { key, from, tier, at, note }.
function M:CrateInbox()
    local A, f = self:Calc(), self:MyFam()
    local a = A.fam[f or ""] or blank()
    local out = {}
    if f then
        for t = 1, #M.CRATES do
            local k = M.GRANT_ID .. ":" .. t
            if not (a.cinUsed and a.cinUsed[k]) then out[#out + 1] = M:GrantCrate(k) end
        end
        -- the free festival crate: one per festival, for everyone, while it is on (and a week after)
        local tn = now()
        for _, w in ipairs(M.FEST_CRATES) do
            for n = 1, M.FEST_GIFT_COUNT do   -- three free crates per festival: fest:<key>, fest:<key>:2, fest:<key>:3
                local k = "fest:" .. w.key .. (n > 1 and (":" .. n) or "")
                if M:FestGiftValid(k, tn) and not (a.cinUsed and a.cinUsed[k]) then out[#out + 1] = M:FestGift(k) end
            end
        end
        for key, g in pairs(a.bbc or {}) do
            if not (a.cinUsed and a.cinUsed[key]) then out[#out + 1] = g end
        end
        local dk = "daily:" .. math.floor(tn / DAY)
        if M:DailyGiftValid(dk, tn) and not (a.cinUsed and a.cinUsed[dk]) then out[#out + 1] = M:DailyGift(dk) end
        for key, g in pairs(A.drops or {}) do
            if (g.to == "*" or g.to == f) and not (a.cinUsed and a.cinUsed[key]) then out[#out + 1] = g end
        end
    end
    for key, g in pairs(A.cin[f or ""] or {}) do
        if not (a.cinUsed and a.cinUsed[key]) then out[#out + 1] = g end
    end
    table.sort(out, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.key < y.key end)
    return out
end

function M:OpenGift(key)
    for _, g in ipairs(self:CrateInbox()) do
        if g.key == key then return self:BuyCrate(g.tier, nil, key) end
    end
    return false, "That crate is already open."
end

-- The ones the app opened (Modules/AppLink.lua). q: { tier, at, prize, gift, daily, price }. Returns what BuyCrate does.
function M:AppCrate(q)
    local cr = M.CRATES[q.tier or 0]
    if not (cr and type(q.prize) == "string" and q.at) then return false, "The app did not say which crate." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local used, key = a.cinUsed or {}, nil
    if q.daily then key = "daily:" .. math.floor(q.at / DAY); if used[key] then key = nil end
    elseif q.gift then
        for _, g in ipairs(self:CrateInbox()) do if g.tier == q.tier and not g.daily then key = g.key; break end end
        -- a festival's ones, also when they ran out between the phone and here
        if not key and q.tier == 6 then
            for _, w in ipairs(M.FEST_CRATES) do for n = 1, M.FEST_GIFT_COUNT do
                local k = "fest:" .. w.key .. (n > 1 and (":" .. n) or "")
                if not key and M:FestGiftValid(k, q.at) and not used[k] then key = k end
            end end
        end
    end
    if (q.gift or q.daily) and not key then return false, "That crate was opened in game first." end
    local price = not key and q.price or 0
    if not key then
        if not M.CratePriceOk(q.tier, cr, price, q.at) then return false, "It has another price now. Nothing was paid." end
        if q.tier == 6 and not M:FestAt(q.at) then return false, "The Festival crate is on sale only while a festival runs." end
        local ok, why = enough(price); if not ok then return false, why end
    end
    local before = #a.crates
    local done, res = self:Append({ k = "buy", it = "crate", arg = tostring(q.tier), amt = price, c = key and "g:" .. key or nil, b = "app:" .. math.floor(q.at) .. ":" .. q.prize })
    if not done then return false, res end
    local a2 = self:Calc().fam[self:MyFam() or ""] or blank()
    local got = a2.crates[#a2.crates]
    if not (got and #a2.crates > before) then return false, "The crate did not open." end
    local K = GuildOS.Keepsakes; if K and K.Forget then K:Forget() end
    return true, self:PrizeName(got.prize), got.prize, got.gold
end
function M:AppPetCrate(q)      -- q: { at, gift, price, text }
    local Pt, key = GuildOS.Pets, nil
    if not (Pt and q.at and type(q.text) == "string") then return nil, "Pets are not loaded." end
    if q.gift then
        local g = self:PetInbox()[1]
        if not g then return nil, "That crate was opened in game first." end
        key = g.key
    else
        if q.price ~= M.ITEMS.petcrate.price then return nil, "It has another price now. Nothing was paid." end
        local ok, why = enough(q.price); if not ok then return nil, why end
    end
    local n = Pt:Crates().n
    local done, res = self:Append({ k = "buy", it = "petcrate", amt = key and 0 or q.price, c = key and "g:" .. key or nil, b = Pt.CRATE_RULE, text = q.text })
    if not done then return nil, res end
    local c = Pt:Crates()
    if not (c.last and c.n > n) then return nil, "The crate did not open. Nothing was paid." end
    Pt:Sync()
    return c.last
end

-- Buy a crate for a guildmate; it waits in their Inventory. You get 10% off your next crate.
function M:GiftCrate(to, tier, note)
    local cr = M.CRATES[tier or 0]
    local m = self:Member(to)
    if not (cr and m) then return false, "Pick a guildmate and a crate." end
    if tier == 6 and not self:FestNow() then return false, "The Festival crate is on sale only while a festival runs." end
    if self:Fam(m.name) == self:MyFam() then return false, "Send it to someone else." end
    local ok, why = enough(cr.price); if not ok then return false, why end
    local done, res = self:Append({ k = "cgift", to = m.name, arg = tostring(tier), amt = cr.price, note = note })
    if not done then return false, res end
    return true, m.name, cr.name
end

-- What I hold but have not used.
function M:Inventory()
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local w = wk()
    local roll = tonumber(a.reroll[w]) or 0
    local bundle = {}
    for tier, cr in ipairs(M.CRATES) do
        if not a.bundleUsed[w] and (a.crateWk[w .. ":" .. tier] or 0) >= 4 then bundle[#bundle + 1] = cr.name end
    end
    local vs = {}
    for _, v in ipairs(self:Vouchers(true)) do if not v.paid then vs[#vs + 1] = v end end
    return {
        crates = self:CrateInbox(), petCrates = self:PetInbox(),
        disc = a.crateDisc and true or false,
        boost = a.boost or 0,
        rollsLeft = math.max(0, M.ROLL_BASE + (a.rollUp or 0) - roll),
        rollUp = a.rollUp or 0,
        pity = a.pity or 0,
        pityT = a.pityT or {},
        shards = (a.shards or 0) - (a.shardSpent or 0),
        freeBundle = bundle,
        vouchers = vs,
        pass = a.pass[date("%Y%m", now())] and true or false,
    }
end

-- Withdraw a group gift I started. Before anyone has chipped in it just goes; after, an officer has to approve it.
-- Officers, Co-GM and the Guildmaster can delete any group gift. Everything chipped in is given back.
function M:CancelPool(pid)
    local A = self:Calc()
    local meta = A.pmeta[pid or ""]
    if not meta then return false, "That group gift is gone." end
    local mine = self:MyFam()
    local n = #(A.pgifts[pid] or {})
    if GuildOS:IsOfficer() then
        local ok, res = self:Append({ k = "pooldel", b = pid, it = "do" })
        return ok, ok and "deleted" or res
    end
    if meta.f ~= mine then return false, "Only the person who started it, or an officer, can delete it." end
    if n == 0 then
        local ok, res = self:Append({ k = "pooldel", b = pid, it = "do" })
        return ok, ok and "deleted" or res
    end
    if A.preq[pid] then return false, "An officer already has your request." end
    local ok, res = self:Append({ k = "pooldel", b = pid, it = "req" })
    return ok, ok and "requested" or res
end

function M:CancelWager(wid)
    local mine = self:MyFam()
    local w = (self:Calc().wagersBy or {})[wid or ""]
    if not (w and w.a == mine) then return false, "That is not your challenge." end
    if w.acc then return false, "They already accepted it." end
    if w.state ~= "open" then return false, "That challenge is over." end
    local ok, res = self:Append({ k = "wcancel", b = wid })
    return ok, ok and true or res
end

-- Gold vouchers. mine=true: my family's, otherwise everyone's. Newest first.
function M:Vouchers(mine)
    local A, out = self:Calc(), {}
    local me2 = self:MyFam()
    for _, v in ipairs(A.vouchers) do if not mine or v.fam == me2 then out[#out + 1] = v end end
    table.sort(out, function(x, y) return x.at > y.at end)
    return out
end
function M:VoucherWeek(t) local A = self:Calc(); return (A.vweek or {})[wk(t or now())] or 0 end

-- An officer marks a voucher paid (after paying it from the Guild Bank).
function M:PayVoucher(key, undo)   -- `undo`: it was not paid after all
    if not GuildOS:IsOfficer() then return false, "Officers only." end
    local found
    for _, v in ipairs(self:Calc().vouchers) do if v.key == key then found = v end end
    if not found then return false, "No such voucher." end
    if not undo and found.paid then return false, "Already paid." end
    local all = {}
    for k, v in pairs(self:Paid()) do all[k] = v end
    if undo then all[key] = nil else all[key] = me() or true end
    local e = E()
    if not (e and e:SetShared("marksvpaid", all)) then return false, "Could not save." end
    self:Dirty()
    return true, M:Proper(found.fam) .. " " .. M:GoldText(found.amt)
end

----------------------------------------------------------------------
-- Admin: a log of what the Guildmaster and officers did, scheduled drops, alerts, and the crate reminder
----------------------------------------------------------------------
function M:AdminLog(text)
    local db = GuildOS.db
    if not db then return end
    db.marksAdminLog = db.marksAdminLog or {}
    local L = db.marksAdminLog
    L[#L + 1] = { at = now(), by = me(), text = text }
    while #L > 100 do table.remove(L, 1) end
    pcall(function() GuildOS:Print("|cffffd070Admin log:|r " .. text) end)
end

-- Crate drops dated ahead, newest last: { fam, id, at, to, arg, note }.
function M:PendingDrops()
    local out = {}
    for _, d in ipairs(self:Calc().pending or {}) do out[#out + 1] = d end
    table.sort(out, function(x, y) return x.at < y.at end)
    return out
end
-- Cancel a scheduled drop (it is voided, so nobody ever gets it).
function M:CancelDrop(id)
    if not self:IsGM() then return false, "Guildmaster only." end
    for _, d in ipairs(self:PendingDrops()) do
        if d.id == id and d.fam == self:MyFam() then
            local ok, r = self:Void(me(), id)
            return ok, ok and "cancelled" or r
        end
    end
    return false, "No such scheduled drop."
end

-- Things the Guildmaster should look at, as lines of text.
function M:Alerts()
    local out = {}
    local A = self:Calc()
    local t = now()
    -- vouchers waiting for the Guild Bank
    local unpaid, old, bigs = 0, 0, {}
    for _, v in ipairs(A.vouchers or {}) do
        if not v.paid then
            unpaid = unpaid + v.amt
            if t - v.at > 3 * DAY then old = old + 1 end
            if v.amt >= 1000 and t - v.at < 7 * DAY then bigs[#bigs + 1] = M:Proper(v.fam) .. " " .. M:GoldText(v.amt) end
        end
    end
    if old > 0 then out[#out + 1] = old .. " gold voucher" .. (old == 1 and " has" or "s have") .. " waited over 3 days (" .. M:GoldText(unpaid) .. " unpaid in all)." end
    if #bigs > 0 then out[#out + 1] = "Big unpaid voucher" .. (#bigs == 1 and "" or "s") .. ": " .. table.concat(bigs, ", ") .. "." end
    -- someone opening a lot of crates
    local cut = t - DAY
    for f, a in pairs(A.fam) do
        local n = 0
        for _, rec in ipairs(a.crates or {}) do if rec.at >= cut and not rec.from then n = n + 1 end end
        if n >= 25 then out[#out + 1] = M:Proper(f) .. " opened " .. n .. " crates in the last day." end
    end
    -- items that sold before and have had no buyers for 60 days
    local R60, RA = self:SalesData(60), self:SalesData(nil)
    local quiet = {}
    for key, I in pairs(RA.items) do
        if (key:match("^keep:") or key:match("^opt:") or key:match("^frame:")) and not R60.items[key] then quiet[#quiet + 1] = I.name end
    end
    table.sort(quiet)
    if #quiet > 0 then out[#out + 1] = #quiet .. " item" .. (#quiet == 1 and "" or "s") .. " sold before but had no buyers for 60 days: " .. table.concat(quiet, ", ", 1, math.min(#quiet, 6)) .. (#quiet > 6 and ", ..." or "") .. "." end
    local pend = self:PendingDrops()
    if #pend > 0 then out[#out + 1] = #pend .. " crate drop" .. (#pend == 1 and " is" or "s are") .. " scheduled; the next is " .. GuildOS:Stamp(pend[1].at) .. "." end
    return out
end
-- Said to the Guildmaster once a day.
function M:AlertNotice()
    if not self:IsGM() then return end
    local db = GuildOS.db
    if not db or now() - (tonumber(db.marksAlertAt) or 0) < 20 * 3600 then return end
    local L = self:Alerts()
    local n = 0
    for _, l in ipairs(L) do if not l:find("scheduled;") then n = n + 1 end end
    db.marksAlertAt = now()
    if n > 0 then GuildOS:Print("|cffff8060Marks Admin:|r " .. n .. " thing" .. (n == 1 and "" or "s") .. " to look at. Open the Shop's Admin tab > Alerts.") end
end

-- Officers: one line when Guild Bank vouchers are waiting to be paid. At login, when more arrive, and every hour while any wait.
function M:VoucherRemind()
    if not (GuildOS.IsOfficer and GuildOS:IsOfficer()) then return end
    local n, silver, oldest = 0, 0, nil
    for _, v in ipairs(self:Calc().vouchers or {}) do
        if not v.paid then n = n + 1; silver = silver + (v.amt or 0); if not oldest or v.at < oldest then oldest = v.at end end
    end
    if n <= 0 then self._vNagN = 0; return end
    local t = now()
    if n > (self._vNagN or 0) or t - (self._vNagAt or 0) >= 3600 then
        self._vNagN, self._vNagAt = n, t
        local days = math.floor((t - oldest) / DAY)
        GuildOS:Print("|cffff8060Marks Admin:|r " .. n .. " Guild Bank voucher" .. (n == 1 and "" or "s") .. " waiting to be paid (" .. M:GoldText(silver) .. " in all, the oldest " .. (days <= 0 and "from today" or (days .. " day" .. (days == 1 and "" or "s") .. " old")) .. "). Shop > Vouchers.")
    end
end

-- One line when free crates are waiting in Inventory, at login and again when more arrive.
function M:CrateRemind()
    local n = self:Waiting()
    if n <= 0 then self._remindedN = 0; return end
    if n > (self._remindedN or 0) then
        self._remindedN = n
        GuildOS:Print("|cffffd070Marks:|r you have " .. n .. " free crate" .. (n == 1 and "" or "s") .. " waiting. Open " .. (n == 1 and "it" or "them") .. " in the Shop > Inventory.")
    end
end

----------------------------------------------------------------------
-- Sales tracking: what people buy, for balancing. Everything comes from the shared ledgers, so every client (and the
-- saved data) already holds it; this only adds up. Nothing new is sent. The Admin tab shows it, /outlawos marks report
-- prints it, and a copy of the latest report and one line per week are kept in the saved data (db.marksReport, db.marksStats).
----------------------------------------------------------------------
local function pct(n, d) if not d or d <= 0 then return 0 end return 100 * n / d end
local function fmtn(n) return (tostring(math.floor(n + 0.5)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end

-- What one history entry is, for the report: category, item name, key, Marks paid. nil when it is not a purchase.
local function saleOf(e)
    local K = GuildOS.Keepsakes
    if e.k == "buy" then
        local it = e.it
        if it == "keep" then local c = K and K.BY_ID[e.arg or ""]; return "Keepsakes", c and c.name or tostring(e.arg), "keep:" .. tostring(e.arg), e.amt
        elseif it == "frame" then local fr = M.FRAME_BY[e.arg or ""]; return "Frames", (fr and fr[2] or tostring(e.arg)) .. " frame", "frame:" .. tostring(e.arg), e.amt
        elseif it == "opt" then
            local o = M.OPT_BY[e.arg or ""]; local sd = o and M.OPT_SLOT[o.slot]
            if not sd then return nil end
            return "Style: " .. sd.label, o.name, "opt:" .. e.arg, e.amt
        elseif it == "crate" then
            local cr = M.CRATES[tonumber(e.arg) or 0]
            return "Crates", cr and cr.name or "Crate", "crate:" .. tostring(e.arg), e.amt
        elseif it == "petwear" or it == "petitem" then
            local Pt = GuildOS.Pets
            local w1 = Pt and (it == "petwear" and Pt.WEAR_BY[e.arg or ""] or it == "petitem" and Pt.ITEM_BY[e.arg or ""])
            return "Pets", w1 and (w1.name or w1[2]) or tostring(e.arg), it .. ":" .. tostring(e.arg), e.amt
        elseif it == "pass" then return "Season Pass", (M.SEASONS[e.arg or ""] and M.SEASONS[e.arg].name or "Season") .. " Pass", "pass:" .. tostring(e.arg), e.amt
        elseif it == "reroll" or it == "rollup" then return "Shop re-rolls", it == "rollup" and "Extra re-roll" or "Shop re-roll", "item:" .. it, e.amt
        elseif it == "spick" then return "Shards", "Took with Shards", "spick", 0
        elseif M.ITEMS[it or ""] then return "Shop items", M.ITEMS[it].name, "item:" .. it, e.amt
        end
        return nil
    elseif e.k == "shout" or e.k == "bounty" then
        local d = M.ITEMS[e.k]
        return "Shop items", d and d.name or e.k, "item:" .. e.k, e.amt
    elseif e.k == "kgift" or e.k == "cgift" or e.k == "gift" then
        return "Gifts", e.k == "gift" and "Marks gift" or (e.k == "kgift" and "Wrapped gift" or "Crate gift"), "gift:" .. e.k, e.gm and 0 or e.amt
    end
    return nil
end

-- How much cheaper than full price a keepsake or Style purchase was (percent), by the weekly shelf it came from.
local function discountOf(e, key)
    if e.k ~= "buy" or not e.amt or e.amt <= 0 then return 0 end
    local id, full
    if e.it == "keep" then id = e.arg; full = M.PRICE_BY_ID[id or ""] or nil
        if not full then local K = GuildOS.Keepsakes; local c = K and K.BY_ID[id or ""]; full = c and M.KEEP_PRICE[c.rarity] end
    elseif e.it == "opt" then id = e.arg; full = M.OptPrice(id or "")
    elseif e.it == "petwear" then id = e.arg; local w1 = GuildOS.Pets and GuildOS.Pets.WEAR_BY[id or ""]; full = w1 and w1.price
    elseif e.it == "petitem" then id = "item:" .. tostring(e.arg); local w1 = GuildOS.Pets and GuildOS.Pets.ITEM_BY[e.arg or ""]; full = w1 and w1.price
    else return 0 end
    local w = wk(e.at)
    for _, ww in ipairs({ w, w - 1 }) do
        for _, r in ipairs(M:Shelf(ww)) do
            if r.id == id and r.price == e.amt and r.was then return r.pct or math.floor(100 * (1 - r.price / r.was) + 0.5) end
        end
    end
    if full and full > 0 and e.amt < full then return math.floor(100 * (1 - e.amt / full) + 0.5) end
    return 0
end

-- The numbers behind the report. days = how far back (nil = all time).
function M:SalesData(days)
    local A = self:Calc()
    local t = now()
    local since = days and (t - days * DAY) or 0
    local R = { days = days, at = t, cats = {}, items = {}, buyers = {}, weeks = {}, members = 0, spent = 0, count = 0,
        bought = {}, crates = {}, gold = { n = 0, silver = 0 }, free = { paid = 0, daily = 0, bb = 0, rf = 0, bd = 0, fest = 0, other = 0 }, vch = { n = 0, silver = 0, paidN = 0, paidSilver = 0 }, sale = { n = 0, full = 0, pct = 0, bands = { 0, 0, 0 } } }
    for tier = 1, M.NTIERS do R.crates[tier] = { paid = 0, free = 0, rar = {}, n = 0, gold = 0 } end
    local w0 = wk(t)
    for f, a in pairs(A.fam) do
      if not tostring(f):find("^vyctoria") then   -- the Guild Master's own buying and test spending is left out of the report
        R.members = R.members + 1
        for _, e in ipairs(a.history or {}) do
            local cat, name, key, amt = saleOf(e)
            if cat then
                R.bought[key] = (R.bought[key] or 0) + 1
                local wi = w0 - wk(e.at)
                if wi >= 0 and wi < 8 and amt then
                    local W = R.weeks[wi]; if not W then W = { spent = 0, n = 0, who = {} }; R.weeks[wi] = W end
                    W.spent = W.spent + amt; W.n = W.n + 1; W.who[f] = true
                end
                if e.at >= since and not (cat == "Gifts") and cat ~= "Shards" then
                    local C = R.cats[cat]; if not C then C = { n = 0, spent = 0, who = {} }; R.cats[cat] = C end
                    C.n = C.n + 1; C.spent = C.spent + amt; C.who[f] = true
                    local I = R.items[key]; if not I then I = { name = name, cat = cat, n = 0, spent = 0, who = {} }; R.items[key] = I end
                    I.n = I.n + 1; I.spent = I.spent + amt; I.who[f] = true
                    if amt > 0 then R.spent = R.spent + amt end
                    if e.k == "buy" and (e.it == "keep" or e.it == "opt" or e.it == "petwear" or e.it == "petitem") and amt > 0 then
                        local d = discountOf(e, key)
                        if d > 0 then
                            R.sale.n = R.sale.n + 1; R.sale.pct = R.sale.pct + d
                            local b = (d <= 15) and 1 or ((d <= 30) and 2 or 3); R.sale.bands[b] = R.sale.bands[b] + 1
                            I.sale = (I.sale or 0) + 1
                        else R.sale.full = R.sale.full + 1 end
                    end
                    R.count = R.count + 1; R.buyers[f] = true
                end
            end
        end
        for _, rec in ipairs(a.crates or {}) do
            if rec.at >= since and R.crates[rec.tier] then
                local C = R.crates[rec.tier]
                C.n = C.n + 1
                if rec.src then
                    local sk = R.free[rec.src] and rec.src or (rec.src == "xm" and "fest") or "other"
                    R.free[sk] = R.free[sk] + 1
                elseif rec.from then R.free.other = R.free.other + 1
                else R.free.paid = R.free.paid + 1 end
                local rar = M:PrizeRarity(rec.prize); C.rar[rar] = (C.rar[rar] or 0) + 1
                if rec.at >= M.ODDS2_FROM and not rec.pity then C.n2 = (C.n2 or 0) + 1; C.rar2 = C.rar2 or {}; C.rar2[rar] = (C.rar2[rar] or 0) + 1
                    C.exp = C.exp or {}; local od = M.OddsFor(rec.tier, rec.at); for _, r2 in ipairs(M.RARITIES) do C.exp[r2] = (C.exp[r2] or 0) + (od[r2] or 0) / 100 end end
                if rec.gold then C.gold = C.gold + 1; R.gold.n = R.gold.n + 1; R.gold.silver = R.gold.silver + rec.gold end
            end
        end
      end
    end
    for _, v in ipairs(A.vouchers or {}) do
        if v.at >= since and not tostring(v.fam):find("^vyctoria") then
            R.vch.n = R.vch.n + 1; R.vch.silver = R.vch.silver + (v.amt or 0)
            if v.paid then R.vch.paidN = R.vch.paidN + 1; R.vch.paidSilver = R.vch.paidSilver + (v.amt or 0) end
        end
    end
    return R
end

-- Items that exist in the Shop and Style tabs and have never been bought (all time).
function M:NeverBought(R)
    R = R or self:SalesData(nil)
    local out = {}
    for _, sl in ipairs(M.OPT_SLOTS) do
        for _, o in ipairs(sl.list) do
            local key = "opt:" .. sl.key .. ":" .. o[1]
            if not M.OPT_NOBUY[sl.key .. ":" .. o[1]] and not R.bought[key] then out[#out + 1] = o[2] .. " (" .. sl.label .. ")" end
        end
    end
    for _, fr in ipairs(M.FRAMES) do if not R.bought["frame:" .. fr[1]] then out[#out + 1] = fr[2] .. " frame" end end
    local K = GuildOS.Keepsakes
    for _, r in ipairs(SHOP_KEEPS) do
        if not R.bought["keep:" .. r[1]] then local c = K and K.BY_ID[r[1]]; out[#out + 1] = (c and c.name or r[1]) .. " (keepsake)" end
    end
    return out
end

local function sortedKeys(t, by)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(x, y) local a, b = by(t[x]), by(t[y]); if a ~= b then return a > b end return tostring(x) < tostring(y) end)
    return keys
end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- The report as lines of text. days nil = all time.
function M:SalesLines(days)
    local R = self:SalesData(days)
    local L = {}
    local function add(s) L[#L + 1] = s end
    add("|cffffd070SALES REPORT|r  " .. (days and ("last " .. days .. " days") or "all time") .. "   (" .. date("%d %b %Y", R.at) .. ")")
    add(count(R.buyers) .. " of " .. R.members .. " members bought something. " .. fmtn(R.spent) .. " Marks spent on " .. R.count .. " purchases" .. (count(R.buyers) > 0 and (", " .. fmtn(R.spent / count(R.buyers)) .. " each") or "") .. ".")
    add("")
    add("|cffffd070By category|r  (purchases, Marks, buyers)")
    for _, cat in ipairs(sortedKeys(R.cats, function(c) return c.spent end)) do
        local C = R.cats[cat]
        add("   " .. cat .. ":  " .. C.n .. ",  " .. fmtn(C.spent) .. ",  " .. count(C.who))
    end
    add("")
    add("|cffffd070Top 10 items|r  (purchases, buyers, average paid)")
    local keys = sortedKeys(R.items, function(i) return i.n end)
    for i = 1, math.min(10, #keys) do
        local I = R.items[keys[i]]
        add("   " .. I.name .. ":  " .. I.n .. ",  " .. count(I.who) .. ",  " .. fmtn(I.n > 0 and I.spent / I.n or 0))
    end
    add("")
    local SA = R.sale
    if SA.n + SA.full > 0 then
        add("|cffffd070Sales|r  (keepsakes, Style items and pet things)")
        add("   " .. string.format("%.0f", pct(SA.n, SA.n + SA.full)) .. "% were bought on sale, average " .. (SA.n > 0 and string.format("%.0f", SA.pct / SA.n) or "0") .. "% off.  By discount: 5-15% " .. SA.bands[1] .. ",  20-30% " .. SA.bands[2] .. ",  35-50% " .. SA.bands[3] .. ".  At full price: " .. SA.full .. ".")
        add("")
    end
    add("|cffffd070Crates opened|r  (actual rarity share against the table, crates opened since the odds table started)")
    local RN = { common = "Com", uncommon = "Unc", rare = "Rare", epic = "Epic", legendary = "Leg" }
    for tier = 1, M.NTIERS do
        local cr = M.CRATES[tier]
        local C = R.crates[tier]
        if C.n > 0 then
            local parts = {}
            local src, n = C.rar2, C.n2 or 0
            if n > 0 then
                for _, r in ipairs(M.RARITIES) do parts[#parts + 1] = RN[r] .. " " .. string.format("%.0f", pct((src or {})[r] or 0, n)) .. "% (" .. string.format("%.0f", pct((C.exp or {})[r] or 0, n)) .. ")" end
            end
            add("   " .. cr.name .. ":  " .. C.n .. " opened" .. (n > 0 and ("  -  " .. table.concat(parts, "  ")) or "") .. (C.gold > 0 and ("  -  " .. C.gold .. " vouchers") or ""))
            if n > 0 then
                -- is any rarity further from the table than chance explains? (3 standard deviations, from 30 crates and only where chance could show it)
                local flags = {}
                for _, r in ipairs(M.RARITIES) do
                    local p = ((C.exp or {})[r] or 0) / n
                    local sd = math.sqrt(n * p * (1 - p))
                    local obs = (C.rar2 or {})[r] or 0
                    if n >= 30 and n * p >= 5 and n * (1 - p) >= 5 and math.abs(obs - n * p) / sd > 3 then flags[#flags + 1] = r .. (obs > n * p and " high" or " low") .. " (" .. string.format("%.0f", pct(obs, n)) .. "% vs " .. (M.CRATE_ODDS[tier][r] or 0) .. "%)" end
                end
                if #flags > 0 then add("      |cffff8060CHECK:|r " .. table.concat(flags, ", ") .. ". Look at the pity counts and the table.")
                elseif n < 100 then add("      " .. (100 - n) .. " more crates of this kind for a solid read.") end
            end
        end
    end
    if R.gold.n > 0 then add("   Vouchers won: " .. R.gold.n .. ", " .. M:GoldText(R.gold.silver) .. " in all.") end
    add("")
    do
        local FR = R.free
        local freeN = FR.daily + FR.bb + FR.rf + FR.bd + FR.fest + FR.other
        add("|cffffd070Free crates against bought|r  (crates opened)")
        add("   Bought with Marks: " .. FR.paid .. ".  Free: " .. freeN .. " (" .. string.format("%.0f", pct(freeN, freeN + FR.paid)) .. "% of all opened).")
        add("   Free by source:  daily " .. FR.daily .. ",  Bounty Board " .. FR.bb .. ",  raffle " .. FR.rf .. ",  anniversary " .. FR.bd .. ",  festival " .. FR.fest .. ",  guild gifts and drops " .. FR.other)
        add("   Vouchers: " .. R.vch.n .. " won (" .. M:GoldText(R.vch.silver) .. "), " .. R.vch.paidN .. " paid (" .. M:GoldText(R.vch.paidSilver) .. "), " .. (R.vch.n - R.vch.paidN) .. " still unpaid (" .. M:GoldText(R.vch.silver - R.vch.paidSilver) .. ").  Marks spent in this period: " .. fmtn(R.spent) .. ".")
    end
    add("")
    add("|cffffd070Marks spent per week|r  (this week first: Marks, purchases, buyers)")
    for wi = 0, 7 do
        local W = R.weeks[wi]
        add("   " .. (wi == 0 and "This week" or (wi == 1 and "Last week" or (wi .. " weeks ago"))) .. ":  " .. (W and (fmtn(W.spent) .. ",  " .. W.n .. ",  " .. count(W.who)) or "0"))
    end
    local never = self:NeverBought(self:SalesData(nil))
    add("")
    add("|cffffd070Never bought, ever|r  (" .. #never .. " items)  " .. (#never > 0 and table.concat(never, ", ", 1, math.min(#never, 14)) .. (#never > 14 and (", and " .. (#never - 14) .. " more") or "") or "none"))
    return L, R
end

-- Keep one line per week in the saved data (the ledgers can be cut at 400 days, this is not), and the latest report as text.
function M:SnapshotStats(keepText, days)
    local db = GuildOS.db
    if not db then return end
    local R = self:SalesData(8 * 7)
    db.marksStats = db.marksStats or {}
    for wi, W in pairs(R.weeks) do
        local wkId = wk(R.at) - wi
        db.marksStats[tostring(wkId)] = { week = date("%Y-%m-%d", wkId * WEEK - 3 * DAY), spent = W.spent, n = W.n, buyers = count(W.who) }
    end
    if keepText then
        local L = self:SalesLines(days)
        local txt = {}
        for _, l in ipairs(L) do txt[#txt + 1] = (l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
        db.marksReport = { at = R.at, days = days, text = table.concat(txt, "\n") }
    end
end

function M:SeasonNow() return M.SEASONS[date("%Y%m", now())] end

-- What I have gained in Notoriety this calendar month (the same number the Wanted board shows).
function M:MyMonthGain()
    local e = E()
    local f = self:MyFam()
    if not (e and e.NotorietyBoard and f) then return 0 end
    local ok, rows = pcall(e.NotorietyBoard, e)
    if not ok or type(rows) ~= "table" then return 0 end
    for _, r in ipairs(rows) do if low(r.name) == f then return r.monthGain or 0 end end
    return 0
end

function M:BuyPass()
    local sn = self:SeasonNow()
    if not sn then return false, "There is no pass this month." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    if a.pass[sn.key] then return false, "You already have this month's pass." end
    local ok, why = enough(M.PASS.price); if not ok then return false, why end
    local done, res = self:Append({ k = "buy", it = "pass", arg = sn.key, amt = M.PASS.price })
    if not done then return false, res end
    self:Dirty()
    local okc, n, marks = self:ClaimAll()   -- anything you already earned this month is yours at once
    return true, sn.name, okc and n or 0, okc and marks or 0
end

-- State of the pass for the current month: { sn, owned, gain, tiers = { { gain, marks, opt, keep, got, ready } } }
function M:PassState()
    local sn = self:SeasonNow()
    if not sn then return nil end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local gain = self:MyMonthGain()
    local st = { sn = sn, owned = a.pass[sn.key] and true or false, gain = gain, tiers = {} }
    for i, T in ipairs(M.PASS.tiers) do
        local got = a.passGot[sn.key .. ":" .. i] and true or false
        local un = a.passUnlock[sn.key .. ":" .. i] and true or false
        st.tiers[i] = { gain = T.gain, marks = T.marks, opt = T.opt, keep = T.keep, kb = (T.kb and sn.key == "202612") and T.kb or nil, got = got, ready = st.owned and not got and (gain >= T.gain or un), price = M:TierPrice(T.gain) }
    end
    st.bonus = { list = {}, ready = 0 }
    local base = M.PASS.free[#M.PASS.free].gain
    for n = 1, M.BONUS.max do
        local g = base + M.BONUS.every * n
        local got = a.passGot["b" .. sn.key .. ":" .. n] and true or false
        local ready = st.owned and not got and gain >= g
        st.bonus.list[n] = { gain = g, marks = M.BONUS.marks, got = got, ready = ready }
        if ready then st.bonus.ready = st.bonus.ready + 1 end
    end
    st.free = {}
    for i, T in ipairs(M.PASS.free) do
        local got = a.passGot["f" .. sn.key .. ":" .. i] and true or false
        local un = a.passUnlock["f" .. sn.key .. ":" .. i] and true or false
        st.free[i] = { gain = T.gain, marks = T.marks, opt = T.opt, got = got, ready = not got and (gain >= T.gain or un), price = M:TierPrice(T.gain) }
    end
    return st
end

-- Unlocking a Season Pass tier early costs this many Marks for every Notoriety point the tier asks for.
M.PASS_UNLOCK_PER = 8
function M:TierPrice(gain) return math.floor((gain or 0) * M.PASS_UNLOCK_PER / 5 + 0.5) * 5 end
-- Buys the tier (track "f" free or "p" Premium) and claims it. Returns true, or false and why.
function M:UnlockTier(track, n)
    local st = self:PassState()
    local T = st and ((track == "f" and st.free[n or 0]) or (track == "p" and st.tiers[n or 0]))
    if not T then return false, "Pick a reward." end
    if track == "p" and not st.owned then return false, "Buy this month's pass first." end
    if T.got then return false, "Already claimed." end
    if T.ready then return false, "You can claim this one already." end
    local price = self:TierPrice(T.gain)
    if self:Balance(me()) < price then return false, "You need " .. price .. " Marks to unlock this tier." end
    local done, res = self:Append({ k = "buy", it = "ptier", arg = track .. ":" .. st.sn.key .. ":" .. n, amt = price })
    if not done then return false, res end
    self:Dirty()
    if track == "f" then return self:ClaimFree(n) end
    return self:ClaimPass(n)
end

function M:ClaimFree(tier)
    local st = self:PassState()
    local T = st and st.free[tier or 0]
    if not (st and T) then return false, "Pick a reward." end
    if T.got then return false, "Already claimed." end
    if not T.ready then return false, "Gain " .. T.gain .. " Notoriety this month first (you have " .. st.gain .. ")." end
    local done, res = self:Append({ k = "claim", c = "free:" .. st.sn.key .. ":" .. tier, amt = T.marks })
    if not done then return false, res end
    return true
end

function M:ClaimBonus(n)
    local st = self:PassState()
    local B = st and st.bonus.list[n or 0]
    if not (st and B) then return false, "Pick a reward." end
    if not st.owned then return false, "Bonus tiers are for Premium. Buy this month's pass first." end
    if B.got then return false, "Already claimed." end
    if not B.ready then return false, "Gain " .. B.gain .. " Notoriety this month first." end
    local done, res = self:Append({ k = "claim", c = "bonus:" .. st.sn.key .. ":" .. n, amt = B.marks })
    if not done then return false, res end
    return true
end

-- Claim every reward that is ready: free track, Premium track (if owned) and bonus tiers (Premium). Returns true, count, marks.
function M:ClaimAll()
    local st = self:PassState()
    if not st then return false, "There is no pass this month." end
    local n, marks = 0, 0
    for i, T in ipairs(st.free) do
        if T.ready and self:ClaimFree(i) then n = n + 1; marks = marks + (T.marks or 0) end
    end
    for i, T in ipairs(st.tiers) do
        if T.ready and self:ClaimPass(i) then n = n + 1; marks = marks + (T.marks or 0) end
    end
    for i, B in ipairs(st.bonus.list) do
        if B.ready and self:ClaimBonus(i) then n = n + 1; marks = marks + B.marks end
    end
    self:Dirty()
    if n == 0 then return false, "Nothing to claim yet." end
    return true, n, marks
end

-- One line: how far to the next pass reward I can still earn.
function M:NextReward()
    local st = self:PassState()
    if not st then return nil end
    local best
    local function consider(g, what) if g > st.gain and (not best or g < best.g) then best = { g = g, what = what } end end
    local unclaimed = false
    for _, T in ipairs(st.free) do if not T.got then if T.ready then unclaimed = true else consider(T.gain, "free reward") end end end
    if st.owned then
        for _, T in ipairs(st.tiers) do if not T.got then if T.ready then unclaimed = true else consider(T.gain, "Premium reward") end end end
        for _, B in ipairs(st.bonus.list) do if not B.got then if B.ready then unclaimed = true else consider(B.gain, "bonus reward") end end end
    end
    if unclaimed then return "You have pass rewards waiting. Open the Season Pass tab and press Claim all." end
    if best then return (best.g - st.gain) .. " Notoriety to your next pass reward (" .. best.what .. ")." end
    return "Every pass reward for this month is claimed."
end

-- The shelf item that saves me the most Marks right now (unowned and affordable): r, saving.
function M:BestDeal()
    local me0 = me()
    local bal = self:Balance(me0)
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local K = GuildOS.Keepsakes
    local owned = K and K:Owned(me0) or {}
    local best, bs
    for _, r in ipairs(self:MyRotation()) do
        local have = r.opt and a.opts[r.id] or (r.pet and GuildOS.Pets:HasWear(r.id)) or (not r.opt and owned[r.id])
        local save = (r.was or r.price) - r.price
        if not have and r.price <= bal and save > 0 and (not bs or save > bs) then best, bs = r, save end
    end
    return best, bs
end

-- Spending and earning this calendar month, from my own ledger.
function M:SpendSummary()
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local mk = date("%Y%m", now())
    local cat, order = {}, {}
    local function add(name, amt) if not cat[name] then cat[name] = 0; order[#order + 1] = name end cat[name] = cat[name] + amt end
    local earned = 0
    for _, e in ipairs(a.history) do
        if date("%Y%m", e.at) == mk then
            if e.k == "claim" then earned = earned + (e.amt or 0)
            elseif e.k == "buy" and e.it ~= "spick" then
                local it = e.it
                add(it == "keep" and "Shop keepsakes" or it == "opt" and "Style items" or it == "crate" and "Crates" or it == "pass" and "Season Pass"
                    or (it == "reroll" or it == "rollup") and "Re-rolls" or "Other shop items", e.amt or 0)
            elseif e.k == "gift" or e.k == "kgift" or e.k == "cgift" then add("Gifts you sent", e.gm and 0 or (e.amt or 0))
            elseif e.k == "wager" or e.k == "waccept" then add("Rival wagers", e.amt or 0)
            elseif e.k == "cheer" or e.k == "shout" or e.k == "bounty" then add("Cheers, shout-outs, bounties", e.amt or 0) end
        end
    end
    local out = {}
    for _, name in ipairs(order) do out[#out + 1] = { name = name, amt = cat[name] } end
    table.sort(out, function(x, y) return x.amt > y.amt end)
    return out, earned
end

-- Wishlist items on this week's shelf that I do not own: a list of names.
function M:WishOnShelf()
    local K = GuildOS.Keepsakes
    local wl = self:Wishlist(me())
    local want = {}
    for _, id in ipairs(wl) do want[id] = true end
    local owned = K and K:Owned(me()) or {}
    local out = {}
    for _, r in ipairs(self:MyRotation()) do
        if not r.opt and want[r.id] and not owned[r.id] then out[#out + 1] = r.id end
    end
    local L = self:Limited()
    if L and want[L.id] and not owned[L.id] then out[#out + 1] = L.id end
    return out
end
function M:WishUnowned()
    local K = GuildOS.Keepsakes
    local owned = K and K:Owned(me()) or {}
    local n = 0
    for _, id in ipairs(self:Wishlist(me())) do if not owned[id] then n = n + 1 end end
    return n
end

-- Buy all the Style items on the shelf (two, or three from week 2973) for 10% less than the sale price. Returns true, count, spent.
function M:BuyDuo()
    local items = {}
    for _, r in ipairs(self:MyRotation()) do if r.opt then items[#items + 1] = r end end
    if #items < 2 then return false, "No Style duo this week." end
    local a = self:Calc().fam[self:MyFam() or ""] or blank()
    local total = 0
    for _, r in ipairs(items) do
        if a.opts[r.id] then return false, "You already own one of them." end
        if M.OPT_OFF[r.id:match("^(%a+):")] then return false, "One of them is not for sale right now." end
        total = total + M.DuoPrice(r.price)
    end
    local ok, why = enough(total); if not ok then return false, why end
    for _, r in ipairs(items) do
        local done, res = self:Append({ k = "buy", it = "opt", arg = r.id, amt = M.DuoPrice(r.price) })
        if not done then return false, res end
    end
    return true, #items, total
end

function M:ClaimPass(tier)
    local st = self:PassState()
    local T = st and st.tiers[tier or 0]
    if not (st and T) then return false, "Pick a reward." end
    if not st.owned then return false, "Buy this month's pass first." end
    if T.got then return false, "Already claimed." end
    if not T.ready then return false, "Gain " .. T.gain .. " Notoriety this month first (you have " .. st.gain .. ")." end
    local done, res = self:Append({ k = "claim", c = "pass:" .. st.sn.key .. ":" .. tier, amt = T.marks or 0 })
    if not done then return false, res end
    local K = GuildOS.Keepsakes; if K and K.Forget then K:Forget() end
    return true
end

-- Wagers I am part of, newest first.
function M:Wagers()
    local f = self:MyFam()
    local out = {}
    for _, w in ipairs(self:Calc().wagers or {}) do if w.a == f or w.b == f then out[#out + 1] = w end end
    return out
end

function M:Challenge(to, stake)
    local m = self:Member(to)
    if not m then return false, "Not on the guild roster." end
    local rf, mine = self:Fam(m.name), self:MyFam()
    if rf == mine then return false, "Pick someone else." end
    if not M.STAKES[stake or 0] then return false, "Pick a stake." end
    for _, w in ipairs(self:Wagers()) do
        if (w.state == "open" or w.state == "active" or w.state == "waiting") and (w.a == rf or w.b == rf) then return false, "You already have a wager running with them." end
    end
    local a = self:Calc().fam[mine or ""] or blank()
    if (a.wagerWeek[wk()] or 0) >= 3 then return false, "Three challenges a week is the limit." end
    local ok, why = enough(stake); if not ok then return false, why end
    local done, res = self:Append({ k = "wager", to = m.name, amt = stake })
    if not done then return false, res end
    return true, m.name
end

function M:AcceptWager(wid)
    local mine = self:MyFam()
    local w = (self:Calc().wagersBy or {})[wid or ""]
    if not (w and w.b == mine) then return false, "That challenge is not for you." end
    if w.acc then return false, "Already accepted." end
    if w.state == "expired" then return false, "That challenge ran out." end
    local ok, why = enough(w.stake); if not ok then return false, why end
    local done, res = self:Append({ k = "waccept", b = wid, amt = w.stake })
    if not done then return false, res end
    self:WagerTick()
    return true
end

-- Report my own Notoriety at the start and the end of each of my wagers.
function M:WagerTick()
    local mine = self:MyFam()
    if not mine then return end
    local t = now()
    for _, w in ipairs(self:Wagers()) do
        if w.acc then
            local sn = w.sn[mine] or {}
            local score = math.min(5000, math.floor(notoriety(mine)))
            if not sn.s and t >= w.acc and t <= w.acc + 2 * DAY then
                self:Append({ k = "wsnap", b = w.id, it = "s", amt = score })
            elseif sn.s and not sn.e and t >= w.acc + M.WAGER_DAYS * DAY and t <= w.acc + M.WAGER_GRACE_DAYS * DAY then
                self:Append({ k = "wsnap", b = w.id, it = "e", amt = score })
            end
        end
    end
end

-- Tips left on a Showcase this week: { total, count }
function M:TipsFor(name)
    local a = self:Calc().fam[self:Fam(name) or ""]
    local total, n, from = 0, 0, now() - 7 * DAY
    for _, g in ipairs(a and a.incoming or {}) do
        if g.note == "Showcase tip" and g.at >= from then total = total + g.amt; n = n + 1 end
    end
    return total, n
end
function M:Tip(to, amt) return self:Gift(to, amt or 5, "Showcase tip") end

-- A bought profile sound, played when I open a guildmate's card.
function M:PlayProfileSound(name)
    if GuildOS.db and GuildOS.db.settings and GuildOS.db.settings.marksSoundOff then return end
    local ok, fx = pcall(self.FlairOf, self, name)
    local o = ok and fx and fx.sn and M.OPT_BY["sn:" .. fx.sn]
    if not (o and o.c and PlaySound) then return end
    local t = GetTime and GetTime() or 0
    self._snd = self._snd or {}
    if self._snd[low(name)] and t - self._snd[low(name)] < 20 then return end
    self._snd[low(name)] = t
    pcall(PlaySound, o.c, GuildOS:SoundChannel("Master"))
end
-- A short table / wheel sound from Media\Sounds (made for OutlawOS). Honors the same "sounds off" setting as profile sounds.
function M:Snd(name)
    if GuildOS.db and GuildOS.db.settings and GuildOS.db.settings.marksSoundOff then return end
    if PlaySoundFile and name then pcall(PlaySoundFile, "Interface\\AddOns\\OutlawOS\\Media\\Sounds\\mk_" .. name .. ".mp3", GuildOS:SoundChannel("Master")) end
end
function M:OptValue(name, slot)
    local v = self:FlairOf(name)[slot]
    local o = v and M.OPT_BY[slot .. ":" .. v]
    return o and o.c or nil
end

----------------------------------------------------------------------
-- More ways to earn: the Lucky Draw and the things the client notices by itself
----------------------------------------------------------------------
function M:SpinState()
    local f = self:MyFam()
    local a = f and self:Calc().fam[f] or blank()
    local t = now()
    local ready = t >= (a.spinAt or 0) + M.SPIN_HOURS * 3600 - 3600
    if GuildOS.db and GuildOS.db.marksSpinTest then ready = true end
    local extra = (a.xTok or 0) - (a.xUsed or 0)
    return { extra = extra, boughtToday = a.xBuyDay and a.xBuyDay[dy(t)] and true or false, ready = ready, left = ready and 0 or ((a.spinAt or 0) + M.SPIN_HOURS * 3600 - t), n = a.spinN or 0, won = a.spinWon or 0, last = a.spinAt or 0 }
end

-- Take the spin. Returns true, Marks won.
function M:Spin()
    local f = self:MyFam()
    if not f then return false, "Not ready yet." end
    local st = self:SpinState()
    local useExtra = (not st.ready) and st.extra > 0
    if not st.ready and not useExtra then return false, "Your next spin is not ready yet." end
    self._spinTest = nil
    if GuildOS.db and GuildOS.db.marksSpinTest then
        -- a test spin (Guild Master only, /outlawos marks resetspin): a real roll, but nothing is paid and nothing is saved
        GuildOS.db.marksSpinTest = nil
        self._spinTest = true
        return true, M:SpinRoll({ id = math.random(1, 2000000000), at = now() }, f)
    end
    local d = self:DB()
    local top = 0
    for id in pairs(d and d.led and d.led[f] or {}) do if id > top then top = id end end
    local t = now()
    local roll = M:SpinRoll({ id = top + 1, at = t }, f)
    local ok, res = self:Append({ k = "claim", c = useExtra and "spinx" or "spin", amt = roll, at = t })
    if not ok then return false, res end
    self:Dirty()
    if res.at ~= t then return false, "Try again." end
    if roll >= 500 and GuildOS.Print then GuildOS:Print("Marks: you won " .. roll .. " Marks in the Lucky Draw!") end
    return true, roll
end

-- A free extra Lucky Draw spin for running a dungeon with guildmates: M.DUNGEON_GUILDIES guildmates in the group (you count),
-- for M.DUNGEON_MIN minutes in the same dungeon. Once a day. Checked every minute.
M.DUNGEON_GUILDIES, M.DUNGEON_MIN = 3, 10
function M:GuildiesInGroup()
    if not (IsInGroup and IsInGroup()) then return 0 end
    local fams, n = {}, 0
    local function add(unit)
        if not (UnitExists and UnitExists(unit)) then return end
        local nm = UnitName and UnitName(unit)
        if GuildOS.Compat.IsSecret(nm) then return end
        local inG = UnitIsInMyGuild and UnitIsInMyGuild(unit)
        if not inG and nm then inG = self:Member(nm) and true or false end
        local f = nm and self:Fam(nm)
        if inG and f and not fams[f] then fams[f] = true; n = n + 1 end
    end
    add("player")
    for i = 1, 4 do add("party" .. i) end
    return n
end
function M:DungeonCheck()
    local inI, typ = false, nil
    if IsInInstance then inI, typ = IsInInstance() end
    if not inI or typ ~= "party" then self._dgMin = 0; return end
    local f = self:MyFam()
    if not f then return end
    if self:GuildiesInGroup() >= M.DUNGEON_GUILDIES then self._dgMin = (self._dgMin or 0) + 1 else return end
    if self._dgMin < M.DUNGEON_MIN then return end
    local day = tostring(dy(now()))
    local a = self:Calc().fam[f] or blank()
    if a.earned["dgn|" .. day .. "|"] then return end
    local ok = self:Append({ k = "claim", c = "dgn", amt = 0, arg = day })
    if ok then
        self:Dirty()
        if GuildOS.Print then GuildOS:Print("Marks: a free extra Lucky Draw spin for running a dungeon with your guildmates! Open Shop > Earn.") end
    end
end

-- The pop-up for a Bounty Board crate: the crate's picture, its rarity in the crate's own colour, and a click to open the Shop.
-- Several in a row (a party clearing back to back) wait their turn.
M.BBC_COL = { "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }   -- Plain, Fine, Gilded, Grand, Kingpin
function M:CratePopup(tier, head, why)
    if not (CreateFrame and UIParent) then return end
    self._popQ = self._popQ or {}
    self._popQ[#self._popQ + 1] = { tier, head, why }
    if self._popUp then return end
    local function show()
        local q = table.remove(self._popQ, 1)
        if not q then self._popUp = nil; return end
        local t = q[1]
        self._popUp = true
        local cr = M.CRATES[t]
        local nm = cr and cr.name or "crate"
        local col = M.BBC_COL[t] or "ffd070"
        local f = self._popF
        if not f then
            f = CreateFrame("Frame", "GuildOSBoardCratePopup", UIParent, "BackdropTemplate")
            GuildOS:RightClose(f, nil, true)
            f:SetSize(420, 96)
            f:SetPoint("TOP", UIParent, "TOP", 0, -160)
            f:SetFrameStrata("FULLSCREEN_DIALOG")
            f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
            f:SetBackdropColor(0.07, 0.05, 0.03, 0.96)
            f:EnableMouse(true)
            f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(72, 72); f.icon:SetPoint("LEFT", f, "LEFT", 12, 0)
            f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); f.head:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 12, -4)
            f.head:SetText("Bounty Board clear!")
            f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            f.body:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -6); f.body:SetWidth(310); f.body:SetJustifyH("LEFT")
            f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            f.hint:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 12, 0); f.hint:SetText("Click to open the Shop, right-click to dismiss.")
            f:SetScript("OnMouseUp", function(self, btn)
                self._gen = (self._gen or 0) + 1; self:Hide()
                if btn == "RightButton" then M._popQ, M._popUp = {}, nil; return end   -- just gone, with any waiting; the crates are in the Inventory
                local P = GuildOS.MarksPanel
                if P and P.Open then pcall(P.Open, P, "inv") end
                if M._popQ and #M._popQ > 0 then show() else M._popUp = nil end
            end)
            self._popF = f
        end
        f._gen = (f._gen or 0) + 1
        local gen = f._gen
        f.icon:SetTexture("Interface\\AddOns\\OutlawOS\\Media\\" .. (M.CRATE_ICON[t] or "mk_pk_c1"))
        if GuildOS.IconAnim then if t <= 5 then GuildOS.IconAnim.Reg(f.icon, "crate" .. t) else GuildOS.IconAnim.Clear(f.icon) end end
        local r, g, b = tonumber(col:sub(1, 2), 16) / 255, tonumber(col:sub(3, 4), 16) / 255, tonumber(col:sub(5, 6), 16) / 255
        f:SetBackdropBorderColor(r, g, b, 1)
        f.head:SetText(q[2] or "Bounty Board clear!")
        f.body:SetText("You received a |cff" .. col .. nm .. "|r " .. (q[3] or "for completing a Bounty Board dungeon!"))
        f:SetAlpha(1); f:Show()
        if PlaySound and SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST) end
        C_Timer.After(10, function()
            if f._gen == gen and f:IsShown() then
                f:Hide()
                if #M._popQ > 0 then show() else M._popUp = nil end
            end
        end)
    end
    show()
end

-- Bounty Board clears: one random crate for each board dungeon cleared this week. Called at login, every half hour and
-- the moment a board clear is logged (Modules/DungeonLog.lua).
function M:BoardCrates()
    local f = self:MyFam()
    if not f or not GuildOSDB then return end
    local t = now()
    local a = self:Calc().fam[f] or blank()
    local function claim(c, amt, arg) return self:Append({ k = "claim", c = c, amt = amt, arg = arg }) end
    local EK = E()
    if t >= M.BBC_FROM and EK and EK.MyBoardClears then
        local seen, names = {}, { UnitName and UnitName("player") or nil, f }
        for _, nm in ipairs(names) do
            local okb, set = pcall(EK.MyBoardClears, EK, nm)
            if okb and type(set) == "table" then
                for dk in pairs(set) do
                    local arg = wk(t) .. ":" .. dk
                    if not seen[arg] and not a.earned["bbc|" .. arg .. "|"] then
                        seen[arg] = true
                        if claim("bbc", 0, arg) then
                            GuildOS:Print("|cffffd070Marks:|r Bounty Board clear! A free crate is waiting in Shop > Inventory.")
                            local g2 = self:Calc().fam[f]
                            g2 = g2 and g2.bbc and g2.bbc["bb:" .. arg]
                            if g2 then pcall(self.CratePopup, self, g2.tier) end
                        end
                    end
                end
            end
        end
    end
end

-- Raffle and anniversary crates (2.10.00), checked at login and every half hour with the Bounty Board ones.
-- A Plain crate for everyone who entered the Sunday raffle and did not win (once the draw is over: 3 places drawn and 15 minutes
-- quiet), and a Grand crate on the anniversary of joining the guild (up to 3 days late), once a year.
M.RFC_FROM = 1797724800            -- Sun 20 Dec 2026 00:00 UTC: the first raffle and the first anniversaries that count
-- The Christmas gift: Marks and Winter Veil crates for everyone who logs in on Christmas Day 2026, once per member (alts share it).
-- From midnight Eastern to midnight Pacific, so it is the whole of Christmas Day everywhere in the US.
M.XMAS = { arg = "2026", marks = 250, crates = 5, from = 1798174800, to = 1798272000, late = 8 * DAY }
-- Somebody who played on Christmas with an older version gets it when they update, up to `late` afterwards: their own ledger
-- must hold something they did that day (the daily Marks, a crate, a spin).
function M:XmasGift()
    local X, t, f = M.XMAS, now(), self:MyFam()
    if self._xmasDone or not f or t < X.from then return end
    if t >= X.to + X.late then self._xmasDone = true; return end
    local a = self:Calc().fam[f]
    if a and a.earned["xmas|" .. X.arg .. "|"] then self._xmasDone = true; return end
    if t >= X.to then
        local d, here = self:DB(), false
        for _, e in pairs(d and d.led[f] or {}) do if e.at >= X.from and e.at < X.to then here = true; break end end
        if not here then self._xmasDone = true; return end
    end
    if self:Append({ k = "claim", c = "xmas", amt = X.marks, arg = X.arg }) then
        self._xmasDone = true
        GuildOS:Print("|cffffd070Marks:|r Merry Christmas! " .. X.marks .. " Marks are yours, and " .. X.crates .. " Winter Veil crates are waiting in Shop > Inventory.")
        pcall(self.CratePopup, self, 6, "Merry Christmas!", "and " .. (X.crates - 1) .. " more, plus " .. X.marks .. " Marks. Thank you for being here!")
    end
end

function M:OccasionCrates()
    pcall(self.XmasGift, self)
    local f = self:MyFam()
    if not f or not GuildOSDB then return end
    local t = now()
    if t < M.RFC_FROM then return end
    local EK = E()
    local a = self:Calc().fam[f] or blank()
    local function claim(c, arg) return self:Append({ k = "claim", c = c, amt = 0, arg = arg }) end
    local function got(key)
        local g = self:Calc().fam[f]
        g = g and g.bbc and g.bbc[key]
        return g
    end
    -- the raffle
    if EK and EK.Raffle and EK.ParseRaffle then
        local okr, r = pcall(EK.Raffle, EK)
        if okr and type(r) == "table" and type(r.winners) == "table" and #r.winners >= 3 and tonumber(r.drawnAt) and t - r.drawnAt >= 900 and r.drawnAt >= M.RFC_FROM then
            local arg = tostring(wk(r.drawnAt))
            if not a.earned["rfc|" .. arg .. "|"] then
                local me2 = {}
                local pn = UnitName and UnitName("player")
                if pn then me2[low(pn)] = true end
                me2[low(f)] = true
                local entered, won = false, false
                local okp, list = pcall(EK.ParseRaffle, EK, r.text)
                for _, en in ipairs(okp and list or {}) do if me2[low((tostring(en.name):gsub("%-.*$", "")))] then entered = true end end
                for _, w2 in ipairs(r.winners) do if w2 and me2[low((tostring(w2.name):gsub("%-.*$", "")))] then won = true end end
                if entered and not won and claim("rfc", arg) then
                    GuildOS:Print("|cffffd070Marks:|r Thanks for entering the raffle. A free Plain crate is waiting in Shop > Inventory.")
                    local g2 = got("rf:" .. arg)
                    if g2 then pcall(self.CratePopup, self, g2.tier, "Raffle crate!", "for entering the Sunday Raffle. Thank you!") end
                end
            end
        end
    end
    -- the anniversary
    if EK and EK.JoinedAt then
        local pn = UnitName and UnitName("player")
        local okj, joined = pcall(EK.JoinedAt, EK, pn or f)
        if okj and type(joined) == "number" and joined > 0 then
            local jd = date("*t", joined)
            local yr = tonumber(date("%Y", t))
            if jd and yr and yr > jd.year then
                local ann = time({ year = yr, month = jd.month, day = jd.day, hour = 12 })
                if ann and t >= ann and t - ann <= 3 * DAY then
                    local arg = date("!%Y", t)
                    if not a.earned["bday|" .. arg .. "|"] and claim("bday", arg) then
                        GuildOS:Print("|cffffd070Marks:|r Happy guild anniversary! A free Grand crate is waiting in Shop > Inventory.")
                        local g2 = got("bd:" .. arg)
                        if g2 then pcall(self.CratePopup, self, g2.tier, "Happy anniversary!", "for another year with the Outlaws. Thank you!") end
                    end
                end
            end
        end
    end
end

-- A raid this member signed up for at least a day ahead and was in (Modules/RaidNight.lua reads both). Once a raid.
function M:ClaimRaid(id, title)
    local f = self:MyFam()
    if not f or not GuildOSDB or now() < M.RAID_FROM then return false end
    local a = self:Calc().fam[f] or blank()
    local arg = tostring(id):sub(1, 40)
    if a.earned["raid|" .. arg .. "|"] or (a.earnWk[wk(now()) .. ":raid"] or 0) >= M.RAID_WEEK then return false end
    return self:Append({ k = "claim", c = "raid", amt = M.RAID_MARKS, arg = arg, note = clip(title or "", 40) }) and true or false
end

-- Everything a member earns without pressing anything. Runs at login and every half hour.
function M:EarnAuto()
    local f, d = self:MyFam(), self:DB()
    if not (f and d and GuildOSDB) then return end
    local t = now()
    local a = self:Calc().fam[f] or blank()
    local made = 0
    local function claim(c, amt, arg, to)
        local ok = self:Append({ k = "claim", c = c, amt = amt, arg = arg, to = to })
        if ok then made = made + 1 end
        return ok
    end
    GuildOSDB.marksEarn = GuildOSDB.marksEarn or {}
    local s = GuildOSDB.marksEarn
    local today = dy(t)
    local v2 = t >= M.ODDS2_FROM
    local EV = v2 and M.EARN2 or M.EARN
    -- A little something for every day you play (from the new rules on)
    if v2 and not a.earned["day|" .. tostring(today) .. "|"] then claim("day", M.DAILY_MARKS, tostring(today)) end
    -- Bounty Board clears: one random crate for each board dungeon cleared this week (once per dungeon per Marks week)
    self:BoardCrates()
    pcall(self.OccasionCrates, self)
    if GuildOS.Challenges and GuildOS.Challenges.Tick then pcall(GuildOS.Challenges.Tick, GuildOS.Challenges) end
    -- Streak Keeper: days in a row. One missed day is forgiven, once a week.
    if s.last == nil then s.n, s.cycle = 1, today
    elseif s.last < today then
        local gap = today - s.last
        if gap == 1 then s.n = (s.n or 0) + 1
        elseif gap == 2 and (s.graceAt or -99) <= today - 7 then s.n = (s.n or 0) + 1; s.graceAt = today
        else s.n, s.cycle = 1, today end
    end
    s.last = today
    pcall(self.PublishStreak, self, s.n or 1, today)
    for _, c in ipairs(M.SK_ORDER) do
        local ms = (v2 and M.SK_MS2 or M.SK_MS)[c]
        if (s.n or 0) >= ms[1] and not a.earned[c .. "|" .. tostring(s.cycle) .. "|"] then claim(c, ms[2], tostring(s.cycle)) end
    end
    if (s.n or 0) >= M.SK_MS.sk30[1] then s.n, s.cycle = 0, today end
    -- Welcome back: away for a month, then here again
    if s.seen and not self._backChecked and t - s.seen >= M.BACK_AWAY_DAYS * DAY and t >= (a.backAt or 0) + M.BACK_COOLDOWN_DAYS * DAY then
        if claim("back", v2 and M.BACK_MARKS2 or M.BACK_MARKS) then GuildOS:Print("Marks: welcome back! +" .. (v2 and M.BACK_MARKS2 or M.BACK_MARKS) .. " Marks.") end
    end
    self._backChecked = true
    s.seen = t
    -- A recruit that stayed: an invite I made through the join list, still in the guild a week later
    local JR = GuildOS.JoinRequests
    if JR and JR.List then
        local okl, rows = pcall(JR.List, JR)
        for _, r in ipairs(okl and rows or {}) do
            if r.status == "invited" and r.decidedBy and M.short(r.decidedBy) and low(r.decidedBy) == low(me()) and r.character and (r.decidedAt or 0) > 0
               and t - r.decidedAt >= M.EARN.recWait * DAY and self:Member(r.character) then
                local rf = self:Fam(r.character)
                if rf and rf ~= f and not a.earned["rec|" .. "" .. "|" .. rf] then claim("rec", EV.rec, nil, r.character) end
            end
        end
    end
    -- A mentorship I finished as the mentee
    local Mt = GuildOS.Mentorship
    local okm, md = pcall(function() return Mt and Mt.DB and Mt:DB() end)
    if okm and md and md.pairs then
        for _, p in pairs(md.pairs) do
            if p.st == "graduated" and p.mentee and p.mentor and self:Fam(p.mentee) == f then
                local rf = self:Fam(p.mentor)
                if rf and rf ~= f and not a.earned["grad|mentee|" .. rf] then claim("grad", EV.gradMentee, "mentee", p.mentor) end
            end
        end
    end
    -- An order I crafted that is done
    local CO = GuildOS.CraftOrders
    local mk = CO and CO.MyKey and CO:MyKey()
    if CO and CO.Store and mk then
        local okc, orders = pcall(CO.Store)
        for id, o in pairs(okc and orders or {}) do
            if type(o) == "table" and o.st == "done" and o.cr == mk and o.who and o.who ~= mk and (o.at or 0) > t - 14 * DAY then
                local who = CO.NameOf(o.who)
                local rf = self:Fam(who)
                local arg = tostring(id):sub(1, 40)
                if rf and rf ~= f and not a.earned["craft|" .. arg .. "|" .. rf] then claim("craft", EV.craft, arg, who) end
            end
        end
    end
    -- Guild Bank gold I put in over the last week, once a Marks week
    local GB = GuildOS.GuildBank
    local w = wk(t)
    if GB and GB.Contributions and not a.earned["bank|" .. w .. "|"] then
        local okb, tot = pcall(GB.Contributions, GB, 7)
        if okb and type(tot) == "table" then
            local copper = 0
            for name, r in pairs(tot) do if self:Fam(name) == f then copper = copper + (r.dg or 0) end end
            local marks = v2 and math.min(EV.bankMax, math.floor(copper / 10000 / EV.bankGoldPer) * EV.bankPer) or math.min(EV.bankMax, math.floor(copper / 10000 / EV.bankGoldPer))
            if marks >= 1 then claim("bank", marks, tostring(w)) end
        end
    end
    -- The season ladder: in the last days of the month, the top three Notoriety gainers can claim
    local ym = date("%Y%m", t)
    if date("%Y%m", t + M.EARN.ladderDays * DAY) ~= ym and not a.earned["lad|" .. ym .. "|"] then
        local rk = self:LadderRank()
        if rk and rk <= #EV.ladder then claim("lad", EV.ladder[rk], ym) end
    end
    if made > 0 then self:Dirty() end
    return made
end

-- Login streak, shared (2.05.00): each client tells the guild its streak once a day. It only feeds the streak flame, never Marks.
function M:PublishStreak(n, today)
    local d = self:DB(); local f = self:MyFam()
    if not (d and f) then return end
    d.streaks = type(d.streaks) == "table" and d.streaks or {}
    d.streaks[f] = { n = n, day = today }
    self:Publish("sk", { n = n, day = today }, "BULK")
end
-- Days in a row for a member, or nil when unknown or stale (more than two days old).
function M:StreakOf(name)
    local f = self:Fam(name or me()); if not f then return nil end
    local s = GuildOSDB and GuildOSDB.marksEarn
    if f == self:MyFam() and s and s.n then return s.n end
    local d = self:DB(); local r = d and d.streaks and d.streaks[f]
    if r and tonumber(r.n) and tonumber(r.day) and dy(now()) - r.day <= 2 then return r.n end
    return nil
end

-- Where I stand this month by Notoriety gained (1 to 3 is a prize), or nil. Ties share the better place.
function M:LadderRank()
    local e, f = E(), self:MyFam()
    if not (e and e.NotorietyBoard and f) then return nil end
    local ok, rows = pcall(e.NotorietyBoard, e)
    if not ok or type(rows) ~= "table" then return nil end
    local mine = 0
    for _, r in ipairs(rows) do if low(r.name) == f then mine = r.monthGain or 0 end end
    if mine <= 0 then return nil end
    local ahead = 0
    for _, r in ipairs(rows) do if (r.monthGain or 0) > mine then ahead = ahead + 1 end end
    return ahead + 1, mine
end

-- The top of this month's ladder for the Earn page: { { name, gain } }, up to n.
function M:LadderTop(n)
    local e = E()
    local out = {}
    if not (e and e.NotorietyBoard) then return out end
    local ok, rows = pcall(e.NotorietyBoard, e)
    if not ok or type(rows) ~= "table" then return out end
    local list = {}
    for _, r in ipairs(rows) do if (r.monthGain or 0) > 0 then list[#list + 1] = { name = r.name, gain = r.monthGain } end end
    table.sort(list, function(x, y) if x.gain ~= y.gain then return x.gain > y.gain end return tostring(x.name) < tostring(y.name) end)
    for i = 1, math.min(n or 3, #list) do out[i] = list[i] end
    return out
end

-- What the Earn page shows: my totals from each source.
function M:EarnSummary()
    local f = self:MyFam()
    local a = f and self:Calc().fam[f] or blank()
    local by = { day = 0, spin = 0, spinx = 0, dgn = 0, sk = 0, back = 0, rec = 0, grad = 0, craft = 0, bank = 0, lad = 0 }
    for _, e in ipairs(a.history) do
        if e.k == "claim" then
            local pre = tostring(e.c or ""):match("^(%a+)")
            if by[pre] then by[pre] = by[pre] + e.amt end
        end
    end
    by.cheer, by.sets = a.cheerEarn or 0, a.setPay or 0
    local s = GuildOSDB and GuildOSDB.marksEarn or {}
    return { by = by, streak = s.n or 0, spin = self:SpinState(), cycle = s.cycle }
end

function M:Init()
    wireKeepsakes()
    local S = GuildOS.SyncService
    if S and S.On then
        if S.GUILD_ONLY_DOMAINS then S.GUILD_ONLY_DOMAINS[SYNC] = true end
        S:On(SYNC, function(env, sender) pcall(M.OnSync, M, env, sender) end)
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(40 + math.random() * 20, function()
            pcall(M.AutoClaims, M)
            pcall(M.EarnAuto, M)
            local LS = GuildOS.LoginSync
            local w = LS and LS:CanDirect() and 1 or nil
            pcall(w and M.PublishOwnLine or M.PublishRecent, M)
            pcall(M.PublishOldLines, M)
            M:Publish("pull", { h = M:LedgerDigest(), cap = M.LEDGER_MAX, w = w, o = 1 }, "BULK")
            -- once an hour, for an entry that was lost on the way; clients before 2.12.06 do not answer it
            if C_Timer.NewTicker then
                GuildOS.Compat.NewTicker(3600, function()
                    C_Timer.After(math.random() * 600, function() pcall(function() M:Publish("have", { h = M:LedgerDigest(), cap = M.LEDGER_MAX, w = w }, "BULK") end) end)
                end)
            end
            pcall(M.WagerTick, M)
            pcall(M.SnapshotStats, M)
            pcall(M.CrateRemind, M)
            pcall(M.AlertNotice, M)
        end)
        if C_Timer.NewTicker then GuildOS.Compat.NewTicker(600, function() pcall(M.WagerTick, M) end); GuildOS.Compat.NewTicker(1800, function() pcall(M.EarnAuto, M) end); GuildOS.Compat.NewTicker(60, function() pcall(M.DungeonCheck, M) end); GuildOS.Compat.NewTicker(120, function() pcall(M.CrateRemind, M); pcall(M.VoucherRemind, M) end) end
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() C_Timer.After(6, function() pcall(M.Init, M) end) end)


----------------------------------------------------------------------
-- A bought login line: shown in chat when that guildmate comes online
----------------------------------------------------------------------
do
    local seenAt = {}
    local lf = CreateFrame("Frame")
    GuildOS.Compat.Share(lf, "CHAT_MSG_SYSTEM")
    lf:SetScript("OnEvent", function(_, _, msg)
        if GuildOS.Compat.IsSecret(msg) or type(msg) ~= "string" then return end   -- chat in lockdown: nothing readable
        local name = msg:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%[?([^%]%s]+)%]? has come online")
        if not name then return end
        local ok, fx = pcall(function() return M:FlairOf(name) end)
        local line = ok and fx and fx.ll
        if not line or low(name) == low(me()) then return end
        local t = GetTime and GetTime() or 0
        if seenAt[low(name)] and t - seenAt[low(name)] < 1800 then return end
        seenAt[low(name)] = t
        GuildOS:Print("|cff" .. M:ToastHex(name) .. M:Proper(M:Fam(name) or name) .. " arrives:|r " .. line)
    end)
end
