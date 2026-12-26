local _, ns = ...
local L = ns.L
local W, Theme, Skin, Media = ns.Widgets, ns.Theme, ns.Skin, ns.Media

--[[ The Vortex UI settings window.

      ┌ sidebar ────────┬ page header: title, one line about the page ·· Reset · Layout · on/off   scale · close ┐
      │ brand · search  │ tabs                                                                                   │
      │ Home …          │ live preview (stays while the settings scroll)                                         │
      │ Frames        v │ cards of settings                                                                      │
      │   Unit Frames … │                                                                                        │
      └ profile · Undo · Simple view ···· a warning, when there is one ······················ Reload UI · Close ─┘

    The sidebar lists the parts of Config.GROUPS (Groups.lua); the open one shows its pages. Pages are built the first
    time they open: one per module key, plus those registered with Config:RegisterPage (home, appearance, profiles,
    diagnostics, about …). The window moves by its top and bottom edges and resizes by its corner; size, place and
    scale are kept for the account. ]]
local Config = ns.Config or {} -- the front door from Vortex_UI/UI/Launcher.lua; its methods are replaced here
ns.Config = Config
Config.loaded = true
Config.pages, Config.builders, Config.navRows, Config.partRows = {}, {}, {}, {}

local RAIL_W, FOOTER_H = 264, 56
local HEAD_H = 122 -- the rail head: brand and search
local NAV_ROW, NAV_PART = 30, 38
local ROUND = 12 -- the window's own corners
local MIN_SCALE, MAX_SCALE = 0.7, 1.4
local DEFAULT_W, DEFAULT_H = 1300, 946
local MIN_W, MIN_H = 1100, 700
-- the window never covers more of the screen than this (80 % x 85 % was far too big at 1440p)
local SCREEN_W, SCREEN_H = 0.66, 0.72
local UNDO_LISTED = 15 -- the last changes a right-click on Undo offers
Config.RAIL_W, Config.MIN_W, Config.MIN_H = RAIL_W, MIN_W, MIN_H
Config.HEAD_H, Config.FOOTER_H, Config.DEFAULT_W, Config.DEFAULT_H = HEAD_H, FOOTER_H, DEFAULT_W, DEFAULT_H

-- info = { label = L key, icon = name, object = module-like page table, schema = table or function } names the
-- page in the list and lets search index its rows.
Config.pageInfo = {}
function Config:RegisterPage(key, builder, info)
    self.builders[key] = builder
    if info then self.pageInfo[key] = info end
end

---------------------------------------------------------------- frame
local function uiStore() return ns.DB.sv.global.ui end

local snapPosition
local function savePosition(f)
    if snapPosition then snapPosition(f) end
    local point, _, rel, x, y = f:GetPoint(1)
    local s = uiStore()
    s.point, s.rel, s.x, s.y = point, rel, x, y
    s.w, s.h = f:GetSize()
end
-- the window moves from its whole top edge: the rail head, a strip along the top border and every page header
function Config:StartDrag() if self.frame then self.frame:StartMoving() end end
function Config:StopDrag()
    if not self.frame then return end
    self.frame:StopMovingOrSizing()
    savePosition(self.frame)
end
local function dragHandle(frame)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function() Config:StartDrag() end)
    frame:SetScript("OnDragStop", function() Config:StopDrag() end)
end
Config.DragHandle = dragHandle

-- The window scale is relative to a readable base: with a very small UI scale (0.53 on a 1440p screen)
-- the window is scaled up so its text is as large as at Blizzard's default UI scale (about 0.71).
local function readable()
    local e = UIParent:GetEffectiveScale() or 1
    if e <= 0 then return 1 end
    return math.max(1, math.min(1.6, 0.71 / e))
end
-- The window keeps the size the player gave it (DEFAULT_W x DEFAULT_H at first, never under MIN_W x MIN_H); it
-- never follows page content. Small screens get a lower scale instead of a cramped window, keeping it within
-- SCREEN_W x SCREEN_H of the screen.
local function wanted()
    local s = uiStore()
    local w = math.max(MIN_W, math.floor(tonumber(s.w) or DEFAULT_W))
    local h = math.max(MIN_H, math.floor(tonumber(s.h) or DEFAULT_H))
    return w, h
end
-- The most of the screen the window may cover: SCREEN_W x SCREEN_H of it, but a short screen (1080p at the game's
-- own scale is 768 UI units tall) may give it up to 80 % x 85 % so its text stays readable.
local function screenCap(uw, uh)
    return math.max(uw * SCREEN_W, math.min(uw * 0.8, 1000)), math.max(uh * SCREEN_H, math.min(uh * 0.85, 650))
end
Config.ScreenCap = screenCap
local function fitToScreen(f)
    local uw, uh = UIParent:GetWidth(), UIParent:GetHeight()
    if type(uw) ~= "number" or uw <= 0 or type(uh) ~= "number" or uh <= 0 then return end
    local w, h = wanted()
    if f:GetWidth() ~= w or f:GetHeight() ~= h then f:SetSize(w, h) end
    local scale = f:GetScale() or 1
    local cw, ch = screenCap(uw, uh)
    if cw / scale < w or ch / scale < h then
        f:SetScale(math.max(0.5, math.min(scale, cw / w, ch / h)))
    end
