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

local pieces = setmetatable({}, { __mode = "k" }) -- [their frame] = our holder

-- A frame of ours under one of theirs: the same place, or a little in or out.
local function ours(frame)
    local h = CreateFrame("Frame", nil, D.host(frame))
    h.isPhoenix = true
    h:SetFrameLevel(frame:GetFrameLevel())
    return h
end
local function holder(frame, l, t, r, b)
    local h = ours(frame)
    h:SetPoint("TOPLEFT", l or 0, t or 0); h:SetPoint("BOTTOMRIGHT", r or 0, b or 0)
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

-- a picture of theirs that comes and goes with a state: ours is painted again with it
local function follow(mark, h)
    local function again() if h:IsShown() then h.paint(h) end end
    for _, fn in ipairs({ "Show", "Hide", "SetShown" }) do hooksecurefunc(mark, fn, again) end
end

-- (painted again with every theme, for as long as the window is dressed)
local function put(d, h, paint)
    h.paint = paint
    h:Show()
    Skin:Register(h, function(self) if self:IsShown() then paint(self) end end)
    d[#d + 1] = function() h:Hide() end
end
-- a picture of the game's in one colour of the theme (grey first: most of them are gold), and its way back
local function tint(tex, token)
    tex:SetDesaturated(true)
    Skin:TintRegion(tex, Theme:Color(token))
end
local function untint(d, tex)
    d[#d + 1] = function() tex:SetDesaturated(false); Skin:Restore(tex) end
end

-- the plate of a control
local function face(h, tone, border, round) Skin:Panel(h, tone, { border = border, round = round, sub = D.SUB.control }) end
local function key(h) -- the face of a Phoenix button without words
    h.fill = h.fill or W.Texture(h, "BACKGROUND", 1)
    h.fill:SetAllPoints()
    face(h, "raised", h.over and "accent.primary" or "border.subtle")
    h.fill:SetVertexColor(1, 1, 1, h.over and 0.08 or 0.03)
    Skin:RoundFill(h, h.fill, 4)
end
local function field(h) face(h, "sunken", (h.over or h.focus) and "accent.primary" or "border.subtle") end

---------------------------------------------------------------- fields, buttons
local function writing(box, h) -- (the field is lit while you write in it)
    if h.hooked then return end
    h.hooked = true
    box:HookScript("OnEditFocusGained", function() h.focus = true; field(h) end)
    box:HookScript("OnEditFocusLost", function() h.focus = false; field(h) end)
end
-- a text field: its three-part border goes, a sunken field stands a little wider than the text
function CONTROLS.field(d, box)
    for _, k in ipairs({ "Left", "Middle", "Right", "Mid" }) do hide(d, piece(box, k)) end
    local h = pieces[box] or holder(box, -7, 1, 2, -1)
    put(d, h, field)
    writing(box, h)
end
-- a field of several lines, which scrolls
function CONTROLS.textbox(d, f)
    local h = pieces[f] or holder(f, -5, 5, 5, -5)
    put(d, h, field)
    if piece(f, "EditBox") then writing(f.EditBox, h) end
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
    local marks = {}
    for _, r in ipairs({ b:GetRegions() }) do if is(r, "Texture") then marks[#marks + 1] = r; untint(d, r) end end
    put(d, pieces[b] or holder(b), function() for _, r in ipairs(marks) do tint(r, "text.primary") end end)
end

-- the broom over the bags and the bank: a key with a sign of ours
function CONTROLS.sort(d, b)
    hideStates(d, b)
    local h = pieces[b]
    if not h then
        h = holder(b, 1, -1, -1, 1)
        h.sign = W.Icon(h, "sort", 14, "text.secondary")
        h.sign:SetPoint("CENTER")
    end
    hover(b, h)
    put(d, h, function(self)
        key(self)
        ns.Icons:Tint(self.sign, self.over and "text.primary" or "text.secondary")
    end)
end

-- a dark disc with a thin ring, around the middle of something
local function disc(b, at, size)
    local h = holder(b)
    h:ClearAllPoints(); h:SetPoint("CENTER", at); h:SetSize(size, size)
    h.disc = W.Texture(h, "BACKGROUND", 1, ns.Media.textures.MASK_CIRCLE); h.disc:SetAllPoints()
    h.ring = W.Texture(h, "BACKGROUND", 2, ns.Media.textures.RING_CIRCLE); h.ring:SetAllPoints()
    return h
end
-- a round button that lies on the map: its picture on the disc
function CONTROLS.round(d, b)
    hide(d, b.Border); hide(d, piece(b, "Background"))
    local h = pieces[b] or disc(b, b.Icon, 28)
    hover(b, h)
    put(d, h, function(self)
        W.Color(self.disc, "bg.base", 0.92)
        W.Color(self.ring, self.over and "accent.primary" or "border.strong")
    end)
end
-- one of a few choices (a radio button): the disc, with its dot in the accent
function CONTROLS.radio(d, b)
    hideStates(d, b)
    local h = pieces[b] or disc(b, b, math.min(16, math.max(12, (b:GetHeight() or 16) * 0.9)))
    hover(b, h)
    local mark = b.GetCheckedTexture and b:GetCheckedTexture()
    if mark then untint(d, mark) end
    put(d, h, function(self)
        W.Color(self.disc, "bg.sunken")
        W.Color(self.ring, self.over and "accent.primary" or "border.strong")
        if mark then tint(mark, "accent.primary") end
    end)
end

-- a round picture in a gold rim (tank, healer, damage, leader): the rim is cut off, a thin ring stands around what is left.
-- Of the picture's size: what is inside the rim, and how far that lies up and to the left. (WoW Forever's four are smaller, in a
-- glow; the sword and shield for all roles, and those switched off, are Retail's.)
local RIM, RIM_FOREVER = { 0.755, 0.0215 }, { 0.545, 0.002 }
local ALIKE = { ["ui-lfg-roleicon-generic"] = true }
local function rimOf(tex)
    local name = artName(tex) or ""
    return ns.flavor == "forever" and not ALIKE[name] and not name:find("disabled", 1, true) and RIM_FOREVER or RIM
end
local medals = setmetatable({}, { __mode = "k" }) -- [picture] = our ring
local function medal(tex)
    local h, on = ours(tex:GetParent()), tex:GetParent()
    h.ring = W.Texture(h, "OVERLAY", 1, ns.Media.textures.RING_CIRCLE)
    h.ring:SetPoint("TOPLEFT", -1, 1); h.ring:SetPoint("BOTTOMRIGHT", 1, -1)
    function h.fit()
        local size = tex:GetWidth() or 0
        if not h:IsShown() or size <= 0 then return end -- (0 until the window was laid out)
        local inside, off = unpack(rimOf(tex))
        h:ClearAllPoints(); h:SetPoint("CENTER", tex, "CENTER", -off * size, off * size); h:SetSize(inside * size, inside * size)
    end
    on:HookScript("OnShow", h.fit); on:HookScript("OnSizeChanged", h.fit)
    hooksecurefunc(tex, "SetAtlas", function() h.fit() end)
    medals[tex] = h
    return h
end
function M.WEAR.medal(tex)
    local h = medals[tex] or medal(tex)
    h:Show()
    h.fit()
    Skin:ClipCircle(h, tex)
    Skin:Register(h, function(self) W.Color(self.ring, "border.strong") end)
    return function() h:Hide(); Skin:Unclip(tex) end
end

-- a picture to choose by (the categories of the group finder): in a thin line, dark under its words, in the accent for the picked
-- one and under the mouse
function CONTROLS.banner(d, b)
    local mark, h = piece(b, "SelectedTexture"), pieces[b]
    hideStates(d, b); hide(d, b.Cover); hide(d, mark)
    if not h then
        h = holder(b)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", b.Icon, -1, 1); h:SetPoint("BOTTOMRIGHT", b.Icon, 1, -1)
        h.shade = W.Texture(h, "BORDER", 1, ns.Media.textures.WHITE)
        h.shade:SetPoint("TOPLEFT", b.Icon); h.shade:SetPoint("BOTTOMRIGHT", b.Icon, "BOTTOM")
        h.shade:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0.75), CreateColor(0, 0, 0, 0))
        h.bar = W.Texture(h, "BORDER", 2)
        h.bar:SetPoint("TOPLEFT"); h.bar:SetPoint("BOTTOMLEFT"); h.bar:SetWidth(3)
        for _, fn in ipairs(mark and { "Show", "Hide", "SetShown" } or {}) do
            hooksecurefunc(mark, fn, function() if h:IsShown() then h.paint(h) end end)
        end
    end
    hover(b, h)
    put(d, h, function(self)
        local picked = mark ~= nil and mark:IsShown()
        Skin:Border(self, (picked or self.over) and "accent.primary" or "border.strong") -- (square, like every painting of theirs)
        self.bar:SetShown(picked)
        W.Color(self.bar, "accent.primary")
    end)
end

-- a list that opens from a small arrow, without words of its own
function CONTROLS.arrow(d, b)
    for _, r in ipairs({ b:GetRegions() }) do
        if is(r, "Texture") and (artName(r) or ""):find(D.ARROW, 1, true) then hide(d, r) end
    end
    local h = pieces[b] or holder(b, 1, 0, -1, 1)
    if not h.icon then h.icon = W.Icon(h, "chevron-down", 12, "text.primary"); h.icon:SetPoint("CENTER") end
    hover(b, h)
    put(d, h, key)
end

function CONTROLS.button(d, b)
    if M.HasButtonFace(b) then return end -- (its window's own file was here first, and knows which button is the main one)
    d[#d + 1] = function() M.SkinPopupButton(b, nil, false) end
    M.SkinPopupButton(b, "secondary", true)
end

-- the small square button (refresh, options): a key, its picture stays
function CONTROLS.square(d, b)
    hideStates(d, b)
    local icon = piece(b, "Icon")
    icon = is(icon, "Texture") and icon or nil
    if icon then untint(d, icon) end
    local h = pieces[b] or holder(b, 4, -4, -4, 4)
    hover(b, h)
    put(d, h, function(self) key(self); if icon then tint(icon, "text.primary") end end)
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
    local mark = b.GetCheckedTexture and b:GetCheckedTexture()
    if mark then untint(d, mark) end
    put(d, h, function(self) field(self); if mark then tint(mark, "accent.primary") end end)
end

-- an item's place: the game's stone border goes, a dark tile stands under the icon (its quality border stays)
function CONTROLS.item(d, b)
    hide(d, b:GetNormalTexture())
    put(d, pieces[b] or holder(b, -1, 1, 1, -1), function(h) face(h, "sunken", "border.subtle", 0) end)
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
CONTROLS.up, CONTROLS.down = turn("arrow-up"), turn("arrow-down") -- (a line of a list moves up or down)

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
    put(d, h, function(self) face(self, self.over and "hover" or "raised", "border.subtle", 0) end)
    if Skin:ButtonFonts(b, 12, HEAD) then d[#d + 1] = function() Skin:RestoreButtonFonts(b) end end
end

-- a heading that folds what is under it: a plate with an arrow, right while it is shut and down while it is open
function CONTROLS.fold(d, b)
    local minus = piece(b, "CollapseIcon") -- (the group list of WoW Forever shows one of two signs, the others turn theirs)
    local sign = minus or piece(b, "StateIcon") or b.Right
    for _, r in ipairs({ b:GetRegions() }) do if is(r, "Texture") then hide(d, r) end end
    local h = pieces[b]
    if not h then
        h = minus and holder(b, 3, -8, -3, 0) or holder(b, 0, -2, 0, 2) -- (there the plate is lower than the row)
        h.icon = W.Icon(h, "chevron-right", 11, "text.secondary")
        h.icon:SetPoint("RIGHT", -10, 0)
        for _, fn in ipairs(minus and { "Show", "Hide" } or { "SetAtlas" }) do
            hooksecurefunc(sign, fn, function() if h:IsShown() then h.paint(h) end end)
        end
    end
    hover(b, h)
    put(d, h, function(self)
        local art = artName(sign) or ""
        local open = (art:find("expanded", 1, true) or art:find("minus", 1, true)) ~= nil
        if minus then open = minus:IsShown() end
        ns.Icons:Apply(self.icon, open and "chevron-down" or "chevron-right", 11)
        face(self, self.over and "hover" or "raised", "border.subtle")
    end)
end

-- the small plus or minus before a line of a list: the arrow alone
function CONTROLS.expand(d, b)
    hideStates(d, b)
    local h = pieces[b]
    if not h then
        h = holder(b)
        h.icon = W.Icon(h, "chevron-right", 11, "text.secondary")
        h.icon:SetPoint("CENTER")
        hooksecurefunc(b, "SetNormalTexture", function() if h:IsShown() then hideStates({}, b); h.paint(h) end end)
    end
    hover(b, h)
    put(d, h, function(self)
        local sign = b:GetNormalTexture()
        ns.Icons:Apply(self.icon, (sign and artName(sign) or ""):find("minus", 1, true) and "chevron-down" or "chevron-right", 11)
        ns.Icons:Tint(self.icon, self.over and "accent.primary" or "text.secondary")
    end)
end

-- a heading in the quest log: the same plate; the small button in it (collapse) has the arrow
function CONTROLS.plate(d, b)
    hideStates(d, b)
    local h = pieces[b] or holder(b, 0, 0, 0, 1)
    hover(b, h)
    put(d, h, function(self) face(self, self.over and "hover" or "raised", "border.subtle") end)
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
    local mark = piece(b, "SelectedTexture") -- (the open tab of the bank)
    hide(d, mark)
    local h = pieces[b]
    if not h then
        h = holder(b)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", icon or b, "TOPLEFT", -4, 4); h:SetPoint("BOTTOMRIGHT", icon or b, "BOTTOMRIGHT", 4, -4)
        h.line = W.Texture(h, "ARTWORK", 2)
        h.line:SetPoint("TOPRIGHT", -1, -5); h.line:SetPoint("BOTTOMRIGHT", -1, 5); h.line:SetWidth(2)
        if mark then follow(mark, h) end
    end
    hover(b, h)
    put(d, h, function(self)
        local open = mark and mark:IsShown() or false
        face(self, open and "raised" or "base", self.over and "accent.primary" or "border.strong")
        self.line:SetShown(open)
        W.Color(self.line, "accent.primary")
    end)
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
        follow(b.SelectedTexture, h)
    end
    hover(b, h)
    put(d, h, function(self)
        local open = b.SelectedTexture:IsShown()
        face(self, open and "raised" or "base", (open or self.over) and "border.strong" or "border.subtle")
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
        h.rail:SetPoint("TOP"); h.rail:SetPoint("BOTTOM"); Skin:Hairline(h.rail, true)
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

-- a slider: a slim track, the accent up to a white knob (the engine moves its thumb: ours hangs on that)
function CONTROLS.slider(d, s)
    local thumb, box = piece(s, "Thumb") or s:GetThumbTexture(), piece(s, "NineSlice")
    for _, k in ipairs({ "Left", "Middle", "Right" }) do hide(d, piece(s, k)) end
    for _, r in ipairs(box and { box:GetRegions() } or {}) do hide(d, r) end
    hide(d, thumb)
    local h = pieces[s]
    if not h then
        h = holder(s)
        h:ClearAllPoints(); h:SetPoint("LEFT", 2, 0); h:SetPoint("RIGHT", -2, 0); h:SetHeight(4)
        h.track, h.fill = W.Texture(h, "BACKGROUND", 1), W.Texture(h, "BACKGROUND", 2)
        h.track:SetAllPoints()
        h.fill:SetPoint("TOPLEFT"); h.fill:SetPoint("BOTTOMRIGHT", thumb, "CENTER", 0, -2)
        h.dot = ours(s)
        h.dot:SetFrameLevel(s:GetFrameLevel() + 1)
        h.dot:SetPoint("CENTER", thumb); h.dot:SetSize(12, 12)
        h.knob = W.Texture(h.dot, "ARTWORK", 1); h.knob:SetPoint("CENTER")
    end
    hover(s, h)
    put(d, h, function(self)
        local lit = s:IsEnabled()
        self.track:SetVertexColor(1, 1, 1, 0.14)
        W.Color(self.fill, "accent.primary", lit and 1 or 0.3)
        Skin:RoundFill(self, self.track, Skin.PILL)
        Skin:PixelSize(self.dot, 12, 12)
        Skin:Disc(self.knob, self.dot:GetHeight())
        self.knob:SetVertexColor(1, 1, 1, lit and (self.over and 1 or 0.92) or 0.35)
    end)
end

-- the bar of a craft in the professions book: the same track, without its caps
function CONTROLS.rankbar(d, f)
    for _, k in ipairs({ "capLeft", "capRight", "BGLeft", "BGRight", "BGMiddle" }) do hide(d, piece(f, k)) end
    put(d, pieces[f] or holder(f, -2, 2, 2, -2), field)
end

-- any other bar in a brass frame: the same track around it
function CONTROLS.meter(d, f) put(d, pieces[f] or holder(f, -1, 1, 1, -1), field) end

-- a window in or beside another one (the ignore list, the qualities of an item): a shell of its own
local inner = setmetatable({}, { __mode = "k" })
function CONTROLS.window(d, f)
    inner[f] = true
    M.Shell(f, true, true)
    d[#d + 1] = function() inner[f] = nil; M.Shell(f, false) end
end
function M:PaintInner() for f in pairs(inner) do M.Shell(f, true, true) end end
M.RESKINS[#M.RESKINS + 1] = "PaintInner"

-- a dialog in or beside its window, by the frame around it; and the one an icon is picked from
local function plate(h) face(h, "base", "border.strong") end
function CONTROLS.dialog(d, f) put(d, pieces[f] or holder(f), plate) end
function CONTROLS.chooser(d, f)
    hide(d, f.BG)
    put(d, pieces[f] or holder(f, 4, -4, -4, 4), plate)
end

-- a card with a reward on it (journeys, WoW Forever's legacy track): what is reached is lighter than what is ahead, and the last
-- step has the accent around it
function CONTROLS.reward(d, f)
    local card, h = f.RewardCardBG, pieces[f]
    if not h then
        h = holder(f, 7, -7, -7, 7)
        hooksecurefunc(card, "SetAtlas", function() if h:IsShown() then h.paint(h) end end)
    end
    put(d, h, function(self)
        local art = artName(card) or ""
        local ahead, line = art:find("disable", 1, true), "border.strong"
        if art:find("green", 1, true) then line = "accent.primary" elseif ahead then line = "border.subtle" end
        face(self, ahead and "sunken" or "raised", line)
    end)
end

-- a tree to choose in WoW Forever's legacy window: a card behind its round picture, in the accent for the open one
function CONTROLS.treecard(d, b)
    local mark, h = b.SelectedGlow, pieces[b]
    hide(d, mark)
    if not h then
        h = holder(b)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", b.Background, 11, -4); h:SetPoint("BOTTOMRIGHT", b.Background, -11, 4)
        for _, fn in ipairs({ "Show", "Hide", "SetShown" }) do
            hooksecurefunc(mark, fn, function() if h:IsShown() then h.paint(h) end end)
        end
    end
    hover(b, h)
    put(d, h, function(self)
        local open = mark:IsShown()
        face(self, open and "raised" or "base", (open or self.over) and "accent.primary" or "border.subtle")
    end)
end

-- an inset: a card, one tone darker than the window
-- a black floor with a question on it (the bank's next tab): a card
function CONTROLS.prompt(d, f)
    local black = piece(f, "Background")
    hide(d, black)
    local h = pieces[f] or holder(f)
    h:SetAllPoints(black)
    put(d, h, function(self) Skin:Panel(self, "sunken", { border = "border.subtle", sub = D.SUB.card }) end)
end
function CONTROLS.inset(d, f)
    local frame = piece(f, "NineSlice") or piece(f, "BackgroundNineSlice")
    hide(d, piece(f, "Bg")); hide(d, frame)
    local h = pieces[f]
    if not h then -- (the frame around the quest log's lists stands a little outside them)
        if piece(f, "TopDetail") then h = holder(f, 3, -7, -3, 6) else h = holder(f) end
        if frame then h:SetAllPoints(frame) end
    end
    -- (some lie as a frame over the list they belong to: a card there would cover it)
    local level = f:GetParent():GetFrameLevel()
    h:SetFrameLevel(f:GetFrameLevel() > level + 1 and level or f:GetFrameLevel())
    put(d, h, function(self) Skin:Panel(self, "sunken", { border = "border.subtle", sub = D.SUB.card }) end)
end
