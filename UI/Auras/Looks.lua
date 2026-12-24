local _, ns = ...
local Skin, Media, Theme = ns.Skin, ns.Media, ns.Theme
local Looks = {}
ns.AuraLooks = Looks

--[[ How an aura looks on a frame; which one and where is up to Set.lua. The same for a button of ours (samples) and for one the
    game's aura container made, which fills in what it is handed: the picture, the time left, the stacks, the colour of the aura's
    type, and whether a new cast loses nothing of it.

    s = a spot or a row's icon (Set.lua); set = { owner =, health =, shape =, a = the settings of aura icons }

    ns.AuraLooks
        .Paint(set, b, s)       everything the aura has no say in
        .Hook(b, s)             what the container fills in on a button of its own
        .Unhook(b)              ... first of all it takes its hands off, or it would go on filling in what the old look needed
        .Fill(b, s, sample)     what it would fill in for a sample
        .Place(set, b, s)       its size and place, unless a row puts it somewhere
        .FrameIcon(b, a, side)  crop and border of a picture with that side
        .WHOLE                  looks without a place of their own ]]
local WHITE = Media.textures.WHITE
-- over the owner: the first right on the health (kept free there), bars under the texts, the rest on top, a step apart where
-- icons share a place
local FILL_LEVEL, BAR_LEVEL, LEVEL, STEP = 2, 6, 7, 5
local WHOLE = { fill = true, wash = true, fade = true, edge = true }
Looks.WHOLE = WHOLE
local BARE = { style = "none", shadow = "none" }
local LINE = 2
local NONE = {}

---------------------------------------------------------------- parts, made when a look needs them
local function dress(b)
    b.dressed, b.Dispel, b.DispelShape = true, false, false
    b.Icon = b.bare or b:CreateTexture(nil, "ARTWORK")
    b.Icon:SetAllPoints()
    b.Cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.Cooldown:SetAllPoints(b.Icon)
    b.Cooldown:SetDrawEdge(false)
    b.Cooldown:SetReverse(true)
    b.Over = CreateFrame("Frame", nil, b)
    b.Over:SetAllPoints()
    b.Over:SetFrameLevel(b.Cooldown:GetFrameLevel() + 2)
    b.Count = b.Over:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    Skin:ClipIcon(b, b.Icon)
end

-- The edge around an icon in the colour of the aura's type, with the icon's corners.
local function typeEdge(b)
    if b.Dispel then return end
    b.Dispel = b:CreateTexture(nil, "BACKGROUND")
    b.Dispel:SetTexture(WHITE)
    b.Dispel:SetPoint("TOPLEFT", -1, 1)
    b.Dispel:SetPoint("BOTTOMRIGHT", 1, -1)
    b.Dispel:Hide()
    b.DispelShape = CreateFrame("Frame", nil, b)
    b.DispelShape:SetAllPoints(b.Dispel)
    Skin:Clip(b.DispelShape, b.Dispel, true)
end

local function bar(b)
    if not b.bar then
        b.bar = CreateFrame("StatusBar", nil, b)
        b.bar:SetPoint("TOPLEFT", 1, -1)
        b.bar:SetPoint("BOTTOMRIGHT", -1, 1)
        b.bar:SetStatusBarTexture(WHITE)
        b.bar.bg = b.bar:CreateTexture(nil, "BACKGROUND")
        b.bar.bg:SetTexture(WHITE)
        b.bar.bg:SetAllPoints()
    end
    return b.bar
end

-- The colour of the health bar's fill. (Those of several spots lie on the same frame level: their sublevels say which one wins.)
local function tint(set, b, slot)
    if not b.tint then
        b.tint, b.shade = b:CreateTexture(nil, "ARTWORK"), b:CreateTexture(nil, "ARTWORK")
        b.shade:SetTexture(WHITE)
        Skin:Clip(set.shape, b.tint)
        Skin:Clip(set.shape, b.shade)
    end
    local sub = 5 - 2 * math.min(slot or 1, 6)
    b.tint:SetDrawLayer("ARTWORK", sub)
    b.shade:SetDrawLayer("ARTWORK", sub + 1)
    return b.tint
end

-- A colour over the whole health bar, or from its lower edge up.
local function cover(set, b, fade)
    if not b.cover then
        b.cover = b:CreateTexture(nil, "ARTWORK", nil, 7)
        Skin:Clip(set.shape, b.cover)
    end
    b.cover:SetTexture(fade and Media.textures.FADE_V or WHITE)
    b.cover:SetAllPoints(set.health)
    return b.cover
end

local function glow(b, whole)
    if not b.glow then
        b.glow = CreateFrame("Frame", nil, whole and b or b.Over)
        b.glow:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
        b.glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
    end
    return b.glow
end

