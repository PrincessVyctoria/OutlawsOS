----------------------------------------------------------------------
-- OutlawOS - The Great Heist, the trimmings (3.13.00), on top of Modules/Heist.lua: the Warden's letters, what is behind the
-- doors, who tipped him off, which role suits you, the day's twist in the mini-games and their best times, crests, streaks and
-- rivals for the crews, the wanted posters, the road home and the closing credits. The screens are in UI/HeistExtra.lua.
----------------------------------------------------------------------
local H = GuildOS.Heist
if not H then return end
local floor, max, min = math.floor, math.max, math.min

----------------------------------------------------------------------
-- The Warden writes every morning. The last line is about the doors.
----------------------------------------------------------------------
H.LETTERS = {
    "To whom it may concern.\n\nMy vault is the safest place in the north. Six doors, forty guards, and me. I hear there are Outlaws in town, asking about it over their soup.\n\nAsk all you like.",
    "A quiet night. The cook says you ordered seconds.\n\nI have told the guards that you are tourists. Loud ones.",
    "One of you waved at me this morning. From the roof. Of MY tower.\n\nI waved back before I knew what I was doing. It will not happen again.",
    "I have counted my keys. I have counted them again. There was one more the second time, and that is somehow worse.",
    "To settle an argument in the guard room: no, you may NOT \"just have a quick look\" inside.\n\nAnd please stop sending the penguin to ask.",
    "Somebody has oiled my hinges.\n\nThey used to shriek so nicely. I slept well behind that noise. I have not slept since.",
    "One week of this. My guards have learned your songs. They sing them on duty, in harmony.\n\nI am not angry. I am only writing it down.",
    "HA.\n\nA note came in the night, signed \"A Friend\". Somebody in your town has told me about your plan! It is written in a neat, round hand, every letter perfect.\n\nWho could it be, I wonder? I won't tell. I wouldn't like to spoil it.",
    "My Friend has written again. There is a greasy thumbprint in the corner. No gloves, this one. How careless, and how very useful.\n\nAlso, something in my cellar glittered tonight. I have told it to stop.",
    "My Friend writes that they are up at four every morning, before anybody else in town, and that this is when they see your lanterns.\n\nAt FOUR. I like this person more and more.",
    "I turned the latest note over. Something is written on the back and crossed out: \"two onions, a pinch of salt, stir until it smells like home\".\n\nI have read it eleven times. It must be a code.",
    "I have moved my bed in front of the vault.\n\nIt is cold here. The vault hums at night. I hum back. We are managing.",
    "So it is tonight. I know it, and you know I know it.\n\nI have polished my boots. If it has to happen, it will happen to a man with clean boots.",
    "You took it. You took ALL of it. You even took the rug.\n\nI am coming after you, as soon as I find my other boot.",
    "I followed your tracks to a tavern. It was warm inside. Somebody gave me soup.\n\nI will write the arrest warrants tomorrow. Perhaps the day after.\n\nIt is very good soup.",
}
H.LETTER_PS = {
    [0] = "P.S. All six doors are shut. I checked.",
    "P.S. The Ice Gate is open. Ice melts. It proves nothing.",
    "P.S. Two doors. I have two doors fewer than I am comfortable with.",
    "P.S. The clockmaker swore that lock could not be opened. He also swore when it was.",
    "P.S. You let the beasts out. They came back. They liked you better and only wanted their blankets.",
    "P.S. There is one door left. ONE. I have started to talk to it.",
    "P.S. Keep the key. I have no use for it now.",
}
function H:LetterDay() return self:Now() < self.SHOW_FROM and 0 or self:Day() or self.DAYS end
function H:Letter(d)
    local t = self.LETTERS[d]
    if not t then return nil end
    return t, d == self:LetterDay() and self.LETTER_PS[self:DoorNow() - 1] or nil
end
function H:LetterNew() local d = self:LetterDay(); local s = self:Data(); return d > 0 and not (s.read and s.read[d]) end
function H:LetterRead(d) local s = self:Data(); s.read = s.read or {}; s.read[d] = true end

