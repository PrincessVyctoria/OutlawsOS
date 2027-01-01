----------------------------------------------------------------------
-- OutlawOS - Tips on new pages (2.32.00)
-- One small line under the tabs the first times a page is opened: what it is for and the one thing to try. It is
-- part of the page, not a window over it, and it goes after three visits or a click on "Got it". A page shows one
-- line, never a list. Settings > Profile turns them off or shows them again. Kept for the whole account.
----------------------------------------------------------------------
local T = {}
GuildOS.PageTips = T
local UI, C = GuildOS.UI, GuildOS.Colors
T.H, T.VISITS = 26, 3

T.TEXT = {
    home = "Your start page: what is happening, who is on, and anything that needs you. New here? Begin with whatever has a gold dot.",
    roster = "The Ledger is everyone in the guild. Click a name for their card, or press Ctrl+F to search.",
    raids = "Raid Night comes first: pick your role there and you are signed up.",
    shop = "You earn Marks by playing with the guild and spend them here. Shop > Earn shows how to get more.",
    recipes = "Who in the guild can make what. Search an item, then click a crafter to ask them.",
    guild = "The guild's own corner: the Bounty Board under Wanted, the raffle, polls and movie nights.",
    bank = "What the guild bank holds, seen from anywhere. Need something? Use Requests.",
    groups = "Looking for a group? See who is forming one, or press Form a group and let them come to you.",
    market = "Post what you sell or look for. One click on a post tells the other person you want it.",
    alliance = "News, chat and events from the guilds we are allied with.",
    recruitment = "Everything for bringing people in: messages, the scanner and the trials.",
    management = "Desk shows what waits for an officer. People and Admin hold the rest.",
    calendar = "Every event in one place. Click one to sign up; the time shown is yours.",
    mentorship = "New? Ask for a Mentor here. Been around a while? Apply to be one.",
    newsroom = "The Outlaw Gazette, the puzzle and the polls. Something to tell the guild? Send a tip.",
    pets = "Your pets: what they can do, how they look, their battles, adventures and items.",
    mychar = "Your own page: roles, specs, titles and what you have done with the guild.",
    settings = "Not sure where something is? Type it in the search box. Every page can be put back with Reset this page.",
}

local function seen()
    GuildOSDB.pageTips = GuildOSDB.pageTips or {}
    return GuildOSDB.pageTips
end
function T:On() return GuildOSDB == nil or seen().off ~= true end
function T:Set(on) seen().off = not on or nil; self:Refresh() end
function T:Again() GuildOSDB.pageTips = nil; self.shownFor = nil; self:Refresh(); GuildOS:Print("Page tips are back on.") end

local function build(f)
    local b = CreateFrame("Frame", nil, f)
    b:SetHeight(T.H - 4)
    local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(C.gold.r, C.gold.g, C.gold.b, 0.10)
    b.ok = UI:SetButtonVariant(UI:CreateButton(b, "Got it", 60, 18), "ghost")
    b.ok:SetPoint("RIGHT", -6, 0)
    b.ok:SetScript("OnClick", function() if T.key then seen()[T.key] = T.VISITS; T:Refresh() end end)
    b.fs = UI:CreateText(b, "", 12, C.text.r, C.text.g, C.text.b)
    b.fs:SetPoint("LEFT", 12, 0); b.fs:SetPoint("RIGHT", b.ok, "LEFT", -10, 0)
    b.fs:SetJustifyH("LEFT"); b.fs:SetWordWrap(false)
    b:Hide()
    return b
end

-- The room the line takes now, asked by the window's layout: 0 with none.
function T:Height() return self.showing and self.H or 0 end

function T:Place(x, y, right)
    if not self.bar then return end
    self.bar:SetShown(self.showing and true or false)
    self.bar:ClearAllPoints()
    self.bar:SetPoint("TOPLEFT", x, y); self.bar:SetPoint("TOPRIGHT", right, y)
end

function T:Refresh()
    local f, key = self.window, self.key
    if not f then return end
    local text = key and self.TEXT[key]
    local want = text and self:On() and (seen()[key] or 0) < self.VISITS and f.band ~= "bar" and f.band ~= "watch" or false
    if want then
        self.bar = self.bar or build(f)
        self.bar.fs:SetText("|cffe9c46aTip:|r " .. text)
    end
    if want ~= (self.showing or false) then
        self.showing = want
        f:Layout(f:GetWidth())
    end
end

-- A page was opened. A visit counts when the player leaves it, so the line stays for the whole of one.
function T:Opened(f, key)
    if self.key and self.key ~= key and self.showing then seen()[self.key] = (seen()[self.key] or 0) + 1 end
    self.window, self.key = f, key
    self:Refresh()
end
