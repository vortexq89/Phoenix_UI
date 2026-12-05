local _, ns = ...
local W, Skin, Media = ns.Widgets, ns.Skin, ns.Media

--[[ Chips: a wrapping row of pill buttons. Used for element switchers (Bar 1 … Pet, Player … Arena), preview
    states, filters and module pickers.
    W:Chips(parent, items, multi) with items { {value=, label=, icon=?, tip=?}, ... }
      single: value is the picked key; Shift-click adds or removes a chip in :GetExtra() (the "also edit" set)
      multi:  value is a set { [value] = true }
    :SetWidth(w) re-wraps; the height follows the rows (:GetHeight()). onChange(self, value, shift). ]]
local H, GAP, PADX, R = 26, 6, 12, 10
local LABEL_SIZE = 13

--[[ design v2: a chip is a smooth rounded segment drawn with the crisp corner pieces (Skin:RoundFill and a rounded
    1 px border), not the stretched pill texture whose soft edge turned into jagged pixels at small UI scales. Idle:
    a faint glass fill; hover: brighter; picked: an accent-tinted fill with an accent border and white text;
    Shift-picked ("also edit"): the secondary accent border. ]]
--[[ design v4 (owner): the element switcher (Player, Target, Focus …) is a segmented console - the chips sit as
    keys in one recessed tray; the picked key lights up: an accent gradient lit from below, a bright accent rim, a
    soft accent glow under it and a light bar along its base. Idle keys are calm text with a hairline between them,
    hover lifts them. Shift-picked ("also edit") keys carry the secondary accent rim and bar. ]]
local SEG_H = 30
local function keyColor(on, extra)
    if extra and not on then return ns.Theme:Color("accent.secondary") end
    return ns.Theme:Color("accent.primary")
end

local function brighter(r, g, b) return math.min(1, r * 1.25), math.min(1, g * 1.25), math.min(1, b * 1.25) end

local function paintKey(c, on, extra)
    local hover = c.hover and not c.owner.disabled
    local lit = on or extra
    local r, g, b = keyColor(on, extra)
    if lit then
        local top, base = on and 0.42 or 0.18, on and 0.16 or 0.06
        c.fill:SetVertexColor(1, 1, 1, 1)
        c.fill:SetGradient("VERTICAL", CreateColor(r, g, b, top), CreateColor(r * 0.5, g * 0.5, b * 0.5, base))
        Skin:SetBorderColor(c, r, g, b, on and 1 or 0.75)
        c.keyBar:SetVertexColor(brighter(r, g, b))
    else
        local a = hover and 0.07 or 0
        c.fill:SetGradient("VERTICAL", CreateColor(1, 1, 1, a), CreateColor(1, 1, 1, a * 1.5))
        Skin:SetBorderColor(c, 1, 1, 1, hover and 0.16 or 0)
    end
    c.keyBar:SetShown(lit)
    c.keyGlow:SetShown(on)
    c.keyGlow:SetVertexColor(r, g, b, hover and 0.55 or 0.42)
    local prevLit = c.prev and (c.prev.lit or c.prev.hover)
    if c.sep then c.sep:SetShown(not (lit or hover or prevLit)) end
    c.lit = lit
    Skin:Text(c.label, "body", "text.primary", 14)
    c.label:SetShadowOffset(0, -1)
    c.label:SetShadowColor(0, 0, 0, lit and 0.8 or 0.4)
    local alpha = 0.62
    if on then alpha = 1 elseif hover or extra then alpha = 0.92 end
    c.label:SetTextColor(1, 1, 1, alpha)
    if c.icon then ns.Icons:Tint(c.icon, on and "text.primary" or "text.muted") end
end

