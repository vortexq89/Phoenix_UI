local _, ns = ...

--[[ ns.Migrations — ordered schema upgrades of VortexUIDB (ARCHITECTURE §5.4).
    Each step runs at most once, inside SafeCall, and must tolerate any shape of old data. ]]
local Mg = {}
ns.Migrations = Mg

-- legacy (Vortex_UI 11.x AceDB profile) path -> { module, key, transform? }
local THEMES = { PhoenixFlame = "vortex", Dark = "vortex", Blizzard = "vortex", Class = "class", Custom = "custom" }
local function bool(v) if type(v) == "boolean" then return v end end

local LEGACY_MAP = {
    { "general.theme", "General", "theme.preset", function(v) return THEMES[v] end },
    { "general.automation.delete", "Automation", "fillDelete", bool },
    { "general.automation.decline", "Automation", "declineDuels", bool },
    { "general.automation.repair", "Automation", "repair", function(v)
        if v == false then return "off" elseif v == "Guild" then return "guild" elseif v ~= nil then return "player" end
    end },
    { "general.automation.sell", "Automation", "sellJunk", bool },
    { "general.automation.invite", "Automation", "acceptInvites", bool },
    { "general.automation.release", "Automation", "autoRelease", bool },
    { "general.automation.resurrect", "Automation", "acceptResurrect", bool },
    { "general.automation.cinematic", "Automation", "skipCinematics", bool },
    { "general.cosmetic.afkscreen", "AFK", "enabled", bool },
    { "general.cosmetic.talkhead", "Quality", "hideTalkingHead", bool },
    { "general.cosmetic.errors", "Quality", "filterErrors", bool },
    { "general.display.ilvl", "ItemLevel", "enabled", bool },
    { "general.display.fps", "DataTexts", "fps", bool },
    { "general.display.ms", "DataTexts", "latency", bool },
    { "general.display.movementSpeed", "DataTexts", "speed", bool },
    { "unitframes.classcolor", "UnitFrames", "classColor", bool },
    { "nameplates.healthtext", "NamePlates", "healthText", bool },
    { "actionbar.buttons.key", "ActionBars", "hotkeys", bool },
    { "actionbar.buttons.macro", "ActionBars", "macroText", bool },
    { "actionbar.buttons.range", "ActionBars", "rangeTint", bool },
    { "castbars.icon", "CastBars", "icon", bool },
    { "castbars.timer", "CastBars", "timer", bool },
    { "castbars.showLatency", "CastBars", "latency", bool },
    { "tooltip.mouseanchor", "Tooltip", "anchor", function(v) if v == true then return "CURSOR" end end },
    { "tooltip.hideincombat", "Tooltip", "hideInCombat", bool },
    { "tooltip.targetOfTarget", "Tooltip", "target", bool },
    { "tooltip.roleIcons", "Tooltip", "role", bool },
    { "chat.link", "Chat", "urls", bool },
    { "chat.copy", "Chat", "copyButton", bool },
    -- 11.x "Save chat history" kept received lines across sessions; 2.0 keeps what you typed (secret message text
    -- can no longer be stored). The switch carries over; the old stored lines do not.
    { "chat.history.enabled", "Chat", "keepHistory", bool },
    -- 11.x Mythic+ panel. Timer scale/position/colours have no counterpart: Edit Mode places the timer, the theme
    -- colours it. enhanceKeystones (keystone tooltips) and autoGossip have no 2.0 feature to map to.
    { "mythicplus.enabled", "MythicPlus", "enabled", bool },
    { "mythicplus.showTimer", "MythicPlus", "timer", bool },
    { "mythicplus.showObjectives", "MythicPlus", "timerForces", bool },
    { "mythicplus.showObjectives", "MythicPlus", "timerBosses", bool },
    { "mythicplus.deathTracker", "MythicPlus", "timerDeaths", bool },
    { "maps.coords", "Minimap", "coords", bool },
    { "maps.clock", "DataTexts", "clock", bool },
    { "misc.safequeue", "PvP", "safeQueue", bool },
    { "misc.tabbinder", "PvP", "tabBinder", bool },
    { "misc.surrender", "PvP", "surrender", bool },
}