----------------------------------------------------------------------
-- Behind the doors
----------------------------------------------------------------------
H.ROOMS = {
    { "The ice has given way, and there is a tunnel behind it. Somebody lost a glove here, and somebody else came back to look for it. Both sets of footprints lead on.", "Next door: you can smell soup. Guards are nothing without their dinner." },
    { "They left in a hurry. The soup is still warm and the cards are still on the table. The guard by the fire had a very good hand.", "Next door: something is ticking. It has been ticking since you came in." },
    { "Brass wheels as big as carts, all of them turning for one small lock. On the workbench lies a note: \"Cannot be opened. T. Wexley.\" Somebody has drawn a smiling face on it.", "Next door: scratching. It stops when you listen." },
    { "The cages were never locked. The blankets are folded, and every bowl has a name on it. Two eyes watch you from the straw and decide that you will do.", "Next door: you will meet the whole crew in there. Twice." },
    { "A hundred of you look back, and one of them winks. There is only one way through, and it is the mirror with the crack.", "The last door: round, golden and humming. Bring everybody." },
    { "And there it is. Gold up to the knees, and in the middle the Heart of the Vault, turning in the air as if it had been waiting for company.", "The way out: fast." },
}

----------------------------------------------------------------------
-- Who tipped off the Warden? Four people from town, clues in the letters from day eight on, and everybody has one vote.
----------------------------------------------------------------------
H.SUSPECTS = {
    { "Mother Pottle", "The cook. Up at four to light the ovens. Writes the menu on the board every day, and it's lovely to look at." },
    { "Tibb Wexley",   "The clockmaker. Draws every wheel as neat as print. Nobody has ever seen him before noon." },
    { "Big Orrin",     "The sled keeper. Up with the dogs, long before dawn. Never learned to write, and signs with an X." },
    { "Silas Sable",   "The ice merchant. A beautiful hand, and up before the sun. Nobody has ever seen him without his gloves." },
}
H.CLUES = { { 8, "The notes are written in a neat, round hand." }, { 9, "There is a greasy thumbprint. No gloves." }, { 10, "The Friend is up at four every morning." }, { 11, "On the back: two onions, a pinch of salt." } }
H.VOTE_FROM = 8
local CULPRIT = 1
function H:VoteOpen() local d = self:Day(); return d ~= nil and d >= self.VOTE_FROM and self:Now() < self.FINALE_AT end
function H:VoteOver() return self:Now() >= self.FINALE_AT + self.OPEN_SEC end
function H:Votes()
    local n, all = { 0, 0, 0, 0 }, 0
    for _, x in pairs(self:Data().x) do if x.tv then n[x.tv] = n[x.tv] + 1; all = all + 1 end end
    return n, all
end
function H:MyVote() local x = self:Data().x[self:Key()]; return x and x.tv end
function H:Vote(i)
    if not self.SUSPECTS[i] then return false, "Pick one of the four." end
    if not self:VoteOpen() then return false, self:Now() >= self.FINALE_AT and "The vote is over." or "The vote starts on day " .. self.VOTE_FROM .. "." end
    self:TouchX(function(x) x.tv = i end, true)
    return true, "You think it was " .. self.SUSPECTS[i][1] .. ". You can change your mind until the Big Score."
end
function H:Verdict()      -- who it was, and whether most of us knew
    if not self:VoteOver() then return nil end
    local n, all = self:Votes()
    local top = 1
    for i = 2, 4 do if n[i] > n[top] then top = i end end
    return CULPRIT, all > 0 and top == CULPRIT and n[top] * 2 > 0, all
end
H.CONFESSION = "It was Mother Pottle! The Warden once called her soup \"adequate\", and nobody up there had ever said anything so nice. She is very sorry. There is soup for everybody."

----------------------------------------------------------------------
-- Which role are you? Each answer is for one of the four.
----------------------------------------------------------------------
H.QUIZ = {
    { "The door is locked. What now?", { { 3, "It won't be a door for long." }, { 1, "Hold my tea. Two minutes." }, { 4, "I'll bring the sled round to the window." }, { 2, "The guard has the key on his belt. Left side." } } },
    { "What's in your bag?", { { 2, "Snacks for a long wait." }, { 4, "A spare rein and a good whistle." }, { 1, "Forty tiny tools, all in order." }, { 3, "You need a bag?" } } },
    { "Somebody is coming!", { { 4, "Everybody in. Hold on to your hats." }, { 3, "Good. I was getting bored." }, { 2, "I know. I told you a minute ago." }, { 1, "Shh. Nearly done." } } },
    { "How do you spend your share?", { { 1, "On a better lock, to see if I can open it." }, { 2, "I bury it, and I remember where." }, { 3, "A feast. For everybody. Twice." }, { 4, "On something faster." } } },
}
function H:QuizRole(answers)      -- { role, role, role, role }: most of them, and the first one when it's a tie
    local n, best = { 0, 0, 0, 0 }, nil
    for _, r in ipairs(answers) do n[r] = n[r] + 1 end
    for _, r in ipairs(answers) do if not best or n[r] > n[best] then best = r end end
    return best