end
Config.FitToScreen = fitToScreen
Config.SCREEN_W, Config.SCREEN_H = SCREEN_W, SCREEN_H

-- Puts the window's top-left corner on a whole screen pixel: a window that sits between pixels draws its
-- 1px borders and its text half on one pixel and half on the next (soft text, 2px grey lines).
function snapPosition(f)
    local left, top = f:GetLeft(), f:GetTop()
    if type(left) ~= "number" or type(top) ~= "number" then return end
    local unit = ns.Skin.Pixels(f, 1)
    if not unit or unit <= 0 then return end
    local x = math.floor(left / unit + 0.5) * unit
    local y = math.floor((top - UIParent:GetHeight() / f:GetScale()) / unit + 0.5) * unit
    local point, rel, relPoint, _, _ = f:GetPoint(1)
    if f:GetNumPoints() == 1 and point == "TOPLEFT" and relPoint == "TOPLEFT" and (rel == UIParent or rel == nil) then
        -- already anchored there: shift it. Anchoring again while a scale change runs can be refused by the game
        -- ("anchor family connection"), which left the window with no place at all (8 Dec report).
        f:AdjustPointsOffset(x - left, y - (top - UIParent:GetHeight() / f:GetScale()))
        return
    end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
end
Config.SnapPosition = snapPosition

-- A new scale changes how many UI units one screen pixel is: borders are re-measured (1 screen pixel) and
-- the window is put back on the pixel grid.
local function setScale(f, v)
    f:SetScale(v * readable())
    fitToScreen(f)
    snapPosition(f)
    Skin:Reapply(f)
end

-- 768 / physical height: the UI scale at which one UI pixel is one screen pixel.
local function pixelPerfect()
    local _, ph = GetPhysicalScreenSize()
    if not ph or ph <= 0 then return nil end
    return 768 / ph
end

---------------------------------------------------------------- top bar
local function profileItems()
    local out = {}
    for _, name in ipairs(ns.DB:GetProfiles()) do out[#out + 1] = { value = name, label = name, icon = "profiles" } end
    return out
end

-- One way into Layout mode for the window, the installer and the setup wizard. Vortex's movers when the module
-- runs, Blizzard's Edit Mode otherwise; in combat it says so instead of closing windows and doing nothing.
function Config:OpenLayout()
    if InCombatLockdown() then ns:Print(L.MOVERS_COMBAT) return false end
    if _G.VortexUI_Config then _G.VortexUI_Config:Hide() end
    local movers = ns.modules.Movers
    if movers and movers:IsEnabled() and movers.SetUnlocked then
        movers:SetUnlocked(true)
        if movers.IsUnlocked == nil or movers:IsUnlocked() then return true end
    end
    ns.EditMode:Open()
    return true
end


---------------------------------------------------------------- rail head (brand, search) and close
local function buildTopBar(f)
    local h = CreateFrame("Frame", nil, f)
    h:SetPoint("TOPLEFT"); h:SetSize(RAIL_W, HEAD_H)
    h:SetFrameLevel(f:GetFrameLevel() + 10)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() f:StartMoving() end)
    h:SetScript("OnDragStop", function() f:StopMovingOrSizing(); savePosition(f) end)
    f.header = h
    -- the top border, right of the rail head up to the close button
    local top = CreateFrame("Frame", nil, f)
    top:SetPoint("TOPLEFT", RAIL_W, 0); top:SetPoint("TOPRIGHT", -48, 0); top:SetHeight(10)
    top:SetFrameLevel(f:GetFrameLevel() + 55)
    dragHandle(top)
    f.topDrag = top

    h.emblem = h:CreateTexture(nil, "ARTWORK")
    -- a crest-sized emblem and a large wordmark, as the head of the window
    h.emblem:SetSize(40, 40)
    ns.Icons:AccentEmblem(h.emblem, 40)
    ns.EmblemFX:Attach(h.emblem, 40, ns.Icons:Sheen(h.emblem))
    h.emblem:SetPoint("TOPLEFT", 18, -12)
    h.brand = W.Text(h, "brand", "text.primary")
    h.brand:SetPoint("LEFT", h.emblem, "RIGHT", 8, 1)
    h.brand:SetText("VORTEX")
    h.brandUI = W.Text(h, "heading", "accent.primary")
    h.brandUI:SetPoint("LEFT", h.brand, "RIGHT", 5, -1)
    h.brandUI:SetText("UI")
    -- the number only: a pre-release tag ("-beta1") made the badge run past the sidebar into the page title (seen in
    -- game); the full version is in its tooltip
    h.version = W:Badge(h, "v" .. (tostring(ns.version):match("^[%d%.]+") or tostring(ns.version)), "accent.primary")
    W.AttachTooltip(h.version, "Vortex UI", "v" .. tostring(ns.version))
    h.version:SetPoint("LEFT", h.brandUI, "RIGHT", 8, 0)

    -- close: the window's top-right corner, over the page header
    -- the window's own controls sit together at its top right: scale and close
    f.winTray = CreateFrame("Frame", nil, f)
    f.winTray:SetPoint("TOPRIGHT", -12, -10)
    f.winTray:SetSize(250, 36)
    f.winTray:SetFrameLevel(f:GetFrameLevel() + 58)
    h.close = W:IconButton(f.winTray, "close", 26, L.CLOSE)
    h.close.danger = true
    h.close:SetPoint("RIGHT", -5, 0)
    h.close:SetFrameLevel(f:GetFrameLevel() + 60)
    h.close.onClick = function() f:Hide() end

    h.search = W:SearchField(h, RAIL_W - 28, L.SEARCH_PLACEHOLDER, function(text) Config:Search(text) end)
    h.search:SetHeight(34)
    h.search:SetPoint("TOPLEFT", 14, -74)
    h.rule = W.Texture(h, "BORDER")
    Skin:Hairline(h.rule)
    h.rule:SetPoint("TOPLEFT", 0, -64); h.rule:SetPoint("TOPRIGHT", -1, -64)
    -- an ember trim on the rule under the brand
    h.trim = W.Texture(h, "ARTWORK", 2, Media.window.HEADER_GLOW)
    h.trim:SetBlendMode("ADD")
    h.trim:SetTexCoord(1, 0, 0, 1)
    h.trim:SetPoint("LEFT", h.rule, "LEFT", 0, -8); h.trim:SetPoint("RIGHT", h.rule, "RIGHT", 0, -8)
    h.trim:SetHeight(32)
    h.search.onChange = function() Config:SearchEnter() end
    h.search:HookScript("OnKeyDown", function(_, key)
        if key == "DOWN" then Config:SearchMove(1) elseif key == "UP" then Config:SearchMove(-1) end
    end)

    function h:Arrange()
        self.search:SetWidth(RAIL_W - 28)
        -- the version badge stays inside the rail: a long build tag drops its suffix (the full one is in the tooltip)
        local room = RAIL_W - 16 - 40 - 8 - self.brand:GetUnboundedStringWidth() - 5
            - self.brandUI:GetUnboundedStringWidth() - 8 - 10
        local full = "v" .. ns.version
        self.version:Set(full, "accent.primary")
        if self.version:GetWidth() > room then self.version:Set((full:gsub("%-.*$", "")), "accent.primary") end
    end
    W.AttachTooltip(h.version, "Vortex UI", "v" .. ns.version)
    Skin:Register(h, function(self)
        Skin:Text(self.brand, "brand", "text.primary", 20) -- 22 pushed the version badge over the sidebar edge
        Skin:Text(self.brandUI, "brand", "accent.primary", 20)
        W.Color(self.rule, "border.subtle")
        local r, g, b = ns.Theme:Color("accent.primary")
        self.trim:SetVertexColor(r, g, b, 0.55)
    end)
