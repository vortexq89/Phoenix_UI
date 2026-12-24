local _, ns = ...
local M = ns.modules.UnitFrames

--[[ Spells you pick: an indicator of the raid frames or the nameplates, from its settings to spots (Spots.lua).

    M.NewIndicator(o)                 the settings of one, switched off; o: how it starts
    M.IndicatorOffset(ind, i)         where its icon i goes: point, x, y on the health bar
    M.SpellsIn(text)                  the spells a list names: "774, Regrowth" -> { 774, 8936 }
    M.SpellSpot(ids, look) -> spot    one place for whichever of these spells is there; spot.spell = { id, name, icon } of the first
    M.IndicatorSpots(out, ind, o)     adds a spot for each of its spells, or one for all of them, and returns the spells;
                                      o = { slot = its number, filter = "HELPFUL", texture =, shade = of the health bar }
    M.KeepApart(out, spot, ind)       adds a spot; where another one sits already, it moves on the way its indicator grows ]]
function M.NewIndicator(o)
    o = o or {}
    return { kind = "off", point = o.point or "TOPRIGHT", x = o.x or 0, y = 0, size = o.size or 10, max = 1,
        grow = "LEFT", spacing = o.spacing or 1, style = o.style or "icon", color = o.color or { r = 0.2, g = 0.9, b = 0.3, a = 1 },
        -- kind "spells": which ("774, 155777"), one place for all of them, only your own, a bar's length
        spells = "", together = false, mine = true, length = 30, glow = false, flash = false, missing = false }
end

-- one pixel of room to the edge of the health bar
local function inset(point)
    return (point:find("LEFT") and 1 or point:find("RIGHT") and -1 or 0), (point:find("TOP") and -1 or point:find("BOTTOM") and 1 or 0)
end

local STEP = { RIGHT = { 1, 0 }, LEFT = { -1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }
function M.IndicatorOffset(ind, i)
    local dx, dy = inset(ind.point)
    local s = STEP[ind.grow] or STEP.LEFT
    local d = (i - 1) * (ind.size + (ind.spacing or 1))
    return ind.point, dx + (ind.x or 0) + s[1] * d, dy + (ind.y or 0) + s[2] * d
end

function M.SpellsIn(text)
    local out = {}
    for part in text:gmatch("[^,;\n]+") do
        part = strtrim(part)
        local id = tonumber(part) or part ~= "" and C_Spell.GetSpellIDForSpellIdentifier(part)
        if id then out[#out + 1] = id end
    end
    return out
end

function M.SpellSpot(ids, look)
    look.ids, look.spell, look.style = {}, M.SpellInfo(ids[1]), look.style or "icon"
    look.icon = look.spell.icon
    for _, id in ipairs(ids) do
        for aura in pairs(M.AuraIDs(id)) do look.ids[aura] = true end
    end
    return look
end

-- The box of a spot, from the point it hangs on.
local function box(s)
    local w, h = s.style == "bar" and s.length or s.size, s.size
    local left = s.x - (s.point:find("RIGHT") and w or s.point:find("LEFT") and 0 or w / 2)
    local low = s.y - (s.point:find("TOP") and h or s.point:find("BOTTOM") and 0 or h / 2)
    return left, low, w, h
end

local function apart(out, s, ind)
    local l, b, w, h = box(s)
    for _, o in ipairs(out) do
        if o.point == s.point and o.on == s.on and not M.WHOLE_LOOKS[o.style] then
            local ol, ob, ow, oh = box(o)
            if l < ol + ow and ol < l + w and b < ob + oh and ob < b + h then
                local gap = ind.spacing or 1
                if ind.grow == "RIGHT" then s.x = s.x + ol + ow + gap - l
                elseif ind.grow == "UP" then s.y = s.y + ob + oh + gap - b
                elseif ind.grow == "DOWN" then s.y = s.y + ob - gap - h - b
                else s.x = s.x + ol - gap - w - l end
                return false
            end
        end
    end
    return true
end

function M.KeepApart(out, spot, ind)
    if not M.WHOLE_LOOKS[spot.style] then
        for _ = 1, #out do if apart(out, spot, ind) then break end end
    end
    out[#out + 1] = spot
end

function M.IndicatorSpots(out, ind, o)
    local ids = M.SpellsIn(ind.spells)
    local one = ind.together or M.WHOLE_LOOKS[ind.style]
    for i = 1, one and math.min(1, #ids) or #ids do
        local point, x, y = M.IndicatorOffset(ind, i)
        M.KeepApart(out, M.SpellSpot(one and ids or { ids[i] }, { filter = o.filter .. (ind.mine and "|PLAYER" or ""), point = point,
            x = x, y = y, size = ind.size, length = ind.length, style = ind.style ~= "dispel" and ind.style or nil, color = ind.color,
            texture = o.texture, shade = o.shade, glow = ind.glow, flash = ind.flash, missing = ind.missing, slot = o.slot }), ind)
    end
    return ids
end
