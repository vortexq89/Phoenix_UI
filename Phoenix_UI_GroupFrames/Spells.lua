local _, ns = ...
local M = ns.modules.GroupFrames
local UF = ns.modules.UnitFrames

--[[ Your spells on the party and raid buttons, in a fight too (Spots.lua in Unit Frames).

    Buffs > "Each spell in its own place"   the spells the game lists for your class and specialization, in its order: the
                                            two corners on the right, then beside them. Where it lists none, the corners
                                            fill up with whatever there is (Update.lua).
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
local WHOLE = { fill = true, edge = true } -- looks without a place of their own: one for all spells of the indicator

local cache = {}
function M.ResetSpots() wipe(cache) end

-- Your spells that stay on other players: { { id, name, icon, … }, … }
function M.KnownSpells()
    local out = {}
    for _, s in ipairs(UF.GroupSpells()) do if s.known then out[#out + 1] = s end end
    return out
end

-- How buffs show: each spell in its place needs spells the game knows.
function M.BuffMode(p)
    local mode = p.groupAuras.buffs.mode
    return (mode ~= "spells" or #M.KnownSpells() > 0) and mode or "corners"
end

local function spellOf(id)
    for _, s in ipairs(UF.GroupSpells()) do if s.id == id then return s end end
    return { id = id, name = C_Spell.GetSpellName(id), icon = C_Spell.GetSpellTexture(id) }
end

-- The spells an indicator looks for ("774, Regrowth").
function M.SpellsOf(ind)
    local out = {}
    for part in ind.spells:gmatch("[^,;\n]+") do
        part = strtrim(part)
        local id = tonumber(part) or part ~= "" and C_Spell.GetSpellIDForSpellIdentifier(part)
        if id then out[#out + 1] = id end
    end
    return out
end

local function spot(ids, look)
    look.ids, look.spell, look.style = {}, spellOf(ids[1]), look.style or "icon"
    look.icon = look.spell.icon
    for _, id in ipairs(ids) do
        for aura in pairs(UF.AuraIDs(id)) do look.ids[aura] = true end
    end
    return look
end

-- A spot for every spell side by side, or one for all of them.
local function indicatorSpots(out, ind, slot, texture, taken)
    local ids = M.SpellsOf(ind)
    local one = ind.together or WHOLE[ind.style]
    for i = 1, one and math.min(1, #ids) or #ids do
        local point, x, y = M.IndicatorOffset(ind, i)
        out[#out + 1] = spot(one and ids or { ids[i] }, { filter = ind.mine and "HELPFUL|PLAYER" or "HELPFUL", point = point, x = x,
            y = y, size = ind.size, length = ind.length, style = ind.style ~= "dispel" and ind.style or nil, color = ind.color,
            texture = texture, glow = ind.glow, flash = ind.flash, slot = slot })
    end
    for _, id in ipairs(ids) do taken[id] = true end
end

-- The first two corners without an indicator (the right side when every one has its own).
local function freePlaces(p)
    local used, free = {}, {}
    for _, ind in ipairs(p.indicators) do
        if ind.kind ~= "off" and not (ind.kind == "spells" and (WHOLE[ind.style] or #M.SpellsOf(ind) == 0)) then used[ind.point] = true end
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
            out[#out + 1] = spot({ s.id }, { filter = "HELPFUL|PLAYER", point = at[1], x = at[2] * (1 + beside * (bu.size + 1)),
                y = at[3], size = bu.size, glow = bu.glow, flash = bu.flash })
        end
    end
end

function M:SpotsOf(key, p)
    if cache[key] then return cache[key] end
    local spots, taken, ids = {}, {}, {}
    for slot, ind in ipairs(p.indicators) do
        if ind.kind == "spells" then indicatorSpots(spots, ind, slot, UF:BarTexture(key), taken) end
    end
    if M.BuffMode(p) == "spells" then cornerSpots(spots, p, taken) end
    for i, s in ipairs(spots) do ids[i] = s.spell.id end
    UF.WatchAuras(ids)
    cache[key] = spots
    return spots
end

-- What a sample player carries of them: a different few on everybody, at different times.
function M.SpotSamples(spots, player)
    local out, i = {}, player.index
    for k, s in ipairs(spots) do
        if player.everySpell or (i * 5 + k * 3) % 7 < 3 then
            local duration = 12 + k % 3 * 3
            local elapsed = (i * 2 + k * 4) % duration
            out[k] = { icon = s.icon, duration = duration, elapsed = elapsed, glow = elapsed > duration * 0.7 }
        end
    end
    return out
end