end

---------------------------------------------------------------- page rows
-- a module that runs needs no mark; one that is off says Off, one in trouble shows a coloured dot
local function paintStatus(self, m)
    if not (m and not m.locked) then self.dot:Hide(); self.off:Hide(); return end
    local token = (m.state == "errored" and "state.danger") or (m.needsReload and "state.warning")
    self.dot:SetShown(token ~= nil)
    if token then W.Color(self.dot, token, 1) end
    self.off:SetShown(not token and not self.near and not m:IsEnabled())
end

-- a sidebar row's icon and name: fixed rows 20 px, module rows an indented 16 px
local function placeIconAndLabel(r)
    local iconSize = r.fixed and 20 or 16
    r.icon:SetSize(iconSize, iconSize)
    r.icon:ClearAllPoints()
    r.icon:SetPoint("LEFT", r.fixed and 24 or 30, 0)
    r.label:ClearAllPoints()
    r.label:SetPoint("LEFT", r.fixed and 58 or 54, 0)
    r.label:SetPoint("RIGHT", -44, 0)
end

-- One page row: icon, name and the on/off dot.
local function navRow(parent, key)
    local label, icon = Config:EntryInfo(key)
    local family = Config:FamilyOf(key)
    if family then label = L[family.label] end
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(NAV_ROW)
    r.key = key
    -- the open page is a rounded key in the accent tint, with an accent bar at the rail's edge
    r.bg = W.Texture(r, "BACKGROUND")
    Skin:RoundFill(r, r.bg, W.Metrics.radius.nav, 10, 1)
    r.bar = W.Texture(r, "ARTWORK")
    r.bar:SetPoint("LEFT")
    r.bar:SetSize(3, 18)
    r.icon = W.Icon(r, icon, 20) -- every row carries its icon (fixed rows larger, module rows indented)
    r.label = W.Text(r, "body", "text.secondary")
    r.label:SetPoint("LEFT", 34, 0)
    r.label:SetPoint("RIGHT", -44, 0)
    r.label:SetText(label)
    r.label:SetWordWrap(false)
    r.dot = W:Dot(r, 6)
    r.dot:SetPoint("RIGHT", -16, 0)
    r.off = W.Text(r, "small", "text.muted", "RIGHT")
    r.off:SetPoint("RIGHT", -16, 0)
    r.off:SetText(L.OFF)
    r.off:Hide()
    -- the dot is the module's switch: a click turns the module on or off
    local m0 = ns.modules[key]
    if m0 and not m0.locked then
        r.switch = CreateFrame("Button", nil, r)
        r.switch:SetSize(24, 24)
        r.switch:SetPoint("RIGHT", -12, 0)
        r.switch.icon = W.Icon(r.switch, "power", 14)
        r.switch.icon:SetPoint("CENTER")
        r.switch:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            ns:SetModuleEnabled(key, not m0.db.enabled)
            r:Paint()
        end)
        r.switch:SetScript("OnEnter", function(self)
            W.ShowTooltip(self, r.label:GetText(), (m0.db.enabled and L.ENABLED or L.DISABLED) .. " \226\128\148 " .. L.NAV_SWITCH_TIP)
        end)
        r.switch:SetScript("OnLeave", function(self) self.hover = false; r:Paint(); W.HideTooltip() end)
        r.switch:HookScript("OnEnter", function(self) self.hover = true; r:Paint() end)
    end
    function r:Paint()
        local m = ns.modules[self.key]
        local off = m and not m.locked and not m:IsEnabled()
        -- fixed rows (Home, Layout, Profiles): a 20 px icon and a larger name; module rows: an indented 16 px icon.
        -- (the icon used to be hidden with SetAlpha(0) on module rows; the game's tint repaint showed it again on top
        -- of the name, seen on Forever)
        placeIconAndLabel(self)
        local size = self.fixed and 15 or 14
        if self.active then
            W.Color(self.bg, "accent.primary", 0.18)
            W.Color(self.bar, "accent.primary")
            self.bar:Show()
            Skin:Text(self.label, "body", "text.primary", size)
        else
            self.bg:SetVertexColor(1, 1, 1, self.hover and 0.05 or 0)
            self.bar:Hide()
            Skin:Text(self.label, "body", self.hover and "text.primary" or "text.secondary", size)
        end
        self.label:SetAlpha((off and not self.active and not self.hover) and 0.5 or 1)
        W.Color(self.icon, self.active and "accent.primary" or (self.hover and "text.primary" or "text.secondary"))
        if self.switch then
            -- a module that runs needs no lamp, and one that is off says so; the switch shows on the row you point at
            self.near = self.hover or self.switch.hover
            self.switch.icon:SetShown(self.near and true or false)
            W.Color(self.switch.icon, self.switch.hover and "accent.primary" or "text.primary", self.switch.hover and 1 or 0.7)
        end
        Skin:Text(self.off, "small", "text.muted", 11)
        paintStatus(self, m)
    end
    r:SetScript("OnEnter", function(self) self.hover = true; self:Paint() end)
    r:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); W.HideTooltip() end)
    r:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
        Config:Show(self.key)
    end)
    Skin:Register(r, function(self) self:Paint() end)
    return r
