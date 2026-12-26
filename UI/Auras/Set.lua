local _, ns = ...
local Skin, Media, Secret, Looks = ns.Skin, ns.Media, ns.Secret, ns.AuraLooks

--[[ Auras on the game's own container. In a fight the game keeps to itself what somebody carries: an addon that asks for it gets
    an error. Its aura container can do the asking (CustomAuraContainerTemplate, Blizzard_AuraContainer): an aura slot shows the
    first aura that passes a filter string and a list of spell IDs, an aura group all that pass, side by side, on buttons we dress
    once. It also knows what we may not read: the time left, the type, and from when on a new cast loses nothing of it.

    A spot is one aura in a place of its own:
        { ids = { [774] = true } (nil: whatever passes the filter), filter = "HELPFUL|PLAYER", icon = its picture,
          within = seconds                      nothing that lasts longer, and nothing that lasts for ever
          sort =                                which one, if there are several (as in a row)
          glow = bool, flash = bool, color = { r, g, b, a }, alpha = number,
          types = bool | "purge"                coloured by the aura's type (an icon: a line around it); "purge": only a buff that
                                                can be purged or stolen
          missing = bool                        its picture in grey as long as the aura is not there (set:Missing)
          moves = bool                          goes along when the rows are moved (set:Shift)
          over = number                         on top of others in the same place
          look = { Paint, Hook, Fill }          a look of its own, made like ns.AuraLooks (then nothing below counts)
          style = "icon" | "square" | "bar"     in a place: point =, on = (point of the health bar, nil: the same), x =, y =,
                                                size =, length = (of a bar), line = the colour of its border (nil: the settings')
                  "fill"                        the filled part of the health bar in a colour (texture =, shade = { strength,
                                                reverse =, vertical = }, the lower slot = wins)
                  "wash" | "fade" | "edge" }    all of the health bar, or its lower part; a line around the frame (width =, halo = the
                                                width of a soft light around it)

    A row is every aura of a kind. The rows of a set follow one another, in lines of perRow icons:
        { size = of the largest icon, spacing =, perRow =, gap = more room before the next row, left = grows to the left,
          up = lines go up, point =, on =, x =, y =     which point of it hangs on which point of the health bar
          { filter =, ids = | hide = { [774] = true } (only these | not these), max =, size =, width = (nil: as high),
            sort = "game" | "name" | "time" | "last" (what ends last) | "unit" (what bosses do first),
            style = "icon" | "square", color = (of a square), look =,
            glow = bool, grey = bool, types = bool | "purge", newLine = bool,
            side = "foe" | "friend"             only on such units (set:SetUnit)
            tips = "always" | "ooc" }, … }      a tooltip under the mouse (nil: none, and the mouse belongs to the frame underneath)

    ns.AuraSet.New(owner, health, shape) -> set
                                           owner: the frame they lie on, health: its health bar (or whatever they hang on), shape:
                                           the frame whose corners and outline count (nil: the owner)
        set:Layout(spots, a, rows)         where and how they look; a: an aura settings table (zoom, border, timer, count). The
                                           same tables again mean that nothing changed
        set:SetUnit(unit, who, side)       whose auras (nil: nobody's); who: somebody else behind the same unit is read anew
        set:Read()                         all of them once more, for a unit the game sends no events about
        set:Missing(on)                    whether what is not there is shown in grey right now
        set:Shift(x, y)                    the rows, that much further to the right and up
        set:Clear()                        nobody's, and no signs
        set:Samples(list, lists)           a frame without a unit (previews, test frames):
                                           list[i] = { icon, duration, elapsed, count, glow, dispel, purge }, or nil for "not there";
                                           lists[r] = the icons of row r: { { …, dispel = "Magic" }, … }
        set.buttons[i], set.tiles[n]       the buttons of its spots, and of a sample's rows (tile.row = which)
    ns.AuraSet.built                       how many containers were made, how many had to wait, and the milliseconds it took

    A button the container made is out of bounds while auras are secret, so a new look waits until they are not. What a set
    looks for, whether it is on, and the unit may change at any time. A set makes its container when it first has a unit (frames
    for a focus or five bosses may wait all evening), in a fight too, and only a few rows of them in one picture: twenty enemies
    may come into view at once, and the game makes ten buttons for a row before the first aura is there. ]]
local Set = {}
Set.__index = Set

local WHITE = Media.textures.WHITE
local WHOLE = Looks.WHOLE
local NONE = {}
local waiting = {} -- sets whose look is not up to date yet

-- What the rows hang on: a frame over the health bar, which may move at any time (the game's container and its buttons may not).
function Set:Stand()
    if not self.stand then
        self.stand = CreateFrame("Frame", nil, self.owner)
        self.stand:SetAllPoints(self.health)
    end
    return self.stand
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
    Looks.Place(set, f, s)
    f:SetFrameLevel(f:GetFrameLevel() - 1)
    Looks.FrameIcon(f, set.a, s.size)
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
local function wear(set, b, s)
    local look = s.look or Looks
    Looks.Unhook(b)
    look.Paint(set, b, s)
    look.Hook(b, s)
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

local SORT = { game = { "Default" }, name = { "Name" }, time = { "Expiration" }, last = { "ExpirationOnly", "Reverse" },
    unit = { "UnitFrameDebuff" } }
local function order(sort)
    local by = SORT[sort or "game"]
    return AuraContainerSortMethod[by[1]], AuraContainerSortDirection[by[2] or "Normal"]
end

local function liveSpots(set, c)
    local buttons = set.theirs
    for i, s in ipairs(set.spots) do
        local key, filters, method, direction = tostring(i), { includeSpellIDs = s.ids, maxDuration = s.within }, order(s.sort)
        if buttons[i] then
            c:SetAuraSlotFilterString(key, s.filter)
            c:SetAuraSlotCandidateFilters(key, filters)
            c:SetAuraSlotSortMethod(key, method, direction)
            c:SetAuraSlotEnabled(key, true)
        else
            buttons[i] = c:AddAuraSlot(key, s.filter, { candidateFilters = filters, sortMethod = method, sortDirection = direction,
                initializeFrame = function(b) wear(set, b, s) end })
        end
        set.want[buttons[i]] = s
    end
    for i = #set.spots + 1, #buttons do c:SetAuraSlotEnabled(tostring(i), false) end
end

---------------------------------------------------------------- rows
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
    b:SetSize(row.width or row.size, row.size)
    b:EnableMouse(false)
    b:SetIcon(b.bare)
end

local function anchor(set, frame)
    local rows = set.rows
    frame:ClearAllPoints()
    frame:SetPoint(rows.point, set:Stand(), rows.on, rows.x, rows.y)
end

local function lineSize(rows) return rows.perRow * (rows.size + rows.spacing) - rows.spacing end

local function flow(set, c)
    local rows, D = set.rows, AnchorUtil.FlowDirection
    anchor(set, c)
    c:SetFlowLayoutAnchorPoint((rows.up and "BOTTOM" or "TOP") .. (rows.left and "RIGHT" or "LEFT"))
    c:SetFlowLayoutGrowthDirection(rows.left and D.Left or D.Right, rows.up and D.Up or D.Down)
    c:SetFlowLayoutMaximumLineSize(lineSize(rows))
end

-- Whether row r counts for the unit the set watches now.
local function counts(set, r)
    local row = set.rows[r]
    return row ~= nil and (row.side == nil or set.side == nil or row.side == set.side)
end

-- A row the set does not have yet costs ten buttons: one is always made, more of them as long as this picture has time (set.stop).
-- set.more: some are left for the next picture. (Row after row, for the game puts them in the order they came.)
local function liveRows(set, c)
    local rows, made = set.rows, false
    set.more = nil
    if #rows > 0 then flow(set, c) end
    for r, row in ipairs(rows) do
        local key = "row" .. r
        local filters = { includeSpellIDs = row.ids, excludeSpellIDs = row.hide }
        local method, direction = order(row.sort)
        local space = rows.spacing
        local layout = { elementSpacing = space, lineSpacing = space, groupSpacing = rows.gap, groupLineSpacing = space,
            forceNewLine = row.newLine or false, elementWidth = row.width or row.size, elementHeight = row.size }
        if set.lines[r] then
            c:SetAuraGroupFilterString(key, row.filter)
            c:SetAuraGroupCandidateFilters(key, filters)
            c:SetAuraGroupMaxFrameCount(key, row.max)
            c:SetAuraGroupSortMethod(key, method, direction)
            c:SetAuraGroupLayout(key, layout)
            for i, b in ipairs(set.lines[r]) do if needed(i, row) then set.want[b] = row end end
        elseif made and GetTimePreciseSec() >= set.stop then
            set.more = true
            break
        else
            made = true
            set.lines[r] = {}
            c:AddAuraGroup(key, row.filter, { maxFrameCount = row.max, candidateFilters = filters, sortMethod = method,
                sortDirection = direction, layout = layout, initializeFrame = function(b) born(set, r, b) end })
            if #set.lines[r] > 0 then BATCH = BATCH or #set.lines[r] end
        end
    end
    for r in ipairs(set.lines) do c:SetAuraGroupEnabled("row" .. r, counts(set, r)) end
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

---------------------------------------------------------------- one after another
local ENOUGH = 4 -- milliseconds of making containers in one frame; whoever comes after that waits for the next one
local built = { sets = 0, waited = 0, ms = 0, longest = 0 }
local spent, queue, builder = 0, {}, CreateFrame("Frame")
builder:Hide()

local function wait(set, first)
    set.later = true
    if set.queued then return end
    set.queued = true
    table.insert(queue, first and 1 or #queue + 1, set)
end

-- Brings a set up to date; what is new costs time, and the rest of its rows may have to wait.
local function build(set)
    local from, new = GetTimePreciseSec(), set.native == nil
    set.later, set.more, set.stop = nil, nil, from + (ENOUGH - spent) / 1000
    ns.SafeCall(live, set)
    local ms = (GetTimePreciseSec() - from) * 1000
    spent = spent + ms
    built.sets, built.ms, built.longest = built.sets + (new and 1 or 0), built.ms + ms, math.max(built.longest, ms)
    if set.more then wait(set, true) end -- (one that is begun is finished before the next)
    builder:Show()
end

builder:SetScript("OnUpdate", function(self)
    spent = 0
    while queue[1] and spent < ENOUGH do
        local set = table.remove(queue, 1)
        set.queued = nil
        if set.unit and set.later then build(set) end
    end
    if not queue[1] and spent == 0 then self:Hide() end
end)

-- A set that has its container is brought up to date at once.
local function start(set)
    if set.native ~= nil or spent < ENOUGH then return build(set) end
    if not set.queued then built.waited = built.waited + 1 end
    wait(set)
end

---------------------------------------------------------------- a frame without a unit
-- Button i of ours in a list, wearing a look.
local function ownButton(set, list, i, parent, s)
    local b = list[i]
    if not b then
        b = CreateFrame("Frame", nil, parent)
        list[i] = b
    end
    local look = s.look or Looks
    if set.worn[b] ~= s then look.Paint(set, b, s); set.worn[b] = s end
    return b
end

-- Where the icons of rows go, as the game's layout puts them (AnchorUtil.ApplyFlowLayout): how[r] of them in row r
-- -> { { x, y }, … } from the corner they grow from, and the room they take
local function placesIn(rows, how)
    local out, wide, high, x, y, tall = {}, 0, 0, 0, 0, 0
    local line, space = lineSize(rows), rows.spacing
    local function nextLine() x, y, tall = 0, y + tall + space, 0 end
    for r, row in ipairs(rows) do
        local w = row.width or row.size
        if #out > 0 and how[r] > 0 then
            if row.newLine then nextLine()
            elseif rows.gap > 0 then
                if x > 0 and x + rows.gap > line then nextLine() else x = x + rows.gap end
            end
        end
        for _ = 1, how[r] do
            if x > 0 and x + w > line then nextLine() end
            out[#out + 1] = { x, y }
            wide, high = math.max(wide, x + w), math.max(high, y + row.size)
            x, tall = x + w + space, math.max(tall, row.size)
        end
    end
    return out, wide, high
end

-- The samples of a row in the order the game would give the auras: what is over first, or by name (of the picture).
local ORDER = {
    time = function(a) return (a.duration or math.huge) - (a.elapsed or 0) end,
    name = function(a) return tostring(a.icon):match("[^_]+$") end,
}
local function sorted(list, by)
    local key, out = ORDER[by], {}
    for i, aura in ipairs(list) do out[i] = { aura, key and key(aura), i } end
    if key then
        table.sort(out, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[3] < b[3] end)
    end
    for i, e in ipairs(out) do out[i] = e[1] end
    return out
end

local function sampleRows(set, given)
    local rows, how, n, any, lists = set.rows, {}, 0, 0, {}
    for r, row in ipairs(rows) do
        lists[r] = sorted(given[r] or NONE, row.sort)
        how[r] = math.min(row.max, #lists[r])
        any = any + how[r]
    end
    if any > 0 then
        local places, wide, high = placesIn(rows, how)
        if not set.tray then set.tray = CreateFrame("Frame", nil, set.owner) end
        set.tray:SetSize(wide, high)
        anchor(set, set.tray)
        local corner = (rows.up and "BOTTOM" or "TOP") .. (rows.left and "RIGHT" or "LEFT")
        for r, row in ipairs(rows) do
            local look = row.look or Looks
            for i = 1, how[r] do
                n = n + 1
                local b, x, y = ownButton(set, set.tiles, n, set.tray, row), unpack(places[n])
                b:ClearAllPoints()
                b:SetPoint(corner, set.tray, corner, rows.left and -x or x, rows.up and y or -y)
                look.Fill(b, row, lists[r][i])
                b.row = row
                b:Show()
            end
        end
    end
    for i = n + 1, #set.tiles do set.tiles[i]:Hide() end
end

---------------------------------------------------------------- a set
-- A frame may wear samples for a while (Test frames): then the game's container rests, and ours are gone when it is over.
local function setMode(set, sample)
    if set.sample == sample then return false end
    set.sample = sample
    set.buttons = sample and set.ours or set.theirs
    if sample then
        set.unit, set.who = nil, nil
        watch(set)
    else
        for _, b in ipairs(set.ours) do b:Hide() end
        for _, b in ipairs(set.tiles) do b:Hide() end
    end
    return true
end

function Set:Layout(spots, a, rows)
    local one, turned = Skin.Pixels(self.owner), setMode(self, self.owner.sample and true or false)
    rows = rows or NONE
    if spots == self.spots and rows == self.rows and a == self.a and one == self.pixel and not turned then return end
    if a ~= self.a or one ~= self.pixel then wipe(self.worn) end -- (the same look in another profile, or on another scale)
    self.spots, self.rows, self.a, self.pixel = spots, rows, a, one
    drawSigns(self)
    showSigns(self)
    if self.sample then return end
    if self.unit or self.native then start(self) else self.later = true end
end

function Set:Read()
    if self.native and self.unit then self.native:UpdateAllAuras() end
end

function Set:SetUnit(unit, who, side)
    if setMode(self, false) then self.later = true end
    if who == nil or Secret.IsSecret(who) then who = false end
    local first = unit and self.later
    if not first and unit == self.unit and who and who == self.who and side == self.side then return end
    local same = unit ~= nil and unit == self.unit
    self.unit, self.who = unit, who
    if side ~= self.side then
        self.side = side
        for r in ipairs(self.native and self.lines or NONE) do self.native:SetAuraGroupEnabled("row" .. r, counts(self, r)) end
    end
    if first then
        start(self)
    else
        watch(self)
        if same then self:Read() end -- somebody else took this place in the group
    end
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
    local f = self:Stand()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", self.health, "TOPLEFT", x, y)
    f:SetPoint("BOTTOMRIGHT", self.health, "BOTTOMRIGHT", x, y)
end

function Set:Samples(list, lists)
    setMode(self, true)
    for i, s in ipairs(self.spots) do
        local b, look = ownButton(self, self.ours, i, self.owner, s), s.look or Looks
        if list[i] then look.Fill(b, s, list[i]) end
        b:SetShown(list[i] ~= nil)
    end
    for i = #self.spots + 1, #self.ours do self.ours[i]:Hide() end
    showSigns(self, list)
    sampleRows(self, lists or NONE)
end

function Set:Clear()
    self:Missing(false)
    if self.owner.sample then self:Samples(NONE, NONE) else self:SetUnit(nil) end
end

ns.AuraSet = { Places = placesIn, built = built }
function ns.AuraSet.New(owner, health, shape)
    local theirs = {}
    return setmetatable({ owner = owner, health = health, shape = shape or owner, missing = false, sample = false, x = 0, y = 0,
        spots = NONE, rows = NONE, buttons = theirs, theirs = theirs, ours = {}, signs = {}, lines = {}, tiles = {}, want = {},
        worn = {} }, Set)
end
