local _, ns = ...
local Config = ns.Config
local U = ns.Util

--[[ A look: every setting that decides how Phoenix is dressed and none that decides where things stand or what
    they do. Colours, fonts, textures, borders, shadows and backgrounds, glows: the theme's own values
    (General.theme) plus each such row of every module, found the way the Appearance pages find theirs.

    What is shared holds only what differs from Phoenix's defaults; putting a look on sets the rest back to
    default, so both players end up with the same picture. ]]
local OWN = { soundChannel = true, fontScale = true, reduceMotion = true, windowArt = true, emblemFX = true } -- not a look
local TYPES = { font = true, texture = true, color = true, style = true }

local function isLook(item)
    local key = type(item.key) == "string" and item.key or ""
    return TYPES[item.type] or Config.IsGlow(item) or key:find("border%.size$") ~= nil or key:find("%.shadowSize$") ~= nil
        or item.label == "BACKGROUND_OPACITY"
end

-- { { m, path, default, item }, ... }, each setting once
function Config:LookPaths()
    local out, seen = {}, {}
    local function add(m, path, item)
        local id = m.key .. ":" .. path
        if seen[id] then return end
        seen[id] = true
        out[#out + 1] = { m, path, U.GetPath(m.defaults, path), item }
    end
    local general, rows = ns.modules.General, {}
    for _, list in pairs(ns.GlobalRows) do for _, item in ipairs(list) do if item.key then rows[item.key] = item end end end
    for key in pairs(general.defaults.theme) do
        if not OWN[key] then add(general, "theme." .. key, rows["theme." .. key]) end
    end
    for _, e in ipairs(Config.MirrorCollect(isLook)) do
        if e.units then
            for _, u in ipairs(e.units) do add(e.m, (e.item.key:gsub("@", u)), e.item) end
        else
            add(e.m, e.item.key, e.item)
        end
    end
    return out
end

-- Your look as a profile table for P:Export (meta.look).
function Config:GetLook()
    local modules = { General = {} }
    for _, p in ipairs(self:LookPaths()) do
        local m, path = p[1], p[2]
        local v = U.GetPath(m.db, path)
        if v ~= nil and not U.Equal(v, p[3]) then
            modules[m.key] = modules[m.key] or {}
            U.SetPath(modules[m.key], path, U.DeepCopy(v))
        end
    end
    return { modules = modules }
end

-- v shaped like default: every field of it there and of its kind (a table with something else inside is refused).
local function like(v, default)
    if type(v) ~= type(default) then return false end
    if type(v) == "number" then return v == v and math.abs(v) < 1e6 end
    if type(v) ~= "table" then return true end
    for k, d in pairs(default) do if not like(v[k], d) then return false end end
    return true
end

local RGB = { r = 1, g = 1, b = 1 }

-- Whether a value from another player can stand in this setting: the default's kind, inside the row's range, one of
-- its choices. Colours are a table, a class colour's name or false (the theme's).
local function fits(v, default, item)
    if v == nil then return false end
    if item and item.type == "color" then
        -- false (the theme's colour) and a class colour's name only where the setting knows them
        if v == false then return type(default) ~= "table" end
        if type(v) == "string" then return item.classToken == true end
        return like(v, RGB)
    end
    if default ~= nil and default ~= false and not like(v, default) then return false end
    if not item then return true end
    if item.min and type(v) == "number" then return v >= item.min and v <= item.max end
    if (item.type == "style" or item.type == "select") and type(item.values) == "table" then
        for _, choice in ipairs(item.values) do if choice.value == v then return true end end
        return false
    end
    return true
end

-- { { m, path, value }, ... } for ApplyLookValues, and how many of them differ from what you have.
function Config:LookValues(payload)
    local theirs = { modules = U.DeepCopy(payload.profile.modules) }
    ns.Migrations:UpgradeProfile(theirs, payload.schema)
    local out, differ = {}, 0
    for _, p in ipairs(self:LookPaths()) do
        local m, path, default = p[1], p[2], p[3]
        local v = U.GetPath(theirs.modules[m.key], path) -- (nil where they have the default)
        if not fits(v, default, p[4]) then v = U.DeepCopy(default) end
        if v ~= nil then
            out[#out + 1] = { m, path, v }
            local mine = U.GetPath(m.db, path)
            if mine ~= nil and not U.Equal(mine, v) then differ = differ + 1 end
        end
    end
    return out, differ
end