end

-- A part of the menu: its icon and name, and an arrow that says whether its pages are unfolded under it.
local function partRow(parent, group)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(NAV_ROW)
    r.group, r.fixed = group, true
    r.bg = W.Texture(r, "BACKGROUND")
    Skin:RoundFill(r, r.bg, W.Metrics.radius.nav, 10, 1)
    r.icon = W.Icon(r, group.icon, 20)
    r.label = W.Text(r, "body", "text.secondary")
    r.label:SetText(L[group.label])
    r.label:SetWordWrap(false)
    placeIconAndLabel(r)
    r.arrow = W.Icon(r, "chevron-right", 12, "text.muted")
    r.arrow:SetPoint("RIGHT", -18, 0)
    function r:Paint()
        local open, here = Config.openPart == self.group.key, Config:PartOf(Config.current) == self.group.key
        self.bg:SetVertexColor(1, 1, 1, self.hover and 0.05 or 0)
        Skin:Text(self.label, "body", (here or open or self.hover) and "text.primary" or "text.secondary", 15)
        W.Color(self.icon, here and "accent.primary" or (self.hover and "text.primary" or "text.secondary"))
        ns.Icons:Apply(self.arrow, open and "chevron-down" or "chevron-right", 12)
        W.Color(self.arrow, self.hover and "text.primary" or "text.muted")
    end
    r:SetScript("OnEnter", function(self) self.hover = true; self:Paint() end)
    r:SetScript("OnLeave", function(self) self.hover = false; self:Paint() end)
    r:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
        Config:OpenPart(self.group)
    end)
    Skin:Register(r, function(self) self:Paint() end)
    return r
end

-- A click on a part unfolds it and opens the page last seen there; on the open one it folds it again.
function Config:OpenPart(group)
    if self.openPart == group.key then
        self.openPart = nil
        self:LayoutSidebar()
        return
    end
    local last = self.lastInPart and self.lastInPart[group.key]
    self:Show(last or group.entries[1])
end

local function buildList(f)
    local sb = CreateFrame("Frame", nil, f)
    sb:SetPoint("TOPLEFT", 0, 0)
    sb:SetPoint("BOTTOMLEFT", 0, FOOTER_H)
    sb:SetWidth(RAIL_W)
    f.sidebar = sb
    sb.edge = W.Texture(sb, "BORDER")
    sb.edge:SetPoint("TOPRIGHT"); sb.edge:SetPoint("BOTTOMRIGHT")
    Skin:Hairline(sb.edge, true)
    Skin:Register(sb, function(self)
        Skin:Clip(f, Skin:Panel(self, "base", { border = false }))
        Skin:SetPanelColor(self, "bg.sunken", "rail")
        W.Color(self.edge, "border.subtle")
    end)
    local scroll = W:Scroll(sb)
    scroll:SetPoint("TOPLEFT", 0, -HEAD_H)
    scroll:SetPoint("BOTTOMRIGHT", -6, 8)
    sb.scroll = scroll
end

