local _, ns = ...
local L, U = ns.L, ns.Util
local W, Skin, Media = ns.Widgets, ns.Skin, ns.Media
local Config = ns.Config
local Page = Config.Page
local text = Page.Text

--[[ One line of a settings page: its label, its control and the small tools beside it (the cog of its sub-options, ⇄ for
    every element, the reset arrow). A plain control shows its label only and keeps its description for the tooltip, so two
    of them share a line; whole-width rows (lists, text) keep their description under the label. ]]
local ROW_H, ROW_H_DESC, POPOVER_W = 32, 48, 400
local COLUMN_STEP = 60 -- how a box on a whole line grows
local DESC_MIN = 130 -- the least room for a description beside a control, or it runs down its side in a thin column
local BUTTON_MIN = 120 -- the buttons under each other share one width while their words fit
-- rows that can share a line: no description, a control that fits half a card
local COMPACT = { toggle = true, range = true, select = true, font = true, texture = true, sound = true, style = true,
    color = true, input = true, key = true }
-- controls as wide as their column
local STRETCH = { range = true, select = true, font = true, texture = true, sound = true, style = true, input = true, key = true }

-- a control gets about two fifths of its line, so the label keeps its words
function Page.ControlWidth(width) return math.max(112, math.floor(width * 0.42)) end

---------------------------------------------------------------- controls
local MEDIA_KIND = { font = "font", sound = "sound", texture = "statusbar" }
local HOVERS = { select = true, font = true, texture = true, style = true }

local function mediaPicker(row, item, kind)
    return W:MediaPicker(row, kind, function()
        local list = Media:List(kind)
        if item.allowDefault then table.insert(list, 1, { value = "", label = L.DEFAULT }) end
        return list
    end)
end

