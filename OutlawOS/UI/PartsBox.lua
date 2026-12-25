----------------------------------------------------------------------
-- OutlawOS - Parts box (2.36.00): a page that is wiped and drawn again uses its own frames, textures and texts again.
--
-- The game never gives back a frame, a texture or a text once it is made. A page that draws itself from new ones on
-- every click or update therefore grows until the next reload. GuildOS.Parts(content) at the start of such a drawing puts
-- everything drawn on `content` back in its box: out of sight, and as blank as the day it was made. What the drawing
-- then asks for on `content` (or on anything standing on it) comes from the box, in the order it was made in, and new
-- only when the box has none left.
--
-- The page's own code does not change: a boxed frame answers CreateTexture and CreateFontString from its box, and
-- GuildOS.MakeFrame, which the files that draw such pages use as CreateFrame, does the same for frames. For any other
-- parent it is the game's own CreateFrame.
----------------------------------------------------------------------
local raw = CreateFrame

-- The kinds that can be made blank again; a name or any other template is left to the game.
local KINDS = { Frame = true, Button = true, EditBox = true, CheckButton = true }
local TEMPLATES = { [""] = true, BackdropTemplate = true, UICheckButtonTemplate = true }

local SCRIPTS = { "OnClick", "PreClick", "PostClick", "OnDoubleClick", "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp", "OnMouseWheel",
    "OnUpdate", "OnShow", "OnHide", "OnSizeChanged", "OnEvent", "OnEnable", "OnDisable", "OnDragStart", "OnDragStop", "OnReceiveDrag",
    "OnKeyDown", "OnKeyUp", "OnChar", "OnTextChanged", "OnTextSet", "OnEnterPressed", "OnEscapePressed", "OnTabPressed", "OnSpacePressed",
    "OnEditFocusGained", "OnEditFocusLost", "OnCursorChanged", "OnHyperlinkClick", "OnHyperlinkEnter", "OnHyperlinkLeave" }

local makeTexture, makeText

-- Everything put on an object since it was made goes: the page's fields, and functions hooked onto it.
local function strip(o)
    local born = o.partsBorn
    for k in pairs(o) do
        if born[k] == nil and k ~= "partsBorn" and k ~= "parts" then o[k] = nil end
    end
end
local function birth(o, scripts)
    local born = {}
    for k in pairs(o) do born[k] = true end
    o.partsBorn = born
    if scripts then
        local had = {}
        for _, s in ipairs(SCRIPTS) do
            if o:HasScript(s) then had[s] = o:GetScript(s) or false end
        end
        born.partsScripts = had
    end
    return o
end

local function box() return { tex = { n = 0 }, texts = {}, frames = {} } end
local function putBack(list)
    for i = 1, list.n do list[i]:Hide() end
    list.n = 0
end
local function empty(p)
    putBack(p.tex)
    for _, l in pairs(p.texts) do putBack(l) end
    for _, l in pairs(p.frames) do putBack(l) end
end
local function own(o)
    o.parts = o.parts or box()
    o.CreateTexture, o.CreateFontString = makeTexture, makeText
end

local rawTexture, rawText
do
    local f = raw("Frame")
    rawTexture, rawText = f.CreateTexture, f.CreateFontString
end

function makeTexture(self, name, layer, template, sub, ...)
    if name or template then return rawTexture(self, name, layer, template, sub, ...) end
    local list = self.parts.tex
    list.n = list.n + 1
    local t = list[list.n]
    if not t then
        t = birth(rawTexture(self, nil, layer, nil, sub))
        list[list.n] = t
        return t
    end
    local shaded = t.SetGradient ~= nil and t.partsShaded
    strip(t)
    t:ClearAllPoints()
    t:SetSize(0, 0)
    t:SetTexture(nil)
    t:SetTexCoord(0, 1, 0, 1)
    if shaded and CreateColor then
        local white = CreateColor(1, 1, 1, 1)
        pcall(t.SetGradient, t, "VERTICAL", white, white)
    end
    t:SetVertexColor(1, 1, 1, 1)
    t:SetBlendMode("BLEND")
    t:SetDesaturated(false)
    if t.SetHorizTile then t:SetHorizTile(false); t:SetVertTile(false) end
    t:SetAlpha(1)
    t:SetDrawLayer(layer or "ARTWORK", sub or 0)
    t:Show()
    return t