-- Rows of every page, made once; LayoutSidebar places them.
function Config:BuildList()
    local c = self.frame.sidebar.scroll.child
    for _, g in ipairs(self:Groups()) do
        for _, key in ipairs(g.entries) do
            if not self.navRows[key] and self:RowOf(key) == key then self.navRows[key] = navRow(c, key) end
        end
    end
end

function Config:LayoutSidebar()
    if not self.frame then return end
    local sb = self.frame.sidebar
    local c = sb.scroll.child
    for _, row in pairs(self.navRows) do row:Hide() end
    for _, row in pairs(self.partRows) do row:Hide() end
    local y = 4
    local function place(row, h)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -y)
        row:Show()
        row:Paint()
        y = y + h
    end
    local function page(key, fixed)
        local row = self.navRows[key]
        if not row then return end
        row.active, row.fixed = key == self:RowOf(self.current), fixed
        place(row, fixed and NAV_PART or NAV_ROW)
    end
    for _, g in ipairs(self:Groups()) do
        if #g.entries == 1 then
            page(g.entries[1], true)
        else
            local row = self.partRows[g.key] or partRow(c, g)
            self.partRows[g.key], row.group = row, g
            place(row, NAV_PART)
            if self.openPart == g.key then
                for _, key in ipairs(g.entries) do page(key) end
                y = y + 6
            end
        end
    end
    c:SetHeight(y + 8)
    sb.scroll:UpdateBar()
end

---------------------------------------------------------------- window art
--[[ The art behind the window, drawn from Vortex's own generated files (Media/Window, tools/media/gen_window_art.py):
      surface   smooth graphite lit from above, with the emblem (in the Phoenix theme: the wings) as a faint watermark
                (cover-fit, top anchored)
      rail      the same graphite, darker, behind the sidebar, with a soft accent light behind the brand
      corners   a soft accent light in the two bottom corners of the page area
    Surfaces are neutral; the light is white and tinted with the theme's accent, so class colour and custom colours
    light the window too. Nothing moves. Textures are dropped while the window is hidden. ]]
local SURFACE_ASPECT, RAIL_ASPECT = 1600 / 1200, 512 / 1200

