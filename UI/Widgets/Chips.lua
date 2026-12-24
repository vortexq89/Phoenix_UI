local _, ns = ...
local W, Skin, Media = ns.Widgets, ns.Skin, ns.Media

--[[ Chips: a wrapping row of pill buttons. Used for element switchers (Bar 1 … Pet, Player … Arena), preview
    states, filters and module pickers.
    W:Chips(parent, items, multi) with items { {value=, label=, icon=?, tip=?}, ... }
      single: value is the picked key; Shift-click adds or removes a chip in :GetExtra() (the "also edit" set)
      multi:  value is a set { [value] = true }
    :SetWidth(w) re-wraps; the height follows the rows (:GetHeight()). onChange(self, value, shift). ]]
local H, GAP, PADX, R = 26, 6, 12, 7
local LABEL_SIZE = 13
local ICON, ICON_GAP = 12, 7

--[[ A chip is a rounded key (Skin:RoundFill and a rounded 1 px border). Idle: a faint fill; hover: brighter; picked: the
    accent as a tint with an accent border and white text; Shift-picked ("also edit"): the second accent, fainter.
    The element switcher (Player, Target, Focus …) is segmented: its keys sit in one field and only the picked one is
    drawn, with a hairline between two idle ones. ]]
local SEG_H = 28

local function paintChip(c, on, extra)
    local hover, seg = c.hover and not c.owner.disabled, c.owner.segmented
    local state = on and "on" or (extra and "extra" or nil)
    W.PaintPick(c, c.fill, state, hover, seg)
    c.lit = state ~= nil
    if c.sep then c.sep:SetShown(not (c.lit or hover or c.prev.lit or c.prev.hover)) end
    Skin:Text(c.label, "body", "text.primary", seg and 14 or LABEL_SIZE)
    c.label:SetTextColor(1, 1, 1, on and 1 or ((hover or extra) and 0.92 or 0.68))
    if c.icon then ns.Icons:Tint(c.icon, on and "accent.primary" or "text.secondary") end
end

