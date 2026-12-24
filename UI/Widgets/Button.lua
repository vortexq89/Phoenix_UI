local _, ns = ...
local W, Skin, Icons = ns.Widgets, ns.Skin, ns.Icons

local function tintIcon(b, token, alpha)
    if not b.icon then return end
    Icons:SetState(b.icon, nil)
    Icons:Tint(b.icon, token, alpha)
end

-- The fill of a standing button, one step above its card; it eases to its hover strength over 0.12 s (jumps with
-- Reduce motion).
local function paintKey(b, hover)
    local fr, fg, fb = W.RGB(W.Metrics.button.bg)
    local from, to = b.lit or 1, hover and 1.35 or 1
    b.lit = to
    local function lit(k) b.fill:SetVertexColor(math.min(1, fr * k), math.min(1, fg * k), math.min(1, fb * k), 1) end
    if from ~= to and ns.Anim and not ns.Anim:ReduceMotion() then
        ns.Anim:Tween(b.fill, 0.12, from, to, lit)
    else
        lit(to)
    end
end

local PAINT = {}
function PAINT.primary(b, hover)
    local r, g, bl = ns.Theme:Color("accent.primary")
    local lift = hover and 0.16 or 0.04
    b.fill:SetGradient("VERTICAL", CreateColor(r * 0.90, g * 0.90, bl * 0.90, 1),
        CreateColor(r + (1 - r) * lift, g + (1 - g) * lift, bl + (1 - bl) * lift, 1))
    Skin:SetBorderColor(b, r, g, bl, 1)
    Skin:Text(b.label, "number", "bg.base", 15)
    b.label:SetShadowColor(0, 0, 0, 0) -- dark text on the accent: a shadow only smears it
    tintIcon(b, "bg.base")
end
function PAINT.ghost(b, hover)
    b.fill:SetVertexColor(1, 1, 1, hover and 0.07 or 0)
    Skin:SetBorderColor(b, 0, 0, 0, 0)
    Skin:Text(b.label, "body", "text.primary", 15)
    b.label:SetTextColor(1, 1, 1, hover and 1 or 0.66)
    tintIcon(b, "text.primary", hover and 1 or 0.6)
end
function PAINT.secondary(b, hover)
    local E = W.Metrics.button
    paintKey(b, hover)
    Skin:SetBorderColor(b, 1, 1, 1, hover and E.borderHoverA or E.borderA)
    Skin:Text(b.label, "body", "text.primary", 15)
    b.label:SetTextColor(1, 1, 1, hover and 1 or E.textA)
    tintIcon(b, "text.primary", hover and 1 or 0.7)
end
function PAINT.danger(b, hover)
    local r, g, bl = ns.Theme:Color("state.danger")
    paintKey(b, hover)
    Skin:SetBorderColor(b, r, g, bl, hover and 0.9 or 0.5)
    Skin:Text(b.label, "body", "state.danger", 15)
    b.label:SetTextColor(r + (1 - r) * 0.35, g + (1 - g) * 0.35, bl + (1 - bl) * 0.35, 1) -- lighter than the token: 4.5:1 on a key
    tintIcon(b, "state.danger")
end

-- A tab of a window: quiet words, a soft key under the pointer; the open one is lit and stands on an accent line.
function PAINT.tab(b, hover)
    b.fill:SetVertexColor(1, 1, 1, b.on and 0.09 or hover and 0.05 or 0)
    Skin:SetBorderColor(b, 0, 0, 0, 0)
    Skin:Text(b.label, "body", "text.primary", 14)
    b.label:SetTextColor(1, 1, 1, (b.on or hover) and 1 or 0.6)
    if b.line then
        b.line:SetShown(b.on == true)
        W.Color(b.line, "accent.primary")
    end
end

