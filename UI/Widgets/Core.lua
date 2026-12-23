local _, ns = ...

--[[ ns.Widgets — themed controls for the config window. Every widget:
    :SetValue(v) / :GetValue(), .onChange = function(widget, value), :SetEnabledState(bool).
    Colours always come from ns.Theme; widgets re-theme on PUI_THEME_CHANGED via ns.Skin:Register. ]]
local W = {}
ns.Widgets = W
local Theme, Skin, Media = ns.Theme, ns.Skin, ns.Media
local WHITE = Media.textures.WHITE

W.ROW_HEIGHT = 30
W.CONTROL_WIDTH = 200

-- Control metrics (t222, specs/001-settings-window): measured sizes and alphas, in one place. Colours are white or
-- black at these alphas over the theme surfaces, the accent, or a theme bg.* token named here (read with W.RGB).
W.EUI = {
    toggle = { w = 38, h = 20, pad = 3, slide = 0.12, offA = 0.13, offBorderA = 0.16, knobOff = 0.72 },
    checkbox = { size = 18, box = "bg.sunken", borderA = 0.22, borderHoverA = 0.40 },
    slider = { track = 4, trackA = 0.14, knob = 14, halo = 24 },
    -- a field holds a value (dropdown, value box, text box): a well darker than its card, with a visible hairline
    field = { bg = "bg.sunken", bgA = 0.75, bgHoverA = 1, borderA = 0.12, borderHoverA = 0.26, textA = 0.88 },
    dropdown = { itemHoverA = 0.08, itemSelA = 0.04, maxHeight = 200, scrollW = 4 },
    -- a button is one step above its card
    button = { bg = "bg.control", borderA = 0.10, borderHoverA = 0.24, textA = 0.88 },
    -- the chosen one of several (chips, segments): the accent as a tint under white text
    picked = { fillA = 0.20, fillHoverA = 0.28, borderA = 0.70, idleA = 0.05, idleHoverA = 0.10 },
    row = { h = 50, dualW = 350, dualGap = 42, tripleW = 180, tripleGap = 50, sepA = 0.05 },
    window = { w = 1300, h = 946, sidebar = 295, header = 138, tabs = 40, footer = 82, pad = 45 },
    -- smooth corners (Skin:SetRound / Skin:RoundFill); control = buttons, fields and dropdowns
    radius = { control = 6, box = 5, card = 10, nav = 7 },
    nav = { selectedA = 1, enabledA = 0.6, disabledA = 0.11, hoverA = 0.90, hoverDisabledA = 0.39, rowH = 28, groupGap = 10 },
}

-- RGB of a metrics colour: a theme token name, so controls follow the active palette.
function W.RGB(token)
    local r, g, b = Theme:Color(token)
    return r, g, b
end

function W.Texture(parent, layer, sub, path)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(path or WHITE)
    return t
end

--[[ A soft shade over a control's fill, under its text: a little light along the top and a little shadow along the
    bottom, so it stands up from its card; below 0, a shadow falls from the top as on a pressed key. ]]
function W.Depth(frame, strength)
    local t = frame.depthShade
    if not t then
        t = W.Texture(frame, "BORDER", -8)
        frame.depthShade = t
        Skin:RoundFill(frame, t, Skin:GetRound(frame) > 0 and Skin:GetRound(frame) or 4)
    end
    local k = strength or 1
    if k < 0 then
        t:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, -0.3 * k))
    else
        t:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.14 * k), CreateColor(1, 1, 1, 0.05 * k))
    end
    return t
end

-- A field's box: fill and hairline, brighter while hot (hovered or open). Call once with the fill texture made.
function W.Field(frame, fill, radius)
    Skin:SetRound(frame, radius or W.EUI.radius.control)
    Skin:RoundFill(frame, fill)
    Skin:Border(frame)
    function frame:PaintField(hot)
        local E = W.EUI.field
        local r, g, b = W.RGB(E.bg)
        fill:SetVertexColor(r, g, b, hot and E.bgHoverA or E.bgA)
        Skin:SetBorderColor(self, 1, 1, 1, hot and E.borderHoverA or E.borderA)
    end
end

-- The one look of "chosen" on chips and segments. state: "on" | "extra" (also being edited) | nil
function W.PaintPick(frame, fill, state, hover, bare)
    local P = W.EUI.picked
    if state then
        local r, g, b = Theme:Color(state == "extra" and "accent.secondary" or "accent.primary")
        local k = state == "extra" and 0.55 or 1
        fill:SetVertexColor(r, g, b, (hover and P.fillHoverA or P.fillA) * k)
        Skin:SetBorderColor(frame, r, g, b, P.borderA * k)
    else
        fill:SetVertexColor(1, 1, 1, hover and P.idleHoverA or (bare and 0 or P.idleA))
        Skin:SetBorderColor(frame, 1, 1, 1, bare and 0 or (hover and 0.24 or 0.12))
    end
