local _, ns = ...
local M = ns.modules.GroupFrames
local UF = ns.modules.UnitFrames

--[[ What party and raid buttons show of the auras on a player, in a fight too: the game's aura container looks for them
    (UI/Auras/Set.lua), we only say what for, where, and how it looks.

    your spells     each in its own place (Spells.lua), or a row of whatever a filter lets through
    indicators      up to six, where and how you like: spells you pick (Spells.lua) or a kind of aura (M.INDICATOR_KINDS)
    debuffs         a row from the lower left corner or in the middle, what bosses put on players first
    big defensive   (or one from somebody else) in the upper left corner, over the role icon while it lasts
    dispel          the button in the colour of a debuff you can remove: a line around it, or its health bar

    M:AurasOf(key, p) -> { spots, rows =, more = { rows, … } }   the same tables until something changes (M.ResetAuras).
                      A spot's or a flow's .part = "dispel" | "defensive" | "debuffs" | "buffs", .slot = the number of its indicator
    M:LayoutAuras(b, p) / M:WatchAuras(b, unit)                  their look on a button / whose auras they are
    M:DrawAuraSamples(b, p)                                      what a sample player carries ]]
M.INDICATOR_KINDS = {
    hots = { filter = "HELPFUL|PLAYER|RAID_IN_COMBAT", sample = "buffs" },
    raidbuffs = { filter = "HELPFUL|RAID", sample = "buffs" },
    externals = { filter = "HELPFUL|EXTERNAL_DEFENSIVE", sample = "defensive" },
    defensives = { filter = "HELPFUL|BIG_DEFENSIVE", sample = "defensive" },
    dispellable = { filter = "HARMFUL|RAID_PLAYER_DISPELLABLE", sample = "debuffs" },
    mydispels = { filter = "HARMFUL|RAID", sample = "debuffs" },
    cc = { filter = "HARMFUL|CROWD_CONTROL", sample = "debuffs" },
    debuffs = { filter = "HARMFUL", sample = "debuffs" },
}
local DISPEL_LOOK = { border = "edge", overlay = "wash", gradient = "fade" }
local NONE = {}

local cache = {}
function M.ResetAuras()
    wipe(cache)
    M.ResetSpots()
end

---------------------------------------------------------------- what a button shows
local function dispel(out, p)
    local d = p.dispel
    local style = DISPEL_LOOK[d.mode]
    if not style then return end
    local strength = style == "wash" and d.alpha or style == "fade" and math.min(1, d.alpha * 2) or 1
    out[#out + 1] = { part = "dispel", filter = M.DispelFilter(d.mine), style = style, types = true, width = math.max(1, d.size),
        alpha = strength }
end

local function defensive(out, p, tips)
    local df = p.groupAuras.defensive
    if not df.enabled then return end
    for over, filter in ipairs({ M.BUFF_FILTERS.external, "HELPFUL|BIG_DEFENSIVE" }) do
        out[#out + 1] = { part = "defensive", filter = filter, style = "icon", point = "TOPLEFT", x = 1, y = -1, size = df.size,
            over = over, tips = tips }
    end
end

-- Several icons of an indicator in a line: the end of it that stays where the first icon sits.
local WAY = { LEFT = { "", "RIGHT" }, RIGHT = { "", "LEFT" }, UP = { "BOTTOM", "" }, DOWN = { "TOP", "" } }
local SIDE = { LEFT = -1, RIGHT = 1, BOTTOM = -1, TOP = 1, [""] = 0 }
local function lineOf(ind, row)
    local point, x, y = UF.IndicatorOffset(ind, 1)
    local high, wide = point:match("^TOP") or point:match("^BOTTOM") or "", point:match("LEFT$") or point:match("RIGHT$") or ""
    local way = WAY[ind.grow] or WAY.LEFT
    local toHigh, toWide = way[1] ~= "" and way[1] or high, way[2] ~= "" and way[2] or wide
    local corner = toHigh .. toWide
    return { size = ind.size, spacing = ind.spacing or 1, perRow = way[2] ~= "" and row.max or 1, gap = 0, left = ind.grow == "LEFT",
        up = ind.grow == "UP", point = corner ~= "" and corner or "CENTER", on = point,
        x = x + (SIDE[toWide] - SIDE[wide]) * ind.size / 2, y = y + (SIDE[toHigh] - SIDE[high]) * ind.size / 2, row }
end