local function importLegacy(sv)
    local legacy = Phoenix_UIDB
    if type(legacy) ~= "table" or type(legacy.profiles) ~= "table" then return end
    local U = ns.Util
    local imported, skipped = 0, 0
    for name, old in pairs(legacy.profiles) do
        if type(name) == "string" and type(old) == "table" and not sv.profiles[name] then
            local profile = { modules = {} }
            for _, row in ipairs(LEGACY_MAP) do
                local ok, value = pcall(U.GetPath, old, row[1]) -- tolerate non-table intermediates
                if ok and value ~= nil then
                    local v = row[4] and row[4](value)
                    if v ~= nil then
                        profile.modules[row[2]] = profile.modules[row[2]] or {}
                        U.SetPath(profile.modules[row[2]], row[3], v)
                        imported = imported + 1
                    else
                        skipped = skipped + 1
                    end
                end
            end
            sv.profiles[name] = profile
        end
    end
    if type(legacy.profileKeys) == "table" then
        for char, name in pairs(legacy.profileKeys) do
            if type(char) == "string" and type(name) == "string" and sv.profiles[name] and not sv.profileKeys[char] then
                sv.profileKeys[char] = name
            end
        end
    end
    Mg.legacyReport = { imported = imported, skipped = skipped }
end

-- 2.0 keys that became per-element style tables in 2.1: { module, old path, new path }.
Mg.MOVES = {
    { "NamePlates", "textSize", "health.size" },
    { "ActionBars", "fontSize", "hotkey.size" },
    { "Auras", "durationSize", "duration.size" },
    { "Auras", "countSize", "count.size" },
    { "GroupFrames", "nameSize", "name.size" },
    { "Bags", "countSize", "count.size" },
}

-- Settings that changed owner: { from module, path, to module, path }. The countdown voice moved from
-- Auras & Cooldowns (Tracker) to Encounters in 2.0 Stage 1, so one module owns every pull and start timer.
Mg.MODULE_MOVES = {
    { "Tracker", "countdown", "Encounters", "countdown" },
    -- the Quality of Life marker bar merged into the Group Frames raid marker bar
    { "Quality", "markers", "GroupFrames", "markers.show" },
}

-- Settings whose value changed shape: { module, old path, new path, convert(old) -> new }.
Mg.CONVERTS = {
    -- 2.0 "Square minimap" switch -> 2.1 shape picker (round, square, rectangle)
    { "Minimap", "square", "shape", function(v) if v == false then return "ROUND" elseif v == true then return "SQUARE" end end },
}

-- Choices that are gone: { module, { its settings }, { [old value] = the nearest one left } }.
local BUFFS = "profiles.%s.groupAuras.buffs.mode"
Mg.RETIRED = {
    -- "Corners" took whatever came first, and was empty in a fight
    { "GroupFrames", { BUFFS:format("party"), BUFFS:format("raid"), BUFFS:format("large") }, { corners = "spells" } },
}

local function convert(modules)
    for _, row in ipairs(Mg.CONVERTS) do
        local db = modules[row[1]]
        if type(db) == "table" and db[row[2]] ~= nil then
            local value = row[4](db[row[2]])
            if value ~= nil and db[row[3]] == nil then db[row[3]] = value end
            db[row[2]] = nil
        end
    end
    for _, row in ipairs(Mg.RETIRED) do
        for _, path in ipairs(row[2]) do
            local ok, value = pcall(ns.Util.GetPath, modules[row[1]], path)
            if ok and value ~= nil and row[3][value] then ns.Util.SetPath(modules[row[1]], path, row[3][value]) end
        end
    end
end

local function moveBetweenModules(modules)
    for _, row in ipairs(Mg.MODULE_MOVES) do
        local from = modules[row[1]]
        local value
        if type(from) == "table" then value = from[row[2]] end
        if value ~= nil then
            modules[row[3]] = type(modules[row[3]]) == "table" and modules[row[3]] or {}
            local to = modules[row[3]]
            local ok, old = pcall(ns.Util.GetPath, to, row[4])
            if ok and old == nil then pcall(ns.Util.SetPath, to, row[4], value) end
            from[row[2]] = nil
        end
    end