local function colorGroup(row, page, m, item)
    local c = W:ColorPair(row, #item.keys, item.alpha, item.tokens)
    c.onChange = function(_, value, i) Config.SetRowValue(page, m, item, value, item.keys[i]) end
    for i, sw in ipairs(c.swatches) do
        if item.labels and item.labels[i] then W.AttachTooltip(sw, text(item.labels[i]), L.COLOR_THEME_HINT) end
    end
    return c
end

local function rowButton(row, page, m, item)
    local c = W:Button(row, text(item.button or item.label), item.variant or "secondary", item.icon)
    c:SetWidth(math.max(BUTTON_MIN, c:GetWidth()))
    c.onClick = function() item.func(m, page) end
    return c
end

local function makeControl(row, page, m, item)
    local t = item.type
    if t == "colors" then return colorGroup(row, page, m, item) end
    if t == "custom" then return item.build(row, m, page) end
    if t == "button" then return rowButton(row, page, m, item) end
    local c
    if t == "toggle" then
        c = W:Toggle(row)
    elseif t == "range" then
        c = W:Slider(row, item.min, item.max, item.step, item.percent)
    elseif t == "select" then
        c = W:Dropdown(row, function()
            local values = type(item.values) == "function" and item.values(m) or item.values
            local out = {}
            for i, v in ipairs(values) do out[i] = { value = v.value, label = text(v.label), icon = v.icon } end
            return out
        end)
    elseif t == "style" then
        c = W:StylePicker(row, item.kind or "border", item.values)
    elseif MEDIA_KIND[t] then
        c = mediaPicker(row, item, MEDIA_KIND[t])
    elseif t == "color" then
        c = (item.classToken and W.ColorField or W.ColorSwatch)(W, row, item.alpha, item.reset and item.token or nil)
    elseif t == "input" then
        c = W:Input(row, item.width)
    elseif t == "key" then
        c = W:KeyCapture(row, item.width)
    end
    if not c then return nil end
    c.onChange = function(_, value) Config.SetRowValue(page, m, item, value) end
    if HOVERS[t] then c.onHover = function(_, value) Page.Hover(page, m, item, value) end end
    return c
end

---------------------------------------------------------------- the cog: sub-options in a popover
-- The rows are built on the first open, into a frame the shared popover adopts.
local function cogRows(row)
    local page, m = row.page, row.m
    local content = CreateFrame("Frame", nil, row)
    content.rows, content.isCog = {}, true
    page.cogRows = page.cogRows or {}
    for i, child in ipairs(row.item.cog) do
        local r = Page.Row(content, page, m, child)
        r:SetWidth(POPOVER_W)
        r:Arrange("line", POPOVER_W)
        if i > 1 then
            r.sep = W:Separator(r)
            r.sep:SetPoint("TOPLEFT", 16, 0); r.sep:SetPoint("TOPRIGHT", -16, 0)
        end
        content.rows[i] = r
        page.cogRows[#page.cogRows + 1] = r
    end
    return content
end

-- Puts the rows of a cog that apply now under each other. -> the height they take
local function arrangeCog(content)
    local y = 0
    for _, r in ipairs(content.rows) do
        r:SetShown(not r.hiddenState)
        if not r.hiddenState then
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("TOPRIGHT", 0, -y)
            if r.sep then r.sep:SetShown(y > 0) end
            y = y + r:GetHeight()
        end
    end
    return y + 6
end

-- A choice in an open cog can show or hide its neighbours (a look with a length, a list of spells): they close up at once.
function Page.ArrangeCogs(page)
    for _, row in ipairs(page.rows) do
        local content = row.cogContent
        if content and content:IsShown() then W.ResizePopover(content, arrangeCog(content)) end
    end
end

local function openCog(row)
    row.cogContent = row.cogContent or cogRows(row)
    for _, r in ipairs(row.cogContent.rows) do r:Refresh() end
    W:Popover(row.cog, text(row.item.label), row.cogContent, POPOVER_W, arrangeCog(row.cogContent))
end

---------------------------------------------------------------- the tools beside a control
-- Right-click on a row restores its default; the arrow beside the control does the same and only shows
-- while the row differs from its default. A left click on a switch's row flips the switch.
local function resetClicked(row)
    if row.control and row.control.disabled then return end
    if not Page.Reset(row.page, row.m, row.item) then return end
    PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
    row:Refresh()
    for _, r in ipairs(row.cogContent and row.cogContent.rows or {}) do r:Refresh() end
    row:Flash()
    Config:SetStatus(L.RESET_ROW_DONE:format(text(row.item.label)), "state.success", "reset")
end

local function rowClicked(row, button)
    if button == "RightButton" then return resetClicked(row) end
    if row.item.type == "toggle" and row.control and not row.control.disabled then row.control:Click() end
end

local function isScoped(page, item)
    if not page.scope or item.get or item.set or item.single or item.relative then return false end
    for _, key in ipairs(Page.Keys(item)) do if key:find("@", 1, true) then return true end end
    return false
end

-- ⇄ copies this row's value from the picked element to every element of the page's chips. Returns how many it set.
function Config.ApplyRowToAll(page, m, item)
    local n, scope = 0, page.scope
    for _, key in ipairs(Page.Keys(item)) do
        local v = U.GetPath(m.db, Page.Path(page, key))
        for _, e in ipairs(scope.values) do
            if e.value ~= scope.unit then
                ns.DB:Set(m, (key:gsub("@", e.value)), Page.Copy(v))
                n = n + 1
            end
        end
    end
    Config:SetStatus(L.APPLIED_TO_ALL:format(text(item.label)), "state.success", "apply-all")
    if scope.bar then
        local all = {}
        for k, e in ipairs(scope.values) do all[k] = e.value end
        scope.bar.units:Flash(all)
    end
    return n
end

-- A row outside the element chips with sync = { "other.path", ... } copies its value to every listed setting of the
-- same module. Returns how many it set.
function Config.SyncRowToAll(m, item)
    local v, n = U.GetPath(m.db, item.key), 0
    for _, path in ipairs(item.sync) do
        if path ~= item.key then
            ns.DB:Set(m, path, Page.Copy(v))
            n = n + 1
        end
    end
    Config:SetStatus(L.APPLIED_TO_ALL:format(text(item.label)), "state.success", "apply-all")
    return n
end

-- A row whose cog lists its rows on the page instead: every text row, and rows marked inline.
function Page.IsInline(item) return item.cog ~= nil and (item.inline or item.textRow) and true or false end

local function applyAll(row, func)
    row.applyAll = W:IconButton(row, "apply-all", 20, L.APPLY_ALL_ROW, L.APPLY_ALL_ROW_DESC)
    row.applyAll.onClick = function() func(); row:Flash() end
end

local function attachTools(row, page, m, item)
    if item.cog and not Page.IsInline(item) then
        assert(not row.holder.isCog, "cog rows cannot nest: use ns.Opt.Flat")
        row.cog = W:Cog(row)
        row.cog.onClick = function() openCog(row) end
    elseif item.link then -- a mirror of another page's row: an arrow to the original
        row.cog = W:IconButton(row, "chevron-right", 22, L.OPEN_IN_MODULE, L[ns.modules[item.link.key].label])
        row.cog.onClick = function()
            local target = Config:Show(item.link.key)
            if target.Focus then C_Timer.After(0.05, function() target:Focus(item.link.item) end) end
        end
    end
    if isScoped(page, item) then
        applyAll(row, function() Config.ApplyRowToAll(page, m, item) end)
    elseif type(item.sync) == "table" and type(item.key) == "string" then
        applyAll(row, function() Config.SyncRowToAll(m, item) end)
    end
    if Page.CanReset(page, m, item) then
        row.reset = W:IconButton(row, "reset", 20, L.RESET_ROW, L.RESET_ROW_HINT)
        row.reset.onClick = function() resetClicked(row) end
        row.reset:Hide()
    end
end

-- The tools of a row, nearest the control first.
local function toolsOf(row)
    local out = {}
    if row.cog then out[#out + 1] = row.cog end
    if row.applyAll then out[#out + 1] = row.applyAll end
    if row.reset then out[#out + 1] = row.reset end
    return out
end

---------------------------------------------------------------- the tooltip
-- Every row explains itself: its description when the row has no room for one, the default
-- value, how to reset it, and whether it needs a reload or waits for combat to end.
local function tipOf(row)
    local page, m, item, lines = row.page, row.m, row.item, {}
    if item.desc and not (row.desc and row.desc:IsShown()) then lines[#lines + 1] = text(item.desc) end
    if item.tip then lines[#lines + 1] = text(item.tip) end
    if Page.CanReset(page, m, item) then
        local d = item.type ~= "colors" and Page.Describe(item, m, Page.Default(page, m, item))
        if d then lines[#lines + 1] = L.TIP_DEFAULT:format(d) end
        lines[#lines + 1] = L.TIP_RESET
    end
    if item.combat then lines[#lines + 1] = L.TIP_COMBAT end
    if item.reload then lines[#lines + 1] = L.TIP_RELOAD_APPLY end
    return #lines > 0 and table.concat(lines, "\n") or nil
end

-- ⇄ is faint until the pointer is on the row; the cog and the reset arrow say something about the row, so they are not
local function lightTools(row, over)
    if row.applyAll then row.applyAll:SetAlpha(row.applyAll.disabled and 0.4 or over and 1 or 0.45) end
end
local function rowEntered(row)
    W.Color(row.hl, "bg.hover", 0.55)
    lightTools(row, true)
    W.ShowTooltip(row.label, text(row.item.label), tipOf(row), true)
end
local function rowLeft(row)
    if row:IsMouseOver() then return end -- the pointer went onto one of the row's own buttons
    W.Color(row.hl, "bg.hover", 0)
    lightTools(row, false)
    W.HideTooltip()
end

---------------------------------------------------------------- placing
local Row = {}

-- the control alone, in a section's header: the switch carries the label and description as a tooltip
local function arrangeGate(row, c, tools)
    local item = row.item
    row.label:Hide()
    if row.desc then row.desc:Hide() end
    if row.badge then row.badge:Hide() end
    if c then c:SetPoint("RIGHT", -2, 0) end
    if c and not row.gateTip then
        row.gateTip = true
        W.AttachTooltip(c, text(item.label), item.desc and text(item.desc) or nil)
    end
    local anchor = c
    for _, b in ipairs(tools) do
        b:SetPoint("RIGHT", anchor or row, anchor and "LEFT" or "RIGHT", -4, 0)
        anchor = b
    end
    row:SetSize((c and c:GetWidth() or 0) + #tools * 24 + 8, 28)
end

-- the control's width on a line: the column's on a half; a whole line starts at the column too and steps out
-- only as far as its choices need, so the boxes under each other line up
local function lineWidth(row, width)
    local most, w = Page.ControlWidth(width or 400), row.holder.column
    if not (w and w < most) then return math.min(row.controlW, most) end
    while w < (row.needW or 0) and w < most do w = w + COLUMN_STEP end
    return math.min(w, most)
end

-- A whole-width control sits under its label. One with its own height (c.natural) keeps it and the row grows
-- to fit it, instead of being squeezed into the row.
local function placeFullWidth(row, c, width)
    local item = row.item
    local topY = item.label == "" and -10 or row.desc and -48 or -32
    if width and c.Arrange then c:Arrange(width - 32) end -- wrapped chips know their height once they know their width
    c:SetPoint("TOPLEFT", 16, topY)
    if c.natural then
        c:SetPoint("TOPRIGHT", -16, topY)
        row:SetHeight(math.max(item.height or 0, math.floor(-topY + c:GetHeight() + 12 + 0.5)))
    else
        c:SetPoint("BOTTOMRIGHT", -16, 12)
    end
end

-- label left, control right, the description under the label
local function arrangeLine(row, c, tools, indent, width)
    local item, whole = row.item, row.item.fullWidth
    if c and STRETCH[item.type] then c:SetWidth(lineWidth(row, width)) end
    if c and whole then placeFullWidth(row, c, width) elseif c then c:SetPoint("RIGHT", -16, 0) end
    local side = not whole and c or nil -- what the tools and the text end before
    local anchor = side
    for _, b in ipairs(tools) do
        if anchor then b:SetPoint("RIGHT", anchor, "LEFT", anchor == c and -6 or -2, 0) else b:SetPoint("TOPRIGHT", -16, -8) end
        anchor = b
    end
    -- explicit text widths: anchors resolve a frame later, so a wrapped description measured from them
    -- reads as one line and spills into the next row. The text column ends before the control column.
    local right = (side and side:GetWidth() or 0) + #tools * 24 + 32
    row.textW = math.max(60, (width or W.CONTROL_WIDTH * 2) - indent - right)
    row.label:SetWidth(row.textW)
    if row.desc then
        row.desc:Show()
        row.label:SetPoint("TOPLEFT", indent, -9)
        row.desc:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -4)
        row.desc:SetWidth(whole and math.max(60, (width or 0) - 32) or row.textW)
    elseif whole then
        row.label:SetPoint("TOPLEFT", 16, -10)
    else
        row.label:SetPoint("LEFT", indent, 0)
    end
end

-- "Reload needed" stands after the label's words, never past the text column into the control. A label that would be cut
-- short keeps its words: the badge folds to its icon (its tooltip names it).
local function placeBadge(row)
    local badge, label = row.badge, row.label
    local badgeW = math.max(64, (badge.text:GetUnboundedStringWidth() or 0) + 26)
    local full = label:GetUnboundedStringWidth() + 8 + badgeW > row.textW
    badge.text:SetShown(not full)
    if full then badge:SetSize(20, 16) else badge:Set(L.RELOAD_NEEDED, "accent.primary") end
    badge.icon:ClearAllPoints()
    if full then badge.icon:SetPoint("CENTER") else badge.icon:SetPoint("LEFT", 6, 0) end
    local room = math.max(0, row.textW - (badge:GetWidth() or 0) - 8)
    label:SetWidth(math.max(40, room))
    badge:ClearAllPoints()
    badge:SetPoint("LEFT", label, "LEFT", math.min(label:GetUnboundedStringWidth(), label:GetWidth(), room) + 8, 0)
    badge:Show()
end

-- mode "line": across a card (or half of it); mode "gate": the section's switch, in its header
function Row:Arrange(mode, width)
    self.lastArrange = { mode, width }
    self.mode, self.textW = mode, nil
    local c, tools = self.control, toolsOf(self)
    if c then c:ClearAllPoints() end
    for _, b in ipairs(tools) do b:ClearAllPoints() end
    self.label:ClearAllPoints()
    if self.icon then self.icon:ClearAllPoints() end
    if self.desc then self.desc:ClearAllPoints() end
    if mode == "gate" then return arrangeGate(self, c, tools) end
    self.label:Show()
    arrangeLine(self, c, tools, self.icon and 38 or 16, width)
    if self.icon then self.icon:SetPoint("RIGHT", self.label, "LEFT", -8, 0) end
    if self.badge then
        if self.reloadArmed then placeBadge(self) else self.badge:Hide() end
    end
end

-- the height a wrapped description needs, once its width is set
function Row:Measure()
    local item, c = self.item, self.control
    if not (self.desc and self.desc:IsShown()) or self.mode == "gate" then return end
    local base = item.height or ROW_H_DESC
    local top = 9 + self.label:GetStringHeight() + 4 + self.desc:GetStringHeight()
    if not (item.fullWidth and c) then
        self:SetHeight(math.max(base, math.floor(top + 10 + 0.5)))
        return
    end
    -- the control sits under the wrapped description, never on top of it, and the row is as tall as the control really is
    c:SetPoint("TOPLEFT", 16, -math.floor(top + 8))
    if c.natural then c:SetPoint("TOPRIGHT", -16, -math.floor(top + 8)) end
    local room = math.max(base - 48, (tonumber(c.GetHeight and c:GetHeight()) or 0) + 10)
    self:SetHeight(math.max(base, math.floor(top + 8 + room + 0.5)))
end

-- The widest choice of a dropdown, measured once per row: a value cut short in its box reads as another one.
local ruler
local function choiceWidth(row)
    if row.choiceW then return row.choiceW end
    ruler = ruler or W.Text(row, "body", "text.primary")
    ruler:Hide()
    local w = 0
    local list = row.item.type == "style" and row.item.values or row.control.GetItems and row.control:GetItems()
    for _, v in ipairs(type(list) == "table" and list or {}) do
        ruler:SetText(text(v.label))
        w = math.max(w, tonumber(ruler:GetUnboundedStringWidth()) or 0)
    end
    row.choiceW = w
    return w
end

-- Whether a row's words fit in half a line; one that does not takes the whole line instead of being cut.
function Row:FitsHalf(cellW)
    local c, item = self.control, self.item
    if not c then return true end
    local ctrl = c:GetWidth() or 0
    if STRETCH[item.type] then ctrl = math.min(self.controlW, Page.ControlWidth(cellW)) end
    if item.type == "select" or item.type == "style" then
        local need = choiceWidth(self) + (item.type == "style" and 66 or 38) -- (a style shows its sample before the name)
        self.needW, self.controlW = need, math.max(self.controlW, need) -- on a line of its own the box holds its choices
        if need > ctrl then return false end
    end
    local rest = cellW - ctrl - #toolsOf(self) * 24
    if self.desc and rest - 48 < DESC_MIN then return false end
    return (self.icon and 38 or 16) + (tonumber(self.label:GetUnboundedStringWidth()) or 0) + 32 <= rest
end

---------------------------------------------------------------- state
-- a section's switch turns its other rows off
local function gatedOff(row)
    local gate = row.card and row.card.gateRow
    return gate ~= nil and gate ~= row and not Config.GetRowValue(row.page, row.m, gate.item)
end

-- Whether a setting has no row on the page now. about: a row, or an entry of page.items
function Page.Hides(page, about)
    local item = about.item
    return item.hidden and item.hidden(about.m, page.scope and page.scope.unit) or Page.SimpleHides(page, item)
end

function Row:Refresh()
    local page, m, item, c = self.page, self.m, self.item, self.control
    local unit = page.scope and page.scope.unit
    self.hiddenState = Page.Hides(page, self)
    if c and c.SetValue and item.type == "colors" then
        local values = {}
        for i, key in ipairs(item.keys) do values[i] = U.GetPath(m.db, Page.Path(page, key)) end
        c:SetValue(values)
    elseif c and c.SetValue and item.type ~= "button" and (item.key or item.get) then
        c:SetValue(Config.GetRowValue(page, m, item))
    end
    self:ShowMixed(Config.IsMixed(page, m, item))
    local enabled = not (item.disabled and item.disabled(m, unit)) and not gatedOff(self)
    if self.reset then self.reset:SetShown(enabled and self:IsModified()) end
    if c then (c.SetEnabledState or W.SetEnabledState)(c, enabled) end
    if self.cog then W.SetEnabledState(self.cog, enabled) end
    if self.applyAll then W.SetEnabledState(self.applyAll, enabled); lightTools(self, self:IsMouseOver()) end
    self.label:SetAlpha(enabled and 1 or 0.4) -- the disabled alpha of every control (W.SetEnabledState)
    if self.icon then self.icon:SetAlpha(enabled and 1 or 0.4) end
end

-- "Mixed": the picked elements hold different values for this row (several chips, or Edit all)
function Row:ShowMixed(on)
    if on and not self.mixed then
        self.mixed = W.Text(self, "small", "state.warning")
        self.mixed:SetText(L.MIXED_VALUES)
        self.mixed:SetPoint("LEFT", self.label, "RIGHT", 8, 0)
    end
    if self.mixed then self.mixed:SetShown(on and true or false) end
end

-- Whether a setting is away from its default. about: a row, or an entry of page.items
function Page.IsModified(page, about)
    local m, item = about.m, about.item
    if item.type == "colors" then
        for _, key in ipairs(item.keys) do
            local d = Page.Default(page, m, item, key)
            if d ~= nil and not U.Equal(U.GetPath(m.db, Page.Path(page, key)), d) then return true end
        end
        return false
    end
    local d = Page.Default(page, m, item)
    return d ~= nil and not U.Equal(Config.GetRowValue(page, m, item), d)
end
function Row:IsModified() return Page.IsModified(self.page, self) end

function Row:Flash()
    local flash = self.flash
    flash:Show()
    ns.Anim:Tween(flash, 0.9, 1, 0, function(v)
        flash:SetAlpha(math.abs(math.sin(v * math.pi * 2)) * v)
    end, function() flash:SetAlpha(0); flash:Hide() end)
end

-- No badge at rest: a row that hands Blizzard frames over says so in its tooltip, and only after it is changed does
-- "Reload needed" appear next to its label (one click applies it).
function Row:ArmReload()
    local b = self.badge
    if not b then return end
    b:Set(L.RELOAD_NEEDED, "accent.primary")
    b:EnableMouse(true)
    b:SetScript("OnMouseUp", function() C_UI.Reload() end)
    b:SetScript("OnEnter", function(me) W.ShowTooltip(me, L.RELOAD_NEEDED, L.RELOAD_NEEDED_TIP) end)
    b:SetScript("OnLeave", function() W.HideTooltip() end)
    self.reloadArmed = true
    b:Show()
    if self.lastArrange then self:Arrange(unpack(self.lastArrange)) end
end

---------------------------------------------------------------- building
local function paintRow(row)
    W.Color(row.hl, "bg.hover", 0)
    W.Color(row.flash, "accent.primary", 0.22)
    Skin:Text(row.label, "body", "text.primary")
    if row.icon then ns.Icons:Tint(row.icon, "accent.primary") end
    if row.desc then Skin:Text(row.desc, "desc", "text.muted") end
end

-- holder: the section, or the content of a cog's popover
function Page.Row(holder, page, m, item)
    m = Config.RowOwner(m, item)
    local row = CreateFrame("Frame", nil, holder)
    for name, method in pairs(Row) do row[name] = method end
    row.item, row.page, row.m, row.holder = item, page, m, holder
    row.compact = COMPACT[item.type] and not item.fullWidth and not item.gate and true or false
    local hasDesc = item.desc ~= nil and not row.compact
    row:SetHeight(item.height or (hasDesc and ROW_H_DESC or ROW_H))
    row.hl = W.Texture(row, "BACKGROUND", 2)
    row.hl:SetAllPoints()
    -- the flash only exists while it plays: a hidden texture can never tint a row by accident
    row.flash = W.Texture(row, "BACKGROUND", 3)
    row.flash:SetAllPoints()
    row.flash:SetAlpha(0)
    row.flash:Hide()
    row.label = W.Text(row, "body", "text.primary")
    -- One line, cut with "..." at the text column (the full label is in the row's tooltip): a wrapped label ran into the
    -- control or the row below. A row with a description grows with its text, so its label may take a second line.
    row.label:SetWordWrap(hasDesc)
    if hasDesc then row.label:SetMaxLines(2) end
    row.label:SetText(text(item.label))
    if item.icon and item.type == "toggle" then row.icon = W.Icon(row, item.icon, 14, "accent.primary") end
    row.control = makeControl(row, page, m, item)
    row.controlW = row.control and row.control:GetWidth() or W.CONTROL_WIDTH
    if hasDesc then
        row.desc = W.Text(row, "desc", "text.muted")
        row.desc:SetWordWrap(true)
        row.desc:SetText(text(item.desc))
    end
    if item.reload then
        row.badge = W:Badge(row, L.RELOAD_NEEDED, "accent.primary", "reload")
        row.badge:Hide()
        if m.needsReload and m.reloadKeys and m.reloadKeys[item] then row:ArmReload() end
    end
    attachTools(row, page, m, item)
    Skin:Register(row, paintRow)
    row:EnableMouse(true)
    row:SetScript("OnEnter", rowEntered)
    row:SetScript("OnLeave", rowLeft)
    row:SetScript("OnMouseUp", rowClicked)
    row:Arrange("line", W.CONTROL_WIDTH * 2)
    return row
end

---------------------------------------------------------------- words between the rows
local Note = {}
function Note:Refresh() -- a text given as a function (a status line) is read again on every refresh
    local item, page = self.item, self.page
    if type(item.text) == "function" then self.text:SetText(item.text()) end
    self.hiddenState = item.hidden and item.hidden(self.m, page.scope and page.scope.unit) or false
end
function Note:Flash() end
-- the height follows the wrapped text at its new width: measured before the width is set, a long help line kept the
-- height of one line and ran over the rows under it
function Note:Arrange(_, width)
    if width then self.text:SetWidth(math.max(60, width - 32)) end
    self:Measure()
end
-- (as much room over the words as under them; a small heading stands close to its rows)
function Note:Measure()
    local over, under = 11, 11
    if self.isSubhead then over, under = 16, 0 end
    self.text:SetPoint("TOPLEFT", 16, -over)
    self:SetHeight(math.floor(over + self.text:GetStringHeight() + under + 0.5))
end

function Page.Note(card, page, m, item)
    local row = CreateFrame("Frame", nil, card)
    for name, method in pairs(Note) do row[name] = method end
    row.item, row.page, row.m, row.isDescription = item, page, m, true
    row.text = W.Text(row, "desc", "text.secondary")
    row.text:SetWordWrap(true)
    row.text:SetPoint("TOPLEFT", 16, -11)
    row.text:SetText(type(item.text) == "function" and item.text() or text(item.text or item.label))
    Skin:Register(row, function(self) Skin:Text(self.text, "desc", "text.secondary") end)
    return row
end
