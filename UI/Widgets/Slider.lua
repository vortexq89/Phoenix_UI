local _, ns = ...
local W, Theme, Skin = ns.Widgets, ns.Theme, ns.Skin

local function snap(v, min, max, step)
    v = math.max(min, math.min(max, v))
    if step and step > 0 then v = min + math.floor((v - min) / step + 0.5) * step end
    return ns.Util.Round(v, 4)
end

local function fmt(v, step, isPercent)
    if isPercent then return ("%d%%"):format(math.floor(v * 100 + 0.5)) end
    if step and step >= 1 then return ("%d"):format(v) end
    local text = ("%.2f"):format(v):gsub("0+$", "")
    return (text:gsub("%.$", ""))
end

-- EllesmereUI slider (specs/001 FR-003): a flat 4 px track (white 0.16), an accent fill (0.75), a square 14 px accent
-- thumb and a 40x26 value box (dark at 0.25, white 0.02 border, dim text).
function W:Slider(parent, min, max, step, isPercent)
    local E = W.EUI.slider
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(W.CONTROL_WIDTH, 26)
    s.min, s.max, s.step, s.isPercent = min, max, step, isPercent
    s.value = min

    local bar = CreateFrame("Button", nil, s)
    bar:SetPoint("LEFT", 0, 0)
    bar:SetPoint("RIGHT", -52, 0)
    bar:SetHeight(20)
    s.bar = bar
    -- design v4: a rounded 4 px track, an accent fill, and a thumb made of an accent ring round a white core that
    -- gets a soft accent glow while it is hovered or dragged
    s.trackFrame = CreateFrame("Frame", nil, bar)
    s.trackFrame:SetPoint("LEFT"); s.trackFrame:SetPoint("RIGHT"); s.trackFrame:SetHeight(6)
    s.track = W.Texture(s.trackFrame, "ARTWORK", 0)
    s.track:SetAllPoints()
    Skin:RoundFill(s.trackFrame, s.track, 3)
    Skin:SetRound(s.trackFrame, 3)
    W.Depth(s.trackFrame, "inset", 1, "ARTWORK", 1) -- a groove cut into the row
    s.fillFrame = CreateFrame("Frame", nil, bar)
    s.fillFrame:SetPoint("LEFT"); s.fillFrame:SetHeight(6)
    s.fill = W.Texture(s.fillFrame, "ARTWORK", 1)
    s.fill:SetAllPoints()
    Skin:RoundFill(s.fillFrame, s.fill, 3)
    s.glow = W.Texture(bar, "OVERLAY", 1, ns.Media.textures.CIRCLE)
    s.glow:SetSize(28, 28)
    s.glow:SetBlendMode("ADD")
    s.thumb = W.Texture(bar, "OVERLAY", 3, ns.Media.textures.CIRCLE)
    s.thumb:SetSize(18, 18)
    s.core = W.Texture(bar, "OVERLAY", 4, ns.Media.textures.DOME) -- a lit dome inside the accent ring
    s.core:SetSize(14, 14)

    local box = CreateFrame("EditBox", nil, s)
    box:SetSize(40, 26)
    box:SetPoint("RIGHT")
    box:SetAutoFocus(false)
    box:SetJustifyH("CENTER")
    box:SetTextInsets(0, 0, 0, 0) -- "150%" fits the 40 px box; with insets it scrolled to its end ("0%")
    box:SetMaxLetters(7)
    s.box = box
    box.bg = W.Texture(box, "BACKGROUND", 0)
    box.bg:SetAllPoints()
    Skin:SetRound(box, W.EUI.radius.box)
    Skin:RoundFill(box, box.bg)
    local fr, fg, fb = W.RGB(E.input)
    box.bg:SetVertexColor(fr, fg, fb, E.inputA)
    Skin:Border(box)
    W.Depth(box, "inset", 0.9) -- the value sits in a sunken well

    local function layout(self)
        local w = self.bar:GetWidth()
        local p = (self.max > self.min) and (self.value - self.min) / (self.max - self.min) or 0
        local x = math.max(0, math.min(w, w * p))
        self.fillFrame:SetWidth(math.max(4, x))
        self.thumb:ClearAllPoints(); self.thumb:SetPoint("CENTER", self.bar, "LEFT", x, 0)
        self.core:ClearAllPoints(); self.core:SetPoint("CENTER", self.bar, "LEFT", x, 0)
        self.glow:ClearAllPoints(); self.glow:SetPoint("CENTER", self.bar, "LEFT", x, 0)
        local hot = self.dragging or self.hover
        local r, g, b = Theme:Color("accent.primary")
        self.glow:SetVertexColor(r, g, b, hot and 0.35 or 0)
        self.core:SetSize(hot and 15 or 14, hot and 15 or 14)
        if not self.box:HasFocus() then
            self.box:SetText(fmt(self.value, self.step, self.isPercent)); self.box:SetCursorPosition(0) -- the start, not the tail
        end
    end

    Skin:Register(s, function(self)
        self.track:SetVertexColor(1, 1, 1, E.trackA)
        local r, g, b = Theme:Color("accent.primary")
        -- the fill glows a little brighter at its top edge
        local gr, gg, gb = Theme:Color("accent.secondary")
        self.fill:SetGradient("VERTICAL", CreateColor(r, g, b, E.fillA), CreateColor(gr, gg, gb, E.fillA))
        self.thumb:SetVertexColor(r, g, b, 1)
        self.core:SetVertexColor(1, 1, 1, 1)
        Skin:SetBorderColor(self.box, 1, 1, 1, E.inputBorderA)
        self.box:SetFont(Theme:Font("number"))
        self.box:SetTextColor(1, 1, 1, 0.92)
        -- the value box grows with General > Font scale, so "100%" is never cut (layout matrix, font x1.3)
        local fs = Theme.settings and tonumber(Theme.settings.fontScale) or 1
        local bw = math.floor(40 * math.max(1, fs) + 0.5)
        self.box:SetWidth(bw)
        self.bar:SetPoint("RIGHT", -(bw + 12), 0)
        layout(self)
    end)

    local function setFromCursor(self)
        local left, w = self.bar:GetLeft(), self.bar:GetWidth()
        if not left or w <= 0 then return end
        local x = GetCursorPosition() / self.bar:GetEffectiveScale()
        local v = snap(self.min + (x - left) / w * (self.max - self.min), self.min, self.max, self.step)
        if v ~= self.value then
            self.value = v
            layout(self)
            if self.onChange then self.onChange(self, v) end
        end
    end
    s.Relayout = layout

    bar:SetScript("OnMouseDown", function()
        if s.disabled then return end
        s.dragging = true
        setFromCursor(s)
        -- follows the cursor on a C_Timer ticker while the button is held (no OnUpdate)
        if s.dragTicker then s.dragTicker:Cancel() end
        s.dragTicker = C_Timer.NewTicker(0.016, function() setFromCursor(s) end)
    end)
    bar:SetScript("OnMouseUp", function()
        s.dragging = false
        if s.dragTicker then s.dragTicker:Cancel(); s.dragTicker = nil end
        if s.onCommit then s.onCommit(s, s.value) end
    end)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", function(_, delta)
        if s.disabled then return end
        local v = snap(s.value + delta * (s.step or (s.max - s.min) / 20), s.min, s.max, s.step)
        if v ~= s.value then s.value = v; layout(s); if s.onChange then s.onChange(s, v) end end
    end)
    bar:SetScript("OnSizeChanged", function() layout(s) end)
    bar:SetScript("OnEnter", function() s.hover = true; layout(s) end)
    bar:SetScript("OnLeave", function() s.hover = false; layout(s) end)

    box:SetScript("OnEnterPressed", function(self)
        local text = self:GetText():gsub("%%", "")
        local n = tonumber(text)
        if n then
            if s.isPercent then n = n / 100 end
            s.value = snap(n, s.min, s.max, s.step)
            if s.onChange then s.onChange(s, s.value) end
        end
        self:ClearFocus()
        layout(s)
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); layout(s) end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnEditFocusLost", function() layout(s) end)

    function s:SetValue(v) self.value = snap(tonumber(v) or self.min, self.min, self.max, self.step); layout(self) end
    function s:GetValue() return self.value end
    s.SetEnabledState = W.SetEnabledState
    return s
end