end

-- Moves flat 2.0 keys into the style specs of one profile and settings that changed module to their new
-- owner; idempotent (a moved key no longer exists).
local function moveProfile(profile)
    local U = ns.Util
    local modules = type(profile) == "table" and type(profile.modules) == "table" and profile.modules
    if modules then moveBetweenModules(modules); convert(modules) end
    for _, row in ipairs(modules and Mg.MOVES or {}) do
        local db = modules[row[1]]
        local ok, value = pcall(U.GetPath, db, row[2])
        if type(db) == "table" and ok and value ~= nil then
            local okNew = pcall(U.SetPath, db, row[3], value)
            if okNew then U.SetPath(db, row[2], nil) end
        end
    end
end

-- One theme. The old accent presets, the picture art kit, chrome bevel icons and the global border /
-- shadow / glow / surface overrides go back to the one theme's values (custom and class accents are kept).
local OLD_PRESETS = { ember = true, frost = true, fel = true, arcane = true }
local function oneTheme(sv)
    for _, profile in pairs(sv.profiles) do
        local g = type(profile) == "table" and type(profile.modules) == "table" and profile.modules.General
        if type(g) == "table" then
            local t = type(g.theme) == "table" and g.theme
            if t then
                if OLD_PRESETS[t.preset] then t.preset = nil end
                for _, k in ipairs({ "borderStyle", "borderSize", "borderColor", "shadowAlpha", "glowColor", "surfaceAlpha" }) do
                    t[k] = nil
                end
            end
            g.artKit, g.artPreset, g.art, g.chromeStyle = nil, nil, nil, nil
        end
    end
end
Mg.OneTheme = oneTheme

-- 7 Nov 2026: Vortex colours. The green accent of the first builds becomes Vortex ember. A stored "eui" preset (the
-- old default) goes back to the default; a custom colour still equal to the old green default follows it unless the
-- profile chose "custom". Class and custom accents the player picked are kept.
local OLD_GREEN = { r = 0.047, g = 0.824, b = 0.616 }
local function vortexColors(sv)
    for _, profile in pairs(sv.profiles) do
        local g = type(profile) == "table" and type(profile.modules) == "table" and profile.modules.General
        local t = type(g) == "table" and type(g.theme) == "table" and g.theme
        if t then
            if t.preset == "eui" then t.preset = nil end
            local cu = t.custom
            if t.preset ~= "custom" and type(cu) == "table" and cu.r == OLD_GREEN.r and cu.g == OLD_GREEN.g
                and cu.b == OLD_GREEN.b then
                t.custom = nil
            end
        end
    end
end
Mg.VortexColors = vortexColors

local function moveKeys(sv)
    for _, profile in pairs(sv.profiles) do moveProfile(profile) end
end

-- Audit C14: auto repair and auto sell junk no longer start switched on (plan 5.14: anything that acts for the
-- player defaults to off). A profile that existed before keeps what it was doing: the old defaults are written out.
local function keepAutomation(sv)
    for _, profile in pairs(sv.profiles) do
        if type(profile) == "table" then
            profile.modules = type(profile.modules) == "table" and profile.modules or {}
            local a = type(profile.modules.Automation) == "table" and profile.modules.Automation or {}
            profile.modules.Automation = a
            if a.repair == nil then a.repair = "player" end
            if a.sellJunk == nil then a.sellJunk = true end
        end
    end
end
Mg.KeepAutomation = keepAutomation

