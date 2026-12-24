local _, ns = ...
local Skin, Media, Secret = ns.Skin, ns.Media, ns.Secret
local M = ns.modules.UnitFrames

--[[ Auras by spell. In a fight the game keeps to itself which auras a player carries, so no addon can look for one by its
    spell. Its own aura container can (CustomAuraContainerTemplate, Blizzard_AuraContainer): an aura slot shows the first
    aura that passes a filter string and a list of spell IDs, on a button we dress once. It also knows what we may not
    read: the time left, and from when on a new cast loses nothing of it.

    A spot is one aura on a unit button:
        { ids = { [774] = true }, filter = "HELPFUL|PLAYER", icon = its picture, glow = bool, flash = bool,
          color = { r, g, b, a },
          style = "icon" | "square" | "bar"     in a place: point =, x =, y =, size =, length = (of a bar)
                  "fill" | "edge" }             the colour of the health bar (texture =), a line around the button

    M.Spots(owner, health) -> set          owner: the unit button, health: its health bar
        set:Layout(spots, a)               where and how they look (a: an aura settings table: zoom, border, timer, count)
        set:SetUnit(unit, who)             whose auras (nil: nobody's); who: the player behind the unit, when known
        set:Samples(list)                  a button without a unit (previews, test frames):
                                           list[i] = { icon, duration, elapsed, count, glow }, or nil for "not there"

    A button the container made is out of bounds while auras are secret, so a new look waits until they are not. What a
    spot looks for, whether it is on, and the unit may change at any time. Spots never take the mouse: a click, and the
    player under the mouse, belong to the unit button. ]]
local Set = {}
Set.__index = Set

local WHITE = Media.textures.WHITE
local FILL_LEVEL, LEVEL = 2, 7 -- over the button: the first right on the health (Build.lua keeps it free), the rest on top
local BARE = { style = "none", shadow = "none" }
local EDGE = 2
local waiting = {} -- sets whose look is not up to date yet

---------------------------------------------------------------- the parts of a spot
-- (made when a look needs them: a raid has hundreds of spots)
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

local function tint(set, b)
    if not b.tint then
        b.tint = b:CreateTexture(nil, "ARTWORK")
        Skin:Clip(set.owner, b.tint)
    end
    return b.tint
end

local function glow(b)
    if not b.glow then
        b.glow = CreateFrame("Frame", nil, b.Over)
        b.glow:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
        b.glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
    end
    return b.glow
end

local function showGlow(b, on)
    for _, piece in ipairs(Skin:BorderPieces(b.glow)) do piece:SetShown(on) end
end

local function flash(b)
    if not b.flashIn then
        local t = b.Over:CreateTexture(nil, "OVERLAY", nil, 7)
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

---------------------------------------------------------------- the look
local function place(set, b, s)
    b:ClearAllPoints()
    if s.style == "fill" then b:SetAllPoints(set.health)
    elseif s.style == "edge" then b:SetAllPoints(set.owner)
    else
        b:SetSize(s.style == "bar" and s.length or s.size, s.size)
        b:SetPoint(s.point, set.health, s.point, s.x, s.y)
    end
    b:SetFrameLevel(set.owner:GetFrameLevel() + (s.style == "fill" and FILL_LEVEL or LEVEL))
end

-- The colour of a square, a bar or the health.
local function tone(set, b, s)
    local style, c = s.style, s.color
    if style == "square" then
        b.Icon:SetTexture(WHITE)
        b.Icon:SetVertexColor(c.r, c.g, c.b, c.a or 1)
    elseif style == "bar" then
        bar(b):SetStatusBarColor(c.r, c.g, c.b, c.a or 1)
        b.bar.bg:SetVertexColor(c.r * 0.25, c.g * 0.25, c.b * 0.25, 0.9)
    elseif style == "fill" then
        tint(set, b):SetTexture(s.texture or WHITE)
        b.tint:SetAllPoints(set.health:GetStatusBarTexture())
        b.tint:SetVertexColor(c.r, c.g, c.b, c.a or 1)
    end
    b.Icon:SetShown(style == "icon" or style == "square")
    if b.bar then b.bar:SetShown(style == "bar") end
    if b.tint then b.tint:SetShown(style == "fill") end
end

-- One spot on a button of ours or of the container's.
local function paint(set, b, s)
    local a, style = set.a, s.style
    local whole = style == "fill" or style == "edge"
    place(set, b, s)
    M.StyleAuraButton(b, a, s.size)
    b:EnableMouse(false)
    b.Icon:SetVertexColor(1, 1, 1, 1)
    tone(set, b, s)
    if style == "icon" then Skin:KeepArt(s.icon) end
    if whole then
        Skin:BorderSpec(b, style == "fill" and BARE
            or { style = "solid", size = EDGE, color = s.color, shadow = "none", round = Skin:GetRound(set.owner) })
        b.Cooldown:SetHideCountdownNumbers(true)
    end
    b.Cooldown:SetDrawSwipe(a.swipe and not whole and style ~= "bar")
    if s.glow then
        Skin:SetRound(glow(b), Skin:GetRound(whole and set.owner or b))
        Skin:Border(b.glow, "accent.primary", 2)
        showGlow(b, false)
    end
end

---------------------------------------------------------------- the game's container
-- What the container fills in on a button of its own.
local function hook(b, s)
    if s.style == "icon" then b:SetIcon(b.Icon) end
    if s.style == "bar" then b:SetDurationBar(b.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime }) end
    if s.style ~= "fill" and s.style ~= "edge" then
        b:SetDurationCooldown(b.Cooldown)
        b:SetApplicationCount(b.Count)
    end
    if s.glow then for _, piece in ipairs(Skin:BorderPieces(b.glow)) do b:AddPandemicRegion(piece) end end
    if s.flash then b:AddAuraShownAnimation(flash(b)) end