local function indicators(out, more, p, tips)
    for slot, ind in ipairs(p.indicators) do
        local def = M.INDICATOR_KINDS[ind.kind]
        if def then
            local harmful, max = def.filter:find("^HARMFUL") ~= nil, math.max(1, math.min(8, ind.max or 1))
            local look = { slot = slot, filter = def.filter, sample = def.sample, size = ind.size, color = ind.color, tips = tips,
                style = ind.style == "dispel" and "square" or ind.style, types = ind.style == "dispel" or harmful and p.auras.dispel }
            if max == 1 then
                look.point, look.x, look.y = UF.IndicatorOffset(ind, 1)
                out[#out + 1] = look
            else
                look.max, look.sort = max, "unit"
                more[#more + 1] = lineOf(ind, look)
                more[#more].slot = slot
            end
        end
    end
end

-- A row of icons from a corner of the health bar, or in its middle.
local function rowAt(part, point, o, filter, types, tips)
    return { part = part, size = o.size, spacing = 1, perRow = o.max, gap = 0, left = point:find("RIGHT") ~= nil, up = false,
        point = point, on = point, x = point:find("LEFT") and 1 or point:find("RIGHT") and -1 or 0, y = point:find("BOTTOM") and 1 or 0,
        { sample = part, filter = filter, max = o.max, size = o.size, sort = "unit", style = "icon", types = types, tips = tips } }
end

function M:AurasOf(key, p)
    if cache[key] and cache[key].of == p then return cache[key] end -- (another profile has other tables)
    local spots, more, tips = {}, {}, p.auras.tooltips and "always" or nil
    for i, s in ipairs(self:SpotsOf(key, p)) do spots[i] = s end
    indicators(spots, more, p, tips)
    defensive(spots, p, tips)
    dispel(spots, p)
    local de, bu = p.groupAuras.debuffs, p.groupAuras.buffs
    if M.BuffMode(p) == "row" then
        more[#more + 1] = rowAt("buffs", "BOTTOMRIGHT", bu, M.BUFF_FILTERS[bu.filter] or M.BUFF_FILTERS.mine, false, tips)
    end
    cache[key] = { of = p, spots = spots, more = more }
    if de.mode ~= "off" then
        cache[key].rows = rowAt("debuffs", de.mode == "center" and "CENTER" or "BOTTOMLEFT", de,
            M.DEBUFF_FILTERS[de.filter] or M.DEBUFF_FILTERS.all, p.auras.dispel, tips)
    end
    return cache[key]
end

---------------------------------------------------------------- on a button
function M:LayoutAuras(b, p)
    local what = self:AurasOf(b.unitKey, p)
    b.Spots:Layout(what.spots, p.auras, what.rows)
    for i = 1, math.max(#what.more, #b.flows) do
        b.flows[i] = b.flows[i] or ns.AuraSet.New(b, b.Health)
        b.flows[i]:Layout(NONE, p.auras, what.more[i])
    end
    if not b.sample then self:WatchAuras(b, UF.UnitOf(b)) end -- (a new flow does not know yet)
end

function M:WatchAuras(b, unit)
    local who = unit and UnitGUID(unit)
    b.Spots:SetUnit(unit, who)
    for _, flow in ipairs(b.flows) do flow:SetUnit(unit, who) end
end

-- What a sample player has of a kind: { aura, … }, those that would pass the filter (Samples.lua marks them with what they are).
local PASSES = { { "CROWD_CONTROL", "cc" }, { "PLAYER_DISPELLABLE", "dispel" }, { "HELPFUL|PLAYER", "mine" }, { "HELPFUL|RAID", "raid" },
    { "HARMFUL|RAID", "yours" } }
local function carries(s, kind, filter)
    if kind == "defensive" then return s.defensive and { s.defensive } or NONE end
    local mark
    for _, rule in ipairs(PASSES) do
        if filter:find(rule[1], 1, true) then mark = rule[2]; break end
    end
    if not mark then return s[kind] or NONE end
    local out = {}
    for _, aura in ipairs(s[kind] or NONE) do if aura[mark] then out[#out + 1] = aura end end
    return out
end

function M:DrawAuraSamples(b, p)
    local what, s = self:AurasOf(b.unitKey, p), b.sample
    local list = M.SpotSamples(what.spots, s)
    for i, spot in ipairs(what.spots) do
        if spot.part == "dispel" then
            list[i] = s.dispel and (s.dispel == "Magic" or not p.dispel.mine) and { dispel = s.dispel } or nil
        elseif spot.part == "defensive" then list[i] = spot.over == 2 and s.defensive or nil
        elseif spot.sample then list[i] = carries(s, spot.sample, spot.filter)[1] end
    end
    b.Spots:Samples(list, what.rows and { carries(s, "debuffs", what.rows[1].filter) })
    for i, flow in ipairs(b.flows) do
        local row = what.more[i] and what.more[i][1]
        flow:Samples(NONE, row and { carries(s, row.sample, row.filter) })
    end
end
