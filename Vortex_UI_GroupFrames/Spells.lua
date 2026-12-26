local _, ns = ...
local M = ns.modules.GroupFrames
local UF = ns.modules.UnitFrames

--[[ Your spells on the party and raid buttons, in a fight too (UI/Auras/Set.lua).

    Buffs > "Each spell in its own place"   the spells the game lists for your class and specialization, in its order: the
                                            two corners on the right, then beside them. Where it lists none, a row of
                                            whatever you put on players takes their place (Auras.lua).
    Indicators > "Spells you pick"          any spell, where and how you like. It is not shown in a corner as well, and
                                            the corners leave out the one it sits in.

    M:SpotsOf(key, p) -> spots   what a button with that settings key shows: the same table until something changes
                                 (M.ResetSpots). spots[i].spell = { id, name, icon } is the spell it stands for, .slot the
                                 number of its indicator (nil: a corner) ]]
-- The left side is taken: the role icon and a big defensive above, debuffs below. Its top corner is the third choice, for when
-- an indicator sits in one on the right.
local PLACES = { { "TOPRIGHT", -1, -1 }, { "BOTTOMRIGHT", -1, 1 }, { "TOPLEFT", 1, -1 } }
local CORNERS = 2
M.MAX_PLACES = 4 * CORNERS

local cache = {}
function M.ResetSpots() wipe(cache) end

-- Your spells that stay on other players: { { id, name, icon, … }, … }
function M.KnownSpells()
    local out = {}
    for _, s in ipairs(ns.SpellAuras.Group()) do if s.known then out[#out + 1] = s end end
    return out
end

-- How buffs show: each spell in its place needs spells the game knows.
function M.BuffMode(p)
    local mode = p.groupAuras.buffs.mode
    return (mode ~= "spells" or #M.KnownSpells() > 0) and mode or "row"
end

-- The first two corners without an indicator (the right side when every one has its own).
local function freePlaces(p)
    local used, free = {}, {}
    for _, ind in ipairs(p.indicators) do
        local placeless = ind.kind == "spells" and (ns.AuraLooks.WHOLE[ind.style] or #ns.SpellAuras.In(ind.spells) == 0)
        if ind.kind ~= "off" and not placeless then used[ind.point] = true end
    end
    for _, at in ipairs(PLACES) do if not used[at[1]] and #free < CORNERS then free[#free + 1] = at end end
    return #free > 0 and free or { PLACES[1], PLACES[2] }
end

local function cornerSpots(out, p, taken)
    local n, bu, places = 0, p.groupAuras.buffs, freePlaces(p)
    for _, s in ipairs(M.KnownSpells()) do
        if n >= math.min(bu.places, M.MAX_PLACES) then return end
        if not taken[s.id] then
            local at, beside = places[n % #places + 1], math.floor(n / #places)
            n = n + 1
            out[#out + 1] = UF.SpellSpot({ s.id }, { filter = "HELPFUL|PLAYER", point = at[1], x = at[2] * (1 + beside * (bu.size + 1)),
                y = at[3], size = bu.size, glow = bu.glow, flash = bu.flash })
        end
    end
end

function M:SpotsOf(key, p)
    if cache[key] and cache[key].of == p then return cache[key].spots end -- (another profile has other tables)
    local spots, taken, ids = {}, {}, {}
    local shade = { p.bar.gradient, reverse = p.bar.reverse, vertical = p.bar.vertical }
    for slot, ind in ipairs(p.indicators) do
        if ind.kind == "spells" then
            local o = { slot = slot, filter = "HELPFUL", texture = UF:BarTexture(key), shade = shade }
            for _, id in ipairs(UF.IndicatorSpots(spots, ind, o)) do taken[id] = true end
        end
    end
    if M.BuffMode(p) == "spells" then cornerSpots(spots, p, taken) end
    for i, s in ipairs(spots) do
        ids[i] = s.spell.id
        s.tips = p.auras.tooltips and not ns.AuraLooks.WHOLE[s.style] and "always" or nil
    end
    ns.SpellAuras.Watch(ids)
    cache[key] = { spots = spots, of = p }
    return spots
end

-- What a sample player carries of them: a different few on everybody, at different times (or player.spells = "all" | "none").
function M.SpotSamples(spots, player)
    local out, i, all = {}, player.index, player.spells == "all"
    if player.spells == "none" then return out end
    local lit = {} -- (whoever has all of them shows what glows: one of each indicator)
    for k, s in ipairs(spots) do
        if s.spell and (all or (i * 5 + k * 3) % 7 < 3) then
            local duration = 12 + k % 3 * 3
            local elapsed = (i * 2 + k * 4) % duration
            if all and s.glow and not lit[s.slot or 0] then elapsed, lit[s.slot or 0] = duration - 2, true end
            out[k] = { icon = s.icon, duration = duration, elapsed = elapsed, glow = elapsed > duration * 0.7 }
        end
    end
    return out
end
