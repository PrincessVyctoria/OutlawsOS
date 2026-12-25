-- A stand-in for the game, enough to load OutlawOS and open its pages (tools/perf_test.py). Not part of the addon.
NOW = 1797124000
local Tsec = 0
FRAMES, ONUPDATE, EVENTS, TIMERS = {}, {}, {}, {}
local function stub() local s; s = setmetatable({}, {__index=function() return s end, __call=function() return nil end}); return s end
local M = {}
local NOOP = function() return nil end
local MT = { __index = function(t, k) local f = M[k]; if f then return f end; if type(k) == "string" and k:match("^[A-Z]") then return NOOP end; return nil end }
local function newObj(kind, parent)
  local o = setmetatable({ _kind = kind, _parent = parent, _scripts = {}, _shown = true, _w = 100, _h = 100 }, MT)
  return o
end
function M.SetScript(self, e, f)
  self._scripts[e] = f
  if e == "OnUpdate" then if f then ONUPDATE[self] = f else ONUPDATE[self] = nil end end
end
function M.HookScript(self, e, f)
  local old = self._scripts[e]
  if old then M.SetScript(self, e, function(...) old(...); f(...) end) else M.SetScript(self, e, f) end
end
function M.GetScript(self, e) return self._scripts[e] end
function M.RegisterEvent(self, e) EVENTS[e] = EVENTS[e] or {}; EVENTS[e][self] = true end
function M.RegisterUnitEvent(self, e) M.RegisterEvent(self, e) end
function M.UnregisterEvent(self, e) if EVENTS[e] then EVENTS[e][self] = nil end end
function M.UnregisterAllEvents(self) for _, s in pairs(EVENTS) do s[self] = nil end end
function M.IsEventRegistered(self, e) return EVENTS[e] and EVENTS[e][self] or false end
function M.Show(self) self._shown = true; local f = self._scripts.OnShow; if f then pcall(f, self) end end
function M.Hide(self) self._shown = false end
function M.SetShown(self, v) if v then self:Show() else self:Hide() end end
function M.IsShown(self) return self._shown end
function M.IsVisible(self) local p = self; while type(p) == "table" and rawget(p, "_scripts") do if not rawget(p, "_shown") then return false end; p = rawget(p, "_parent") end return true end
function M.GetWidth(self) return self._w end
function M.GetHeight(self) return self._h end
function M.SetWidth(self, w) self._w = w end
function M.SetHeight(self, h) self._h = h end
function M.SetSize(self, w, h) self._w, self._h = w, h end
function M.GetSize(self) return self._w, self._h end
function M.GetParent(self) return self._parent end
function M.SetParent(self, p) self._parent = p end
function M.GetName(self) return self._name end
function M.SetText(self, t) self._text = t end
function M.GetText(self) return self._text end
function M.GetStringWidth(self) return #(tostring(self._text or "")) * 7 end
function M.GetStringHeight(self) return 14 end
function M.GetNumLines() return 1 end
function M.GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function M.GetFrameLevel() return 1 end
function M.GetAlpha() return 1 end
function M.GetScale() return 1 end
function M.GetEffectiveScale() return 1 end
function M.GetLeft() return 0 end function M.GetRight() return 100 end function M.GetTop() return 100 end function M.GetBottom() return 0 end
function M.GetCenter() return 50, 50 end
function M.GetNumPoints() return 0 end
function M.GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function M.GetChecked() return false end
function M.GetValue() return 0 end
function M.GetMinMaxValues() return 0, 1 end
function M.GetVerticalScroll() return 0 end
function M.GetHorizontalScroll() return 0 end
function M.GetVerticalScrollRange() return 0 end
function M.GetTexture() return nil end
function M.GetRegions() return end
function M.GetChildren() return end
function M.IsMouseOver() return false end
function M.IsEnabled() return true end
function M.HasFocus() return false end
function M.GetCursorPosition() return 0 end
function M.GetObjectType(self) return self._kind end
function M.IsObjectType(self, k) return self._kind == k end
function M.IsForbidden() return false end
function M.IsProtected() return false end
function M.GetNumChildren() return 0 end
function M.GetMaxLetters() return 0 end
function M.GetNumLetters() return 0 end
function M.IsPlaying() return false end
function M.CreateTexture(self) return newObj("Texture", self) end
function M.CreateMaskTexture(self) return newObj("MaskTexture", self) end
function M.CreateFontString(self) return newObj("FontString", self) end
function M.CreateLine(self) return newObj("Line", self) end
function M.CreateAnimationGroup(self) local g = newObj("AnimationGroup", self); return g end
function M.CreateAnimation(self) return newObj("Animation", self) end
function CreateFrame(kind, name, parent, tmpl)
  local o = newObj(kind or "Frame", parent)
  o._name = name
  if name then _G[name] = o end
  FRAMES[#FRAMES + 1] = o
  return o
end
UIParent = newObj("Frame"); WorldFrame = newObj("Frame"); Minimap = newObj("Frame")
GameTooltip = newObj("GameTooltip"); ItemRefTooltip = newObj("GameTooltip")
DEFAULT_CHAT_FRAME = newObj("Frame"); ChatFrame1 = DEFAULT_CHAT_FRAME
-- time & timers
function GetTime() return Tsec end
function GetServerTime() return NOW + math.floor(Tsec) end
function time(t) if t then return os.time(t) end return NOW + math.floor(Tsec) end
date = os.date
debugprofilestop = function() return Tsec * 1000 end
local function addTimer(d, f, rep, n)
  local t = { at = Tsec + (d or 0), f = f, rep = rep and d or nil, n = n, cancelled = false }
  t.Cancel = function(self) self.cancelled = true end
  t.IsCancelled = function(self) return self.cancelled end
  TIMERS[#TIMERS + 1] = t; return t
end
C_Timer = { After = function(d, f) addTimer(d, f) end, NewTimer = function(d, f) return addTimer(d, f) end,
  NewTicker = function(d, f, n) return addTimer(d, f, true, n) end }
function ADVANCE(dt, step)
  step = step or 1 / 30
  local tgt = Tsec + dt
  while Tsec < tgt do
    Tsec = Tsec + step
    for fr, f in pairs(ONUPDATE) do if fr:IsVisible() then local ok, e = pcall(f, fr, step); if not ok then ONUPDATE[fr] = nil; ERRS[#ERRS+1] = "OnUpdate: " .. tostring(e) end end end
    local i = 1
    while i <= #TIMERS do
      local t = TIMERS[i]
      if t.cancelled then table.remove(TIMERS, i)
      elseif t.at <= Tsec then
        local ok, e = pcall(t.f, t); if not ok then ERRS[#ERRS+1] = "timer: " .. tostring(e) end
        if t.rep and not t.cancelled and (not t.n or (function() t.n = t.n - 1; return t.n > 0 end)()) then t.at = Tsec + t.rep; i = i + 1
        else table.remove(TIMERS, i) end
      else i = i + 1 end
    end
  end
end
ERRS = {}
function FIRE(e, ...)
  local set = EVENTS[e]; if not set then return end
  local list = {}; for fr in pairs(set) do list[#list + 1] = fr end
  for _, fr in ipairs(list) do local f = fr._scripts.OnEvent; if f then local ok, er = pcall(f, fr, e, ...); if not ok then ERRS[#ERRS+1] = e .. ": " .. tostring(er) end end end
end
-- common API
strtrim = function(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
strsplit = function(d, s, n) local out = {}; for p in (tostring(s) .. d):gmatch("(.-)" .. d:gsub("%p", "%%%0")) do out[#out+1] = p end; return unpack(out) end
strjoin = function(d, ...) return table.concat({...}, d) end
strlower, strupper, strsub, strfind, strlen, strrep, format = string.lower, string.upper, string.sub, string.find, string.len, string.rep, string.format
gsub, strmatch, strbyte, strchar, gmatch = string.gsub, string.match, string.byte, string.char, string.gmatch
tinsert, tremove, wipe = table.insert, table.remove, function(t) for k in pairs(t) do t[k] = nil end return t end
table.wipe = wipe
sort = table.sort
floor, ceil, abs, max, min, mod = math.floor, math.ceil, math.abs, math.max, math.min, math.fmod
tContains = function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
CopyTable = function(t) local o = {}; for k, v in pairs(t) do o[k] = type(v) == "table" and CopyTable(v) or v end return o end
hooksecurefunc = function(a, b, c) end
issecurevariable = function() return true end
securecall = function(f, ...) return f(...) end
GetLocale = function() return "enUS" end
GetBuildInfo = function() return "1.15.7", "60000", "Dec 1 2026", 11507 end
IsInGuild = function() return true end
GetGuildInfo = function() return "Eastern Kingdoms Outlaws", "Guild Master", 0, "Test Realm" end
GetNormalizedRealmName = function() return "TestRealm" end
GetRealmName = function() return "Test Realm" end
UnitName = function(u) if u == "player" then return "Tess Tester" end return nil end
UnitFullName = function(u) return "Tess Tester", "TestRealm" end
UnitGUID = function() return "Player-1-0000001" end
UnitLevel = function() return 60 end
UnitClass = function() return "Druid", "DRUID", 11 end
UnitRace = function() return "Night Elf", "NightElf" end
UnitFactionGroup = function() return "Alliance", "Alliance" end
UnitIsDeadOrGhost = function() return false end
UnitExists = function(u) return u == "player" end
UnitAffectingCombat = function() return false end
InCombatLockdown = function() return false end
IsInRaid = function() return false end IsInGroup = function() return false end
GetNumGroupMembers = function() return 0 end
ROSTER = {}
GetNumGuildMembers = function() return #ROSTER, #ROSTER, #ROSTER end
GetGuildRosterInfo = function(i) local r = ROSTER[i]; if not r then return nil end
  return r.name .. "-TestRealm", r.rank, r.ri, 60, r.class, "Elwynn", "", "", r.online, 0, r.cls, 0, 0, false, false, 0, "Player-1-" .. i end
GetGuildRosterLastOnline = function() return 0, 1, 2, 3 end
GuildRoster = function() end C_GuildInfo = { GuildRoster = function() end, CanEditOfficerNote = function() return true end }
GuildControlGetNumRanks = function() return 10 end
GuildControlGetRankName = function(i) return "Rank" .. i end
CanEditOfficerNote = function() return true end CanGuildInvite = function() return true end CanGuildRemove = function() return true end
IsGuildLeader = function() return true end
GetAddOnMetadata = function(a, k) if k == "Version" then return "1.53.01" end return nil end
C_AddOns = { GetAddOnMetadata = GetAddOnMetadata, IsAddOnLoaded = function() return false end, GetNumAddOns = function() return 0 end, GetAddOnInfo = function() return nil end }
IsAddOnLoaded = function() return false end GetNumAddOns = function() return 0 end
WIRE = {}
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function(p, t, ch, tg) WIRE[#WIRE+1] = {p, t, ch} return true end, IsAddonMessagePrefixRegistered = function() return true end }
SendAddonMessage = C_ChatInfo.SendAddonMessage
RegisterAddonMessagePrefix = C_ChatInfo.RegisterAddonMessagePrefix
SendChatMessage = function() end
PlaySound = function() end PlaySoundFile = function() return true, 1 end StopSound = function() end PlayMusic = function() end StopMusic = function() end
GetCVar = function() return "1" end SetCVar = function() end GetCVarBool = function() return true end
C_CVar = { GetCVar = GetCVar, SetCVar = SetCVar, GetCVarBool = GetCVarBool }
GetScreenWidth = function() return 1920 end GetScreenHeight = function() return 1080 end
GetFramerate = function() return 60 end
GetNetStats = function() return 0, 0, 70, 70 end
GetAddOnMemoryUsage = function() return 0 end UpdateAddOnMemoryUsage = function() end
collectgarbage_real = collectgarbage
GetItemInfo = function() return nil end GetItemIcon = function() return nil end
C_Item = { GetItemInfo = GetItemInfo, GetItemIconByID = function() end, RequestLoadItemDataByID = function() end }
Item = { CreateFromItemID = function() return stub() end }
GetSpellInfo = function() return nil end
C_Map = stub() C_PvP = stub() C_FriendList = stub() C_Club = stub() C_Calendar = stub() C_Container = stub() C_Bank = stub()
C_TradeSkillUI = stub() C_QuestLog = stub() C_EncodingUtil = nil
GetProfessions = function() return nil end GetNumSkillLines = function() return 0 end
GetMoney = function() return 0 end
StaticPopupDialogs = {} StaticPopup_Show = function() end StaticPopup_Hide = function() end StaticPopup_Visible = function() end
SlashCmdList = {} 
ChatFrame_AddMessageEventFilter = function() end
ChatTypeInfo = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, colorStr = "ffffffff" } end })
CUSTOM_CLASS_COLORS = nil
LOCALIZED_CLASS_NAMES_MALE = setmetatable({}, { __index = function(_, k) return k end })
LOCALIZED_CLASS_NAMES_FEMALE = LOCALIZED_CLASS_NAMES_MALE
CLASS_ICON_TCOORDS = setmetatable({}, { __index = function() return { 0, 1, 0, 1 } end })
UISpecialFrames = {} Settings = nil InterfaceOptions_AddCategory = function() end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF" GameFontNormal = newObj("Font") GameFontHighlight = newObj("Font") GameFontNormalSmall = newObj("Font") GameFontHighlightSmall = newObj("Font") GameFontNormalLarge = newObj("Font") GameFontDisableSmall = newObj("Font")
CreateFont = function() return newObj("Font") end
FONT_COLOR_CODE_CLOSE = "|r" NORMAL_FONT_COLOR = { r = 1, g = .82, b = 0, GetRGB = function() return 1, .82, 0 end }
YES = "Yes" NO = "No" OKAY = "Okay" CANCEL = "Cancel" ACCEPT = "Accept" CLOSE = "Close"
BNGetNumFriends = function() return 0, 0 end
GetNumFriends = function() return 0 end
IsShiftKeyDown = function() return false end IsControlKeyDown = function() return false end IsAltKeyDown = function() return false end
GetCursorPosition = function() return 0, 0 end
ChatEdit_GetActiveWindow = function() end ChatEdit_InsertLink = function() end
SetItemRef = function() end
GetChannelList = function() end GetChannelName = function() return 0 end JoinChannelByName = function() end
EnumerateFrames = function() return nil end
GetMouseFocus = function() return nil end
GetQuestDifficultyColor = function() return { r = 1, g = 1, b = 1 } end
GetInventoryItemLink = function() end GetContainerNumSlots = function() return 0 end GetContainerItemLink = function() end
GetNumBankSlots = function() return 0 end
GetGameTime = function() return 20, 0 end
C_DateAndTime = { GetCurrentCalendarTime = function() local t = os.date("*t", NOW); return { year = t.year, month = t.month, monthDay = t.day, hour = t.hour, minute = t.min, weekday = t.wday } end }
GetPlayerInfoByGUID = function() return nil end
Mixin = function(o, ...) for _, m in ipairs({...}) do for k, v in pairs(m) do o[k] = v end end return o end
CreateFromMixins = function(...) return Mixin({}, ...) end
CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a, GetRGB = function() return r, g, b end, GetRGBA = function() return r, g, b, a end } end
BackdropTemplateMixin = {}
Enum = setmetatable({}, { __index = function(t, k) local s = setmetatable({}, { __index = function() return 0 end }); rawset(t, k, s); return s end })
bit = {}
function bit.band(a, b) local r, m = 0, 1; for _ = 1, 32 do if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2 end return r end
function bit.bor(a, b) local r, m = 0, 1; for _ = 1, 32 do if a % 2 == 1 or b % 2 == 1 then r = r + m end a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2 end return r end
function bit.bxor(a, b) local r, m = 0, 1; for _ = 1, 32 do if (a % 2) ~= (b % 2) then r = r + m end a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2 end return r end
function bit.lshift(a, n) return (a * 2 ^ n) % 4294967296 end
function bit.rshift(a, n) return math.floor((a % 4294967296) / 2 ^ n) end
function bit.bnot(a) return 4294967295 - (a % 4294967296) end
function bit.tobit(a) a = a % 4294967296; if a >= 2147483648 then a = a - 4294967296 end return a end
Ambiguate = function(n, ctx) return n end

function M.GetBackdropColor() return 0, 0, 0, 1 end
function M.GetBackdropBorderColor() return 0, 0, 0, 1 end
function M.GetTextColor() return 1, 1, 1, 1 end
function M.GetVertexColor() return 1, 1, 1, 1 end
function M.GetTexCoord() return 0, 0, 0, 1, 1, 0, 1, 1 end
function M.GetFontObject() return GameFontNormal end
function M.GetJustifyH() return "LEFT" end
function M.GetHitRectInsets() return 0, 0, 0, 0 end
function M.GetFrameStrata() return "MEDIUM" end
function M.GetID() return 0 end
function M.GetNumRegions() return 0 end
function M.GetCursorPosition() return 0 end
function M.GetBoundsRect() return 0, 0, 100, 100 end
function M.GetRect() return 0, 0, 100, 100 end
function M.GetDrawLayer() return "ARTWORK", 0 end
function M.GetAtlas() return nil end
function M.GetLineHeight() return 14 end
function M.GetSpacing() return 0 end
function M.GetShadowOffset() return 0, 0 end
function M.GetShadowColor() return 0, 0, 0, 0 end
function M.GetStatusBarTexture(self) return M.CreateTexture(self) end
function M.GetFontString(self) self._fs = self._fs or M.CreateFontString(self); return self._fs end
function M.GetNormalTexture(self) return M.CreateTexture(self) end
function M.GetHighlightTexture(self) return M.CreateTexture(self) end
function M.GetPushedTexture(self) return M.CreateTexture(self) end
function M.GetDisabledTexture(self) return M.CreateTexture(self) end
function M.GetCheckedTexture(self) return M.CreateTexture(self) end
function M.GetScrollChild(self) return self._child end
function M.SetScrollChild(self, c) self._child = c end
function M.GetUnboundedStringWidth(self) return M.GetStringWidth(self) end
function M.GetWrappedWidth(self) return M.GetStringWidth(self) end
function M.IsTruncated() return false end
function M.GetNumChildren() return 0 end
function M.GetDuration() return 1 end
function M.GetProgress() return 0 end
function M.GetElapsed() return 0 end
function M.GetAnimations() return end
function M.IsDragging() return false end
function M.IsMovable() return true end
function M.IsResizable() return true end
function M.IsMouseEnabled() return true end
function M.IsKeyboardEnabled() return false end
function M.GetCursorPosition() return 0 end
function M.GetInsertCursorPosition() return 0 end
function M.GetHighlightColor() return 1, 1, 1, 1 end
function M.GetMinResize() return 100, 100 end
function M.GetMaxResize() return 2000, 2000 end
function M.GetResizeBounds() return 100, 100, 2000, 2000 end
function M.GetChildren() return end
function M.GetRegions() return end