-- the default places were laid out again for a fresh install (1366x768 up; several frames now anchor to the
-- bottom edge). A frame the player moved has only the changed parts of its place saved (defaults are stripped), so
-- the missing parts would now come from the new defaults and throw it somewhere else: they are written out from the
-- old defaults instead, with the old size where the new one belongs to the new place. Frames never moved take the
-- new layout.
local OLD_PLACES = {
    { "UnitFrames", { "units", "player" }, { point = "CENTER", x = -290, y = -190 } },
    { "UnitFrames", { "units", "target" }, { point = "CENTER", x = 290, y = -190 } },
    { "UnitFrames", { "units", "targettarget" }, { point = "CENTER", x = 474, y = -190 } },
    { "UnitFrames", { "units", "focus" }, { point = "CENTER", x = -470, y = 40 } },
    { "UnitFrames", { "units", "focustarget" }, { point = "CENTER", x = -320, y = 40 } },
    { "UnitFrames", { "units", "pet" }, { point = "CENTER", x = -350, y = -232 } },
    { "UnitFrames", { "units", "boss" }, { point = "RIGHT", x = -260, y = 200 }, { height = 40, spacing = 34 } },
    { "UnitFrames", { "totems" }, { point = "CENTER", x = 0, y = -214 } },
    { "CastBars", { "bars", "player" }, { point = "BOTTOM", x = 0, y = 230 } },
    { "CastBars", { "bars", "target" }, { point = "CENTER", x = 290, y = -246 } },
    { "CastBars", { "bars", "focus" }, { point = "CENTER", x = -470, y = -6 } },
    { "CastBars", { "bars", "pet" }, { point = "CENTER", x = -350, y = -262 } },
    { "CastBars", { "bars", "boss" }, { point = "RIGHT", x = -260, y = 178 } },
    { "CastBars", { "gcd" }, { point = "BOTTOM", x = 0, y = 214 } },
    { "GroupFrames", { "profiles", "raid" }, { point = "TOPLEFT", x = 24, y = -260 } },
    { "GroupFrames", { "profiles", "large" }, { point = "TOPLEFT", x = 24, y = -260 }, { width = 72 } },
    { "GroupFrames", { "tanks" }, { point = "TOPLEFT", x = 24, y = -120 } },
    { "DamageMeter", { "meter", "win1" }, { point = "BOTTOMRIGHT", x = -16, y = 220 } },
    { "DamageMeter", { "meter", "win2" }, { point = "BOTTOMRIGHT", x = -306, y = 220 } },
    { "DamageMeter", { "meter", "win3" }, { point = "BOTTOMRIGHT", x = -16, y = 420 } },
    { "DamageMeter", { "threat" }, { point = "RIGHT", x = -260, y = -120 } },
    { "Auras", { "headers", "buffs" }, { point = "TOPRIGHT", x = -205, y = -12 } },
    { "Auras", { "headers", "debuffs" }, { point = "TOPRIGHT", x = -205, y = -170 } },
    { "Auras", { "enchant" }, { point = "TOPRIGHT", x = -205, y = -130 } },
    { "Auras", { "private" }, { point = "TOPRIGHT", x = -205, y = -260 } },
    { "ActionBars", { "bars", "bar1" }, { point = "BOTTOM", x = 0, y = 26 } },
    { "ActionBars", { "bars", "bar2" }, { point = "BOTTOM", x = 0, y = 70 } },
    { "ActionBars", { "bars", "bar3" }, { point = "BOTTOM", x = 0, y = 114 } },
    { "ActionBars", { "bars", "pet" }, { point = "BOTTOM", x = 0, y = 158 } },
    { "ActionBars", { "bars", "stance" }, { point = "BOTTOM", x = 0, y = 194 } },
    { "ActionBars", { "bars", "bar4" }, { point = "RIGHT", x = -6, y = 0 }, { width = 40, height = 40 } },
    { "ActionBars", { "bars", "bar5" }, { point = "RIGHT", x = -50, y = 0 }, { width = 40, height = 40 } },
    { "Tracker", { "viewers", "custom1", "position" }, { point = "BOTTOM", x = 0, y = 232 } },
    { "Tracker", { "viewers", "custom2", "position" }, { point = "BOTTOM", x = 0, y = 276 } },
    { "Tracker", { "viewers", "custom3", "position" }, { point = "BOTTOM", x = 0, y = 320 } },
}
Mg.OLD_PLACES = OLD_PLACES

local function keepPlaces(sv)
    for _, profile in pairs(sv.profiles) do
        local modules = type(profile) == "table" and type(profile.modules) == "table" and profile.modules
        for _, e in ipairs(modules and OLD_PLACES or {}) do
            local t = modules[e[1]]
            for _, k in ipairs(e[2]) do t = type(t) == "table" and t[k] or nil end
            if type(t) == "table" and (t.point ~= nil or t.x ~= nil or t.y ~= nil) then
                for k, v in pairs(e[3]) do if t[k] == nil then t[k] = v end end
                for k, v in pairs(e[4] or {}) do if t[k] == nil then t[k] = v end end
            end
        end
    end