end

function makeText(self, name, layer, template, ...)
    if name then return rawText(self, name, layer, template, ...) end
    local lists = self.parts.texts
    local list = lists[template or ""]
    if not list then list = { n = 0 }; lists[template or ""] = list end
    list.n = list.n + 1
    local t = list[list.n]
    if not t then
        t = birth(rawText(self, nil, layer, template))
        list[list.n] = t
        return t
    end
    strip(t)
    t:ClearAllPoints()
    pcall(t.SetText, t, "")
    t:SetWidth(0); t:SetHeight(0)
    if template then
        t:SetFontObject(template)
    else
        t:SetTextColor(1, 1, 1, 1)
        t:SetShadowOffset(0, 0); t:SetShadowColor(0, 0, 0, 0)
        t:SetSpacing(0)
    end
    t:SetJustifyH("CENTER"); t:SetJustifyV("MIDDLE")
    t:SetWordWrap(true)
    if t.SetNonSpaceWrap then t:SetNonSpaceWrap(false) end
    if t.SetMaxLines then t:SetMaxLines(0) end
    t:SetAlpha(1)
    t:SetDrawLayer(layer or "ARTWORK", 0)
    t:Show()
    return t
end

local function blank(f, kind, parent)
    local had = f.partsBorn.partsScripts
    for s, fn in pairs(had) do f:SetScript(s, fn or nil) end
    if f.SetBackdrop then f:SetBackdrop(nil) end
    empty(f.parts)
    strip(f)
    own(f)
    f:UnregisterAllEvents()
    f:ClearAllPoints()
    f:SetSize(0, 0)
    f:SetAlpha(1); f:SetScale(1)
    f:SetFrameStrata(parent:GetFrameStrata())
    f:SetFrameLevel(parent:GetFrameLevel() + 1)
    f:SetHitRectInsets(0, 0, 0, 0)
    f:EnableMouse(kind ~= "Frame")
    f:EnableMouseWheel(false)
    f:SetMovable(false)
    f:RegisterForDrag()
    if f.SetClipsChildren then f:SetClipsChildren(false) end
    if kind == "Button" or kind == "CheckButton" then
        f:Enable()
        f:RegisterForClicks("LeftButtonUp")
        if f.SetMotionScriptsWhileDisabled then f:SetMotionScriptsWhileDisabled(false) end
        if kind == "CheckButton" then f:SetChecked(false) end
    elseif kind == "EditBox" then
        f:ClearFocus()
        if f.Enable then f:Enable() end
        f:SetMultiLine(false); f:SetNumeric(false); f:SetMaxLetters(0)
        f:SetTextInsets(0, 0, 0, 0); f:SetJustifyH("LEFT")
        f:SetAutoFocus(false)
        pcall(f.SetText, f, "")
    end
    f:Show()
end

function GuildOS.MakeFrame(kind, name, parent, template, ...)
    local p = parent and not name and KINDS[kind] and TEMPLATES[template or ""] and parent.parts
    if not p then return raw(kind, name, parent, template, ...) end
    local key = kind .. (template or "")
    local list = p.frames[key]
    if not list then list = { n = 0 }; p.frames[key] = list end
    list.n = list.n + 1
    local f = list[list.n]
    if not f then
        f = birth(raw(kind, nil, parent, template), true)
        own(f)
        list[list.n] = f
    else
        blank(f, kind, parent)
    end
    return f
end

-- Start a drawing on `content`. What it was given outside the box (a scroll frame, a named frame) is hidden too,
-- unless `keep`: a bar with a background of its own.
function GuildOS.Parts(content, keep)
    if not content.parts then own(content) end
    empty(content.parts)
    if keep then return end
    for _, c in pairs({ content:GetChildren() }) do c:Hide() end
    for _, r in pairs({ content:GetRegions() }) do r:Hide() end
end