end

-- ... and first of all takes its hands off, or it would go on filling in what the old look needed.
local function unhook(b)
    b:ClearIcon()
    b:ClearDurationBar()
    b:ClearDurationCooldown()
    b:ClearApplicationCount()
    b:ClearPandemicRegions()
    b:ClearAuraShownAnimations()
    b.Cooldown:Clear()
    b.Count:SetText("")
    if b.glow then showGlow(b, false) end
end

local function wear(set, b, s)
    unhook(b)
    paint(set, b, s)
    hook(b, s)
end

-- The looks that are out of date, as far as the game lets us.
local function restyle(set)
    local left
    for i, s in ipairs(set.spots) do
        if set.worn[i] ~= s then
            local ok, err = pcall(wear, set, set.buttons[i], s)
            if ok then set.worn[i] = s else left = true; ns:Debug("spots: " .. tostring(err)) end
        end
    end
    waiting[set] = left
end

local function openAgain()
    for set in pairs(waiting) do restyle(set) end
end
for _, ev in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ADDON_RESTRICTION_STATE_CHANGED" }) do
    ns.Events:On(ev, waiting, function() if next(waiting) then C_Timer.After(0, openAgain) end end)
end

local function container(set)
    if set.native == nil then
        local ok, c = pcall(CreateFrame, "AuraContainer", nil, set.owner, "CustomAuraContainerTemplate")
        set.native = ok and c or false
        if not ok then ns:Debug("spots: " .. tostring(c)); return end
        c:SetAllPoints(set.health)
        c:SetEditModePreviewEnabled(false)
    end
    return set.native or nil
end

local function watch(set)
    local c = set.native
    if not c then return end
    if set.unit then c:SetUnit(set.unit) end
    c:SetEnabled(set.unit ~= nil and #set.spots > 0)
end

local function live(set)
    local c = (#set.spots > 0 or set.native) and container(set)
    if not c then return end
    for i, s in ipairs(set.spots) do
        local key = tostring(i)
        if set.buttons[i] then
            c:SetAuraSlotFilterString(key, s.filter)
            c:SetAuraSlotCandidateFilters(key, { includeSpellIDs = s.ids })
            c:SetAuraSlotEnabled(key, true)
        else
            set.buttons[i] = c:AddAuraSlot(key, s.filter, {
                candidateFilters = { includeSpellIDs = s.ids },
                initializeFrame = function(b) M.DressAura(b); wear(set, b, s); set.worn[i] = s end,
            })
        end
    end
    for i = #set.spots + 1, #set.buttons do c:SetAuraSlotEnabled(tostring(i), false) end
    restyle(set)
    watch(set)
end

---------------------------------------------------------------- a button without a unit
local function fill(b, s, sample)
    if s.style == "icon" then
        b.Icon:SetTexture(sample.icon)
        Skin:ArtChanged(b.Icon)
    end
    b.Count:SetText((sample.count or 0) > 1 and sample.count or "")
    b.Cooldown:Clear()
    if sample.duration and s.style ~= "fill" and s.style ~= "edge" then
        b.Cooldown:SetCooldown(GetTime() - sample.elapsed, sample.duration)
    end
    if s.style == "bar" then
        b.bar:SetMinMaxValues(0, sample.duration or 1)
        b.bar:SetValue(sample.duration and sample.duration - sample.elapsed or 1)
    end
    if s.glow then showGlow(b, sample.glow and true or false) end
end

---------------------------------------------------------------- a set
function Set:Layout(spots, a)
    local one = Skin.Pixels(self.owner)
    if self.spots ~= spots or self.pixel ~= one then wipe(self.worn) end -- (another look, or the same on another scale)
    self.spots, self.a, self.pixel = spots, a, one
    if not self.owner.sample then ns.SafeCall(live, self) end
end

function Set:SetUnit(unit, who)
    if who == nil or Secret.IsSecret(who) then who = false end
    if unit == self.unit and who and who == self.who then return end
    local same = unit ~= nil and unit == self.unit
    self.unit, self.who = unit, who
    watch(self)
    if same and self.native then self.native:UpdateAllAuras() end -- somebody else took this place in the group
end

function Set:Samples(list)
    for i, s in ipairs(self.spots) do
        local b = self.buttons[i]
        if not b then
            b = CreateFrame("Frame", nil, self.owner)
            M.DressAura(b)
            self.buttons[i] = b
        end
        if self.worn[i] ~= s then paint(self, b, s); self.worn[i] = s end
        if list[i] then fill(b, s, list[i]) end
        b:SetShown(list[i] ~= nil)
    end
    for i = #self.spots + 1, #self.buttons do self.buttons[i]:Hide() end
end

function M.Spots(owner, health)
    return setmetatable({ owner = owner, health = health, spots = {}, buttons = {}, worn = {} }, Set)
end
