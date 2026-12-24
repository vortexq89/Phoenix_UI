local _, ns = ...
local M = ns.modules.NamePlates
local UF = ns.modules.UnitFrames

--[[ The auras of a plate, on the game's own aura container (Spots.lua in Unit Frames): in fights too, without reading one.

    the row      what Auras > Debuffs picks, over the name: crowd control first, then the debuffs, without the spells you never
                 want to see and those with a place of their own. "Each of my spells in its own place" gives every spell you
                 fight with a fixed place in that line instead (crowd control goes over it)
    the buffs    of an enemy, left of the bar
    indicators   four signs of your own choice, beside the bar or on it (Picks.lua in Unit Frames)

    M:AurasOf(kind) -> { spots =, rows =, buffs = }   what a plate of that kind shows: the same tables until something changes
                                                      (M.ResetAuras); .left, .right = the room its indicators take beside the bar,
                                                      .above = the first line over the name, from the bar's middle
    M:LayoutAuras(p) / M:UpdateAuras(p)               their look on a plate / whose auras they are (or a sample's) ]]
local CC_MOST = 2
local NONE = {}
local ALIGN = { CENTER = { "BOTTOM", "CENTER" }, LEFT = { "BOTTOMLEFT", "LEFT" }, RIGHT = { "BOTTOMRIGHT", "RIGHT" } }

-- Filter strings for a row's choice (AuraUtil.AuraFilters).
M.DEBUFF_FILTERS = {
    mine = "HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY", important = "HARMFUL|IMPORTANT",
    all = "HARMFUL|INCLUDE_NAME_PLATE_ONLY", off = nil,
}
M.BUFF_FILTERS = { purgeable = "HELPFUL|RAID_PLAYER_DISPELLABLE", important = "HELPFUL|IMPORTANT", all = "HELPFUL", off = nil }
M.CC_FILTER = "HARMFUL|CROWD_CONTROL"
-- what an indicator can look for besides spells you pick: { filter, its picture on a sample plate }
M.INDICATOR_KINDS = { cc = { M.CC_FILTER, "sheep" }, purge = { M.BUFF_FILTERS.purgeable, "shield" } }

local cache = {}
function M.ResetAuras() wipe(cache) end

-- How debuffs show: each spell in its place needs spells the game knows.
function M.DebuffMode(a)
    return a.debuffs == "spells" and #UF.DebuffSpells() == 0 and "mine" or a.debuffs
end

---------------------------------------------------------------- what a plate shows
local function indicators(out, s, kind)
    local texture, shade = M:BarTexture(kind), { s.gradient, reverse = s.reverse }
    for slot, ind in ipairs(s.indicators) do
        local def = M.INDICATOR_KINDS[ind.kind]
        if ind.kind == "spells" then
            UF.IndicatorSpots(out, ind, { slot = slot, texture = texture, shade = shade,
                filter = kind == "enemy" and "HARMFUL|INCLUDE_NAME_PLATE_ONLY" or "HELPFUL" })
        elseif def then
            local point, x, y = UF.IndicatorOffset(ind, 1)
            UF.KeepApart(out, { filter = def[1], sample = def[2], point = point, x = x, y = y, size = ind.size, length = ind.length,
                style = ind.style, color = ind.color, texture = texture, shade = shade, slot = slot }, ind)
        end
    end
end

-- How far indicators reach out beside the bar, on its line: badges, the raid marker and the buffs go on from there.
local function roomBeside(spots, side)
    local room, out = 0, side == "LEFT" and -1 or 1
    for _, s in ipairs(spots) do
        local wide = s.style == "bar" and s.length or s.size
        if s.point == side and not UF.WHOLE_LOOKS[s.style] and s.x * out >= wide and math.abs(s.y) < s.size then
            room = math.max(room, s.x * out)
        end
    end
    return room
end

-- [spellID] = true: the spells you never want to see, and those with a place of their own
local function hidden(a, spots)
    local out = {}
    for _, id in ipairs(UF.SpellsIn(a.hide)) do for aura in pairs(UF.AuraIDs(id)) do out[aura] = true end end
    for _, s in ipairs(spots) do
        for aura in pairs(not UF.WHOLE_LOOKS[s.style] and s.ids or {}) do out[aura] = true end
    end
    return out
end

-- Each spell you fight with in its own place, line by line from the middle or from one end of the bar.
local function ownPlaces(out, a, hide, y)
    local at, step, list = ALIGN[a.align], a.size + a.spacing, {}
    for _, s in ipairs(UF.DebuffSpells()) do
        if #list < a.max and not hide[s.id] then list[#list + 1] = s.id end
    end
    for i, id in ipairs(list) do
        local col, line = (i - 1) % a.perRow, math.floor((i - 1) / a.perRow)
        local x = col * step
        if a.align == "CENTER" then x = x - (math.min(a.perRow, #list - line * a.perRow) - 1) * step / 2
        elseif a.align == "RIGHT" then x = -x end
        out[#out + 1] = UF.SpellSpot({ id }, { filter = M.DEBUFF_FILTERS.mine, point = at[1], on = at[2], x = x, y = y + line * step,
            size = a.size, glow = a.glow, missing = a.missing, types = a.dispel, moves = true })
    end
    return math.ceil(#list / a.perRow) * step
end

local function debuffRows(s, spots, y, hide)
    local a, at = s.auras, ALIGN[s.auras.align]
    local rows = { size = a.size, spacing = a.spacing, perRow = a.perRow, gap = a.spacing, up = true, left = a.align == "RIGHT",
        point = at[1], on = at[2], x = 0, y = y }
    local function add(sample, filter, max, grey)
        rows[#rows + 1] = { sample = sample, filter = filter, max = max, sort = a.order, hide = hide, style = "icon", size = a.size,
            glow = a.glow and not grey, grey = grey, types = a.dispel }
    end
    local apart = false -- crowd control has an indicator
    for _, spot in ipairs(spots) do apart = apart or spot.filter == M.CC_FILTER end
    if a.cc and not apart then add("cc", M.CC_FILTER, CC_MOST) end
    local filter = M.DEBUFF_FILTERS[M.DebuffMode(a)]
    if not filter then return rows end
    if a.cc or apart then filter = filter .. "|!CROWD_CONTROL" end
    if a.desat and not filter:find("PLAYER", 1, true) then
        add("debuffs", filter .. "|PLAYER", a.max)
        add("others", filter .. "|!PLAYER", a.max, true)
    else
        add("debuffs", filter, a.max)
    end
    return rows
end

local function buffRow(s, kind)
    local a, filter = s.auras, kind == "enemy" and M.BUFF_FILTERS[s.auras.buffs]
    return { size = a.buffSize, spacing = a.spacing, perRow = a.buffMax, gap = 0, left = true, point = "RIGHT", on = "LEFT",
        x = -4, y = 0,
        filter and { sample = "buffs", filter = filter, max = a.buffMax, sort = a.order, style = "icon", size = a.buffSize } or nil }
end

function M:AurasOf(kind)
    local s = self:Style(kind)
    if cache[kind] and cache[kind].style == s then return cache[kind] end -- (another profile has other tables)
    local spots = {}
    local above = M.Geometry(s).auras
    local y = above
    indicators(spots, s, kind)
    local hide = hidden(s.auras, spots)
    if M.DebuffMode(s.auras) == "spells" then y = y + ownPlaces(spots, s.auras, hide, y) end
    cache[kind] = { style = s, spots = spots, rows = debuffRows(s, spots, y, hide), buffs = buffRow(s, kind), above = above,
        left = roomBeside(spots, "LEFT"), right = roomBeside(spots, "RIGHT") }
    return cache[kind]
end

---------------------------------------------------------------- on a plate
-- A kind has its own icons on a plate: what turns from friend to foe in a fight can wear them at once.
local function setsOf(p, kind)
    if not p.auras[kind] then
        p.auras[kind] = { main = UF.Spots(p, p.Health, p.Health), buffs = UF.Spots(p, p.Health, p.Health) }
    end
    return p.auras[kind]
end

function M:LayoutAuras(p)
    for kind, sets in pairs(p.auras) do
        if kind ~= p.kind or p.nameOnly then sets.main:Clear(); sets.buffs:Clear() end
    end
    if p.nameOnly then return end
    local sets, a, what = setsOf(p, p.kind), self:Style(p.kind).auras, self:AurasOf(p.kind)
    sets.main:Layout(what.spots, a, what.rows)
    sets.buffs:Layout(NONE, a, what.buffs)
end

-- What a sample plate carries: something for every spot (one of those that are shown in grey is missing), and its own rows.
local function samples(what, sample)
    local list, gone = {}, false
    for i, s in ipairs(what.spots) do
        local missing = s.missing and i > 1 and not gone
        gone = gone or missing
        local duration = 12 + i % 3 * 4
        local elapsed = (3 + i * 5) % duration
        if not missing then
            list[i] = { icon = s.icon or UF.SAMPLE_ICONS[s.sample], duration = duration, elapsed = elapsed,
                glow = elapsed > duration * 0.7 }
        end
    end
    local function rowsOf(rows)
        local out = {}
        for r, row in ipairs(rows) do out[r] = sample[row.sample] or NONE end
        return out
    end
    return list, rowsOf(what.rows), rowsOf(what.buffs)
end

function M:UpdateAuras(p)
    local sets = not p.nameOnly and p.auras[p.kind]
    if not sets then return end
    if p.sample then
        local list, rows, buffs = samples(self:AurasOf(p.kind), p.sample)
        sets.main:Missing(true)
        sets.main:Samples(list, rows)
        sets.buffs:Samples(NONE, buffs)
        return
    end
    sets.main:SetUnit(p.unit, p.unit)
    sets.buffs:SetUnit(p.unit, p.unit)
    self:UpdateMissing(p)
end

-- What an enemy does not have shows in grey as long as you both fight.
function M:UpdateMissing(p)
    local sets = not p.nameOnly and not p.sample and p.auras[p.kind]
    if sets then sets.main:Missing(p.kind == "enemy" and UnitAffectingCombat("player") and UnitAffectingCombat(p.unit)) end
end

-- Side by side on the bar's line, from the bar outwards: indicators, the arrows of your target, the raid marker on its side,
-- then the badges on the right and an enemy's buffs on the left. A marker above stands over the name, and the icons over it.
function M:PlaceBeside(p)
    local ic, nameOnly = self:Style(p.kind).icons, p.nameOnly
    local what = nameOnly and NONE or self:AurasOf(p.kind)
    local left, right, up, marker = what.left or 0, what.right or 0, 0, p.Marker
    if p.ArrowL:IsShown() then
        p.ArrowL:SetPoint("RIGHT", p.Health, "LEFT", -left - 2, 0)
        p.ArrowR:SetPoint("LEFT", p.Health, "RIGHT", right + 2, 0)
        left, right = left + 2 + p.ArrowL:GetWidth(), right + 2 + p.ArrowR:GetWidth()
    end
    marker:ClearAllPoints()
    if nameOnly then
        marker:SetPoint("BOTTOM", p.Name, "TOP", 0, 1)
    elseif ic.markerPos == "TOP" then
        marker:SetPoint("BOTTOM", p.Health, "CENTER", 0, what.above)
        up = marker:IsShown() and ic.markerSize + 2 or 0
    elseif ic.markerPos == "RIGHT" then
        marker:SetPoint("LEFT", p.Health, "RIGHT", right + 4, 0)
        right = marker:IsShown() and right + 4 + ic.markerSize or right
    else
        marker:SetPoint("RIGHT", p.Health, "LEFT", -left - 4, 0)
        left = marker:IsShown() and left + 4 + ic.markerSize or left
    end
    if not nameOnly then
        p.auras[p.kind].main:Shift(0, up)
        p.auras[p.kind].buffs:Shift(-left, 0)
    end
    local at = p.Health
    for _, part in ipairs({ p.Elite, p.Quest, p.Forces }) do
        if part:IsShown() then
            part:ClearAllPoints()
            part:SetPoint("LEFT", at, "RIGHT", right + 3, 0)
            at, right = part, 0
        end
    end
end

function M:ReleaseAuras(p)
    for _, sets in pairs(p.auras) do sets.main:Clear(); sets.buffs:Clear() end
end
