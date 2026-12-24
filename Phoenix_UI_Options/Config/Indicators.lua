local _, ns = ...
local Opt = ns.Opt

--[[ The settings of aura indicators (Unit Frames' Picks.lua), the same for the raid frames and the nameplates: what a slot
    shows, its spells, and in the cog how it looks and where it sits.

    Opt.IndicatorRows(o) -> rows
        o.path     "profiles.@.indicators."
        o.slots    how many
        o.kinds    what a slot can show (values of a dropdown); "spells" are spells you pick
        o.of(m, unit)              the slots of the element being edited
        o.place(style, m, unit)    where that look starts: { point =, x =, y =, size =, grow =, length = }
        o.source() the spells to pick from
        o.desc, o.list.desc, o.missing.desc   what is said about them all, a slot's spells, and "Grey while it is missing"
        o.old      the looks of kinds that go by a filter and show several auras (nil: every kind has all the looks) ]]
local LOOKS = { { value = "icon", label = "GF_IND_ICON" }, { value = "square", label = "GF_IND_SQUARE" },
    { value = "bar", label = "GF_IND_BAR" }, { value = "fill", label = "GF_IND_FILL" }, { value = "edge", label = "GF_IND_EDGE" } }
local GROW = { { value = "LEFT", label = "GROW_LEFT" }, { value = "RIGHT", label = "GROW_RIGHT" },
    { value = "UP", label = "GROW_UP" }, { value = "DOWN", label = "GROW_DOWN" } }
local POINTS = {}
for _, pt in ipairs({ "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }) do
    POINTS[#POINTS + 1] = { value = pt, label = "ANCHOR_" .. pt }
end

-- A new look brings its usual place and size along, as long as the slot still has those of the look before.
local function brings(o, i, k)
    return function(m, unit, style)
        local ind = o.of(m, unit)[i]
        for leaf, v in pairs(o.place(ind.style, m, unit)) do if ind[leaf] ~= v then return nil end end
        local out = {}
        for leaf, v in pairs(o.place(style, m, unit)) do out[k .. leaf] = v end
        return out
    end
end

local function slotRows(o, i)
    local k, placeless = o.path .. i .. ".", ns.modules.UnitFrames.WHOLE_LOOKS
    local function ind(m, u) return o.of(m, u)[i] end
    local function off(m, u) return ind(m, u).kind == "off" end
    local function notSpells(m, u) return ind(m, u).kind ~= "spells" end
    local function old(m, u) return o.old and notSpells(m, u) or false end      -- shows several auras, in the old looks
    local function notOld(m, u) return not old(m, u) end
    local function nowhere(m, u) return not old(m, u) and placeless[ind(m, u).style] or false end
    local function plain(m, u) return ind(m, u).style == "icon" or ind(m, u).style == "dispel" end -- (no colour to pick)
    local function spellOnly(m, u) return notSpells(m, u) or nowhere(m, u) end
    local cog = {
        { type = "select", key = k .. "style", label = "GF_IND_STYLE", values = LOOKS, hidden = old, disabled = off,
          brings = brings(o, i, k) },
        o.old and { type = "select", key = k .. "style", label = "GF_IND_STYLE", values = o.old, hidden = notOld, disabled = off } or nil,
    }
    for _, it in ipairs({
        { type = "color", key = k .. "color", label = "CD_COLOR", hasAlpha = true, disabled = off, hidden = plain },
        { type = "select", key = k .. "point", label = "GF_IND_POINT", values = POINTS, hidden = nowhere, disabled = off },
        { type = "range", key = k .. "x", label = "OFFSET_X", min = -150, max = 150, step = 1, hidden = nowhere, disabled = off },
        { type = "range", key = k .. "y", label = "OFFSET_Y", min = -150, max = 150, step = 1, hidden = nowhere, disabled = off },
        { type = "range", key = k .. "size", label = "ICON_SIZE", min = 2, max = 60, step = 1, hidden = nowhere, disabled = off },
        { type = "range", key = k .. "length", label = "GF_IND_LENGTH", min = 8, max = 300, step = 1, disabled = off,
          hidden = function(m, u) return old(m, u) or ind(m, u).style ~= "bar" end },
        { type = "range", key = k .. "max", label = "UF_AURA_MAX", min = 1, max = 8, step = 1, hidden = notOld, disabled = off },
        { type = "toggle", key = k .. "together", label = "GF_IND_TOGETHER", desc = "GF_IND_TOGETHER_DESC", hidden = spellOnly },
        { type = "select", key = k .. "grow", label = "GF_IND_GROW", values = GROW, disabled = off,
          hidden = function(m, u) return notOld(m, u) and (spellOnly(m, u) or ind(m, u).together) end },
        { type = "toggle", key = k .. "mine", label = "GF_IND_MINE", desc = "GF_IND_MINE_DESC", hidden = notSpells },
        { type = "toggle", key = k .. "glow", label = "GF_SPELL_GLOW", desc = "GF_SPELL_GLOW_DESC", hidden = notSpells },
        { type = "toggle", key = k .. "flash", label = "GF_SPELL_FLASH", desc = "GF_SPELL_FLASH_DESC", hidden = notSpells },
        { type = "toggle", key = k .. "missing", label = "GF_SPELL_MISSING", desc = o.missing.desc, hidden = spellOnly },
    }) do cog[#cog + 1] = it end
    return { type = "select", key = k .. "kind", label = "GF_IND_SLOT_" .. i, values = o.kinds, cog = cog,
            keywords = "indicator corner square hot dot dispel tracker grid spell missing" },
        Opt.SpellList({ key = k .. "spells", label = "GF_IND_LIST", desc = o.list.desc, rows = 1, source = o.source, hidden = notSpells })
end

function Opt.IndicatorRows(o)
    local rows = { { type = "header", label = "GF_INDICATORS", icon = "auras" }, { type = "description", text = o.desc } }
    for i = 1, o.slots do
        local kind, list = slotRows(o, i)
        rows[#rows + 1], rows[#rows + 2] = kind, list
    end
    return rows
end

-- The spells to pick from: these lists first, then the rest of your spellbook, every name once.
function Opt.SpellsToPick(...)
    local out, seen, lists = {}, {}, { ... }
    lists[#lists + 1] = Opt.SpellbookSpells()
    for _, list in ipairs(lists) do
        for _, s in ipairs(list) do
            if not seen[s.name] then seen[s.name] = true; out[#out + 1] = s end
        end
    end
    return out
end
