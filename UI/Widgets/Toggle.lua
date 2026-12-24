local _, ns = ...
local W = ns.Widgets

--[[ Switch: a pill track with a round knob, both drawn at their exact size in screen pixels (Skin:PixelSize, Skin:Disc).
    Off: a quiet track with a hairline and a grey knob. On: the accent with a white knob. The knob slides and the colours
    blend on ns.Anim (no OnUpdate of its own); reduced motion jumps straight to the end. ]]
local function mix(a, b, p) return a + (b - a) * p end

function W:Toggle(parent)
    local E, Skin = W.Metrics.toggle, ns.Skin
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(E.w, E.h)
    t.track = W.Texture(t, "ARTWORK", 0)
    t.shade = W.Texture(t, "OVERLAY", 1, ns.Media.textures.SOFT_GLOW) -- the knob's soft shadow on the track
    t.knob = W.Texture(t, "OVERLAY", 2)
    t.value = false
    t.progress = 0

    local function measure(self)
        Skin:PixelSize(self, E.w, E.h)
        Skin:SetRound(self, Skin.PILL)
        Skin:RoundFill(self, self.track, Skin.PILL)
        Skin:Border(self)
        self.pad = Skin.Snap(self, E.pad)
        Skin:Disc(self.knob, self:GetHeight() - 2 * self.pad)
        local d = self.knob:GetWidth()
        self.shade:SetSize(d * 1.7, d * 1.7)
        self.shade:ClearAllPoints()
        self.shade:SetPoint("CENTER", self.knob, "CENTER", 0, -1)
        self.shade:SetVertexColor(0, 0, 0, 0.55)
    end

    local function apply(self, p)
        self.progress = p
        local r, g, b = ns.Theme:Color("accent.primary")
        self.knob:ClearAllPoints()
        self.knob:SetPoint("LEFT", self, "LEFT", mix(self.pad, self:GetWidth() - self.pad - self.knob:GetWidth(), p), 0)
        local lift = self.hover and 0.06 or 0
        self.track:SetVertexColor(mix(1, r, p), mix(1, g, p), mix(1, b, p), mix(E.offA + lift, self.hover and 1 or 0.94, p))
        -- white on the accent; dark where the accent itself is nearly white (the silver theme, a priest's class colour)
        local off = self.hover and 0.85 or E.knobOff
        local kr, kg, kb = 1, 1, 1
        if 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.7 then kr, kg, kb = ns.Theme:Color("bg.raised") end
        self.knob:SetVertexColor(mix(off, kr, p), mix(off, kg, p), mix(off, kb, p), 1)
        Skin:SetBorderColor(self, mix(1, r, p), mix(1, g, p), mix(1, b, p), mix(E.offBorderA + lift, 1, p))
    end

    local function paint(self, animate)
        local target = self.value and 1 or 0
        if animate then
            ns.Anim:Tween(self, E.slide, self.progress, target, function(v) apply(self, v) end)
        else
            apply(self, target)
        end
    end
    t.Paint = paint
    Skin:Register(t, function(self) measure(self); paint(self, false) end)

    t:SetScript("OnEnter", function(self) self.hover = true; apply(self, self.progress) end)
    t:SetScript("OnLeave", function(self) self.hover = false; apply(self, self.progress) end)
    t:SetScript("OnClick", function(self)
        if self.disabled then return end
        self.value = not self.value
        PlaySound(self.value and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        paint(self, true)
        if self.onChange then self.onChange(self, self.value) end
    end)
    function t:SetValue(v) self.value = v and true or false; paint(self, false) end
    function t:GetValue() return self.value end
    t.SetEnabledState = W.SetEnabledState
    paint(t, false)
    return t
end

--[[ Checkbox: a rounded well; checked, it fills with the accent and shows a check mark. Same API as the switch. ]]
function W:Checkbox(parent)
    local E, Skin = W.Metrics.checkbox, ns.Skin
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(E.size, E.size)
    c.box = W.Texture(c, "BACKGROUND", 0)
    c.mark = W.Icon(c, "check", 12, "bg.base", "OVERLAY")
    c.mark:SetPoint("CENTER")
    Skin:SetRound(c, W.Metrics.radius.box)
    Skin:RoundFill(c, c.box)
    Skin:Border(c)
    c.value = false
    local function paint(self)
        local r, g, b = ns.Theme:Color("accent.primary")
        if self.value then
            self.box:SetVertexColor(r, g, b, self.hover and 1 or 0.94)
            Skin:SetBorderColor(self, r, g, b, 1)
        else
            local fr, fg, fb = W.RGB(E.box)
            self.box:SetVertexColor(fr, fg, fb, 0.9)
            Skin:SetBorderColor(self, 1, 1, 1, self.hover and E.borderHoverA or E.borderA)
        end
        ns.Icons:Tint(self.mark, "bg.base")
        self.mark:SetShown(self.value)
    end
    c.Paint = paint
    ns.Skin:Register(c, paint)
    c:SetScript("OnEnter", function(self) self.hover = true; paint(self) end)
    c:SetScript("OnLeave", function(self) self.hover = false; paint(self) end)
    c:SetScript("OnClick", function(self)
        if self.disabled then return end
        self.value = not self.value
        PlaySound(self.value and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        paint(self)
        if self.onChange then self.onChange(self, self.value) end
    end)
    function c:SetValue(v) self.value = v and true or false; paint(self) end
    function c:GetValue() return self.value end
    c.SetEnabledState = W.SetEnabledState
    paint(c)
    return c
end