local function show(pieces, on)
    for _, piece in ipairs(pieces) do piece:SetShown(on) end
end

local function flash(b)
    if not b.flashIn then
        local t = (b.Over or b):CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(WHITE)
        t:SetBlendMode("ADD")
        t:SetAllPoints(b)
        t:SetAlpha(0)
        b.flashIn = t:CreateAnimationGroup()
        local fade = b.flashIn:CreateAnimation("Alpha")
        fade:SetFromAlpha(0.8)
        fade:SetToAlpha(0)
        fade:SetDuration(0.6)
    end
    return b.flashIn
end

-- The colours of the types as the game wants them: made again when the theme has made its colours again.
local curve, since
local function typeColors()
    local now = Theme.tokens["dispel.Magic"]
    if now ~= since then since, curve = now, ns.Util.DispelCurve() end
    return curve
end

-- The textures that wear the colour of the aura's type.
local function typed(b, s)
    if s.style == "edge" then return Skin:BorderPieces(b) end
    return { s.style == "icon" and b.Dispel or s.style == "square" and b.Icon or s.style == "fill" and b.tint or b.cover }
end

---------------------------------------------------------------- the look
-- The border of an icon with that side: its corners are never rounder than a quarter of it, or a small one becomes a blob.
local trimmed = setmetatable({}, { __mode = "k" }) -- [border spec] = { [radius] = the same with that radius }
local function borderFor(spec, side)
    local most = side / 4
    if Skin:CornerOf(spec) <= most then return spec end
    trimmed[spec] = trimmed[spec] or {}
    trimmed[spec][most] = trimmed[spec][most] or setmetatable({ round = most }, { __index = spec })
    return trimmed[spec][most]
end

function Looks.FrameIcon(b, a, side)
    local border = borderFor(a.border, side)
    Skin:IconZoom(b.Icon, a.zoom)
    Skin:BorderSpec(b, border, "border.black")
    if b.DispelShape then Skin:SetCorners(b.DispelShape, border) end
    return border
end

local function frameTexts(b, a, side)
    Skin:Swipe(b.Cooldown, Looks.FrameIcon(b, a, side))
    Skin:TextSpec(b.Count, a.count, "number", "text.primary")
    Skin:Place(b.Count, b.Over, a.count)
    local time = b.Cooldown.GetCountdownFontString and b.Cooldown:GetCountdownFontString()
    if time then
        Skin:TextSpec(time, a.duration, "number", "text.primary")
        Skin:Place(time, b.Over, a.duration)
        b.Cooldown:SetHideCountdownNumbers(not a.duration.show)
    end
end

function Looks.Place(set, b, s)
    local style = s.style
    b:SetFrameLevel(set.owner:GetFrameLevel() + STEP * (s.over or 0)
        + (WHOLE[style] and style ~= "edge" and FILL_LEVEL or style == "bar" and BAR_LEVEL or LEVEL))
    if WHOLE[style] then
        b:ClearAllPoints()
        b:SetAllPoints(style == "edge" and set.shape or set.health)
        return
    end
    b:SetSize(style == "bar" and s.length or s.size, s.size)
    if s.point then -- (in a row the game puts them side by side)
        b:ClearAllPoints()
        b:SetPoint(s.point, s.moves and set:Stand() or set.health, s.on or s.point, s.x, s.y)
    end
end

-- The colour of a square, a bar or the health.
local function tone(set, b, s)
    local style, c = s.style, s.color
    if style == "square" then
        b.Icon:SetTexture(WHITE)
        if c then b.Icon:SetVertexColor(c.r, c.g, c.b, c.a or 1) end
    elseif style == "bar" then
        bar(b):SetStatusBarColor(c.r, c.g, c.b, c.a or 1)
        b.bar.bg:SetVertexColor(c.r * 0.25, c.g * 0.25, c.b * 0.25, 0.9)
    elseif style == "fill" then
        tint(set, b, s.slot):SetTexture(s.texture or WHITE)
        b.tint:SetAllPoints(set.health:GetStatusBarTexture())
        b.tint:SetVertexColor(c.r, c.g, c.b, c.a or 1)
        local shade = s.shade or NONE
        Skin:LiveEdge(set.health, b.shade, shade[1], { line = false, reverse = shade.reverse, vertical = shade.vertical })
    elseif style == "wash" or style == "fade" then
        cover(set, b, style == "fade")
    end
    if b.bar then b.bar:SetShown(style == "bar") end
    if b.cover then b.cover:SetShown(style == "wash" or style == "fade") end
    if b.tint and style ~= "fill" then b.tint:Hide(); b.shade:Hide() elseif b.tint then b.tint:Show() end
end