function W:Chips(parent, items, multi, opts)
    local s = CreateFrame("Frame", nil, parent)
    s.segmented = opts and opts.segmented
    local chipH = s.segmented and SEG_H or H
    local chipGap = s.segmented and 2 or GAP
    s:SetSize(10, chipH)
    s.multi, s.chips, s.extra = multi, {}, {}
    if s.segmented then
        -- the console tray the keys sit in
        s.tray = CreateFrame("Frame", nil, s)
        s.tray:SetFrameLevel(math.max(0, s:GetFrameLevel() - 1))
        s.tray.fill = W.Texture(s.tray, "BACKGROUND", 0)
        W.Field(s.tray, s.tray.fill, R + 2)
        Skin:Register(s.tray, function(self) self:PaintField(false) end)
    end
    s.value = multi and {} or nil

    function s:Paint()
        for _, c in ipairs(self.chips) do
            if c:IsShown() then
                local on
                if self.multi then on = self.value[c.value] == true else on = self.value == c.value end
                paintChip(c, on, not self.multi and self.extra[c.value])
            end
        end
    end

    -- "applied" flash: a pulse on the chips whose element just received an edit (multi-select, Edit all, copy)
    function s:Flash(values)
        local set = {}
        for _, v in ipairs(values or {}) do set[v] = true end
        for _, c in ipairs(self.chips) do
            if c:IsShown() and set[c.value] then
                if not c.glow then
                    c.glowFrame = CreateFrame("Frame", nil, c)
                    c.glowFrame:SetAllPoints()
                    c.glow = W.Texture(c.glowFrame, "ARTWORK", 3)
                    Skin:RoundFill(c.glowFrame, c.glow, R)
                    c.glow:SetAlpha(0)
                end
                W.Color(c.glow, "accent.primary", 1)
                ns.Anim:Tween(c.glow, 0.8, 1, 0, function(v) c.glow:SetAlpha(0.55 * v) end)
            end
        end
        self.lastFlash = values
    end

    local function chip(i)
        local c = s.chips[i]
        if c then return c end
        c = CreateFrame("Button", nil, s)
        c.owner = s
        c:SetHeight(chipH)
        c.fill = W.Texture(c, "BACKGROUND", 2)
        Skin:RoundFill(c, c.fill, R)
        Skin:SetRound(c, R)
        Skin:Border(c, "border.subtle")
        c.label = W.Text(c, "body", "text.primary", "CENTER")
        c.label:SetWordWrap(false)
        if s.segmented then
            if i > 1 then
                c.sep = W.Texture(c, "BACKGROUND", 0, Media.textures.WHITE)
                c.sep:SetSize(1, 14)
                c.sep:SetPoint("RIGHT", c, "LEFT", -1, 0)
                c.sep:SetVertexColor(1, 1, 1, 0.10)
                c.prev = s.chips[i - 1]
            end
        end
        c:SetScript("OnEnter", function(self)
            self.hover = true
            s:Paint()
            if self.tip then W.ShowTooltip(self, self.label:GetText(), self.tip) end
        end)
        c:SetScript("OnLeave", function(self) self.hover = false; s:Paint(); W.HideTooltip() end)
        c:SetScript("OnClick", function(self)
            if s.disabled then return end
            PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
            local shift = IsShiftKeyDown()
            if s.multi then
                s.value[self.value] = not s.value[self.value] or nil
            elseif shift and self.value ~= s.value then
                s.extra[self.value] = not s.extra[self.value] or nil
            else
                s.value = self.value
                s.extra[self.value] = nil
            end
            s:Paint()
            if s.onChange then s.onChange(s, s.value, shift and not s.multi) end
        end)
        Skin:Register(c, function() s:Paint() end)
        s.chips[i] = c
        return c
    end

    -- Lays the chips out in rows. A row that is a little too long tightens (less padding and gap) to stay one line on
    -- narrow pages (Bar 1 … Item bar); a longer one wraps at its full padding. room: the width it is about to get.
    local TIGHT = 10 -- px saved per chip in tight mode
    function s:Arrange(room)
        local width = room or self:GetWidth()
        if not width or width < 40 then width = 10000 end
        local total, n = 0, 0
        for _, c in ipairs(self.chips) do
            if c:IsShown() then total, n = total + (c.fullWidth or c:GetWidth()), n + 1 end
        end
        local tight = n > 1 and total + chipGap * (n - 1) > width and total + 4 * (n - 1) - TIGHT * n <= width
        local gap = tight and (self.segmented and 2 or 4) or chipGap
        local inset = self.segmented and 2 or 0
        self.tight = tight
        local x, y, rowW = inset, inset, 0
        for _, c in ipairs(self.chips) do
            if c:IsShown() then
                c.fullWidth = c.fullWidth or c:GetWidth()
                local w = tight and c.fullWidth - TIGHT or c.fullWidth
                c:SetWidth(w)
                if x > inset and x + w > width - inset then
                    x, y = inset, y + chipH + gap
                end
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", x, -y)
                x = x + w + gap
                rowW = math.max(rowW, x - gap)
            end
        end
        self.naturalWidth = rowW + inset
        self:SetHeight(y + chipH + inset)
        if self.tray then
            self.tray:ClearAllPoints()
            self.tray:SetPoint("TOPLEFT")
            self.tray:SetSize(math.max(1, rowW + inset), y + chipH + inset)
        end
    end

    function s:SetItems(list)
        for _, c in ipairs(self.chips) do c:Hide() end
        for i, item in ipairs(list) do
            local c = chip(i)
            c.value, c.tip = item.value, item.tip
            Skin:Text(c.label, "body", "text.primary", LABEL_SIZE) -- measured in the size it is drawn in
            c.label:SetText(item.label or tostring(item.value))
            if item.icon then
                c.icon = c.icon or W.Icon(c, item.icon, ICON)
                ns.Icons:Apply(c.icon, item.icon, ICON)
                c.icon:ClearAllPoints()
                c.icon:SetPoint("RIGHT", c.label, "LEFT", -ICON_GAP, 0) -- beside its word, however tight the row is
                c.icon:Show()
                c.label:SetPoint("CENTER", (ICON + ICON_GAP) / 2 - 1, 0)
            else
                if c.icon then c.icon:Hide(); c.icon = nil end
                c.label:SetPoint("CENTER", 0, 0)
            end
            c.fullWidth = math.floor(c.label:GetUnboundedStringWidth() + PADX * 2 + (item.icon and ICON + ICON_GAP - 2 or 0) + 0.5)
            c:SetWidth(c.fullWidth)
            c:Show()
        end
        self:Arrange()
        self:Paint()
    end

    function s:SetValue(v)
        if self.multi then self.value = type(v) == "table" and v or {} else self.value = v; wipe(self.extra) end
        self:Paint()
    end
    function s:GetValue() return self.value end
    -- single mode: the chips Shift-clicked besides the picked one
    function s:GetExtra() return self.extra end
    function s:ClearExtra() wipe(self.extra); self:Paint() end
    s.SetEnabledState = W.SetEnabledState
    s:SetScript("OnSizeChanged", function(self) self:Arrange() end)
    s:SetItems(items or {})
    return s
