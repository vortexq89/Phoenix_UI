local _, ns = ...

local U = {}
ns.Util = U

function U.DeepCopy(src)
    if type(src) ~= "table" then return src end
    local out = {}
    for k, v in pairs(src) do out[k] = U.DeepCopy(v) end
    return out
end

-- Fill missing keys of dst from defaults (recursively). Never overwrites valid user values; a value
-- whose type differs from its default (corrupt/old/imported data) is replaced by the default.
function U.MergeDefaults(dst, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            U.MergeDefaults(dst[k], v)
        elseif dst[k] == nil or type(dst[k]) ~= type(v) then
            dst[k] = v
        end
    end
    return dst
end

-- Remove every value that equals its default so SavedVariables only hold user changes.
function U.StripDefaults(dst, defaults)
    if type(dst) ~= "table" or type(defaults) ~= "table" then return end
    for k, v in pairs(defaults) do
        local cur = dst[k]
        if type(v) == "table" and type(cur) == "table" then
            U.StripDefaults(cur, v)
            if next(cur) == nil then dst[k] = nil end
        elseif cur == v then
            dst[k] = nil
        end
    end
end

-- "a.b.c" path helpers for option schemas.
-- Deep equality for saved values (numbers compared with a small tolerance so slider rounding is not a change).
function U.Equal(a, b)
    if a == b then return true end
    local ta, tb = type(a), type(b)
    if ta == "number" and tb == "number" then return math.abs(a - b) < 1e-4 end
    if ta ~= "table" or tb ~= "table" then return false end
    for k, v in pairs(a) do if not U.Equal(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- The difference between two saved tables as a list of steps: { path = { key, ... }, v = value } sets a value,
-- without v the key is gone. A list (any number key) is one value: half of a changed list makes no sense.
local function isList(t) for k in pairs(t) do if type(k) == "number" then return true end end return false end
-- A table with nothing in it but empty tables says nothing (reading a path that is not there leaves some behind).
local function hollow(t)
    if type(t) ~= "table" then return false end
    for _, v in pairs(t) do if not hollow(v) then return false end end
    return true
end
-- (always in the same order: the steps are saved, and a file that changes by itself looks like a setting that does)
local function keysOf(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    return keys
end
local function walk(from, to, path, out)
    local function step(k, v)
        local p = {}
        for i, key in ipairs(path) do p[i] = key end
        p[#p + 1] = k
        out[#out + 1] = { path = p, v = U.DeepCopy(v) }
    end
    for _, k in ipairs(keysOf(to)) do
        local old, v = from[k], to[k]
        if type(v) == "table" and type(old) == "table" and not isList(v) and not isList(old) then
            path[#path + 1] = k
            walk(old, v, path, out)
            path[#path] = nil
        elseif not U.Equal(old, v) and not (old == nil and hollow(v)) then
            step(k, v)
        end
    end
    for _, k in ipairs(keysOf(from)) do if to[k] == nil and not hollow(from[k]) then step(k, nil) end end
end
function U.Diff(from, to)
    local out = {}
    walk(from, to, {}, out)
    return out
end
-- Puts U.Diff's steps onto a table (made from the same defaults, perhaps changed since).
function U.Patch(tbl, steps)
    for _, s in ipairs(steps) do
        local t, n = tbl, type(s) == "table" and type(s.path) == "table" and #s.path or 0
        for i = 1, n - 1 do
            local k = s.path[i]
            if type(t[k]) ~= "table" then t[k] = {} end
            t = t[k]
        end
        if n > 0 then t[s.path[n]] = U.DeepCopy(s.v) end
    end
    return tbl
end

function U.GetPath(tbl, path)
    for key in path:gmatch("[^%.]+") do
        if type(tbl) ~= "table" then return nil end
        tbl = tbl[tonumber(key) or key]
    end
    return tbl
end

function U.SetPath(tbl, path, value)
    local keys = {}
    for key in path:gmatch("[^%.]+") do keys[#keys + 1] = tonumber(key) or key end
    for i = 1, #keys - 1 do
        local k = keys[i]
        if type(tbl[k]) ~= "table" then tbl[k] = {} end
        tbl = tbl[k]
    end
    tbl[keys[#keys]] = value
end

-- The first n letters of a text (an accent or a Chinese sign is one letter), and whether that cut something off.
function U.FirstLetters(text, n)
    local out = {}
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if #out == n then return table.concat(out), true end
        out[#out + 1] = ch
    end
    return text, false
end

-- Frame:SetScale rejects 0, negatives, NaN and infinity with a Lua error. A saved or computed scale that is
-- not a usable positive number becomes 1; tiny values are floored at 0.05 so the frame stays reachable.
function U.SafeScale(v)
    if type(v) ~= "number" or v ~= v or v == math.huge or v <= 0 then return 1 end
    return math.max(0.05, v)
end

function U.Round(v, decimals)
    local m = 10 ^ (decimals or 0)
    return math.floor(v * m + 0.5) / m
end

function U.Hex(r, g, b)
    return ("%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

function U.HexToRGB(hex)
    hex = hex:gsub("#", "")
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- Non-secret durations only (our own timers, M+ clock). Never call with combat values.
function U.FormatClock(seconds)
    seconds = math.max(0, seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor(seconds / 60) % 60
    local s = math.floor(seconds % 60)
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

-- A class colour: General's override when one is set, else the game's.
function U.ClassColor(classFile)
    local over = classFile and ns.Theme and ns.Theme.settings.classColors
    over = type(over) == "table" and over[classFile]
    if type(over) == "table" then return over.r or 1, over.g or 1, over.b or 1 end
    local c = classFile and C_ClassColor.GetClassColor(classFile)
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

--[[ A colour as the fill of a bar with white text on it. The game's class and power colours are made for names on a dark
    ground: as a wide surface, white, yellow and mint are so bright that the text on them is lost. General > Colours >
    "Calm bar colours" (theme.softColors) takes a little of their strength and stops them at a brightness white text can
    be read on; the hue stays. Secret colours pass through untouched. ]]
local BRIGHTEST, CALM = 0.56, 0.12
function U.BarColor(r, g, b)
    if ns.Theme.settings.softColors == false or ns.Secret.IsSecret(r) or type(r) ~= "number" then return r, g, b end
    local light = 0.299 * r + 0.587 * g + 0.114 * b
    r, g, b = r + (light - r) * CALM, g + (light - g) * CALM, b + (light - b) * CALM
    local k = light > BRIGHTEST and BRIGHTEST / light or 1
    return r * k, g * k, b * k
end

-- The other way round: a colour as small text over a picture or a dark panel, brought up to a brightness it can be read at
-- (the game's blue and purple of rare and epic items are made for large names).
local DARKEST = 0.55
function U.TextColor(r, g, b)
    if ns.Secret.IsSecret(r) or type(r) ~= "number" then return r, g, b end
    local light = 0.299 * r + 0.587 * g + 0.114 * b
    local k = math.max(0, (DARKEST - light) / (1 - light))
    return r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k
end

-- A power type's colour (token like "MANA"): General's override when one is set, else the game's; nil when unknown.
function U.PowerColor(token)
    if type(token) ~= "string" then return nil end
    local over = ns.Theme and ns.Theme.settings.powerColors
    over = type(over) == "table" and over[token]
    if type(over) == "table" then return over.r or 1, over.g or 1, over.b or 1 end
    local c = PowerBarColor and PowerBarColor[token]
    if type(c) == "table" and c.r then return c.r, c.g, c.b end
    return nil
end

-- A dispel type's colour ("Magic", "Curse", "Disease", "Poison", "Bleed"): General's override, else the game's.
function U.DispelColor(kind)
    local over = kind and ns.Theme and ns.Theme.settings.dispelColors
    over = type(over) == "table" and over[kind]
    if type(over) == "table" then return over.r or 1, over.g or 1, over.b or 1 end
    local c = kind and rawget(_G, "DEBUFF_TYPE_" .. tostring(kind):upper() .. "_COLOR")
    if type(c) == "table" and c.r then return c.r, c.g, c.b end
    return nil
end

-- All of them on one curve, off which the game reads the colour of an aura whose type it keeps to itself
-- (C_UnitAuras.GetAuraDispelTypeColor, the aura container). none: "None" also gives auras without a type their colour;
-- otherwise they get none. nil when the client has no such curves.
local DISPEL_ID = { [1] = "Magic", [2] = "Curse", [3] = "Disease", [4] = "Poison", [9] = "Bleed", [11] = "Bleed" } -- (SpellDispelType)
function U.DispelCurve(none)
    local ok, curve = pcall(function()
        local c = C_CurveUtil.CreateColorCurve()
        c:SetType(Enum.LuaCurveType.Step)
        for id = 0, 12 do
            local r, g, b = U.DispelColor(DISPEL_ID[id] or none)
            c:AddPoint(id, CreateColor(r or 0, g or 0, b or 0, r and 1 or 0))
        end
        return c
    end)
    return ok and curve or nil
end

-- text in a class colour (|cffRRGGBB…|r)
function U.WrapClass(classFile, text)
    return "|cff" .. U.Hex(U.ClassColor(classFile)) .. tostring(text) .. "|r"
end

-- The player's position on the current map as 0..1 fractions, or nil (no map, instance, or secret values).
function U.PlayerMapXY()
    local mapID = C_Map.GetBestMapForUnit("player")
    local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    if ns.Secret.IsSecret(x) or ns.Secret.IsSecret(y) or not (x and y) or (x == 0 and y == 0) then return nil end
    return x, y
end

function U.PlayerKey()
    return UnitName("player") .. " - " .. GetRealmName()
end

