local _, ns = ...
local W, Theme, Skin = ns.Widgets, ns.Theme, ns.Skin

function W:Input(parent, width, placeholder)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(width or W.CONTROL_WIDTH, 26)
    e:SetAutoFocus(false)
    e:SetTextInsets(10, 10, 0, 0)
    e.placeholder = W.Text(e, "desc", "text.muted")
    e.placeholder:SetPoint("LEFT", 10, 0)
    e.placeholder:SetText(placeholder or "")
    e.fill = W.Texture(e, "BACKGROUND", 0)
    W.Field(e, e.fill)
    local function look(self)
        self:PaintField(self.hover or self:HasFocus())
        if self:HasFocus() then local r, g, b = Theme:Color("accent.primary"); Skin:SetBorderColor(self, r, g, b, 0.8) end
    end
    Skin:Register(e, function(self)
        look(self)
        self:SetFont(Theme:Font("body"))
        self:SetTextColor(Theme:Color("text.primary"))
        Skin:Text(self.placeholder, "desc", "text.muted")
    end)
    e:SetScript("OnEnter", function(self) self.hover = true; look(self) end)
    e:SetScript("OnLeave", function(self) self.hover = false; look(self) end)
    e:SetScript("OnEditFocusGained", look)
    e:SetScript("OnEditFocusLost", look)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if self.onChange then self.onChange(self, self:GetText()) end
    end)
    e:SetScript("OnTextChanged", function(self, user)
        self.placeholder:SetShown(self:GetText() == "")
        if user and self.onTextChanged then self.onTextChanged(self, self:GetText()) end
    end)
    function e:SetValue(v) self:SetText(v or ""); self.placeholder:SetShown((v or "") == "") end
    function e:GetValue() return self:GetText() end
    e.SetEnabledState = W.SetEnabledState
    return e
end

-- A field to search with: the magnifier in front, an x that empties it (so does Escape). onText(text) while the player types.
function W:SearchField(parent, width, placeholder, onText)
    local e = W:Input(parent, width, placeholder)
    e:SetTextInsets(30, 24, 0, 0)
    e.placeholder:ClearAllPoints()
    e.placeholder:SetPoint("LEFT", 30, 0); e.placeholder:SetPoint("RIGHT", -8, 0)
    e.placeholder:SetJustifyH("LEFT"); e.placeholder:SetWordWrap(false)
    e.mark = W.Icon(e, "search", 14, "text.muted")
    e.mark:SetPoint("LEFT", 10, 0)
    e.empty = W:IconButton(e, "close", 18)
    e.empty:SetPoint("RIGHT", -4, 0)
    e.empty:Hide()
    e:HookScript("OnTextChanged", function(self) self.empty:SetShown(self:GetText() ~= "") end)
    e.onTextChanged = function(_, text) onText(text) end
    local function clear() e:SetValue(""); onText("") end
    e.empty.onClick = function() clear(); e:ClearFocus() end
    e:HookScript("OnEscapePressed", clear)
    return e
end

-- Read-only value with a leading icon; the copy button selects the text for Ctrl+C (links, install id).
function W:CopyField(parent, value, icon, tipTitle)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(W.CONTROL_WIDTH + 116, 28)
    holder.icon = W.Icon(holder, icon, 16, "accent.primary")
    holder.icon:SetPoint("LEFT", 0, 0)
    local e = W:Input(holder, W.CONTROL_WIDTH + 52)
    e:SetPoint("LEFT", holder.icon, "RIGHT", 10, 0)
    holder.edit, holder.value = e, value
    e:SetValue(value)
    e:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
    e:HookScript("OnTextChanged", function(self, user) if user then self:SetText(holder.value); self:HighlightText() end end)
    local copy = W:IconButton(holder, "copy", 28, tipTitle or ns.L.CHAT_COPY_URL, ns.L.CHAT_COPY_DESC)
    copy:SetPoint("LEFT", e, "RIGHT", 6, 0)
    copy.onClick = function()
        e:SetFocus()
        e:HighlightText()
        ns.Config:SetStatus(ns.L.CHAT_COPY_DESC, "state.info")
    end
    function holder:SetValue(v) self.value = v or ""; e:SetValue(self.value) end
    return holder
end

-- Multi-line text area (profile export/import) inside a scroll frame.
function W:TextArea(parent, width, height)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width, height)
    local scroll = W:Scroll(holder)
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -8, 8)
    local e = CreateFrame("EditBox", nil, scroll.child)
    e:SetMultiLine(true)
    e:SetAutoFocus(false)
    e:SetPoint("TOPLEFT")
    e:SetWidth(width - 28)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnTextChanged", function(self)
        scroll.child:SetHeight(math.max(self:GetHeight(), 1))
        scroll:UpdateBar()
    end)
    e:SetScript("OnCursorChanged", function(_, _, y, _, h)
        local top = -y
        local view = scroll:GetHeight()
        local cur = scroll:GetVerticalScroll()
        if top < cur then scroll:SetVerticalScroll(top) elseif top + h > cur + view then scroll:SetVerticalScroll(top + h - view) end
        scroll:UpdateBar()
    end)
    holder:EnableMouse(true)
    holder:SetScript("OnMouseDown", function() e:SetFocus() end)
    holder:SetScript("OnSizeChanged", function(_, w) e:SetWidth(math.max(40, w - 28)) end)
    holder.edit = e
    Skin:Register(holder, function(self)
        Skin:Panel(self, "sunken", { border = "border.subtle", round = W.Metrics.radius.control })
        e:SetFont(Theme:Font("small"))
        e:SetTextColor(Theme:Color("text.secondary"))
    end)
    function holder:SetValue(v) e:SetText(v or ""); e:SetCursorPosition(0); scroll:SetVerticalScroll(0) end
    function holder:GetValue() return e:GetText() end
    return holder
end