-- Buttons. variant: "secondary" (one step above its card, white text), "primary" (the accent, dark text), "ghost" (text
-- only until it is hovered), "danger" (red text and border).
function W:Button(parent, text, variant, icon, width)
    variant = variant or "secondary"
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 120, 28)
    b.variant = variant
    b.fill = W.Texture(b, "BACKGROUND", 1)
    b.fill:SetAllPoints()
    b.label = W.Text(b, "body", "text.primary", "CENTER")
    if icon then
        -- the icon and the words sit in the middle together, however wide the button is
        b.icon = W.Icon(b, icon, 14)
        b.label:SetPoint("CENTER", 11, 0)
        b.icon:SetPoint("RIGHT", b.label, "LEFT", -7, 0)
    else
        b.label:SetPoint("LEFT", 8, 0); b.label:SetPoint("RIGHT", -8, 0)
    end
    b.label:SetText(text or "")
    -- as wide as asked, and never narrower than its words (German needed more room than the English width)
    if text then b:SetWidth(math.max(width or 72, math.ceil(b.label:GetStringWidth()) + (icon and 42 or 20))) end

    local function paint(self, hover)
        PAINT[self.variant](self, hover)
    end
    local function idle(self) paint(self, false) end
    Skin:SetRound(b, W.Metrics.radius.control)
    Skin:RoundFill(b, b.fill)
    Skin:Border(b, "border.strong")
    if variant == "secondary" or variant == "danger" then W.Depth(b, 1) end
    Skin:Register(b, idle)
    b:SetScript("OnEnter", function(self) if not self.disabled then paint(self, true) end end)
    b:SetScript("OnLeave", idle)
    b:SetScript("OnMouseDown", function(self)
        if not self.disabled and not self.pressed then
            self.pressed = true; self.label:AdjustPointsOffset(0, -1)
            if self.depthShade then W.Depth(self, -0.6) end -- pressed: the light falls the other way
        end
    end)
    b:SetScript("OnMouseUp", function(self)
        if self.pressed then
            self.pressed = false; self.label:AdjustPointsOffset(0, 1)
            if self.depthShade then W.Depth(self, 1) end
        end
    end)
    b:SetScript("OnClick", function(self, ...)
        if self.disabled then return end
        PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
        if self.onClick then self.onClick(self, ...) end
    end)
    b.SetEnabledState = W.SetEnabledState
    function b:SetText(t) self.label:SetText(t) end
    return b
end

-- One tab of a Phoenix window; b:SetOn(true) marks the open one.
function W:TabButton(parent, text, width)
    local b = W:Button(parent, text, "tab", nil, width)
    b:SetHeight(26)
    b.line = W.Texture(b, "ARTWORK", 2)
    b.line:SetPoint("BOTTOMLEFT", 8, 0); b.line:SetPoint("BOTTOMRIGHT", -8, 0)
    b.line:SetHeight(2)
    function b:SetOn(on)
        self.on = on and true or false
        PAINT.tab(self, false)
    end
    b:SetOn(false)
    return b
end

-- Square icon-only button (header actions, close).
function W:IconButton(parent, icon, size, tooltipTitle, tooltipText)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 28, size or 28)
    b.fill = W.Texture(b, "BACKGROUND")
    Skin:RoundFill(b, b.fill, W.Metrics.radius.control)
    b.icon = W.Icon(b, icon, math.max(12, math.floor((size or 28) * 0.54)))
    b.icon:SetPoint("CENTER")
    local function rest(self)
        self.fill:SetVertexColor(1, 1, 1, 0)
        Icons:SetState(self.icon, self.active and "active" or nil)
    end
    Skin:Register(b, rest)
    b:SetScript("OnEnter", function(self)
        self.fill:SetVertexColor(1, 1, 1, 0.09)
        Icons:SetState(self.icon, self.danger and "danger" or "active")
    end)
    b:SetScript("OnLeave", rest)
    b:SetScript("OnClick", function(self, ...)
        PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
        if self.onClick then self.onClick(self, ...) end
    end)
    if tooltipTitle then W.AttachTooltip(b, tooltipTitle, tooltipText) end
    return b
end