end

----------------------------------------------------------------------
-- The day's twist: the same four games, a little different. None on the first day; after that every game has its own round.
----------------------------------------------------------------------
H.TWISTS = {
    { { "rust", "Rusty lock", "The ring sticks and then slips." }, { "flicker", "Bad candle", "The light keeps going out." } },
    { { "sleepy", "Sleepy guards", "They are slower today, but there is one more of them." }, { "dark", "No torches", "It's pitch dark. Watch the lanterns." } },
    { { "slip", "Icy handle", "The mark is fast in the middle and slow at the edges." }, { "thick", "Thick ice", "One more hit, but more green." } },
    { { "fog", "Fog on the road", "You see the ice late." }, { "rush", "Gold rush", "Sacks everywhere!" }, { "night", "Night run", "Only your lantern shows the way." } },
}
function H:Twist(g)
    local d = self:Day()
    if not d or d == 1 then return nil end
    local l = self.TWISTS[g]
    return l[(d + g) % (#l + 1)]      -- none of them every third or fourth day
end

----------------------------------------------------------------------
-- The best of the day. One number each, less is better: hundredths of a second for the lock and the ice; for the guards a
-- mistake counts more than any time; for the sled the gold, and then the knocks.
----------------------------------------------------------------------
H.BOARD = { { "The Lock", "fastest" }, { "The Guards", "cleanest" }, { "The Ice", "fastest" }, { "The Sled", "most gold" } }
function H:Score(g, last)
    local cs = max(1, floor((last.clock or 0) * 100 + 0.5))
    if g == 2 then return min(99999, (last.lost or 0) * 10000 + cs) end
    if g == 4 then return max(1, (200 - min(199, last.gold or 0)) * 10 + min(9, last.lost or 0)) end
    return min(99999, cs)
end
function H:ScoreText(g, v)
    if g == 2 then local m = floor(v / 10000); return (m == 0 and "clean" or m == 1 and "1 slip" or m .. " slips") .. ", " .. string.format("%.1f s", v % 10000 / 100) end
    if g == 4 then local n = 200 - floor(v / 10); return n .. (n == 1 and " sack" or " sacks") end
    return string.format("%.2f s", v / 100)
end
function H:Won(g, last)      -- a mini-game was won: is it my best today, or the best of all?
    local d = self:Day()
    if not d or not last then return nil end
    local v, k = self:Score(g, last), self:Key()
    local x = self:Data().x[k]
    local b = x and x.b and x.b[g]
    local first = (self:Top(g, 1)[1] or {}).v
    if b and b[1] == d and v >= b[2] then return nil end
    self:TouchX(function(q) q.b = q.b or {}; q.b[g] = { d, v, b and min(b[3], v) or v } end)
    if not first or v < first then return "best" end
    return "mine"
end
function H:Top(g, n, ever)
    return self.Kept("top" .. g .. " " .. (n or 5) .. (ever and "e" or "d" .. (self:Day() or self.DAYS)), function() return self:_Top(g, n, ever) end)
end
function H:_Top(g, n, ever)
    local d, l = self:Day() or self.DAYS, {}
    for k, x in pairs(self:Data().x) do local b = x.b and x.b[g]; if b and (ever or b[1] == d) then l[#l + 1] = { k = k, v = ever and b[3] or b[2] } end end
    table.sort(l, function(a, b) if a.v ~= b.v then return a.v < b.v end return a.k < b.k end)
    for i = #l, (n or 5) + 1, -1 do l[i] = nil end
    return l
end

----------------------------------------------------------------------
-- Crews: the crest, the streak, and who to beat today
----------------------------------------------------------------------
H.CREST_COLORS = { { 0.16, 0.34, 0.62 }, { 0.62, 0.16, 0.18 }, { 0.14, 0.46, 0.30 }, { 0.44, 0.22, 0.58 }, { 0.78, 0.50, 0.12 }, { 0.12, 0.48, 0.54 }, { 0.20, 0.22, 0.28 }, { 0.74, 0.34, 0.52 } }
H.CREST_NAMES = { "Key", "Eye", "Fist", "Sled", "Snowflake", "Lantern", "Penguin", "Wolf", "Crowbars", "Moon" }
function H:Crest(c)
    local x = self:Data().x[c] or {}
    local n = 0
    for i = 1, #(c or "") do n = (n * 31 + c:byte(i)) % 9973 end
    return x.em or n % 10 + 1, x.co or floor(n / 10) % 8 + 1
end
function H:SetCrest(em, co)
    local k = self:Key()
    if self:Mine().c ~= k then return false, "Only whoever started the crew can change the crest." end
    self:TouchX(function(x) local a, b = self:Crest(k); x.em, x.co = em or a, co or b end, true)
    return true, "That's your crest now."
end
-- Days in a row on which everybody in the crew did a job; today may still come.
function H:Streak(c)
    local d = self:Day() or self.DAYS
    local n, i = 0, self:CrewDay(c, d) and d or d - 1
    while i >= 1 and self:CrewDay(c, i) do n = n + 1; i = i - 1 end
    return n, self:CrewDay(c, d)
end
function H:CrewDayPts(c, d) local n = self:CrewBonus(c, d); for _, k in ipairs(c.who) do n = n + self:Points(k, d) end return n end
-- The rival of the day: the crews stand in a row by their points up to yesterday, and two beside each other are a pair. It
-- moves along by one each day, so it isn't always the same two.
function H:Rival(c, d)
    d = d or self:Day()
    if not d then return nil end
    local l = self.Kept("row" .. d, function()
        local t = {}
        for _, x in ipairs(self:Crews()) do if #x.who >= self.CREW_MIN then local n = 0; for i = 1, d - 1 do n = n + self:CrewDayPts(x, i) end t[#t + 1] = { c = x, n = n } end end
        table.sort(t, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.c.id < b.c.id end)
        return t
    end)
    for i, x in ipairs(l) do
        if x.c.id == c.id then
            local o = l[(i + d) % 2 == 0 and i + 1 or i - 1] or l[i - 1] or l[i + 1]
            if not o then return nil end
            return o.c, self:CrewDayPts(c, d), self:CrewDayPts(o.c, d)
        end
    end
end

----------------------------------------------------------------------
-- Wanted: a pet, its role, and what it did
----------------------------------------------------------------------
H.CRIMES = {
    { "Picked the lock on the cookie jar. Twice.", "Opened every door in town and closed none of them.", "Borrowed a key and returned it to the wrong kingdom.", "Broke into a bakery only to leave a tip." },
    { "Stared at a guard until he apologized.", "Knows what you did last winter.", "Kept watch for nine hours. It was the wrong house.", "Hooted at the wrong moment, on purpose." },
    { "Pulled a door that said \"push\". It came off.", "Carried off a safe, a table and the man asleep on it.", "Headbutted an ice sculpture of itself.", "Ate the evidence, the plate and the table." },
    { "Parked a sled on the Warden's roof.", "Drove through a wedding and was asked to stay.", "Took the scenic route with somebody else's gold.", "Ran over the same snowman four times." },
}
H.REWARDS = { "Two fish and a firm handshake", "All the soup you can carry", "One slightly used crowbar", "The Warden's second-best boots", "A warm blanket, no questions asked" }

----------------------------------------------------------------------
-- The road home: everybody's sled on one road while the Warden comes after us. 0 is the vault, 1 is the tavern.
----------------------------------------------------------------------
H.ROAD_PTS = 60      -- what it takes to get there, over both days
function H:RoadFrom() return self:DayStart(self.FINALE_DAY + 1) end
function H:RoadOpen() return self:Now() >= self.FINALE_AT + self.OPEN_SEC end
function H:Sleds() return self.Kept("sleds", function() return self:_Sleds() end) end
function H:_Sleds()
    local l = {}
    for k in pairs(self:Data().p) do
        if self:DaysDone(k) > 0 then
            local n = 0
            for d = self.FINALE_DAY + 1, self.DAYS do n = n + self:Points(k, d) end
            l[#l + 1] = { k = k, u = min(1, n / self.ROAD_PTS) }
        end
    end
    table.sort(l, function(a, b) if a.u ~= b.u then return a.u > b.u end return a.k < b.k end)
    return l
end
-- The Warden sets out with the morning after, and is always a little too slow. The hotter it is, the closer he gets.
function H:WardenAt()
    local u = max(0, min(1, (self:Now() - self:RoadFrom()) / (self.CLOSE_AT - self:RoadFrom())))
    return u * (0.35 + 0.5 * self:Heat() / 100)
end

----------------------------------------------------------------------
-- The closing credits, on the page and for Discord
----------------------------------------------------------------------
local function most(fn)      -- who has the most of something, and how much
    local best, n
    for k in pairs(H:Data().p) do local v = fn(k) or 0; if v > 0 and (not n or v > n or v == n and k < best) then best, n = k, v end end
    return best, n
end
function H:Stats()
    local s, o = self:Data(), {}
    local function add(t, k, v) if k then o[#o + 1] = { t, self:Called(k), v } end end
    local k, n = most(function(q) return self:DaysDone(q) end); add("Never missed a day", k, n and n .. (n == 1 and " day" or " days") .. " of jobs")
    k, n = most(function(q) local p = 0; for d = 1, self.DAYS do p = p + self:Points(q, d) end return p end); add("Carried the most gold", k, n and n .. " points")
    k, n = most(function(q) return (s.fin[q] or {}).w end); add("The Warden's worst headache", k, n and n .. " damage")
    for g, t in ipairs({ "Fastest fingers", "Sharpest eyes", "Hardest swing", "Greediest driver" }) do local b = self:Top(g, 1, true)[1]; if b then add(t, b.k, self:ScoreText(g, b.v)) end end
    k, n = most(function(q) local a = nil; for d = 1, self.DAYS do if self.JobCount((s.p[q].d or {})[d]) > 0 then a = d break end end return a and a >= self.LATE and a end); add("Fashionably late", k, n and "joined on day " .. n)
    return o
end
-- { { kind, text, more }, ... }: "h" a heading, "b" a big line, "t" a line, "p" a name with what for, "" a gap.
function H:Credits()
    local l, st = {}, self:FinState()
    local function add(k, t, m) l[#l + 1] = { k, t, m } end
    add("b", "The Great Heist"); add("t", "January 4 to 18, 2027"); add("")
    add("t", self:GradeText(st.grade)); add("t", st.n .. " Outlaws at the Big Score. Heat " .. self:Heat() .. "%. A cut of " .. self:Cut() .. " Marks for everybody."); add("")
    local top = self:TopCrews(3)
    if #top > 0 then
        add("h", "The best crews")
        for i, c in ipairs(top) do local w = {}; for j, k in ipairs(c.who) do w[j] = self:Called(k) end add("p", i .. ". " .. c.name, table.concat(w, ", ")) end
        add("")
    end
    local x = self:Stats()
    if #x > 0 then add("h", "Honorable mentions"); for _, q in ipairs(x) do add("p", q[1], q[2] .. ", " .. q[3]) end add("") end
    for r, R in ipairs(self.ROLES) do
        local who = {}
        for k, p in pairs(self:Data().p) do if p.r == r and self:DaysDone(k) > 0 then who[#who + 1] = self:Called(k) end end
        table.sort(who)
        if #who > 0 then
            add("h", ({ "The Lockpicks", "The Lookouts", "The Muscle", "The Getaway Drivers" })[r])
            for i = 1, #who, 4 do add("t", table.concat(who, "   ", i, min(#who, i + 3))) end
            add("")
        end
    end
    local _, knew, votes = self:Verdict()
    if votes and votes > 0 then add("h", "And the traitor"); add("t", self.CONFESSION); add("t", knew and "Most of us knew." or "Most of us had no idea."); add("") end
    add("h", "With"); add("p", "Warden Hoarfrost", "as himself"); add("p", "The Vault Penguin", "as the penguin"); add("")
    add("t", "No guards were harmed. One rug is still missing."); add(""); add("b", "Thank you, Outlaws.")
    return l
end
-- The same in short for Discord: under 2000 characters, whatever the guild did.
function H:CreditsText()
    local st, L = self:FinState(), { "## The Great Heist: that's a wrap!" }
    local function add(t) L[#L + 1] = t end
    local n = 0
    for k in pairs(self:Data().p) do if self:DaysDone(k) > 0 then n = n + 1 end end
    add(n .. " Outlaws did jobs, " .. st.n .. " of them were at the Big Score. " .. self:GradeText(st.grade))
    add("Heat at the end: **" .. self:Heat() .. "%**. Everybody's cut: **" .. self:Cut() .. " Marks**. Collect it until Jan 25.")
    local top = self:TopCrews(3)
    if #top > 0 then add(""); add("**The best crews**"); for i, c in ipairs(top) do local w = {}; for j, k in ipairs(c.who) do w[j] = self:Called(k) end add(i .. ". **" .. c.name .. "** (" .. c.pts .. "): " .. table.concat(w, ", ")) end end
    local x = self:Stats()
    if #x > 0 then add(""); add("**Honorable mentions**"); for _, q in ipairs(x) do add("- " .. q[1] .. ": **" .. q[2] .. "**, " .. q[3]) end end
    local _, knew, votes = self:Verdict()
    if votes and votes > 0 then add(""); add("**The traitor** was Mother Pottle, the cook. " .. (knew and "Most of us knew." or "Most of us had no idea.")) end
    add(""); add("Thank you, Outlaws. One rug is still missing.")
    while #L > 4 and #table.concat(L, "\n") > 1900 do table.remove(L, #L - 2) end
    return table.concat(L, "\n")
end
function H:Report()
    local MP, t = GuildOS.MarksPanel, self:CreditsText()
    if self.CopyBox then self:CopyBox("The Great Heist, for Discord", t) elseif MP and MP.Info then MP:Info("The Great Heist", t) else GuildOS:Print(t) end
end
-- For the website: how far the guild is, and nothing about anybody.
function H:Public()
    if self.demo or not self:Visible() then return nil end
    local i = self:DoorNow()
    local n = 0
    for k in pairs(self:Data().p) do if self:DaysDone(k) > 0 then n = n + 1 end end
    return { door = i, pts = self:Total(1, min(self.FINALE_DAY, self:Day() or self.FINALE_DAY)), goal = self.DOORS[i] and self.DOORS[i].goal or nil, from = i > 1 and i < 6 and self.DOORS[i - 1].goal or 0, n = n, crews = #self:Crews(), heat = self:Heat(), at = self:Now() }
end

function H:demoExtra(d, k, i, mk, today)
    local function one(n) return { today - (n % 4 == 0 and 1 or 0), 500 + (n * 379) % 900, 400 + (n * 131) % 100 } end
    d.x[k] = { b = {}, v = self.SHOW_FROM + i }
    local r = (i - 1) % 4 + 1
    local b = one(i); if b[1] < 1 then b[1] = 1 end
    if r == 2 then b[2], b[3] = b[2] + 800, b[3] + 700 elseif r == 4 then b[2], b[3] = 1880 + i % 7 * 10, 1860 + i % 3 * 10 end
    d.x[k].b[r] = b
    if today >= self.VOTE_FROM then d.x[k].tv = ({ 1, 4, 1, 2, 1, 3, 1 })[i % 7 + 1] end
    d.x[mk] = d.x[mk] or { b = { { max(1, today), 742, 690 } }, v = self.SHOW_FROM }
end

local T = GuildOS.SelfTest
if T and T.Register then
    T:Register("heist.extra", function()
        if #H.LETTERS ~= H.DAYS then return false, "letters" end
        for _, t in ipairs(H.LETTERS) do if #t > 420 then return false, "a letter is too long" end end
        if #H.ROOMS ~= 6 or #H.SUSPECTS ~= 4 then return false, "rooms" end
        for _, q in ipairs(H.QUIZ) do local has = 0; for _, a in ipairs(q[2]) do has = has + 10 ^ (a[1] - 1) end if has ~= 1111 then return false, "quiz" end end
        if H:QuizRole({ 2, 3, 3, 1 }) ~= 3 or H:QuizRole({ 4, 1, 2, 3 }) ~= 4 then return false, "quiz role" end
        if H:ScoreText(4, H:Score(4, { gold = 7, lost = 2 })) ~= "7 sacks" or H:Score(2, { clock = 40, lost = 0 }) >= H:Score(2, { clock = 9, lost = 1 }) then return false, "score" end
        return true
    end)
end