end
Mg.KeepPlaces = keepPlaces

-- Phoenix UI became Vortex UI: the choice "Phoenix" (who draws a frame, a border, an arrow) and the addon's own font have
-- their new names in what was saved. The Phoenix colours are still a theme of their own and stay what they are.
local function vortexNames(t)
    local path = t.path -- (a step of a specialization's own settings: { path = { … }, v = value })
    if type(path) == "table" and path[#path] == "preset" then return end
    for k, v in pairs(t) do
        if type(v) == "table" then vortexNames(v)
        elseif v == "phoenix" and k ~= "preset" then t[k] = "vortex"
        elseif type(v) == "string" and v:find("^PhoenixFont") then t[k] = v:gsub("^Phoenix", "Vortex") end
    end
end
local function newNames(sv)
    for _, profile in pairs(sv.profiles) do if type(profile) == "table" then vortexNames(profile) end end
    local g = type(sv.global) == "table" and sv.global or {}
    for _, key in ipairs({ "shared", "modules" }) do if type(g[key]) == "table" then vortexNames(g[key]) end end
end

-- Profiles imported from an older export string get the same upgrade.
function Mg:UpgradeProfile(profile, schema)
    if (tonumber(schema) or 0) < ns.C.SCHEMA then
        ns.SafeCall(moveProfile, profile)
        if (tonumber(schema) or 0) < 8 then ns.SafeCall(oneTheme, { profiles = { profile } }) end
        if (tonumber(schema) or 0) < 9 then ns.SafeCall(vortexColors, { profiles = { profile } }) end
        if (tonumber(schema) or 0) < 10 then ns.SafeCall(keepAutomation, { profiles = { profile } }) end
        if (tonumber(schema) or 0) < 11 then ns.SafeCall(keepPlaces, { profiles = { profile } }) end
        ns.SafeCall(newNames, { profiles = { profile } })
    end
    return profile
end

Mg.steps = {
    { version = 1, run = importLegacy },
    { version = 2, run = moveKeys },
    { version = 3, run = moveKeys },   -- GroupFrames.nameSize joined MOVES after step 2 shipped on the branch
    { version = 4, run = moveKeys },   -- Tracker.countdown -> Encounters.countdown (MODULE_MOVES)
    { version = 5, run = moveKeys },   -- Minimap.square -> Minimap.shape (CONVERTS)
    { version = 6, run = moveKeys },   -- Bags.countSize -> Bags.count.size (MOVES)
    { version = 7, run = moveKeys },   -- Quality.markers -> GroupFrames.markers.show (MODULE_MOVES)
    { version = 8, run = oneTheme },   -- one theme
    { version = 9, run = vortexColors }, -- Vortex colours: ember default accent, graphite surfaces
    { version = 10, run = keepAutomation }, -- audit C14: repair / sell junk default off, existing profiles keep theirs
    { version = 11, run = keepPlaces },  -- new default places; frames the player moved stay where they were
    { version = 12, run = moveKeys },  -- Group Frames: buffs in "corners" -> each spell in its own place (RETIRED)
    { version = 13, run = newNames },  -- Phoenix UI is Vortex UI
}

function Mg:Run(sv)
    for _, step in ipairs(self.steps) do
        if sv.schema < step.version then
            -- Audit C12: a step that fails is not stamped. It is reported (ns.ErrorHandler, the Bugs page), runs
            -- again at the next login, and the later steps wait for it since they build on its result.
            if not ns.SafeCall(step.run, sv) then
                self.failed = step.version
                break
            end
            sv.schema = step.version
        end
    end
    -- Legacy tables are dropped from disk once read (they stay listed in the TOC for one release); kept while
    -- the import step itself has not succeeded.
    if sv.schema >= 1 then Phoenix_UIDB, Phoenix_UIPerCharDB = nil, nil end
end
