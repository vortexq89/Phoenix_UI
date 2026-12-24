local _, ns = ...
local Skin, Secret = ns.Skin, ns.Secret
local M = ns.modules.UnitFrames
local unitOf = M.UnitOf

--[[ Buffs and debuffs of the unit frames, on the game's aura container (UI/Auras/Set.lua): in fights too, without reading one.

    A frame has a flow of icons on each side that shows some. Where buffs and debuffs share a side the debuffs stand next to the
    frame and the buffs start a line beyond them, unless one of them was moved by hand: then each has a flow of its own. On a foe
    your debuffs come first and glow from the moment a new cast loses nothing; others' follow, in grey if you like.

    M:AurasOf(key) -> { rows, … }            the flows of a frame, the same tables until something changes (M.ResetAuras).
                                             rows.where = "above" | "below" | "left" | "right"; a row's kind = "mine" | "others" |
                                             "debuffs" (whoever cast them) | "buffs"
    M:LayoutAuras(f, u) / M:UpdateAuras(f)   their look and place / whose auras they are (or a sample's)
    M.AuraReach(u, side)                     how far they reach out of a frame on that side

    The class icon of an arena frame makes way for what matters most on that enemy: crowd control, a big defensive, an important
    buff. Three icons lie on it, the first of those on top. ]]
local FILTERS = {
    buffs = { player = "HELPFUL|PLAYER", raid = "HELPFUL|RAID", purge = "HELPFUL|RAID_PLAYER_DISPELLABLE" },
    debuffs = { player = "HARMFUL|PLAYER", raid = "HARMFUL|RAID" },
}
local ICON_AURAS = { { "HELPFUL|IMPORTANT", "important" }, { "HELPFUL|BIG_DEFENSIVE", "defensive" }, { "HARMFUL|CROWD_CONTROL", "cc" } }
local POLLED = { targettarget = true, focustarget = true } -- (no events for them: Spawn.lua looks five times a second)
local NONE = {}

local cache = {}
function M.ResetAuras() wipe(cache) end

-- Icon size of a kind: debuffs may have their own (debuffSize 0: as large as buffs).
function M.AuraSize(a, kind)
    local own = kind == "debuffs" and tonumber(a.debuffSize) or 0
    return own > 0 and own or a.size
end

---------------------------------------------------------------- what a frame shows
local function addRows(rows, a, kind, hide)
    local newLine = #rows > 0
    local function add(name, filter, o)
        o.kind, o.filter, o.size, o.max, o.sort, o.hide = name, filter, M.AuraSize(a, kind), a.max, a.order, hide
        o.style, o.types, o.tips, o.newLine = "icon", a.dispel and (kind == "debuffs" or "purge"), a.tooltips and "always" or nil, newLine
        rows[#rows + 1] = o
        newLine = false
    end
    local pick = FILTERS[kind][a[kind == "buffs" and "buffFilter" or "debuffFilter"]]
    if kind == "buffs" then
        add("buffs", pick or "HELPFUL", {})
    elseif pick then
        add("mine", pick, { glow = a.glow and pick == FILTERS.debuffs.player })
    else
        add("mine", "HARMFUL|PLAYER", { side = "foe", glow = a.glow })
        add("others", "HARMFUL|!PLAYER", { side = "foe", grey = a.desat })
        add("debuffs", "HARMFUL", { side = "friend" })
    end
end

-- One flow of icons; kinds: from the frame outwards; beyond: room to leave for another flow on that side.
local function flowOf(u, kinds, hide, beyond)
    local a, first = u.auras, kinds[1]
    local where, gap = a[first], a.gap + beyond
    local x, y = first == "buffs" and a.buffX or a.debuffX, first == "buffs" and a.buffY or a.debuffY
    local left = where == "left" or where ~= "right" and a.growth == "LEFT"
    local edge = left and "RIGHT" or "LEFT"
    local rows = { where = where, spacing = a.spacing, perRow = math.max(1, a.perRow), gap = 0, left = left, up = where == "above",
        size = 0, x = x, y = y }
    if where == "above" then rows.point, rows.on, rows.y = "BOTTOM" .. edge, "TOP" .. edge, y + gap
    elseif where == "below" then rows.point, rows.on, rows.y = "TOP" .. edge, "BOTTOM" .. edge, y - gap
    elseif left then rows.point, rows.on, rows.x = "TOPRIGHT", "TOPLEFT", x - gap
    else rows.point, rows.on, rows.x = "TOPLEFT", "TOPRIGHT", x + gap end
    for _, kind in ipairs(kinds) do
        rows.size = math.max(rows.size, M.AuraSize(a, kind))
        addRows(rows, a, kind, hide)
    end
    return rows
end

function M:AurasOf(key)
    local u = self:Unit(key)
    if cache[key] and cache[key].of == u then return cache[key] end -- (another profile has other tables)
    local a, flows = u.auras, { of = u }
    local hide, shared, beyond = ns.SpellAuras.IDsIn(a.hide), a.buffs == a.debuffs, 0
    local both = shared and a.buffX == a.debuffX and a.buffY == a.debuffY
    if a.debuffs ~= "off" then
        flows[1] = flowOf(u, both and { "debuffs", "buffs" } or { "debuffs" }, hide, 0)
        if shared then beyond = math.ceil(a.max / math.max(1, a.perRow)) * (M.AuraSize(a, "debuffs") + a.spacing) end
    end
    if a.buffs ~= "off" and not both then flows[#flows + 1] = flowOf(u, { "buffs" }, hide, beyond) end
    cache[key] = flows
    return flows
end

function M.AuraReach(u, side)
    local a, reach = u.auras, 0
    for _, kind in ipairs({ "buffs", "debuffs" }) do
        if a[kind] == side:lower() then
            reach = math.max(reach, math.min(a.max, a.perRow) * (M.AuraSize(a, kind) + a.spacing) - a.spacing + a.gap)
        end
    end
    return reach
end

---------------------------------------------------------------- on a frame
-- The room to leave free between a frame and its icons: the class resource above it, the hanging power bar and the cast bar below.
local function lift(f, u, where)
    if where == "above" then
        local cp = f.ClassPower and M.db.classPower
        return cp and cp.show == "attached" and f.classPowerActive and cp.height + 2 or 0
    elseif where == "below" then
        local cast = u.cast.attach == "below" and not M.SMALL[f.unitKey] and f.unitKey ~= "player"
        return -M.Hanging(u) - (cast and u.cast.height + u.cast.gap or 0)
    end
    return 0
end

local function layoutClassIcon(f, u)
    local ci = f.ClassIcon
    local what = cache.classIcon
    if not (what and what.of == u) then
        what = { of = u, spots = {}, look = setmetatable({ zoom = u.iconZoom, border = u.border }, { __index = u.auras }) }
        for over, e in ipairs(u.classIcon and u.classIconAuras and ICON_AURAS or NONE) do
            local r, g, b = Skin:SpecColor(M.db.colors[e[2]], M.COLOR_TOKENS[e[2]])
            what.spots[over] = { filter = e[1], kind = e[2], style = "icon", point = "CENTER", x = 0, y = 0, size = u.height, over = over,
                line = u.auraGlow and { r = r, g = g, b = b, a = 1 } or nil }
        end
        cache.classIcon = what
    end
    ci.auras = ci.auras or ns.AuraSet.New(f, ci, ci)
    ci.auras:Layout(what.spots, what.look)
end

function M:LayoutAuras(f, u)
    if f.box then return end -- (a party or raid button: Group Frames has its own)
    f.auras = f.auras or {}
    local flows = self:AurasOf(f.unitKey)
    for i = 1, math.max(#flows, #f.auras) do
        f.auras[i] = f.auras[i] or ns.AuraSet.New(f, f, f)
        f.auras[i]:Layout(NONE, u.auras, flows[i])
        if flows[i] then f.auras[i]:Shift(0, lift(f, u, flows[i].where)) end
    end
    if f.ClassIcon then layoutClassIcon(f, u) end
end

local function sideOf(unit)
    local can = UnitCanAttack("player", unit)
    return (Secret.IsSecret(can) or can) and "foe" or "friend"
end

-- The icons of a sample's rows: its own, or a few for a frame that usually has none (you, your pet, a target's target).
local function samplesOf(f, rows)
    local s, out = f.sample, {}
    local reaction = tonumber(s.reaction)
    local enemy = reaction and reaction < 5 or not reaction and (f.unitKey == "arena" or f.unitKey == "boss")
    for r, row in ipairs(rows) do
        out[r] = {}
        if row.side == nil or row.side == (enemy and "foe" or "friend") then
            local kind = row.kind == "buffs" and "buffs" or "debuffs"
            for _, aura in ipairs(s[kind] or M.SAMPLE_AURAS[kind]) do
                local mine = not aura.notMine
                if row.kind == "mine" and mine or row.kind == "others" and not mine or row.kind == "debuffs" or row.kind == "buffs" then
                    table.insert(out[r], aura)
                end
            end
        end
    end
    return out
end

function M:UpdateAuras(f)
    local sets, icon, s = f.auras, f.ClassIcon and f.ClassIcon.auras, f.sample
    if not sets then return end
    if s then
        for _, set in ipairs(sets) do set:Samples(NONE, samplesOf(f, set.rows)) end
        if icon then
            local list = {}
            for i, spot in ipairs(icon.spots) do list[i] = s.iconAura and s.iconAura.kind == spot.kind and s.iconAura or nil end
            icon:Samples(list)
        end
        return
    end
    local unit = unitOf(f)
    local who, side = UnitGUID(unit), sideOf(unit)
    for _, set in ipairs(sets) do
        set:SetUnit(unit, who, side)
        if POLLED[f.unitKey] then set:Read() end
    end
    if icon then icon:SetUnit(unit, who) end
end