local function buildArt(f)
    local Art, WIN = ns.Art, Media.window
    local c, sb = f.content, f.sidebar
    f.surface = W.Texture(f, "BACKGROUND", -6)
    f.surface:SetPoint("TOPLEFT", c, "TOPLEFT"); f.surface:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT")
    sb.art = W.Texture(sb, "BACKGROUND", -7)
    sb.art:SetPoint("TOPLEFT"); sb.art:SetPoint("BOTTOMRIGHT", -1, 0)
    sb.glow = W.Texture(sb, "BACKGROUND", -6)
    sb.glow:SetBlendMode("ADD")
    sb.glow:SetPoint("TOPLEFT"); sb.glow:SetSize(RAIL_W, RAIL_W)
    for _, t in ipairs({ f.surface, sb.art, sb.glow }) do Skin:Clip(f, t) end
    f.corners = {}
    for i, side in ipairs({ "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local t = W.Texture(c, "BACKGROUND", 2)
        t:SetBlendMode("ADD")
        t:SetPoint(side); t:SetSize(340, 340)
        t.flip = i == 2
        f.corners[i] = t
    end

    local function fit()
        if not Art.WindowArt() then return end
        f.surface:SetTexCoord(Art.CoverCoords(c:GetWidth(), c:GetHeight(), SURFACE_ASPECT, "TOP"))
        sb.art:SetTexCoord(Art.CoverCoords(sb:GetWidth(), sb:GetHeight(), RAIL_ASPECT, "TOP"))
    end
    function f:PaintArt()
        local on = Art.WindowArt()
        local regions = { f.surface, sb.art, sb.glow, f.corners[1], f.corners[2] }
        for _, t in ipairs(regions) do t:SetShown(on) end
        if not on then return end
        f.surface:SetTexture(Theme.settings.preset == "phoenix" and WIN.SURFACE_PHOENIX or WIN.SURFACE)
        sb.art:SetTexture(WIN.RAIL)
        f.surface:SetVertexColor(Theme:Color("art.wash"))
        sb.art:SetVertexColor(Theme:Color("art.wash"))
        local r, g, b = Theme:Color("accent.primary")
        local gr, gg, gb = Theme:Color("accent.glow")
        sb.glow:SetTexture(WIN.CORNER)
        sb.glow:SetTexCoord(0, 1, 1, 0) -- the corner art rises from the bottom: flipped, it hangs from the top
        sb.glow:SetVertexColor(r, g, b, 0.16)
        for _, t in ipairs(f.corners) do
            t:SetTexture(WIN.CORNER)
            if t.flip then t:SetTexCoord(1, 0, 0, 1) else t:SetTexCoord(0, 1, 0, 1) end
            t:SetVertexColor(gr, gg, gb, 0.16)
        end
        fit()
    end
    c:HookScript("OnSizeChanged", fit)
    f:HookScript("OnShow", function() f:PaintArt() end)
    f:HookScript("OnHide", function()
        -- the big textures go while the window is closed; PaintArt sets them again on show
        f.surface:SetTexture(nil); sb.art:SetTexture(nil)
    end)
end

---------------------------------------------------------------- footer
local function buildFooter(f)
    local ft = CreateFrame("Frame", nil, f)
    ft:SetPoint("BOTTOMLEFT"); ft:SetPoint("BOTTOMRIGHT"); ft:SetHeight(FOOTER_H)
    ft.line = W.Texture(ft, "BORDER")
    ft.line:SetPoint("TOPLEFT"); ft.line:SetPoint("TOPRIGHT"); Skin:Hairline(ft.line)
    ft:EnableMouse(true)
    ft:RegisterForDrag("LeftButton")
    ft:SetScript("OnDragStart", function() f:StartMoving() end)
    ft:SetScript("OnDragStop", function() f:StopMovingOrSizing(); savePosition(f) end)
    local h = f.header
    ft.profileDD = W:Dropdown(ft, profileItems, nil, 172)
    ft.profileDD:SetPoint("LEFT", 16, 0)
    ft.profileDD:SetHeight(30)
    ft.profileDD.onChange = function(d, name) ns.DB:SetProfile(name); d:SetValue(name) end
    ft.profileDD:SetValue(ns.DB:GetProfileName())
    W.AttachTooltip(ft.profileDD, L.PROFILE, L.PROFILE_SWITCH_DESC)
    -- Undo: takes back the last change made in this window (Values.lua keeps the steps)
    ft.undo = W:Button(ft, L.UNDO, "ghost", "reset")
    ft.undo:SetHeight(30)
    ft.undo:SetPoint("LEFT", ft.profileDD, "RIGHT", 8, 0)
    ft.undo.onClick = function() Config:Undo() end
    ft.undo:HookScript("OnMouseUp", function(b, button)
        if button ~= "RightButton" or not Config:CanUndo() then return end
        W.HideTooltip()
        MenuUtil.CreateContextMenu(b, function(_, root)
            root:CreateTitle(L.UNDO_LIST)
            local steps = Config.undo
            for i = #steps, math.max(1, #steps - UNDO_LISTED + 1), -1 do
                local step = steps[i]
                root:CreateButton(step.label or step[1].path, function()
                    for place, s in ipairs(steps) do if s == step then return Config:Undo(place) end end
                end)
            end
        end)
    end)
    W.AttachTooltip(ft.undo, L.UNDO, function()
        local top = Config.undo and Config.undo[#Config.undo]
        return (top and top.label and L.UNDO_DESC_NAMED:format(top.label) or L.UNDO_DESC) .. "\n" .. L.UNDO_LIST_HINT
    end)
    -- Before: held down, it shows everything as it was before the changes
    ft.before = W:Button(ft, L.BEFORE, "ghost", "preview")
    ft.before:SetHeight(30)
    ft.before:SetPoint("LEFT", ft.undo, "RIGHT", 6, 0)
    ft.before:HookScript("OnMouseDown", function(b) if b:IsEnabled() then Config:ShowBefore(true) end end)
    for _, script in ipairs({ "OnMouseUp", "OnHide" }) do ft.before:HookScript(script, function() Config:ShowBefore(false) end) end
    W.AttachTooltip(ft.before, L.BEFORE, L.BEFORE_DESC)
    function Config:UpdateUndo()
        local can = self.CanUndo ~= nil and self:CanUndo()
        ft.undo:SetEnabledState(can)
        ft.before:SetEnabledState(can)
    end
    Config:UpdateUndo()
    -- Simple view: hides the fine-tuning rows on every page (Values.lua decides which)
    ft.simple = W:Button(ft, L.SIMPLE_VIEW, "ghost", "hide", 160)
    ft.simple:SetHeight(30)
    ft.simple:SetPoint("LEFT", ft.before, "RIGHT", 6, 0)
    W.AttachTooltip(ft.simple, L.SIMPLE_VIEW, L.SIMPLE_VIEW_DESC)
    function Config:SetSimple(on)
        ns.DB.sv.global.ui.simple = on and true or false
        self.simpleGen = (self.simpleGen or 0) + 1
        ft.simple:SetText(on and L.SIMPLE_VIEW_ALL or L.SIMPLE_VIEW)
        local page = self.current and self.pages and self.pages[self.current]
        if page and page.RefreshRows then page:RefreshRows() end
    end
    ft.simple.onClick = function() Config:SetSimple(not ns.DB.sv.global.ui.simple) end
    if ns.DB.sv.global.ui.simple then ft.simple:SetText(L.SIMPLE_VIEW_ALL) end
    h.profile = ft.profileDD
    ft.statusIcon = W.Icon(ft, "preview", 12, "text.muted")
    ft.statusIcon:SetPoint("LEFT", ft.simple, "RIGHT", 18, 0)
    ft.status = W.Text(ft, "small", "text.muted")
    ft.status:SetPoint("LEFT", ft.statusIcon, "RIGHT", 6, 0)
    ft.status:SetWordWrap(false)
    -- Window scale: applied when the drag ends, so the slider does not move away under the cursor.
    ft.scale = W:Slider(f.winTray, MIN_SCALE, MAX_SCALE, 0.05, true)
    ft.scale:SetWidth(130)
    ft.scale:SetFrameLevel(f.winTray:GetFrameLevel() + 2)
    ft.scale:SetValue(uiStore().scale or 1)
    ft.scale.onChange = function(_, v)
        uiStore().scale = v
        if not IsMouseButtonDown("LeftButton") then setScale(f, v) end
    end
    ft.scale.bar:HookScript("OnMouseUp", function() setScale(f, uiStore().scale or 1) end)
    ft.scaleLabel = W.Text(f.winTray, "small", "text.muted", "RIGHT")
    ft.scaleLabel:SetPoint("RIGHT", ft.scale, "LEFT", -8, 0)
    ft.scaleLabel:SetText(L.SCALE)
    -- Reload UI and Close at the right of the bar
    ft.closeBtn = W:Button(ft, L.CLOSE, "primary", nil, 96)
    ft.closeBtn:SetHeight(30)
    ft.closeBtn:SetPoint("RIGHT", -26, 0)
    ft.closeBtn.onClick = function() f:Hide() end
    ft.reload = W:Button(ft, L.RELOAD_UI, "secondary", "reload")
    ft.reload:SetHeight(30)
    ft.reload:SetPoint("RIGHT", ft.closeBtn, "LEFT", -8, 0)
    ft.reload.onClick = function() ReloadUI() end
    ft.status:SetPoint("RIGHT", ft.reload, "LEFT", -16, 0)
    W.AttachTooltip(ft.scale.bar, L.WINDOW_SCALE, function()
        local pp = pixelPerfect()
        return pp and L.PIXEL_PERFECT:format(pp) or nil
    end)
    -- resize grip, bottom-right corner
    ft.grip = CreateFrame("Button", nil, ft)
    ft.grip:SetSize(16, 16)
    ft.grip:SetPoint("BOTTOMRIGHT", -3, 3)
    ft.grip.icon = W.Icon(ft.grip, "resize", 12, "text.muted")
    ft.grip.icon:SetPoint("CENTER")
    ft.grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    ft.grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        local w, hh = f:GetSize()
        local s = uiStore()
        s.w, s.h = math.max(MIN_W, math.floor(w + 0.5)), math.max(MIN_H, math.floor(hh + 0.5))
        fitToScreen(f)
        savePosition(f)
    end)
    ft.grip:SetScript("OnEnter", function(self) W.Color(self.icon, "text.primary") end)
    ft.grip:SetScript("OnLeave", function(self) W.Color(self.icon, "text.muted") end)
    function ft:Arrange()
        -- no "reload to apply" button: every setting applies live
        self.scale:ClearAllPoints()
        self.scale:SetPoint("RIGHT", f.header.close, "LEFT", -10, 0)
        -- the status line speaks only for a warning (combat) or an error, and only where it has room
        local quiet = (self.statusToken or "text.muted") == "text.muted"
        self.status:SetShown(not quiet); self.statusIcon:SetShown(not quiet)
    end
    f.footer = ft
    Skin:Register(ft, function(self)
        Skin:Clip(f, Skin:Panel(self, "sunken", { border = false, alpha = "footer" }))
        W.Color(self.line, "border.subtle")
        Skin:Text(self.status, "small", self.statusToken or "text.muted")
        W.Color(self.statusIcon, self.statusToken or "text.muted")
        Skin:Text(self.scaleLabel, "small", "text.muted")
        W.Color(self.grip.icon, "text.muted")
    end)
end

local STATUS_ICON = {
    ["state.success"] = "success", ["state.warning"] = "warning", ["state.danger"] = "error", ["state.info"] = "about",
}

-- Footer status line; the leading glyph follows the token unless an explicit icon is given.
function Config:SetStatus(text, token, icon)
    if not self.frame then return end
    local ft = self.frame.footer
    ft.statusToken = token or "text.muted"
    ft.status:SetText(text or "")
    ft.status:SetTextColor(Theme:Color(ft.statusToken))
    ns.Icons:Apply(ft.statusIcon, icon or STATUS_ICON[ft.statusToken] or "preview", 12)
    W.Color(ft.statusIcon, ft.statusToken)
    ft.statusIcon:SetShown((text or "") ~= "")
    ft:Arrange() -- the line shows only for a warning or an error
end

function Config:UpdateFooter()
    local f = self.frame
    if not f then return end
    f.footer:Arrange()
    f.header.profile:SetValue(ns.DB:GetProfileName())
    if InCombatLockdown() then self:SetStatus(L.STATUS_COMBAT, "state.warning", "lock") else self:SetStatus(L.STATUS_LIVE) end
end

function Config:Build()
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "VortexUI_Config", UIParent) -- name required by UISpecialFrames (Esc to close)
    f:Hide() -- (a new frame is shown: the first Toggle after a login took the window for open and closed it)
    tinsert(UISpecialFrames, "VortexUI_Config")
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    local s = uiStore()
    if s.simple == nil then s.simple = true end -- (the main settings first; one click shows the rest)
    -- v4: the window is resizable; sizes kept by the fixed v3 window start again from the Flow default
    if s.v ~= 4 then s.w, s.h, s.v = nil, nil, 4 end
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H) end
    f:SetSize(wanted())
    f:SetPoint(s.point or "CENTER", UIParent, s.rel or "CENTER", s.x or 0, s.y or 0)
    setScale(f, math.max(MIN_SCALE, math.min(MAX_SCALE, tonumber(s.scale) or 1)))
    Skin:Register(f, function(self)
        Skin:Panel(self, "base", { border = "border.strong", shadow = 18, round = ROUND })
        -- graphite under everything (never pure black), the window art on top of it
        -- (buildArt); General > Window art off leaves the plain graphite.
        if not self.flatBG then
            self.flatBG = W.Texture(self, "BACKGROUND", -7, Media.textures.WHITE)
            self.flatBG:SetPoint("TOPLEFT", 1, -1); self.flatBG:SetPoint("BOTTOMRIGHT", -1, 1)
            Skin:Clip(self, self.flatBG)
        end
        Skin:SetCorners(self, { round = ROUND }, 1) -- what fills the window's edge keeps its round corners (Config.ClipToWindow)
        W.Color(self.flatBG, "bg.base", 1)
        -- the window's edge carries a soft ember light, so it reads as an object over the world
        local r, g, b = Theme:Color("accent.primary")
        Skin:SetBorderColor(self, r, g, b, 0.45)
        Skin:Glow(self, 14, "Soft", r, g, b, 0.28)
        if self.PaintArt then self:PaintArt() end
    end)
    self.frame = f
    for _, ev in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
        ns.Events:On(ev, f, function() setScale(f, math.max(MIN_SCALE, math.min(MAX_SCALE, tonumber(uiStore().scale) or 1))) end)
    end

    buildList(f)
    buildTopBar(f)
    buildFooter(f)

    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", RAIL_W, 0)
    content:SetPoint("BOTTOMRIGHT", 0, FOOTER_H)
    content:SetClipsChildren(true)
    f.content = content
    f.ambient = W.Texture(content, "BACKGROUND", 1, Media.textures.FADE_V)
    f.ambient:SetPoint("TOPLEFT"); f.ambient:SetPoint("TOPRIGHT"); f.ambient:SetHeight(160)
    Skin:Clip(f, f.ambient)
    Skin:Register(f.ambient, function(t) W.Color(t, "accent.primary", ns.Art.WindowArt() and 0.04 or 0) end)
    buildArt(f)
    f:PaintArt()

    self:BuildList()
    f.header:Arrange()

    f:SetScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
        if self.InvalidateSearch then self:InvalidateSearch() end
        if self.UpdateSearchHint then self:UpdateSearchHint() end
        self:UpdateFooter()
        f.header.profile:SetValue(ns.DB:GetProfileName())
        for _, row in pairs(self.navRows) do row:Paint() end
        if self.current and self.pages[self.current] and self.pages[self.current].Refresh then self.pages[self.current]:Refresh() end
    end)
    f:SetScript("OnHide", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
        W.HideTooltip()
        f.header.search:ClearFocus()
    end)
    f:SetScript("OnSizeChanged", function()
        f.header:Arrange()
        f.footer:Arrange()
            local page = self.current and self.pages[self.current]
        if page and page.Layout and f:IsShown() then page:Layout() end
    end)

    ns.Events:Listen("VUI_MODULE_STATE", self, function(_, _, key)
        local row = self.navRows[key]
        if row then row:Paint() end
        local page = self.pages[key]
        if page and page.Refresh and f:IsShown() then page:Refresh() end
        self:UpdateFooter()
    end)
    ns.Events:Listen("VUI_PROFILE_CHANGED", self, function()
        if f:IsShown() then
            local page = self.pages[self.current]
            if page and page.Refresh then page:Refresh() end
            self:UpdateFooter()
        end
    end)
    ns.Events:On("PLAYER_REGEN_DISABLED", self, function() self:UpdateFooter() end)
    ns.Events:Listen("VUI_COMBAT_END", self, function() self:UpdateFooter() end)
    return f
