local _, ns = ...
local Skin, W, Theme = ns.Skin, ns.Widgets, ns.Theme
local M = ns:GetModule("Skins")
local D = M.D
local piece, is, hide, artName = D.piece, D.is, D.hide, D.artName

--[[ The controls of the game's own windows in Phoenix's look (Dress.lua walks the window and asks M.ControlOf what a frame is).
    Every control keeps its place, its size, its words and its click; its art fades out and a frame of ours stands in the same
    place, on the same level and on the lowest layers, so it is over the window's own art and under the control's words and
    icons. CONTROLS[kind](d, frame) dresses one; d takes the functions that undo it. ]]
local CONTROLS = {}
M.CONTROLS = CONTROLS
D.BUTTONS = { Button = true, CheckButton = true, DropdownButton = true, ItemButton = true }

local pieces = setmetatable({}, { __mode = "k" }) -- [their frame] = our holder

-- A frame of ours under one of theirs: the same place, or a little in or out.
local function holder(frame, l, t, r, b)
    local h = CreateFrame("Frame", nil, frame)
    h.isPhoenix = true
    h:SetPoint("TOPLEFT", l or 0, t or 0); h:SetPoint("BOTTOMRIGHT", r or 0, b or 0)
    h:SetFrameLevel(frame:GetFrameLevel())
    pieces[frame] = h
    return h
end

local ALLSTATES = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }
local function hideStates(d, b)
    for _, g in ipairs(ALLSTATES) do if b[g] then hide(d, b[g](b)) end end
end

-- the mouse over a control of theirs: its picture runs again
local function hover(b, h)
    if h.hooked then return end
    h.hooked = true
    b:HookScript("OnEnter", function() h.over = true; if h:IsShown() then h.paint(h) end end)
    b:HookScript("OnLeave", function() h.over = false; if h:IsShown() then h.paint(h) end end)
end