local function paintChip(c, on, extra)
    if c.owner.segmented then return paintKey(c, on, extra) end
    local hover = c.hover and not c.owner.disabled
    local ar, ag, ab = ns.Theme:Color("accent.primary")
    if on then
        c.fill:SetVertexColor(ar, ag, ab, hover and 0.30 or 0.22)
        Skin:SetBorderColor(c, ar, ag, ab, 0.95)
    elseif extra then
        local sr, sg, sb = ns.Theme:Color("accent.secondary")
        c.fill:SetVertexColor(sr, sg, sb, 0.12)
        Skin:SetBorderColor(c, sr, sg, sb, 0.8)
    else
        c.fill:SetVertexColor(1, 1, 1, hover and 0.09 or 0.045)
        Skin:SetBorderColor(c, 1, 1, 1, hover and 0.22 or 0.11)
    end
    Skin:Text(c.label, "body", "text.primary", LABEL_SIZE)
    c.label:SetShadowOffset(0, 0)
    c.label:SetTextColor(1, 1, 1, on and 1 or ((hover or extra) and 0.92 or 0.70))
    if c.icon then ns.Icons:Tint(c.icon, on and "accent.primary" or "text.muted") end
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
        s.tray.fill:SetAllPoints()
        Skin:SetRound(s.tray, R + 3)
        Skin:RoundFill(s.tray, s.tray.fill, R + 3)
        Skin:Border(s.tray, "border.subtle")
        W.Depth(s.tray, "inset", 1)
        Skin:Register(s.tray, function()
            local tr = ns.Theme:Color("bg.sunken")
            s.tray.fill:SetVertexColor(tr, tr * 0.95, tr * 0.9, 0.92)
            Skin:SetBorderColor(s.tray, 1, 1, 1, 0.06)
        end)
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
            c.keyGlow = W.Texture(c, "BACKGROUND", -1, Media.textures.SOFT_GLOW)
            c.keyGlow:SetPoint("TOPLEFT", -10, 4)
            c.keyGlow:SetPoint("BOTTOMRIGHT", 10, -10)
            c.keyGlow:SetBlendMode("ADD")
            c.keyBar = W.Texture(c, "OVERLAY", 3, Media.textures.WHITE)
            c.keyBar:SetHeight(2)
            c.keyBar:SetPoint("BOTTOMLEFT", R, 2)
            c.keyBar:SetPoint("BOTTOMRIGHT", -R, 2)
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

    -- Lays the chips out in rows. When they would wrap, the chips first tighten (less padding and gap) so a
    -- row of elements (Bar 1 … Item bar) stays one line on narrow pages; only what still does not fit wraps.
    local TIGHT = 10 -- px saved per chip in tight mode
    function s:Arrange()
        local width = self:GetWidth()
        if not width or width < 40 then width = 10000 end
        local total, n = 0, 0
        for _, c in ipairs(self.chips) do
            if c:IsShown() then total, n = total + (c.fullWidth or c:GetWidth()), n + 1 end
        end
        local tight = n > 1 and total + chipGap * (n - 1) > width
        local gap = tight and (self.segmented and 2 or 4) or chipGap
        local inset = self.segmented and 3 or 0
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
                c.icon = c.icon or W.Icon(c, item.icon, 11)
                ns.Icons:Apply(c.icon, item.icon, 11)
                c.icon:ClearAllPoints()
                c.icon:SetPoint("LEFT", PADX - 2, 0)
                c.icon:Show()
                c.label:SetPoint("CENTER", 7, 0)
            else
                if c.icon then c.icon:Hide(); c.icon = nil end
                c.label:SetPoint("CENTER", 0, 0)
            end
            c.fullWidth = math.floor(c.label:GetUnboundedStringWidth() + PADX * 2 + (item.icon and 14 or 0) + 0.5)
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
    dimmed = fn(key), tip = fn(key), onReorder = fn(keys), onRightClick = fn(key)|nil }.
    :Layout() redraws from spec.order(); :SetValue() does the same (settings rows call it on reset). ]]
local CHIP_H, CHIP_GAP = 26, 6
function W:OrderChips(parent, spec)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(2 * CHIP_H + CHIP_GAP)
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
        c.text:SetText(spec.label(key))
        c:SetWidth(c.text:GetUnboundedStringWidth() + (c.icon and 38 or 20))
        c:RegisterForDrag("LeftButton")
        c:RegisterForClicks("RightButtonUp")
        c.key = key
        Skin:Register(c, function(self) Skin:Panel(self, "sunken", { border = "border.default", round = R }) end)
        c:SetScript("OnEnter", function(self) W.ShowTooltip(self, spec.label(key), spec.tip and spec.tip(key)) end)
        c:SetScript("OnLeave", W.HideTooltip)
        c:SetScript("OnDragStart", function(self) holder:BeginDrag(self) end)
        c:SetScript("OnDragStop", function() holder:EndDrag() end)
        c:SetScript("OnClick", function() if spec.onRightClick then spec.onRightClick(key); holder:Layout() end end)
        holder.chips[key] = c
        return c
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
            if x > 0 and x + c:GetWidth() > width then x, y = 0, y - (CHIP_H + CHIP_GAP) end
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", x, y)
            c:SetAlpha(spec.dimmed and spec.dimmed(key) and 0.45 or 1)
            c:Show()
            self.slots[i] = { key = key, x = x, y = y, w = c:GetWidth() }
            x = x + c:GetWidth() + CHIP_GAP
        end
        for key, c in pairs(self.chips) do
            local listed = false
            for _, k in ipairs(order) do if k == key then listed = true end end
            if not listed then c:Hide() end
        end
        self:SetHeight(-y + CHIP_H)
    end

    function holder:SetValue() self:Layout() end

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
        -- the drop marker follows the cursor on a C_Timer ticker (no OnUpdate, specs/001 T015)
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
