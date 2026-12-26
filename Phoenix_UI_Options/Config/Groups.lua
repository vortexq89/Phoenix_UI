local _, ns = ...
local Config = ns.Config

--[[ The sidebar: eight parts, each a list of pages (module keys, or page keys registered with Config:RegisterPage). A part
    with one page is that page; the others unfold, one at a time, so there are never more than eight things to choose from
    first. Every module and page sits in exactly one part. This is menu-only: it never touches saved settings, and a module
    that is missing here (a new one, or a third-party plug-in) falls into the part for its category, so every page stays
    reachable. Pages a client lacks (Mythic+ and Sim on WoW Forever) simply drop out of their part. ]]
Config.GROUPS = {
    { key = "home", label = "HOME", icon = "home", entries = { "home" } },
    { key = "layout", label = "MOVERS", icon = "movers", entries = { "Movers" } },
    { key = "frames", label = "RAIL_FRAMES", icon = "unitframes",
      entries = { "studio", "UnitFrames", "GroupFrames", "NamePlates", "CastBars" } },
    { key = "bars", label = "RAIL_BARS", icon = "actionbars",
      entries = { "ActionBars", "Tracker", "CooldownText", "Auras", "SpellHistory" } },
    { key = "combat", label = "RAIL_COMBAT", icon = "pvp",
      entries = { "Encounters", "DamageMeter", "CombatText", "MythicPlus", "PvP", "Sim" } },
    { key = "windows", label = "RAIL_WINDOWS", icon = "interface",
      entries = { "Minimap", "DataTexts", "Chat", "social", "Bags", "Tooltip", "ItemLevel", "Quests", "GroupFinder", "Skins" } },
    { key = "helpers", label = "RAIL_HELPERS", icon = "test", entries = { "Automation", "Quality", "AFK" } },
    { key = "look", label = "RAIL_LOOK", icon = "palette",
      entries = { "appearance", "colors", "fonts", "textures", "glows", "sounds", "General", "profiles",
                  "about", "Bugs", "diagnostics", "plugins" } },
}

-- Pages reached through one sidebar row: its tabs lead to them (Renderer.lua, makeFamily). The first one is the row.
Config.FAMILIES = {
    { label = "APPEARANCE", pages = { "appearance", "colors", "fonts", "textures", "glows", "sounds" } },
    { label = "RAIL_SUPPORT", pages = { "about", "Bugs", "diagnostics", "plugins" } },
}
function Config:FamilyOf(key)
    for _, f in ipairs(self.FAMILIES) do
        for _, k in ipairs(f.pages) do if k == key then return f end end
    end
end
-- The page whose sidebar row stands for this one (itself, for most).
function Config:RowOf(key)
    local f = self:FamilyOf(key)
    return f and f.pages[1] or key
end

-- Where an unlisted module goes.
local FALLBACK = { system = "look", interface = "windows", combat = "combat", social = "windows", utility = "helpers" }

local partOf = {} -- [page] = the key of its part

-- A page or module that exists: built-in pages need a builder, modules must be visible.
function Config:EntryExists(key)
    if self.builders[key] then return true end
    local m = ns.modules[key]
    return m ~= nil and not m.hidden
end

-- The parts with their live pages: { key, label, icon, entries = { key, ... } }. Missing pages are dropped, and unlisted
-- modules are appended to the part of their category.
function Config:Groups()
    local out, placed, extra = {}, {}, {}
    for _, g in ipairs(self.GROUPS) do
        for _, key in ipairs(g.entries) do placed[key] = true end
    end
    for _, m in ipairs(ns.moduleList) do
        if not m.hidden and not placed[m.key] then
            local part = FALLBACK[m.category] or "look"
            extra[part] = extra[part] or {}
            table.insert(extra[part], m.key)
        end
    end
    wipe(partOf)
    for _, g in ipairs(self.GROUPS) do
        local entries = {}
        for _, list in ipairs({ g.entries, extra[g.key] or {} }) do
            for _, key in ipairs(list) do
                if self:EntryExists(key) then
                    entries[#entries + 1] = key
                    partOf[key] = g.key
                end
            end
        end
        if #entries > 0 then out[#out + 1] = { key = g.key, label = g.label, icon = g.icon, entries = entries } end
    end
    return out
end

function Config:PartOf(key)
    if not next(partOf) then self:Groups() end
    return partOf[key]
end

-- Label and icon of any entry (module or page).
function Config:EntryInfo(key)
    local m = ns.modules[key]
    if m then return ns.L[m.label] or m.label, m.icon end
    local p = self.pageInfo[key]
    if p then return ns.L[p.label] or p.label, p.icon end
    return key, "question"
end

-- The schema behind a page (a module's options or a built-in page's), for counts and search.
function Config:SchemaOf(key)
    if ns.modules[key] then return ns.options[key] end
    local info = self.pageInfo[key]
    local schema = info and info.schema
    if type(schema) == "function" then schema = schema() end
    return schema
end

-- How many settings a page has.
function Config:SettingsOf(key)
    local now = self.CountSettings and self.CountSettings(self:SchemaOf(key) or {}) or 0
    -- settings a module keeps on the global pages (General's colours, fonts and texture) still count
    for _, list in pairs(ns.GlobalRows or {}) do
        local mine = {}
        for _, item in ipairs(list) do if item.module == key then mine[#mine + 1] = item end end
        if self.CountSettings then now = now + self.CountSettings(mine) end
    end
    return now
end