local function paintIcon(set, b, s)
    local a, icon = set.a, s.style == "icon"
    if not b.dressed then dress(b) end
    if s.types and icon then typeEdge(b) end
    frameTexts(b, a, s.size)
    if s.line then
        Skin:BorderSpec(b, { style = "solid", size = LINE, color = s.line, shadow = "none", round = Skin:GetRound(b) })
    end
    b.Icon:SetVertexColor(1, 1, 1, 1)
    b.Icon:SetDesaturated(s.grey and true or false)
    b.Icon:SetShown(icon or s.style == "square")
    b.Cooldown:SetDrawSwipe(a.swipe and s.style ~= "bar")
    if icon and s.icon then Skin:KeepArt(s.icon) end
end

local function paintWhole(set, b, s)
    if b.dressed then -- it was an icon before
        b.Icon:Hide()
        b.Cooldown:SetHideCountdownNumbers(true)
        b.Cooldown:SetDrawSwipe(false)
    end
    local c = s.color
    Skin:BorderSpec(b, s.style ~= "edge" and BARE
        or { style = "solid", size = s.width or LINE, color = c, shadow = "none", round = Skin:GetRound(set.shape) })
    if s.halo then Skin:Glow(b, s.halo, "Soft", c.r, c.g, c.b, 0.8) else Skin:HideGlow(b) end
end

function Looks.Paint(set, b, s)
    local whole = WHOLE[s.style]
    Looks.Place(set, b, s)
    if whole then paintWhole(set, b, s) else paintIcon(set, b, s) end
    b:SetAlpha(s.alpha or 1)
    tone(set, b, s)
    if b.Dispel then b.Dispel:Hide() end -- (what the look before had on; the aura decides again)
    if b.glow then show(Skin:BorderPieces(b.glow), false) end
    if s.glow then
        Skin:SetRound(glow(b, whole), Skin:GetRound(whole and set.shape or b))
        Skin:Border(b.glow, "accent.primary", LINE)
        show(Skin:BorderPieces(b.glow), false)
    end
end

---------------------------------------------------------------- what the aura decides
function Looks.Hook(b, s)
    if s.style == "icon" then b:SetIcon(b.Icon) end
    if s.style == "bar" then b:SetDurationBar(b.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime }) end
    if not WHOLE[s.style] then
        b:SetDurationCooldown(b.Cooldown)
        b:SetApplicationCount(b.Count)
    end
    if s.types then
        local options = { style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, customDispelColorCurve = typeColors() }
        if s.types == "purge" then
            options.showWhenHarmful, options.showWhenHelpful = false, true
            options.stealableFilter = Enum.CustomAuraButtonDispelTypeStealableFilter.Stealable
        end
        for _, t in ipairs(typed(b, s)) do b:AddDispelTypeTexture(t, options) end
    end
    if s.glow then for _, piece in ipairs(Skin:BorderPieces(b.glow)) do b:AddPandemicRegion(piece) end end
    if s.flash then b:AddAuraShownAnimation(flash(b)) end
    b:EnableMouse(s.tips and true or false) -- (its own tooltip; clicks always go on to the frame underneath)
    b:SetHideTooltipInCombat(s.tips == "ooc")
end

function Looks.Unhook(b)
    b:ClearIcon()
    b:ClearDurationBar()
    b:ClearDurationCooldown()
    b:ClearApplicationCount()
    b:ClearDispelTypeTextures()
    b:ClearPandemicRegions()
    b:ClearAuraShownAnimations()
    b:ClearSpellName()
    b:ClearApplicationBar()
    if b.timeText then b:ClearDurationText() end
    if b.glow then show(Skin:BorderPieces(b.glow), false) end
    if not b.dressed then return end
    b.Cooldown:Clear()
    b.Count:SetText("")
    if b.Dispel then b.Dispel:Hide() end
end

function Looks.Fill(b, s, sample)
    local whole = WHOLE[s.style]
    if s.style == "icon" then
        b.Icon:SetTexture(sample.icon)
        Skin:ArtChanged(b.Icon)
    elseif s.style == "bar" then
        b.bar:SetMinMaxValues(0, sample.duration or 1)
        b.bar:SetValue(sample.duration and sample.duration - (sample.elapsed or 0) or 1)
    end
    if not whole then
        b.Count:SetText((sample.count or 0) > 1 and sample.count or "")
        b.Cooldown:Clear()
        if sample.duration then b.Cooldown:SetCooldown(GetTime() - (sample.elapsed or 0), sample.duration) end
    end
    if s.types then
        local r, g, bl = ns.Util.DispelColor((s.types ~= "purge" or sample.purge) and sample.dispel or nil)
        for _, t in ipairs(typed(b, s)) do
            t:SetShown(r ~= nil)
            if r then t:SetVertexColor(r, g, bl, 1) end
        end
    end
    if s.glow then show(Skin:BorderPieces(b.glow), sample.glow and true or false) end
end