end

-- /vortex reset: forget the saved size and position.
function Config:ResetPosition()
    wipe(uiStore())
    local f = self.frame
    if not f then return end
    f:ClearAllPoints()
    f:SetPoint("CENTER")
    f:SetSize(DEFAULT_W, DEFAULT_H)
    uiStore().v = 4
    setScale(f, 1)
    f.footer.scale:SetValue(1)
end

function Config:Show(key)
    local f = self:Build()
    key = key or self.current or "home"
    if not self:EntryExists(key) then key = "home" end
    if self.current and self.pages[self.current] then
        local old = self.pages[self.current]
        old:Hide()
    end
    local page = self.pages[key]
    if not page then
        page = (self.builders[key] or self.BuildModulePage)(f.content, key)
        page:SetAllPoints(f.content)
        self.pages[key] = page
    end
    local previous = self.current
    self.current = key
    local part = self:PartOf(key)
    if part then
        self.lastInPart = self.lastInPart or {}
        self.openPart, self.lastInPart[part] = part, key
    end
    self:LayoutSidebar()
    if page.Refresh then page:Refresh() end
    if page.Layout then page:Layout() end
    if self.results then self.results:Hide() end
    if not f:IsShown() then
        f:Show()
    end
    if previous ~= key then
        ns.Anim:FadeIn(page, 0.14)
    else
        page:Show()
    end
    return page
end

-- Throw a built page away and build it again (a page whose rows depend on data, e.g. combat text user areas).
function Config:RebuildPage(key)
    local page = self.pages and self.pages[key]
    if not page then return end
    page:Hide()
    self.pages[key] = nil
    if self.current == key then self.current = nil; self:Show(key) end
end

function Config:Toggle(key)
    local f = self:Build()
    if f:IsShown() and (not key or key == self.current) then f:Hide() else self:Show(key) end
end
