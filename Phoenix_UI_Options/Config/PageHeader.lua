local _, ns = ...
local L, U = ns.L, ns.Util
local W, Skin, Media = ns.Widgets, ns.Skin, ns.Media
local Config = ns.Config
local Page = Config.Page
local text = Page.Text

--[[ The header of a page, outside the scroll so it stays put: the title and one line of summary under it; on the right the
    module's switch, "Move on screen", "Reset page", and how many settings are away from their defaults. The sub-pages' tabs
    stand along its bottom (Renderer). ]]
local PAD, HEADER_H = 45, 92
Page.PAD, Config.HEADER_H = PAD, HEADER_H

-- the header grows with General > Font scale, so its summary never runs into the first row
function Page.HeaderHeight()
    local fs = ns.Theme and ns.Theme.settings and tonumber(ns.Theme.settings.fontScale) or 1
    return HEADER_H + math.floor(math.max(0, fs - 1) * 30 + 0.5)
end

---------------------------------------------------------------- resetting more than a row
-- Wide resets need a second click within 3 s; the button turns red while armed.
function Page.ArmReset(button, prompt, action)
    local function arm(on)
        button.armed, button.danger = on, on
        if button.icon then ns.Icons:SetState(button.icon, on and "danger" or nil) end
    end
    button.onClick = function()
        if button.armed then
            arm(nil)
            action()
            return
        end
        arm(true)
        Config:SetStatus(prompt, "state.warning", "reset")
        C_Timer.After(3, function()
            if not button.armed then return end
            arm(nil)
            Config:UpdateFooter()
        end)
    end
end

local function hasDefaults(m)
    for k in pairs(m.defaults or {}) do if k ~= "enabled" then return true end end
    return false
end

-- Every setting of the module back to its default; the module stays on or off as it is.
local function resetModule(page, m)
    for k, v in pairs(m.defaults) do
        if k ~= "enabled" then ns.DB:Set(m, k, U.DeepCopy(v)) end
    end
    ns.Combat:Run("reset." .. m.key, function()
        if m:IsEnabled() then ns.SafeCall(m.Refresh, m) end
    end)
    page:Refresh()
    if page.preview then page.preview:Redraw() end
    Config:SetStatus(L.RESET_MODULE_DONE:format(text(m.label)), "state.success", "reset")
end

---------------------------------------------------------------- the changed settings
local function changedItems(page)
    local out = {}
    for _, entry in ipairs(page.items or {}) do
        if not entry.note and entry.item.key ~= "enabled" and Page.IsModified(page, entry) then out[#out + 1] = entry.item end
    end
    return out
end
function Config.ChangedCount(page) return #changedItems(page) end

-- clicking the count walks through the changed settings, one per click
local function buildChanged(h, page)
    h.changed = W:Badge(h, "", "accent.primary")
    h.changed:Hide()
    W.AttachTooltip(h.changed, L.CHANGED_TITLE, L.CHANGED_DESC)
    h.changed:EnableMouse(true)
    h.changed:SetScript("OnMouseUp", function()
        local list = changedItems(page)
        if #list == 0 then return end
        h.walk = (h.walk or 0) % #list + 1
        page:Focus(list[h.walk])
    end)
end

---------------------------------------------------------------- the header
local Header = {}

-- a module with settings per specialization says whose settings these are
function Header:PaintDesc()
    local m = self.m
    local _, spec = ns.DB:CurrentSpec()
    local own = m.key and spec and ns.DB:IsSpecOwn(m.key)
    self.desc:SetText((own and ns.Theme:Wrap(L.SPEC_OWN_PAGE:format(spec), "accent.text") .. "  " or "") .. text(m.desc))
end

function Header:Changed()
    local n = Config.ChangedCount(self.page)
    if n > 0 then self.changed:Set(L.CHANGED_COUNT:format(n), "accent.primary") end
    self.changed:SetShown(n > 0)
end

function Header:Refresh()
    local m = self.m
    -- (that a module is on is said by its switch: the badge shows only when something needs attention)
    if m.state == "errored" then self.state:Set(L.STATE_ERROR, "state.danger")
    elseif m.needsReload then self.state:Set(L.BADGE_RELOAD, "state.warning") end
    self.state:SetShown(m.state == "errored" or m.needsReload and true or false)
    self:PaintDesc()
    self:Changed()
    if not self.toggle then return end
    self.toggle:SetValue(m.db.enabled)
    self.toggleLabel:SetText(m.db.enabled and L.ENABLED or L.DISABLED)
end

local function paint(h)
    local lit = ns.Art.WindowArt()
    local r, g, b = ns.Theme:Color("accent.primary")
    W.Color(h.bg, "bg.base", ns.Art.PanelAlpha("header"))
    -- with Window art a faint wash of the accent on the left and a flare on the right of the line under it
    h.glow:SetShown(lit)
    h.glow:SetVertexColor(1, 1, 1, 1)
    h.glow:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.06), CreateColor(r, g, b, 0))
    h.flare:SetShown(lit)
    h.flare:SetVertexColor(r, g, b, 0.85)
    Skin:Text(h.title, "title", "text.primary", 26)
    Skin:Text(h.desc, "desc", "text.secondary")
    if h.toggleLabel then Skin:Text(h.toggleLabel, "small", "text.secondary") end
    W.Color(h.line, "border.subtle")
end