local function put(d, h, paint)
    h.paint = paint
    h:Show()
    Skin:Register(h, paint)
    d[#d + 1] = function() h:Hide() end
end

local function key(h) -- the face of a Phoenix button without words
    h.fill = h.fill or W.Texture(h, "BACKGROUND", 1)
    h.fill:SetAllPoints()
    Skin:Panel(h, "raised", { border = h.over and "accent.primary" or "border.subtle" })
    h.fill:SetVertexColor(1, 1, 1, h.over and 0.08 or 0.03)
    Skin:RoundFill(h, h.fill, 4)
end
local function field(h) Skin:Panel(h, "sunken", { border = (h.over or h.focus) and "accent.primary" or "border.subtle" }) end

---------------------------------------------------------------- fields, buttons
-- a text field: its three-part border goes, a sunken field stands a little wider than the text
function CONTROLS.field(d, box)
    for _, k in ipairs({ "Left", "Middle", "Right", "Mid" }) do hide(d, piece(box, k)) end
    local h = pieces[box] or holder(box, -7, 1, 2, -1)
    put(d, h, field)
    if not h.hooked then
        h.hooked = true
        box:HookScript("OnEditFocusGained", function() h.focus = true; field(h) end)
        box:HookScript("OnEditFocusLost", function() h.focus = false; field(h) end)
    end
end

function CONTROLS.dropdown(d, b)
    hide(d, piece(b, "Background"))
    hide(d, piece(b, "Arrow") or piece(b, "Icon"))
    local h = pieces[b] or holder(b, 0, 1, 0, -1)
    if not h.icon then
        h.icon = W.Icon(h, "chevron-down", 12, "text.secondary")
        h.icon:SetPoint("RIGHT", -7, 0)
    end
    hover(b, h)
    put(d, h, field)
end

-- the cog beside a list: grey instead of gold
function CONTROLS.cog(d, b)
    for _, r in ipairs({ b:GetRegions() }) do
        if is(r, "Texture") then
            r:SetDesaturated(true)
            Skin:TintRegion(r, Theme:Color("text.primary"))
            d[#d + 1] = function() r:SetDesaturated(false); Skin:Restore(r) end
        end
    end
end

-- a round button that lies on the map: its picture on a dark disc with a thin ring
function CONTROLS.round(d, b)
    hide(d, b.Border); hide(d, piece(b, "Background"))
    local h = pieces[b]
    if not h then
        h = holder(b)
        h:ClearAllPoints(); h:SetPoint("CENTER", b.Icon); h:SetSize(28, 28)
        h.disc = W.Texture(h, "BACKGROUND", 1, ns.Media.textures.MASK_CIRCLE); h.disc:SetAllPoints()
        h.ring = W.Texture(h, "BACKGROUND", 2, ns.Media.textures.RING_CIRCLE); h.ring:SetAllPoints()
    end
    hover(b, h)
    put(d, h, function(self)
        W.Color(self.disc, "bg.base", 0.92)
        W.Color(self.ring, self.over and "accent.primary" or "border.strong")
    end)
end

-- a list that opens from a small arrow, without words of its own
local ARROW = "common-dropdown-a-button"
function CONTROLS.arrow(d, b)
    for _, r in ipairs({ b:GetRegions() }) do
        if is(r, "Texture") and (artName(r) or ""):find(ARROW, 1, true) then hide(d, r) end
    end
    local h = pieces[b] or holder(b, 1, 0, -1, 1)
    if not h.icon then h.icon = W.Icon(h, "chevron-down", 12, "text.primary"); h.icon:SetPoint("CENTER") end
    hover(b, h)
    put(d, h, key)
end

function CONTROLS.button(d, b)
    if not M.HasButtonFace(b) then d[#d + 1] = function() M.SkinPopupButton(b, nil, false) end end
    M.SkinPopupButton(b, "secondary", true)
end

-- the small square button (refresh, options): a key, its picture stays
function CONTROLS.square(d, b)
    hideStates(d, b)
    local icon = piece(b, "Icon")
    if icon and icon.SetDesaturated then -- (gold in the game)
        icon:SetDesaturated(true)
        Skin:TintRegion(icon, Theme:Color("text.primary"))
        d[#d + 1] = function() icon:SetDesaturated(false); Skin:Restore(icon) end
    end
    local h = pieces[b] or holder(b, 4, -4, -4, 4)
    hover(b, h)
    put(d, h, key)
end

function CONTROLS.check(d, b)
    hideStates(d, b)
    local h = pieces[b]
    if not h then
        local size = math.min(18, math.max(12, (b:GetHeight() or 24) * 0.62))
        h = holder(b)
        h:ClearAllPoints(); h:SetPoint("CENTER"); h:SetSize(size, size)
    end
    hover(b, h)
    put(d, h, field)
    local mark = b.GetCheckedTexture and b:GetCheckedTexture()
    if mark then
        Skin:TintRegion(mark, Theme:Color("accent.primary"))
        if mark.SetDesaturated then mark:SetDesaturated(true) end
        d[#d + 1] = function() if mark.SetDesaturated then mark:SetDesaturated(false) end; Skin:Restore(mark) end
    end
end

-- an item's place: the game's stone border goes, a dark tile stands under the icon (its quality border stays)
function CONTROLS.item(d, b)
    hide(d, b:GetNormalTexture())
    put(d, pieces[b] or holder(b, -1, 1, 1, -1), function(h) Skin:Panel(h, "sunken", { border = "border.subtle", round = 0 }) end)
end

-- a spell in the spellbook (and beside a window's title): a thin line around its icon instead of the clasp
function CONTROLS.spell(d, b)
    hide(d, b.Border); hide(d, piece(b, "BorderShadow"))
    local h = pieces[b]
    if not h then
        h = holder(b)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", b.Icon, -1, 1); h:SetPoint("BOTTOMRIGHT", b.Icon, 1, -1)
    end
    hover(b, h)
    put(d, h, function(self) Skin:Border(self, self.over and "accent.primary" or "border.strong") end)
end

-- previous and next page
local function turn(icon)
    return function(d, b)
        hideStates(d, b)
        local h = pieces[b] or holder(b, 4, -4, -4, 4)
        if not h.icon then h.icon = W.Icon(h, icon, 13, "text.primary"); h.icon:SetPoint("CENTER") end
        hover(b, h)
        put(d, h, key)
    end
end
CONTROLS.nextpage, CONTROLS.prevpage = turn("chevron-right"), turn("chevron-left")

function CONTROLS.close(d, b)
    M.CloseButton(b, true)
    d[#d + 1] = function() M.CloseButton(b, false) end
end

-- the window's grow and shrink buttons, beside its x and in the same hand
local function sizer(icon)
    return function(d, b)
        hideStates(d, b)
        local h = pieces[b] or holder(b)
        if not h.icon then h.icon = W.Icon(h, icon, 12, "text.secondary"); h.icon:SetPoint("CENTER") end
        hover(b, h)
        put(d, h, function(self) ns.Icons:Tint(self.icon, self.over and "accent.primary" or "text.secondary") end)
    end
end
CONTROLS.grow, CONTROLS.shrink, CONTROLS.tuck = sizer("grow"), sizer("shrink"), sizer("chevron-down") -- (tuck: a dialog out of the way)

---------------------------------------------------------------- tabs, headers, the path at the top
function CONTROLS.tab(d, b)
    M.SkinTabList({ b }, true)
    d[#d + 1] = function() M.SkinTabList({ b }, false) end
end

-- the tabs of the game's options: words over a line, the open one in the accent
function CONTROLS.minitab(d, b)
    for _, k in ipairs({ "Left", "Middle", "Right" }) do hide(d, piece(b, k)) end
    local h = pieces[b]
    if not h then
        h = holder(b, 4, 0, -4, 0)
        h.line = W.Texture(h, "ARTWORK", 2)
        h.line:SetPoint("BOTTOMLEFT", 0, 1); h.line:SetPoint("BOTTOMRIGHT", 0, 1); h.line:SetHeight(2)
        if type(b.OnSelected) == "function" then hooksecurefunc(b, "OnSelected", function() if h:IsShown() then h.paint(h) end end) end
    end
    hover(b, h)
    put(d, h, function(self)
        local open = type(b.IsSelected) == "function" and b:IsSelected()
        self.line:SetShown(open or self.over or false)
        W.Color(self.line, open and "accent.primary" or "border.strong")
        Skin:Text(b.Text, "body", (open or self.over) and "text.primary" or "text.secondary", 13)
    end)
    d[#d + 1] = function() Skin:Restore(b.Text) end
end

-- the head of a column
local HEAD = { "text.secondary", "text.primary", "text.disabled" }
function CONTROLS.head(d, b)
    for _, k in ipairs({ "Left", "Middle", "Right" }) do hide(d, piece(b, k)) end
    hide(d, b:GetHighlightTexture())
    local h = pieces[b] or holder(b, 1, 0, -1, 1)
    hover(b, h)
    put(d, h, function(self) Skin:Panel(self, self.over and "hover" or "raised", { border = "border.subtle", round = 0 }) end)
    if Skin:ButtonFonts(b, 12, HEAD) then d[#d + 1] = function() Skin:RestoreButtonFonts(b) end end
end

-- a heading that folds what is under it: a plate with an arrow, right while it is shut and down while it is open
function CONTROLS.fold(d, b)
    local sign = piece(b, "StateIcon") or b.Right
    for _, r in ipairs({ b:GetRegions() }) do if is(r, "Texture") then hide(d, r) end end
    local h = pieces[b]
    if not h then
        h = holder(b, 0, -2, 0, 2)
        h.icon = W.Icon(h, "chevron-right", 11, "text.secondary")
        h.icon:SetPoint("RIGHT", -10, 0)
        hooksecurefunc(sign, "SetAtlas", function() if h:IsShown() then h.paint(h) end end) -- (the game turns its own sign)
    end
    hover(b, h)
    put(d, h, function(self)
        local art = artName(sign) or ""
        local open = (art:find("expanded", 1, true) or art:find("minus", 1, true)) ~= nil
        ns.Icons:Apply(self.icon, open and "chevron-down" or "chevron-right", 11)
        Skin:Panel(self, self.over and "hover" or "raised", { border = "border.subtle" })
    end)
end

-- a heading in the quest log: the same plate; the small button in it (collapse) has the arrow
function CONTROLS.plate(d, b)
    hideStates(d, b)
    local h = pieces[b] or holder(b, 0, 0, 0, 1)
    hover(b, h)
    put(d, h, function(self) Skin:Panel(self, self.over and "hover" or "raised", { border = "border.subtle" }) end)
end
function CONTROLS.collapse(d, b)
    local sign = b.Icon
    hide(d, sign); hide(d, b:GetHighlightTexture())
    local h = pieces[b]
    if not h then
        h = holder(b)
        h.icon = W.Icon(h, "chevron-right", 11, "text.secondary")
        h.icon:SetPoint("CENTER")
        hooksecurefunc(sign, "SetAtlas", function() if h:IsShown() then h.paint(h) end end)
    end
    hover(b, h)
    put(d, h, function(self)
        ns.Icons:Apply(self.icon, (artName(sign) or ""):find("shrink", 1, true) and "chevron-down" or "chevron-right", 11)
        ns.Icons:Tint(self.icon, self.over and "accent.primary" or "text.secondary")
    end)
end

-- a tab on the window's side: its picture on a plate
function CONTROLS.side(d, b)
    for _, r in ipairs({ b:GetRegions() }) do
        if is(r, "Texture") and (artName(r) or ""):find("skilllinetab", 1, true) then hide(d, r) end
    end
    local icon = piece(b, "Icon") or (b.GetNormalTexture and b:GetNormalTexture())
    local h = pieces[b]
    if not h then
        h = holder(b)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", icon or b, "TOPLEFT", -4, 4); h:SetPoint("BOTTOMRIGHT", icon or b, "BOTTOMRIGHT", 4, -4)
    end
    hover(b, h)
    put(d, h, function(self) Skin:Panel(self, "base", { border = self.over and "accent.primary" or "border.strong" }) end)
end

-- a large tab on the window's side (the quest log, the bank, most of WoW Forever's windows): its picture on a plate that comes out
-- from behind the window, the open one with a line of the accent
function CONTROLS.sidetab(d, b)
    for _, k in ipairs({ "Background", "SelectedTexture", "HighlightTexture" }) do hide(d, piece(b, k)) end
    local h = pieces[b]
    if not h then
        h = holder(b)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", b, "LEFT", -4, 24); h:SetPoint("BOTTOMRIGHT", b.Icon, "RIGHT", 5, -24)
        h.line = W.Texture(h, "ARTWORK", 2)
        h.line:SetPoint("TOPRIGHT", -1, -6); h.line:SetPoint("BOTTOMRIGHT", -1, 6); h.line:SetWidth(2)
        local function again() if h:IsShown() then h.paint(h) end end
        for _, fn in ipairs({ "Show", "Hide", "SetShown" }) do hooksecurefunc(b.SelectedTexture, fn, again) end
    end
    hover(b, h)
    put(d, h, function(self)
        local open = b.SelectedTexture:IsShown()
        Skin:Panel(self, open and "raised" or "base", { border = (open or self.over) and "border.strong" or "border.subtle" })
        self.line:SetShown(open)
        W.Color(self.line, "accent.primary")
    end)
end

-- the path at the top of the adventure guide and the map: one field, its steps plain words with an arrow between them
local STEP = { "text.secondary", "accent.primary", "text.primary" }
local steps = setmetatable({}, { __mode = "k" }) -- [step] = { icon }
local function step(d, b)
    if steps[b] then return end
    hideStates(d, b)
    for _, k in ipairs({ "arrowUp", "arrowDown", "selected" }) do hide(d, piece(b, k)) end
    local arrow = steps[b] or W.Icon(holder(b), "chevron-right", 10, "text.muted")
    arrow:SetPoint("RIGHT", 2, 0)
    steps[b] = arrow
    if Skin:ButtonFonts(b, 12, STEP) then
        d[#d + 1] = function() Skin:RestoreButtonFonts(b); pieces[b]:Hide(); steps[b] = nil end
    end
end
local bars = {} -- [nav bar] = its window's undo list
function CONTROLS.navbar(d, bar)
    local h = pieces[bar] or holder(bar, 0, -3, 0, 3)
    put(d, h, field)
    if not bars[bar] and _G.NavBar_AddButton then
        hooksecurefunc("NavBar_AddButton", function(self)
            if self ~= bar or not bars[bar] then return end
            for _, b in ipairs(self.navList) do step(bars[bar], b) end
        end)
    end
    bars[bar] = d
    d[#d + 1] = function() bars[bar] = nil end
    for _, b in ipairs({ bar:GetChildren() }) do if D.BUTTONS[b:GetObjectType()] then step(d, b) end end
end

---------------------------------------------------------------- scroll bars, insets
-- a scroll bar: a thin rail with a round thumb; its end arrows still work and are not drawn
function CONTROLS.scroll(d, bar)
    local track = bar.Track
    for _, k in ipairs({ "Begin", "Middle", "End" }) do hide(d, piece(track, k)); hide(d, piece(track.Thumb, k)) end
    hide(d, piece(bar, "Background"))
    local h = pieces[bar]
    if not h then
        h = holder(track.Thumb)
        h:ClearAllPoints(); h:SetPoint("TOP"); h:SetPoint("BOTTOM"); h:SetWidth(5)
        h.fill = W.Texture(h, "ARTWORK", 1); h.fill:SetAllPoints()
        h.rail = W.Texture(track, "BACKGROUND", 1)
        h.rail:SetPoint("TOP"); h.rail:SetPoint("BOTTOM"); h.rail:SetWidth(1)
        pieces[bar] = h
    end
    hover(track.Thumb, h)
    put(d, h, function(self)
        self.fill:SetVertexColor(1, 1, 1, self.over and 0.55 or 0.28)
        Skin:RoundFill(self, self.fill, Skin.PILL)
        W.Color(self.rail, "border.subtle")
        self.rail:Show()
    end)
    d[#d + 1] = function() h.rail:Hide() end
    for _, k in ipairs({ "Back", "Forward" }) do hide(d, piece(bar[k], "Texture")) end
end

-- a bar of WoW Forever's (reputation, skills): a sunken track instead of the brass frame, the game's own colour in it
function CONTROLS.progress(d, f)
    local h = pieces[f]
    if not h then
        h = holder(f)
        h:ClearAllPoints()
        h:SetPoint("LEFT", 6, 1); h:SetPoint("RIGHT", -6, 1); h:SetHeight(18)
    end
    put(d, h, field)
end

-- the bar of a craft in the professions book: the same track, without its caps
function CONTROLS.rankbar(d, f)
    for _, k in ipairs({ "capLeft", "capRight", "BGLeft", "BGRight", "BGMiddle" }) do hide(d, piece(f, k)) end
    put(d, pieces[f] or holder(f, -2, 2, 2, -2), field)
end

-- an inset: a card, one tone darker than the window
function CONTROLS.inset(d, f)
    hide(d, piece(f, "Bg")); hide(d, piece(f, "NineSlice"))
    local h = pieces[f]
    if not h then -- (the frame around the quest log's lists stands a little outside them)
        if piece(f, "TopDetail") then h = holder(f, 3, -7, -3, 6) else h = holder(f) end
    end
    -- (some lie as a frame over the list they belong to: a card there would cover it)
    local level = f:GetParent():GetFrameLevel()
    h:SetFrameLevel(f:GetFrameLevel() > level + 1 and level or f:GetFrameLevel())
    put(d, h, function(self) Skin:Panel(self, "sunken", { border = "border.subtle" }) end)
end

---------------------------------------------------------------- what is it
-- a control by the picture of its resting state
local BY_ART = { { "ui-checkbox", "check" }, { "checkbox-minimal", "check" }, { "squarebutton", "square" },
    { "common-button-tertiary-square", "square" }, { "redbutton-exit", "close" }, { "redbutton-expand", "grow" },
    { "redbutton-condense", "shrink" }, { "redbutton-minicondense", "tuck" }, { "ui-quickslot2", "item" },
    { "nextpage", "nextpage" }, { "prevpage", "prevpage" }, { "ui-dialogbox-button", "button" },
    { "questcollapse-show", "nextpage" }, { "questcollapse-hide", "prevpage" }, { "common-button-list-collapse", "plate" } }
-- a control by its picture, for those that are one
local BY_ICON = { { "questlog-icon-shrink", "collapse" }, { "questlog-icon-expand", "collapse" }, { "questlog-icon-setting", "cog" } }
-- a control by its left end, for those drawn in three parts
local BY_LEFT = { { "ui-panel-button", "button" }, { "redbutton", "button" }, { "whoframe-columntabs", "head" },
    { "options_tab", "minitab" }, { "options_listexpand", "fold" } }
local function byName(name, list)
    if name then for _, a in ipairs(list) do if name:find(a[1], 1, true) then return a[2] end end end
end
local function wears(f, word)
    for _, r in ipairs({ f:GetRegions() }) do
        if is(r, "Texture") and (artName(r) or ""):find(word, 1, true) then return true end
    end
    return false
end
local function nameOf(f, k)
    local t = piece(f, k)
    return is(t, "Texture") and artName(t) or nil
end

local SIZERS = { grow = true, shrink = true, tuck = true } -- (they follow the style of the x beside them)
local function buttonKind(f)
    if piece(f, "LeftActive") then return M.db.tabs and "tab" or "keep" end
    local kind = byName(nameOf(f, "Left"), BY_LEFT)
    if kind then return kind end
    if (nameOf(f, "Background") or ""):find("common-dropdown", 1, true) then return "dropdown" end
    if (nameOf(f, "StateIcon") or ""):find("common-button-list", 1, true) then return "fold" end
    if (nameOf(f, "Arrow") or nameOf(f, "Icon") or ""):find(ARROW, 1, true) then return "arrow" end
    local border = nameOf(f, "Border") or ""
    if border:find("spellbook-item-iconframe", 1, true) or border:find("actionbarflyoutbutton", 1, true) then return "spell" end
    if border:find("minimap-trackingborder", 1, true) and piece(f, "Icon") then return "round" end
    kind = byName(nameOf(f, "Icon"), BY_ICON)
    if kind then return kind end
    local rest = f.GetNormalTexture and f:GetNormalTexture()
    kind = byName(rest and artName(rest), BY_ART) or (is(f, "CheckButton") and wears(f, "skilllinetab") and "side") or nil
    return SIZERS[kind] and M.db.closeStyle ~= "phoenix" and "keep" or kind
end

-- What kind of control a frame is, by its parts ("keep": a part of the game that stays as it is).
function M.ControlOf(f)
    local kind = f:GetObjectType()
    if (nameOf(f, "Background") or ""):find("common-sidetab", 1, true) and piece(f, "SelectedTexture") then return "sidetab" end
    if D.BUTTONS[kind] then return buttonKind(f) end
    if kind == "EditBox" then
        return ((piece(f, "Left") and piece(f, "Right")) or wears(f, "common-input-border")) and "field" or nil
    end
    if piece(f, "BGMiddle") and piece(f, "capLeft") then return "rankbar" end
    if piece(f, "FillArea") and (nameOf(f, "Fill") or ""):find("common-stat-bar", 1, true) then return "progress" end
    local track = piece(f, "Track")
    if track and piece(track, "Thumb") and piece(f, "Back") then return "scroll" end
    if piece(f, "home") and piece(f, "overflow") then return "navbar" end
    local nine = piece(f, "NineSlice")
    if nine and piece(f, "Bg") and is(f.Bg, "Texture") and not piece(f, "TitleContainer") then return "inset" end
    if nine and (nameOf(nine, "TopLeftCorner") or ""):find("tooltip-nineslice", 1, true) then return "inset" end -- (a box for text)
    if (nameOf(f, "Border") or ""):find("questlog-frame", 1, true) then return "inset" end
end
