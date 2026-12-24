local _, ns = ...
local Skin, Media, Secret = ns.Skin, ns.Media, ns.Secret
local M = ns.modules.UnitFrames

--[[ Auras on the game's own container. In a fight the game keeps to itself which auras somebody carries, so no addon can look
    for one by its spell, leave one out or put them in order. Its aura container can (CustomAuraContainerTemplate,
    Blizzard_AuraContainer): an aura slot shows the first aura that passes a filter string and a list of spell IDs, an aura
    group all that pass, side by side, on buttons we dress once. It also knows what we may not read: the time left, and from
    when on a new cast loses nothing of it.

    A spot is one aura in a place of its own:
        { ids = { [774] = true } (nil: whatever passes the filter), filter = "HELPFUL|PLAYER", icon = its picture,
          glow = bool, flash = bool, color = { r, g, b, a },
          missing = bool                        its picture in grey as long as the aura is not there (set:Missing)
          moves = bool                          goes along when the rows are moved (set:Shift)
          style = "icon" | "square" | "bar"     in a place: point =, on = (point of the health bar, nil: the same), x =, y =,
                                                size =, length = (of a bar)
                  "fill" | "edge" }             the colour of the health bar (texture =, shade = { strength, reverse =, vertical = },
                                                the lower slot = wins), a line around the frame

    A row is every aura of a kind. The rows of a set follow one another, in lines of perRow icons:
        { size =, spacing =, perRow =, gap = more room before the next row, left = grows to the left, up = lines go up,
          point =, on =, x =, y =               which point of it hangs on which point of the health bar
          { filter =, max =, sort = "game" | "name" | "time", hide = { [774] = true }, style = "icon", size =, glow = bool,
            grey = bool, types = bool }, … }    types: an edge in the colour of the aura's type

    M.Spots(owner, health, shape) -> set   owner: the frame they lie on, health: its health bar, shape: the frame whose corners
                                           and outline count (nil: the owner)
        set:Layout(spots, a, rows)         where and how they look; a: an aura settings table (zoom, border, timer, count). The
                                           same tables again mean that nothing changed
        set:SetUnit(unit, who)             whose auras (nil: nobody's); who: somebody else behind the same unit is read anew
        set:Missing(on)                    whether what is not there is shown in grey right now
        set:Shift(x, y)                    the rows, that much further to the right and up
        set:Clear()                        nobody's, and no signs
        set:Samples(list, lists)           a frame without a unit (previews, test frames):
                                           list[i] = { icon, duration, elapsed, count, glow }, or nil for "not there";
                                           lists[r] = the icons of row r: { { …, dispel = "Magic" }, … }

    A button the container made is out of bounds while auras are secret, so a new look waits until they are not. What a set
    looks for, whether it is on, and the unit may change at any time. None of it takes the mouse: a click, and the player under
    the mouse, belong to the frame underneath. ]]
local Set = {}
Set.__index = Set

local WHITE = Media.textures.WHITE
-- over the owner: the first right on the health (kept free there), bars under the texts, the rest on top
local FILL_LEVEL, BAR_LEVEL, LEVEL = 2, 6, 7
local WHOLE = { fill = true, edge = true } -- looks without a place of their own
M.WHOLE_LOOKS = WHOLE
local BARE = { style = "none", shadow = "none" }
local EDGE = 2
local NONE = {}
local waiting = {} -- sets whose look is not up to date yet

---------------------------------------------------------------- the parts of a button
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

-- (colours of several spots lie on the same frame level: their sublevels say which one is on top)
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
-- What the rows hang on: a frame over the health bar, which may move at any time (the game's container and its buttons may not).
local function stand(set)
    if not set.stand then
        set.stand = CreateFrame("Frame", nil, set.owner)
        set.stand:SetAllPoints(set.health)
    end
    return set.stand
end

local function place(set, b, s)
    b:SetFrameLevel(set.owner:GetFrameLevel() + (s.style == "fill" and FILL_LEVEL or s.style == "bar" and BAR_LEVEL or LEVEL))
    if WHOLE[s.style] then
        b:ClearAllPoints()
        b:SetAllPoints(s.style == "fill" and set.health or set.shape)
        return
    end
    b:SetSize(s.style == "bar" and s.length or s.size, s.size)
    if s.point then -- (in a row the game puts them side by side)
        b:ClearAllPoints()
        b:SetPoint(s.point, s.moves and stand(set) or set.health, s.on or s.point, s.x, s.y)
    end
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
        tint(set, b, s.slot):SetTexture(s.texture or WHITE)
        b.tint:SetAllPoints(set.health:GetStatusBarTexture())
        b.tint:SetVertexColor(c.r, c.g, c.b, c.a or 1)
        local shade = s.shade or NONE
        Skin:LiveEdge(set.health, b.shade, shade[1], { line = false, reverse = shade.reverse, vertical = shade.vertical })
    end
    b.Icon:SetShown(style == "icon" or style == "square")
    if b.bar then b.bar:SetShown(style == "bar") end
    if b.tint and style ~= "fill" then b.tint:Hide(); b.shade:Hide() elseif b.tint then b.tint:Show() end
end

-- A spot or a row's icon on a button of ours or of the container's.
local function paint(set, b, s)
    local a, style = set.a, s.style
    local whole = WHOLE[style]
    if not b.dressed then M.DressAura(b) end
    if s.types then M.TypeEdge(b) end
    place(set, b, s)
    M.StyleAuraButton(b, a, s.size)
    b:EnableMouse(false)
    b.Icon:SetVertexColor(1, 1, 1, 1)
    b.Icon:SetDesaturated(s.grey and true or false)
    tone(set, b, s)
    if style == "icon" and s.icon then Skin:KeepArt(s.icon) end
    if whole then
        Skin:BorderSpec(b, style == "fill" and BARE
            or { style = "solid", size = EDGE, color = s.color, shadow = "none", round = Skin:GetRound(set.shape) })
        b.Cooldown:SetHideCountdownNumbers(true)
    end
    b.Cooldown:SetDrawSwipe(a.swipe and not whole and style ~= "bar")
    if s.glow then
        Skin:SetRound(glow(b), Skin:GetRound(whole and set.shape or b))
        Skin:Border(b.glow, "accent.primary", 2)
        showGlow(b, false)
    end
end

---------------------------------------------------------------- what is not there
-- The picture of an aura in grey, right under the button that covers it as soon as it is there.
local function sign(set, i, s)
    local f = set.signs[i]
    if not f then
        f = CreateFrame("Frame", nil, set.owner)
        f.Icon = f:CreateTexture(nil, "ARTWORK")
        f.Icon:SetAllPoints()
        Skin:ClipIcon(f, f.Icon)
        set.signs[i] = f
    end
    place(set, f, s)
    f:SetFrameLevel(f:GetFrameLevel() - 1)
    M.FrameIcon(f, set.a, s.size)
    local icon, c = s.style == "icon", s.color
    f.Icon:SetTexture(icon and s.icon or WHITE)
    f.Icon:SetDesaturated(icon)
    if icon then f.Icon:SetVertexColor(0.5, 0.5, 0.5, 1); Skin:ArtChanged(f.Icon)
    else f.Icon:SetVertexColor(c.r * 0.25, c.g * 0.25, c.b * 0.25, 0.9) end
end

local function drawSigns(set)
    for i, s in ipairs(set.spots) do
        if s.missing and s.icon and not WHOLE[s.style] then sign(set, i, s) end
    end
end

-- there(i): the aura of spot i is on a sample (on a unit its button lies over the sign)
local function showSigns(set, there)
    for i, f in pairs(set.signs) do
        local s = set.spots[i]
        f:SetShown(set.missing and s and s.missing and s.icon and not WHOLE[s.style] and not (there and there[i]) or false)
    end
end

---------------------------------------------------------------- the game's container
-- What the container fills in on a button of its own.
local function hook(b, s)
    if s.style == "icon" then b:SetIcon(b.Icon) end
    if s.style == "bar" then b:SetDurationBar(b.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime }) end
    if not WHOLE[s.style] then
        b:SetDurationCooldown(b.Cooldown)
        b:SetApplicationCount(b.Count)
    end
    if s.types then
        b:AddDispelTypeTexture(b.Dispel, { style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
            customDispelColorCurve = M.DispelCurve() })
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
    b:ClearDispelTypeTextures()
    b:ClearPandemicRegions()
    b:ClearAuraShownAnimations()
    if not b.dressed then return end
    b.Cooldown:Clear()
    b.Count:SetText("")
    if b.Dispel then b.Dispel:Hide() end
    if b.glow then showGlow(b, false) end
end

local function wear(set, b, s)
    unhook(b)
    paint(set, b, s)
    hook(b, s)
    set.worn[b] = s
end

-- The looks that are out of date, as far as the game lets us.
local function restyle(set)
    local left
    for b, s in pairs(set.want) do
        if set.worn[b] ~= s then
            local ok, err = pcall(wear, set, b, s)
            if not ok then left = true; ns:Debug("spots: " .. tostring(err)) end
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
    c:SetEnabled(set.unit ~= nil and #set.spots + #set.rows > 0)
end

local function liveSpots(set, c)
    for i, s in ipairs(set.spots) do
        local key = tostring(i)
        if set.buttons[i] then
            c:SetAuraSlotFilterString(key, s.filter)
            c:SetAuraSlotCandidateFilters(key, { includeSpellIDs = s.ids })
            c:SetAuraSlotEnabled(key, true)
        else
            set.buttons[i] = c:AddAuraSlot(key, s.filter, { candidateFilters = { includeSpellIDs = s.ids },
                initializeFrame = function(b) wear(set, b, s) end })
        end
        set.want[set.buttons[i]] = s
    end
    for i = #set.spots + 1, #set.buttons do c:SetAuraSlotEnabled(tostring(i), false) end
end

---------------------------------------------------------------- rows
local SORT = { game = "Default", name = "Name", time = "Expiration" }
local BATCH -- how many buttons the game makes for a row at a time (seen at the first one)

-- The game takes a row's buttons from the end of a batch: with a limit the first ones are never shown.
local function needed(i, row) return not BATCH or -i % BATCH < row.max end

-- A button the game has just made for row r. One that is never shown gets its picture and nothing else.
local function born(set, r, b)
    local line, row = set.lines[r], set.rows[r]
    line[#line + 1] = b
    if needed(#line, row) then
        wear(set, b, row)
        set.want[b] = row
        return
    end
    b.bare = b:CreateTexture(nil, "ARTWORK")
    b.bare:SetAllPoints()
    b:SetSize(row.size, row.size)
    b:EnableMouse(false)
    b:SetIcon(b.bare)
end

local function anchor(set, frame)
    local rows = set.rows
    frame:ClearAllPoints()
    frame:SetPoint(rows.point, stand(set), rows.on, rows.x, rows.y)
end

local function flow(set, c)
    local rows, D = set.rows, AnchorUtil.FlowDirection
    anchor(set, c)
    c:SetFlowLayoutAnchorPoint((rows.up and "BOTTOM" or "TOP") .. (rows.left and "RIGHT" or "LEFT"))
    c:SetFlowLayoutGrowthDirection(rows.left and D.Left or D.Right, rows.up and D.Up or D.Down)
    c:SetFlowLayoutMaximumLineSize(rows.perRow * (rows.size + rows.spacing) - rows.spacing)
end

local function liveRows(set, c)
    local rows = set.rows
    if #rows > 0 then flow(set, c) end
    for r, row in ipairs(rows) do
        local key = "row" .. r
        local filters = { excludeSpellIDs = row.hide }
        local sort, normal = AuraContainerSortMethod[SORT[row.sort]], AuraContainerSortDirection.Normal
        local layout = { elementSpacing = rows.spacing, lineSpacing = rows.spacing, groupSpacing = rows.gap, elementWidth = rows.size,
            elementHeight = rows.size }
        if set.lines[r] then
            c:SetAuraGroupFilterString(key, row.filter)
            c:SetAuraGroupCandidateFilters(key, filters)
            c:SetAuraGroupMaxFrameCount(key, row.max)
            c:SetAuraGroupSortMethod(key, sort, normal)
            c:SetAuraGroupLayout(key, layout)
            c:SetAuraGroupEnabled(key, true)
            for i, b in ipairs(set.lines[r]) do if needed(i, row) then set.want[b] = row end end
        else
            set.lines[r] = {}
            c:AddAuraGroup(key, row.filter, { maxFrameCount = row.max, candidateFilters = filters, sortMethod = sort,
                sortDirection = normal, layout = layout, initializeFrame = function(b) born(set, r, b) end })
            BATCH = BATCH or #set.lines[r]
        end
    end
    for r = #rows + 1, #set.lines do c:SetAuraGroupEnabled("row" .. r, false) end
end

local function live(set)
    local c = (#set.spots + #set.rows > 0 or set.native) and container(set)
    if not c then return end
    wipe(set.want)
    liveSpots(set, c)
    liveRows(set, c)
    restyle(set)
    watch(set)
end

---------------------------------------------------------------- a frame without a unit
local function fill(b, s, sample)
    if s.style == "icon" then
        b.Icon:SetTexture(sample.icon)
        Skin:ArtChanged(b.Icon)
    end
    b.Count:SetText((sample.count or 0) > 1 and sample.count or "")
    b.Cooldown:Clear()
    if sample.duration and not WHOLE[s.style] then
        b.Cooldown:SetCooldown(GetTime() - sample.elapsed, sample.duration)
    end
    if s.style == "bar" then
        b.bar:SetMinMaxValues(0, sample.duration or 1)
        b.bar:SetValue(sample.duration and sample.duration - sample.elapsed or 1)
    end
    if s.types then
        local r, g, bl = ns.Util.DispelColor(sample.dispel)
        b.Dispel:SetShown(r ~= nil)
        if r then b.Dispel:SetVertexColor(r, g, bl, 1) end
    end
    if s.glow then showGlow(b, sample.glow and true or false) end
end

-- Button i of ours in a list, wearing a look.
local function ownButton(set, list, i, parent, s)
    local b = list[i]
    if not b then
        b = CreateFrame("Frame", nil, parent)
        list[i] = b
    end
    if set.worn[b] ~= s then paint(set, b, s); set.worn[b] = s end
    return b
end

-- Where the icons of rows go, as the game's layout puts them (AnchorUtil.ApplyFlowLayout): counts[r] of them in row r
-- -> { { x, y }, … } from the corner they grow from, and the room they take
function M.RowPlaces(rows, counts)
    local out, wide, high, x, y = {}, 0, 0, 0, 0
    local step = rows.size + rows.spacing
    local line = rows.perRow * step - rows.spacing
    for r in ipairs(rows) do
        if x > 0 and counts[r] > 0 and rows.gap > 0 then
            x = x + rows.gap
            if x > line then x, y = 0, y + step end
        end
        for _ = 1, counts[r] do
            if x > 0 and x + rows.size > line then x, y = 0, y + step end
            out[#out + 1] = { x, y }
            wide, high, x = math.max(wide, x + rows.size), math.max(high, y + rows.size), x + step
        end
    end
    return out, wide, high
end

local function sampleRows(set, lists)
    local rows, counts, n, any = set.rows, {}, 0, 0
    for r, row in ipairs(rows) do
        counts[r] = math.min(row.max, #(lists[r] or NONE))
        any = any + counts[r]
    end
    if any > 0 then
        local places, wide, high = M.RowPlaces(rows, counts)
        if not set.tray then set.tray = CreateFrame("Frame", nil, set.owner) end
        set.tray:SetSize(wide, high)
        anchor(set, set.tray)
        local corner = (rows.up and "BOTTOM" or "TOP") .. (rows.left and "RIGHT" or "LEFT")
        for r, row in ipairs(rows) do
            for i = 1, counts[r] do
                n = n + 1
                local b, x, y = ownButton(set, set.tiles, n, set.tray, row), unpack(places[n])
                b:ClearAllPoints()
                b:SetPoint(corner, set.tray, corner, rows.left and -x or x, rows.up and y or -y)
                fill(b, row, lists[r][i])
                b:Show()
            end
        end
    end
    for i = n + 1, #set.tiles do set.tiles[i]:Hide() end
end

---------------------------------------------------------------- a set
function Set:Layout(spots, a, rows)
    local one = Skin.Pixels(self.owner)
    rows = rows or NONE
    if spots == self.spots and rows == self.rows and a == self.a and one == self.pixel then return end
    if a ~= self.a or one ~= self.pixel then wipe(self.worn) end -- (the same look in another profile, or on another scale)
    self.spots, self.rows, self.a, self.pixel = spots, rows, a, one
    drawSigns(self)
    showSigns(self)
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

function Set:Missing(on)
    on = on and true or false
    if on == self.missing then return end
    self.missing = on
    showSigns(self)
end

function Set:Shift(x, y)
    if x == self.x and y == self.y then return end
    self.x, self.y = x, y
    local f = stand(self)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", self.health, "TOPLEFT", x, y)
    f:SetPoint("BOTTOMRIGHT", self.health, "BOTTOMRIGHT", x, y)
end

function Set:Samples(list, lists)
    for i, s in ipairs(self.spots) do
        local b = ownButton(self, self.buttons, i, self.owner, s)
        if list[i] then fill(b, s, list[i]) end
        b:SetShown(list[i] ~= nil)
    end
    for i = #self.spots + 1, #self.buttons do self.buttons[i]:Hide() end
    showSigns(self, list)
    sampleRows(self, lists or NONE)
end

function Set:Clear()
    self:Missing(false)
    if self.owner.sample then self:Samples(NONE, NONE) else self:SetUnit(nil) end
end

function M.Spots(owner, health, shape)
    return setmetatable({ owner = owner, health = health, shape = shape or owner, missing = false, x = 0, y = 0, spots = NONE, rows = NONE,
        buttons = {}, signs = {}, lines = {}, tiles = {}, want = {}, worn = {} }, Set)
end
