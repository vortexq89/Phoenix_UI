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

-- Slider: a slim pill track, the accent up to a white knob with a soft shadow (an accent halo while it is hovered or
-- dragged), and the value in a field that can be typed into.
function W:Slider(parent, min, max, step, isPercent)
    local E = W.Metrics.slider
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(W.CONTROL_WIDTH, 26)
    s.min, s.max, s.step, s.isPercent = min, max, step, isPercent
    s.value = min

    local bar = CreateFrame("Button", nil, s)
    bar:SetPoint("LEFT", 0, 0)
    bar:SetPoint("RIGHT", -58, 0)
    bar:SetHeight(20)
    s.bar = bar
    s.trackFrame = CreateFrame("Frame", nil, bar)
    s.trackFrame:SetPoint("LEFT"); s.trackFrame:SetPoint("RIGHT")
    s.track = W.Texture(s.trackFrame, "ARTWORK", 0)
    s.fillFrame = CreateFrame("Frame", nil, bar)
    s.fillFrame:SetPoint("LEFT")
    s.fillFrame:SetFrameLevel(s.trackFrame:GetFrameLevel() + 1)
    s.fill = W.Texture(s.fillFrame, "ARTWORK", 1)
    -- the knob has a frame of its own over both: as textures of the bar it was drawn under them
    s.knob = CreateFrame("Frame", nil, bar)
    s.knob:SetSize(E.knob, E.knob)
    s.knob:SetFrameLevel(s.trackFrame:GetFrameLevel() + 2)
    s.glow = W.Texture(s.knob, "BACKGROUND", 0)
    s.glow:SetPoint("CENTER")
    s.shade = W.Texture(s.knob, "BACKGROUND", 1, ns.Media.textures.SOFT_GLOW)
    s.shade:SetPoint("CENTER", 0, -1)
    s.shade:SetSize(E.knob * 1.7, E.knob * 1.7)
    s.shade:SetVertexColor(0, 0, 0, 0.6)
    s.thumb = W.Texture(s.knob, "ARTWORK", 3)
    s.thumb:SetPoint("CENTER")

    local box = CreateFrame("EditBox", nil, s)
    box:SetSize(46, 26)
    box:SetPoint("RIGHT")
    box:SetAutoFocus(false)
    box:SetJustifyH("CENTER")
    box:SetTextInsets(0, 0, 0, 0) -- "150%" fits the 46 px box; with insets it scrolled to its end ("0%")
    box:SetMaxLetters(7)
    s.box = box
    box.bg = W.Texture(box, "BACKGROUND", 0)
    W.Field(box, box.bg)

    local function layout(self)
        local w = self.bar:GetWidth()
        local p = (self.max > self.min) and (self.value - self.min) / (self.max - self.min) or 0
        local x = math.max(0, math.min(w, w * p))
        self.knob:ClearAllPoints()
        -- the knob stays inside the track's ends, and on whole pixels; the fill ends under its near edge, so a disabled
        -- (see-through) knob does not show it
        local half = self.knob:GetWidth() / 2
        local at = Skin.Snap(self.bar, math.max(half, math.min(w - half, x)))
        self.knob:SetPoint("CENTER", self.bar, "LEFT", at, 0)
        self.fillFrame:SetWidth(math.max(E.track, at - half + 2))
        self.fillFrame:SetShown(at - half >= E.track)
        local hot = self.dragging or self.hover
        local r, g, b = Theme:Color("accent.primary")
        self.glow:SetVertexColor(r, g, b, hot and 0.30 or 0)
        self.box:PaintField(self.boxHover or self.box:HasFocus())
        if not self.box:HasFocus() then
            self.box:SetText(fmt(self.value, self.step, self.isPercent)); self.box:SetCursorPosition(0) -- the start, not the tail
        end
    end

    Skin:Register(s, function(self)
        Skin:PixelSize(self.trackFrame, nil, E.track)
        Skin:PixelSize(self.fillFrame, nil, E.track)
        Skin:PixelSize(self.knob, E.knob, E.knob)
        Skin:RoundFill(self.trackFrame, self.track, Skin.PILL)
        Skin:RoundFill(self.fillFrame, self.fill, Skin.PILL)
        Skin:Disc(self.thumb, self.knob:GetHeight())
        Skin:Disc(self.glow, E.halo)
        self.track:SetVertexColor(1, 1, 1, E.trackA)
        local r, g, b = Theme:Color("accent.primary")
        self.fill:SetVertexColor(r, g, b, 1)
        self.thumb:SetVertexColor(1, 1, 1, 1)
        self.box:SetFont(Theme:Font("number"))
        self.box:SetTextColor(1, 1, 1, 0.92)
        -- the value box grows with General > Font scale, so "100%" is never cut (layout matrix, font x1.3)
        local fs = Theme.settings and tonumber(Theme.settings.fontScale) or 1
        local bw = math.floor(46 * math.max(1, fs) + 0.5)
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
    box:SetScript("OnEnter", function() s.boxHover = true; layout(s) end)
    box:SetScript("OnLeave", function() s.boxHover = false; layout(s) end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText(); self:PaintField(true) end)
    box:SetScript("OnEditFocusLost", function() layout(s) end)

    function s:SetValue(v) self.value = snap(tonumber(v) or self.min, self.min, self.max, self.step); layout(self) end
    function s:GetValue() return self.value end
    s.SetEnabledState = W.SetEnabledState
    return s
end