end

--[[ W:OrderChips(parent, spec): drag-to-reorder chips (Data Texts segments, bag categories). Drag a chip and drop
    it where the accent marker shows. spec = { order = fn() -> keys, label = fn(key), icon = fn(key)|nil,
    dimmed = fn(key), tip = fn(key), onReorder = fn(keys), onRightClick = fn(key, chip)|nil,
    add = { label, onClick }|nil (a last chip that makes another one) }.
    :Layout() redraws from spec.order(); :SetValue() does the same (settings rows call it on reset). ]]
local CHIP_H, CHIP_GAP = 26, 6
function W:OrderChips(parent, spec)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(2 * CHIP_H + CHIP_GAP)
    holder.natural = true -- as high as its lines (the settings row grows with it)
    holder.chips = {}
    holder.marker = W.Texture(holder, "OVERLAY", 2, Media.textures.WHITE)
    holder.marker:SetSize(2, CHIP_H)
    holder.marker:Hide()
    Skin:Register(holder.marker, function(t) W.Color(t, "accent.primary") end)

    local function chip(key)
        local c = holder.chips[key]
        if c then return c end
        c = CreateFrame("Button", nil, holder)
        c:SetHeight(CHIP_H)
        local icon = spec.icon and spec.icon(key)
        if icon then
            c.icon = W.Icon(c, icon, 13, "accent.primary")
            c.icon:SetPoint("LEFT", 8, 0)
        end
        c.text = W.Text(c, "small", "text.primary", "LEFT")
        c.text:SetPoint("LEFT", c.icon or c, c.icon and "RIGHT" or "LEFT", c.icon and 6 or 10, 0)
        c:RegisterForDrag("LeftButton")
        c:RegisterForClicks("RightButtonUp")
        c.key = key
        Skin:Register(c, function(self) Skin:Panel(self, "sunken", { border = "border.strong", round = R }) end)
        c:SetScript("OnEnter", function(self) W.ShowTooltip(self, spec.label(key), spec.tip and spec.tip(key)) end)
        c:SetScript("OnLeave", W.HideTooltip)
        c:SetScript("OnDragStart", function(self) holder:BeginDrag(self) end)
        c:SetScript("OnDragStop", function() holder:EndDrag() end)
        c:SetScript("OnClick", function() if spec.onRightClick then spec.onRightClick(key, c); holder:Layout() end end)
        holder.chips[key] = c
        return c
    end
    local function put(c, label, x, y, width)
        c.text:SetText(label) -- (a name may have changed)
        c:SetWidth(c.text:GetUnboundedStringWidth() + (c.icon and 38 or 20))
        if x > 0 and x + c:GetWidth() > width then x, y = 0, y - (CHIP_H + CHIP_GAP) end
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", x, y)
        c:Show()
        return x, y
    end
    if spec.add then
        local b = CreateFrame("Button", nil, holder)
        b:SetHeight(CHIP_H)
        b.icon = W.Icon(b, "add", 12, "accent.primary")
        b.icon:SetPoint("LEFT", 8, 0)
        b.text = W.Text(b, "small", "text.secondary", "LEFT")
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
        b:SetScript("OnClick", spec.add.onClick)
        local function paint(self)
            Skin:Panel(self, "raised", { border = self.over and "accent.primary" or "border.subtle", round = R })
            Skin:Text(self.text, "small", self.over and "text.primary" or "text.secondary")
        end
        Skin:Register(b, paint)
        b:SetScript("OnEnter", function(self) self.over = true; paint(self) end)
        b:SetScript("OnLeave", function(self) self.over = false; paint(self) end)
        holder.add = b
    end

    -- Lays the chips out left to right, wrapping; keeps the slot rectangles for the drop test.
    function holder:Layout()
        local width = self:GetWidth()
        if not width or width <= 0 then width = W.CONTROL_WIDTH * 2 end
        local x, y = 0, 0
        self.slots = {}
        local order = spec.order()
        for i, key in ipairs(order) do
            local c = chip(key)
            x, y = put(c, spec.label(key), x, y, width)
            c:SetAlpha(spec.dimmed and spec.dimmed(key) and 0.45 or 1)
            self.slots[i] = { key = key, x = x, y = y, w = c:GetWidth() }
            x = x + c:GetWidth() + CHIP_GAP
        end
        for key, c in pairs(self.chips) do
            local listed = false
            for _, k in ipairs(order) do if k == key then listed = true end end
            if not listed then c:Hide() end
        end
        if self.add then _, y = put(self.add, spec.add.label, x, y, width) end
        self:SetHeight(-y + CHIP_H)
    end

    function holder:SetValue() self:Layout() end
    function holder:Arrange(width) self:SetWidth(width); self:Layout() end

    -- Index the dragged chip would take for the cursor position, from the slot rectangles.
    local function dropIndex()
        local cx, cy = GetCursorPosition()
        local scale = holder:GetEffectiveScale()
        local left, top = holder:GetLeft(), holder:GetTop()
        if not (left and top) then return nil end
        cx, cy = cx / scale - left, cy / scale - top
        local best, bestDist = #holder.slots + 1, math.huge
        for i, sl in ipairs(holder.slots) do
            local mid = sl.y - CHIP_H / 2
            if math.abs(cy - mid) <= CHIP_H then
                local d = math.abs(cx - sl.x)
                if d < bestDist then best, bestDist = i, d end
                local dEnd = math.abs(cx - (sl.x + sl.w))
                if dEnd < bestDist then best, bestDist = i + 1, dEnd end
            end
        end
        return best
    end
    holder.DropIndex = dropIndex

    function holder:BeginDrag(c)
        self.dragging = c
        c:SetAlpha(0.6)
        -- the drop marker follows the cursor on a C_Timer ticker (no OnUpdate)
        if self.dragTicker then self.dragTicker:Cancel() end
        self.dragTicker = C_Timer.NewTicker(0.02, function()
            local i = dropIndex()
            local sl = i and (self.slots[i] or self.slots[#self.slots])
            if not sl then self.marker:Hide(); return end
            local x = self.slots[i] and sl.x - CHIP_GAP / 2 - 1 or sl.x + sl.w + CHIP_GAP / 2 - 1
            self.marker:ClearAllPoints()
            self.marker:SetPoint("TOPLEFT", x, sl.y)
            self.marker:Show()
        end)
    end

    -- Moves key from its index to target (an insertion index before the move) and saves the list.
    function holder:Move(key, target)
        local order = spec.order()
        local from
        for i, k in ipairs(order) do if k == key then from = i end end
        if target and from and target ~= from and target ~= from + 1 then
            table.remove(order, from)
            if target > from then target = target - 1 end
            table.insert(order, target, key)
            spec.onReorder(order)
        end
        self:Layout()
    end

    function holder:EndDrag()
        local c = self.dragging
        if self.dragTicker then self.dragTicker:Cancel(); self.dragTicker = nil end
        self.marker:Hide()
        self.dragging = nil
        if c then self:Move(c.key, dropIndex()) end
    end

    holder:SetScript("OnSizeChanged", function(self) self:Layout() end)
    holder:Layout()
    return holder
end
