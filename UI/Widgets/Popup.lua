local _, ns = ...
local W, Skin = ns.Widgets, ns.Skin

-- Small movable, themed dialog (copy URL, copy chat …). Its edit boxes close it on Escape
-- (no keyboard capture on the frame itself: SetPropagateKeyboardInput is restricted in combat).
function W:Popup(title, width, height, icon)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(width, height)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.accent = W.Texture(f, "ARTWORK", 2)
    f.accent:SetPoint("TOPLEFT", 12, 0); f.accent:SetPoint("TOPRIGHT", -12, 0)
    f.accent:SetHeight(2)
    f.title = W.Text(f, "heading", "text.secondary")
    f.title:SetPoint("TOPLEFT", icon and 36 or 16, -14)
    if icon then
        f.icon = W.Icon(f, icon, 14, "accent.primary")
        f.icon:SetPoint("RIGHT", f.title, "LEFT", -6, 0)
    end
    f.title:SetText(title)
    f.close = W:IconButton(f, "close", 24, ns.L.CLOSE)
    f.close:SetPoint("TOPRIGHT", -8, -8)
    f.close.onClick = function() f:Hide() end
    Skin:Register(f, function(self)
        Skin:Panel(self, "raised", { border = "border.strong", round = W.EUI.radius.card, shadow = 18 })
        self.accent:SetVertexColor(1, 1, 1, 1)
        Skin:Gradient(self.accent, "HORIZONTAL", "accent.primary", "accent.secondary")
        Skin:Text(self.title, "heading", "text.primary", W.TITLE_SIZE)
    end)
    f:Hide()
    return f
end

--[[ The game takes ReloadUI only straight from a click, and changing its Edit Mode layout uses that click up (blocked
    in the report of 23 Dec, Retail). Whoever changes the layout asks here for a click of its own. ]]
local ask
function W:AskReload()
    if not ask then
        ask = W:Popup(ns.L.RELOAD_NEEDED, 380, 130, "reload")
        ask.text = W.Text(ask, "body", "text.secondary")
        ask.text:SetPoint("TOPLEFT", 16, -44); ask.text:SetWidth(348)
        ask.text:SetWordWrap(true)
        ask.text:SetText(ns.L.RELOAD_ASK)
        ask.go = W:Button(ask, ns.L.RELOAD_UI, "primary", "reload", 170)
        ask.go:SetPoint("BOTTOMRIGHT", -16, 14)
        ask.go.onClick = function() ReloadUI() end
    end
    ask:Show()
    ask:Raise()
    return ask
end