local function buildArt(h)
    h.bg = W.Texture(h, "BACKGROUND", 0)
    h.bg:SetAllPoints()
    h.glow = W.Texture(h, "BACKGROUND", 1)
    h.glow:SetPoint("TOPLEFT"); h.glow:SetPoint("BOTTOMLEFT"); h.glow:SetWidth(520)
    Skin:Clip(Config.frame, h.bg) -- it reaches the window's round corner
    h.line = W.Texture(h, "BORDER")
    Skin:Hairline(h.line)
    h.line:SetPoint("BOTTOMLEFT", 0, 0); h.line:SetPoint("BOTTOMRIGHT", 0, 0)
    h.flare = W.Texture(h, "OVERLAY", 0, Media.window.HEADER_GLOW)
    h.flare:SetBlendMode("ADD")
    h.flare:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, 20); h.flare:SetPoint("TOPRIGHT", h, "BOTTOMRIGHT", 0, 20)
    h.flare:SetHeight(32)
end

-- The buttons, from the right corner to the left. Returns the last of them (nil: a page without any).
local function buildButtons(h, page, m)
    local last
    -- beside the last one, or in the corner itself on a page without a switch
    local function place(b, gap, y)
        if last then b:SetPoint("RIGHT", last, "LEFT", -gap, 0) else b:SetPoint("TOPRIGHT", -40, y) end
        last = b
    end
    if not m.locked then -- (built-in pages, Profiles or Fonts, have no switch and move nothing)
        h.toggle = W:Toggle(h)
        place(h.toggle, 0, -58)
        h.toggle.onChange = function(_, v) ns:SetModuleEnabled(m.key, v) end
        h.toggleLabel = W.Text(h, "small", "text.secondary", "RIGHT")
        place(h.toggleLabel, 8)
        h.move = W:IconButton(h, "movers", 30, L.LAYOUT_MODE, L.LAYOUT_MODE_DESC)
        h.move.onClick = function() Config:OpenLayout() end
        place(h.move, 16)
    end
    if hasDefaults(m) then
        h.reset = W:IconButton(h, "reset", 30, L.RESET_MODULE, L.RESET_MODULE_DESC)
        Page.ArmReset(h.reset, L.RESET_MODULE_CONFIRM:format(text(m.label)), function() resetModule(page, m) end)
        place(h.reset, 4, -54)
    end
    if m.key and Config.Studio.Has(m.key) then
        -- Phoenix Studio (docs/STUDIO.md): the same settings, changed by clicking the frame's parts
        h.studio = W:Button(h, L.STUDIO_OPEN, "primary", "editmode")
        h.studio.onClick = function() Config.Studio.Open(m.key, page.scope and page.scope.unit) end
        place(h.studio, 10)
    end
    if m.action then -- (a built-in page's own)
        h.action = W:Button(h, L[m.action.label], "secondary", m.action.icon)
        h.action.onClick = m.action.run
        place(h.action, 10, -54)
    end
    local buttons = last ~= nil
    buildChanged(h, page)
    place(h.changed, 10, -58)
    return buttons
end

function Page.Header(page, m)
    local h = CreateFrame("Frame", nil, page)
    for name, method in pairs(Header) do h[name] = method end
    h.page, h.m = page, m
    h:SetHeight(Page.HeaderHeight())
    h:SetFrameLevel(page:GetFrameLevel() + 20)
    if Config.DragHandle then Config.DragHandle(h) end -- the page header moves the window
    buildArt(h)
    local buttons = buildButtons(h, page, m)
    h.state = W:Badge(h, "", "state.success")
    h.state:SetPoint("RIGHT", h.changed, "LEFT", -8, 0)
    h.state:Hide()
    -- The title stops before the badges (a long German one ran under the buttons); a cut one ends in "…", and the full name
    -- is in the summary's tooltip. A box, because a RIGHT anchor would also pin the text's middle to the badges.
    h.textArea = CreateFrame("Frame", nil, h)
    h.textArea:SetPoint("TOPLEFT", h, "TOPLEFT", PAD, -26)
    h.textArea:SetPoint("BOTTOMRIGHT", h.state, "BOTTOMLEFT", -12, -40)
    h.title = W.Text(h, "title", "text.primary", "LEFT")
    h.title:SetWordWrap(false)
    h.title:SetPoint("TOPLEFT", h.textArea); h.title:SetPoint("TOPRIGHT", h.textArea)
    h.title:SetText(text(m.label))
    -- the summary: one line of its own under the title, level with the buttons and ending before them
    h.descArea = CreateFrame("Frame", nil, h)
    h.descArea:SetPoint("TOPLEFT", h.title, "BOTTOMLEFT", 0, -6)
    if buttons then
        h.descArea:SetPoint("BOTTOM", h, "BOTTOM", 0, 0); h.descArea:SetPoint("RIGHT", h.changed, "LEFT", -12, 0)
    else
        h.descArea:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -56, 0)
    end
    h.desc = W.Text(h, "desc", "text.secondary", "LEFT")
    h.desc:SetPoint("TOPLEFT", h.descArea); h.desc:SetPoint("TOPRIGHT", h.descArea)
    h.desc:SetWordWrap(false)
    h.desc:SetMaxLines(1)
    h.descHit = CreateFrame("Frame", nil, h)
    h.descHit:SetAllPoints(h.desc)
    W.AttachTooltip(h.descHit, text(m.label), text(m.desc))
    h:PaintDesc()
    Skin:Register(h, paint)
    return h
end