end

function W.Text(parent, role, token, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    Skin:Text(fs, role or "body", token or "text.primary")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

function W.Color(tex, token, alpha)
    if ns.Icons:Owns(tex) then
        ns.Icons:SetState(tex, nil)
        return ns.Icons:Tint(tex, token, alpha)
    end
    local r, g, b, a = Theme:Color(token)
    tex:SetVertexColor(r, g, b, alpha or a)
end

-- Tintable glyph from the Phoenix icon set (ns.Icons). Colour with ns.Icons:Tint / :SetState.
function W.Icon(parent, name, size, token, layer)
    return ns.Icons:Create(parent, name, size or 16, token or "text.secondary", layer)
end

-- Icon tiles (module cards, page header, search results): a tinted glyph sits on an accent tile; full-colour
-- game art instead fills the tile on a neutral backing, so it never reads as an orange square with a speck.
function W.TileColor(bg, icon, token, alpha)
    local art = ns.Icons:IsArt(icon)
    W.Color(bg, art and "bg.sunken" or token, art and 1 or alpha)
    local w = bg:GetWidth()
    if type(w) == "number" and w > 0 then
        icon.puiGlyph = icon.puiGlyph or icon:GetWidth()
        local size = art and (w - 4) or icon.puiGlyph
        icon:SetSize(size, size)
    end
end

-- Shared disabled handling.
function W.SetEnabledState(frame, enabled)
    frame.disabled = not enabled
    frame:SetAlpha(enabled and 1 or 0.4)
    if frame.EnableMouse then frame:EnableMouse(enabled) end
end

---------------------------------------------------------------- themed tooltip
local tip
local function getTip()
    if tip then return tip end
    tip = CreateFrame("Frame", nil, UIParent)
    tip:SetFrameStrata("TOOLTIP")
    tip:SetClampedToScreen(true)
    tip.title = W.Text(tip, "body", "text.primary")
    tip.text = W.Text(tip, "desc", "text.secondary")
    tip.text:SetWordWrap(true)
    tip.title:SetPoint("TOPLEFT", 10, -9)
    tip.text:SetPoint("TOPLEFT", tip.title, "BOTTOMLEFT", 0, -4)
    tip.text:SetWidth(260)
    Skin:Register(tip, function(f)
        Skin:Panel(f, "raised", { border = "border.strong", round = W.EUI.radius.control, shadow = 10 })
        Skin:Text(f.title, "body", "text.primary")
        Skin:Text(f.text, "desc", "text.secondary")
    end)
    tip:Hide()
    return tip
end

-- beside = true: the tip sits right of the owner's text, centred on it, so it never covers the rows above
-- (a setting's label); otherwise it sits above the owner.
function W.ShowTooltip(owner, title, text, beside)
    local t = getTip()
    t.title:SetText(title or "")
    t.text:SetText(text or "")
    t.text:SetShown(text ~= nil and text ~= "")
    local w = math.max(t.title:GetStringWidth(), text and math.min(260, t.text:GetStringWidth()) or 0)
    t.text:SetWidth(math.max(w, 1))
    t:SetSize(w + 20, t.title:GetStringHeight() + (t.text:IsShown() and t.text:GetStringHeight() + 4 or 0) + 18)
    t:ClearAllPoints()
    -- beside the pointer (GUI polish plan §6): below and right of it, or above it near the foot of the screen, so the
    -- tip never lies on the row or the control it explains. Placed once when it opens; it does not chase the pointer.
    local cx, cy = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    if type(cx) == "number" and type(cy) == "number" and scale and scale > 0 and (cx > 0 or cy > 0) then
        local x, y = cx / scale + 18, cy / scale
        if y - 22 - t:GetHeight() < 0 then
            t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y + 14)
        else
            t:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y - 22)
        end
    elseif beside and owner.GetUnboundedStringWidth then
        local tw = math.min(owner:GetUnboundedStringWidth() or 0, owner:GetWidth() or 0)
        t:SetPoint("LEFT", owner, "LEFT", math.floor(tw + 16), 0)
    else
        t:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 6)
    end
    t.beside = beside and true or nil
    ns.Anim:FadeIn(t, 0.1)
end

function W.HideTooltip()
    if tip then tip:Hide() end
end

function W.AttachTooltip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        local t = type(title) == "function" and title(self) or title
        local d = type(text) == "function" and text(self) or text
        if t then W.ShowTooltip(self, t, d) end
    end)
    frame:HookScript("OnLeave", W.HideTooltip)
end
