local _, ns = ...
local W, Skin = ns.Widgets, ns.Skin

W.TITLE_SIZE = 16 -- a section's title: one step over its rows, in plain words rather than small caps

-- Card container used for option sections. icon (optional) replaces the accent tick before the title.
-- flat = a section of a settings page: no panel behind it, the title over a 1 px line and the rows straight
-- under it; the page stacks sections with no gap. Non-flat cards (Home, popups) keep their raised panel.
function W:Card(parent, title, icon, flat)
    local c = CreateFrame("Frame", nil, parent)
    c.flat = flat and true or nil
    c.header = W.Text(c, "heading", "text.primary", nil)
    -- The tick (10 px) or icon (14 px) sits 6 px before the title and lines up with the 16 px row inset.
    c.header:SetPoint("TOPLEFT", icon and title and 36 or 32, -16)
    c.header:SetText(title or "")
    c.hasHeader = title ~= nil
    c.header:SetShown(c.hasHeader)
    if icon and c.hasHeader then
        c.icon = W.Icon(c, icon, 14, "accent.primary")
        c.icon:SetPoint("RIGHT", c.header, "LEFT", -6, 0)
    else
        c.tick = W.Texture(c, "ARTWORK", 1)
        c.tick:SetSize(10, 2)
        c.tick:SetPoint("RIGHT", c.header, "LEFT", -6, 0)
        c.tick:SetShown(c.hasHeader)
    end
    Skin:Register(c, function(self)
        if self.flat then
            -- with Window art on, a section is a smooth-cornered glass card over the window art
            local art = ns.Art.WindowArt()
            if art then
                Skin:Panel(self, "raised", { border = "border.subtle", round = W.Metrics.radius.card, alpha = "section" })
                Skin:Shadow(self, 14, nil, 0.35) -- the card stands a little off the window
            else
                Skin:HidePanel(self) -- Window art off: flat again
            end
            local inset = art and 16 or 0
            if self.hasHeader then
                self.rule = self.rule or W.Texture(self, "ARTWORK", 0)
                self.rule:ClearAllPoints()
                self.rule:SetPoint("TOPLEFT", inset, -(self.headH or 40))
                self.rule:SetPoint("TOPRIGHT", -inset, -(self.headH or 40))
                self.rule:SetHeight(Skin.Pixels(self, 1))
                self.rule:SetColorTexture(1, 1, 1, 0.06)
            end
        else
            Skin:Panel(self, "raised", { border = "border.subtle", sheen = 28, alpha = "card",
                round = ns.Art.WindowArt() and W.Metrics.radius.card or 0 })
        end
        Skin:Text(self.header, "heading", "text.primary", W.TITLE_SIZE)
        -- on the flat window a section title is plain small caps, without the accent icon or tick
        local plain = self.flat and not ns.Art.WindowArt()
        if self.icon then self.icon:SetShown(not plain) end
        if self.tick then self.tick:SetShown(self.hasHeader and not plain) end
        self.header:SetTextColor(1, 1, 1, 0.92)
        if self.tick then
            self.tick:SetVertexColor(1, 1, 1, 1)
            Skin:Gradient(self.tick, "HORIZONTAL", "accent.primary", "accent.secondary")
        end
    end)
    return c
end

-- 1px separator line.
function W:Separator(parent, token)
    local t = W.Texture(parent, "ARTWORK")
    t:SetHeight(Skin.Pixels(parent, 1))
    W.Color(t, token or "border.subtle") -- the token's own alpha: a fixed 0.6 drew hard white lines on Home
    return t
end

-- Small pill label: RELOAD, AFTER COMBAT, NEW, ERROR … with an optional leading icon.
function W:Badge(parent, text, token, icon)
    local b = CreateFrame("Frame", nil, parent)
    b.bg = W.Texture(b, "BACKGROUND", 0)
    b.text = W.Text(b, "small", token or "state.warning", "CENTER")
    if icon then
        b.icon = W.Icon(b, icon, 10, token or "state.warning")
        b.icon:SetPoint("LEFT", 6, 0)
        b.text:SetPoint("CENTER", 6, 0)
    else
        b.text:SetPoint("CENTER", 0, 0)
    end
    function b:Set(t, tok)
        self.token = tok or self.token or "state.warning"
        self.text:SetText(t)
        self.text:SetTextColor(ns.Theme:Color(self.token))
        W.Color(self.bg, self.token, 0.16)
        if self.icon then ns.Icons:Tint(self.icon, self.token) end
        Skin:PixelSize(self, self.text:GetStringWidth() + (self.icon and 28 or 16), 17)
        Skin:RoundFill(self, self.bg, Skin.PILL)
    end
    b:Set(text or "", token)
    Skin:Register(b, function(self) Skin:Text(self.text, "small"); self:Set(self.text:GetText() or "", self.token) end)
    return b
end

-- Round status dot.
function W:Dot(parent, size)
    return Skin:Disc(W.Texture(parent, "OVERLAY", 1), size or 6)
end

-- The lines of a text ("- one\n- two") as points with a dot in the accent colour.
-- points:Place(x, y, width) puts them under one another from there down, and returns the height they take.
function W:Points(parent, text)
    local points = {}
    for line in text:gmatch("[^\n]+") do
        local fs = W.Text(parent, "body", "text.secondary")
        fs:SetWordWrap(true)
        fs:SetText((line:gsub("^%- ", "")))
        fs.dot = W:Dot(parent, 5)
        Skin:Register(fs, function(t) Skin:Text(t, "body", "text.secondary"); W.Color(t.dot, "accent.primary") end)
        points[#points + 1] = fs
    end
    function points:Place(x, y, width)
        local top = y
        for _, fs in ipairs(self) do
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 18, -y)
            fs:SetWidth(width - 18)
            fs.dot:ClearAllPoints()
            fs.dot:SetPoint("CENTER", parent, "TOPLEFT", x + 5, -(y + 8))
            y = y + math.max(16, fs:GetStringHeight()) + 8
        end
        return y - 8 - top
    end
    return points
end
