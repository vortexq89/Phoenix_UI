local _, ns = ...
local Opt = ns.Opt

local L = ns.L
local scaleGet = ns.Combat.CVarAccessors("uiScale", "number")
local _, rawScaleSet = ns.Combat.CVarAccessors("uiScale", "number")
local _, useScaleSet = ns.Combat.CVarAccessors("useUiScale")
-- uiScale only applies while useUiScale is on; the client keeps it between 0.64 and 1
local function scaleSet(m, v) useScaleSet(m, true); rawScaleSet(m, math.max(0.64, math.min(1, v))) end

-- Screen fit: what the screen gives Phoenix (pixels, UI units, scale) and, on a short screen, the two answers.
local function screenText()
    local G = ns.modules.General
    local pw, ph, uw, uh, sc = G.ScreenInfo()
    local line = L.GEN_FIT_SCREEN_VALUE:format(pw, ph, uw, uh, math.floor(sc * 100 + 0.5))
    if G.IsShort() then line = line .. "\n" .. L.GEN_FIT_SHORT end
    return line
end
local function screenReadout(row)
    local f = CreateFrame("Frame", nil, row)
    f:SetSize(300, 48) -- three lines on a short screen: the numbers and the hint (it was cut there, 8 Dec report)
    f.text = ns.Widgets.Text(f, "small", "text.secondary", "RIGHT")
    f.text:SetPoint("RIGHT")
    f.text:SetWidth(300)
    f.text:SetWordWrap(true)
    function f:SetValue(v) self.text:SetText(v) end
    f:SetValue(screenText())
    return f
end
local SCALE_MODES = {
    { value = "game", label = "GEN_SCALE_MODE_GAME" },
    { value = "pixel", label = "GEN_SCALE_MODE_PIXEL" },
    { value = "custom", label = "GEN_SCALE_MODE_CUSTOM" },
}
local FITS = { { value = "standard", label = "GEN_FIT_STANDARD" }, { value = "compact", label = "GEN_FIT_COMPACT" } }
local CHANNELS = {
    { value = "Master", label = "GEN_CHANNEL_MASTER" }, { value = "SFX", label = "GEN_CHANNEL_SFX" },
    { value = "Music", label = "GEN_CHANNEL_MUSIC" }, { value = "Ambience", label = "GEN_CHANNEL_AMBIENCE" },
    { value = "Dialog", label = "GEN_CHANNEL_DIALOG" },
}

local presets = {}
for _, p in ipairs(ns.Theme.presets) do presets[#presets + 1] = { value = p.key, label = p.label } end

-- Class colour overrides: two swatch rows; right-click a swatch to return to the game's colour.
local function classColors(first, last)
    local keys, tokens, labels = {}, {}, {}
    for i = first, last do
        local cf = ns.Theme.CLASSES[i]
        if not cf then break end -- (WoW Forever lists fewer classes)
        keys[#keys + 1] = "theme.classColors." .. cf
        tokens[#tokens + 1] = "class." .. cf
        labels[#labels + 1] = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cf] or cf
    end
    -- a row left with no swatch (Forever) is not offered
    return { type = "colors", keys = keys, tokens = tokens, labels = labels, keywords = "class colour color override custom",
        feature = #keys == 0 and "retailClasses" or nil }
end

-- Power and dispel colour overrides: swatch rows like the class colours (right-click returns to the game's colour).
local POWER_LABEL = { MAELSTROM = "MAELSTROM_POWER", INSANITY = "INSANITY_POWER", CHI = "CHI_POWER", SOUL_SHARDS = "SOUL_SHARDS_POWER",
    ARCANE_CHARGES = "ARCANE_CHARGES_POWER", ESSENCE = "POWER_TYPE_ESSENCE" }
local function powerColors(first, last)
    local keys, tokens, labels = {}, {}, {}
    for i = first, last do
        local p = ns.Theme.POWERS[i]
        if not p then break end -- (and fewer powers)
        keys[#keys + 1] = "theme.powerColors." .. p
        tokens[#tokens + 1] = "power." .. p
        local g = rawget(_G, POWER_LABEL[p] or p)
        labels[#labels + 1] = type(g) == "string" and g or p
    end
    return { type = "colors", keys = keys, tokens = tokens, labels = labels, keywords = "power colour color mana rage energy override",
        feature = #keys == 0 and "retailClasses" or nil }
end
local DISPEL_LABEL = { Magic = ns.L.GEN_DISPEL_MAGIC, Curse = ns.L.GEN_DISPEL_CURSE, Disease = ns.L.GEN_DISPEL_DISEASE,
    Poison = ns.L.GEN_DISPEL_POISON, Bleed = ns.L.GEN_DISPEL_BLEED }
local function dispelColors()
    local keys, tokens, labels = {}, {}, {}
    for _, d in ipairs(ns.Theme.DISPELS) do
        keys[#keys + 1] = "theme.dispelColors." .. d
        tokens[#tokens + 1] = "dispel." .. d
        labels[#labels + 1] = DISPEL_LABEL[d]
    end
    return { type = "colors", keys = keys, tokens = tokens, labels = labels, label = "GEN_DISPEL_COLORS",
      desc = "GEN_DISPEL_COLORS_DESC", keywords = "dispel debuff colour color magic curse poison disease bleed" }
end

-- The global rows of Phoenix › Colors, Fonts and Textures. They stay General's settings
-- (module = "General"), so profiles, reset and presets keep working; the pages are built in Config/Appearance.lua.
local function owned(list)
    for _, item in ipairs(list) do item.module = "General" end
    return list
end
ns.GlobalRows = {
    colors = owned({
    { type = "header", label = "APPEARANCE", icon = "theme" },
    { type = "select", key = "theme.preset", label = "THEME", desc = "THEME_DESC", values = presets, keywords = "color colour accent" },
    { type = "color", key = "theme.custom", label = "THEME_CUSTOM_COLOR",
      hidden = function(m) return m.db.theme.preset ~= "custom" end },
    { type = "toggle", key = "theme.liveEdge", label = "GEN_LIVE_EDGE", desc = "GEN_LIVE_EDGE_DESC",
      keywords = "gradient ember edge bar glow light signature" },
    { type = "toggle", key = "theme.softColors", label = "GEN_SOFT_COLORS", desc = "GEN_SOFT_COLORS_DESC",
      keywords = "class colour color bright pastel muted readable contrast" },
    { type = "header", label = "GEN_CLASS_COLORS", icon = "palette", desc = "GEN_CLASS_COLORS_DESC" },
    Opt.With(classColors(1, 7), { label = "GEN_CLASS_COLORS_A" }),
    Opt.With(classColors(8, 13), { label = "GEN_CLASS_COLORS_B" }),
    { type = "header", label = "GEN_POWER_COLORS", icon = "palette", desc = "GEN_POWER_COLORS_DESC" },
    Opt.With(powerColors(1, 5), { label = "GEN_POWER_COLORS_A" }),
    Opt.With(powerColors(6, 10), { label = "GEN_POWER_COLORS_B" }),
    Opt.With(powerColors(11, 16), { label = "GEN_POWER_COLORS_C" }),
    dispelColors(),
    }),
    font = owned({
    { type = "header", label = "TYPOGRAPHY", icon = "fonts" },
    { type = "toggle", key = "theme.expressway", label = "GEN_EXPRESSWAY", desc = "GEN_EXPRESSWAY_DESC",
      keywords = "font expressway elvui ellesmere phoenix" },
    { type = "font", key = "theme.uiFont", label = "UI_FONT", desc = "UI_FONT_DESC", allowDefault = true },
    { type = "font", key = "theme.unitFont", label = "UNIT_FONT", desc = "UNIT_FONT_DESC", allowDefault = true },
    { type = "range", key = "theme.fontScale", label = "FONT_SCALE", desc = "FONT_SCALE_DESC", min = 0.8, max = 1.4, step = 0.05,
      percent = true, keywords = "size accessibility" },
    { type = "select", key = "theme.outline", label = "GEN_OUTLINE", desc = "GEN_OUTLINE_DESC", values = ns.Opt.OUTLINE,
      keywords = "font outline thick monochrome global" },
    { type = "toggle", key = "blizzardFonts", label = "GEN_BLIZZARD_FONTS", desc = "GEN_BLIZZARD_FONTS_DESC",
      keywords = "replace blizzard game fonts names world" },
    }),
    edges = owned({
    { type = "header", label = "GEN_EDGES", icon = "palette", desc = "GEN_EDGES_DESC" },
    { type = "select", key = "theme.borderStyle", label = "BORDER", desc = "GEN_BORDER_DESC", values = Opt.BORDER_GLOBAL,
      keywords = "border edge glow outline shadow pixel inset ember global" },
    { type = "select", key = "theme.corners", label = "CORNERS", desc = "CORNERS_DESC", values = Opt.CORNERS_GLOBAL,
      keywords = "corner radius rounded round square shape" },
    { type = "range", key = "theme.borderSize", label = "BORDER_SIZE", min = 1, max = 6, step = 1 },
    { type = "color", key = "theme.borderColor", label = "BORDER_COLOR", token = "border.black", alpha = true, reset = true,
      classToken = true },
    { type = "range", key = "theme.shadowAlpha", label = "GEN_SHADOW_ALPHA", min = 0, max = 1, step = 0.05, percent = true,
      keywords = "shadow strength depth dark" },
    { type = "header", label = "GEN_WINDOW_LOOK", icon = "layout" },
    { type = "toggle", key = "theme.windowArt", label = "WINDOW_ART", desc = "WINDOW_ART_DESC",
      keywords = "background art image design glass rounded embers forge window" },
    { type = "toggle", key = "theme.emblemFX", label = "EMBLEM_FX", desc = "EMBLEM_FX_DESC", keywords = "logo glow embers animation" },
    }),
    texture = owned({
    { type = "header", label = "BAR_TEXTURE", icon = "textures" },
    { type = "texture", key = "theme.barTexture", label = "BAR_TEXTURE", desc = "BAR_TEXTURE_DESC" },
    }),
}

local LAYOUT_SETS = {
    { value = "classic", label = "GEN_SET_CLASSIC" },
    { value = "wide", label = "GEN_SET_WIDE" },
    { value = "healer", label = "GEN_SET_HEALER" },
    { value = "low", label = "GEN_SET_LOW" },
}

-- the game's own Edit Mode layout: Phoenix's, or back to the one before; both need a reload (Core/EditMode.lua)
local function switchGameLayout(use)
    local ok, why
    if use then ok, why = ns.EditMode:UsePhoenixLayout() else ok, why = ns.EditMode:LeavePhoenixLayout() end
    if ok then ns.Widgets:AskReload() else ns:Print(why) end
end
local LAYOUT_WORDS = "edit mode layout quest tracker objective cooldown manager micro menu bags experience minimap overlap position"

local generalRows = {
    { type = "tab", label = "TAB_DISPLAY" },
    { type = "header", label = "GEN_SCALE", icon = "layout", desc = "GEN_SCALE_HEADER_DESC" },
    { type = "custom", label = "GEN_FIT_SCREEN", desc = "GEN_FIT_SCREEN_DESC", height = 54, get = screenText,
      build = screenReadout, keywords = "screen resolution size units fit" },
    { type = "select", label = "GEN_SCALE_MODE", desc = "GEN_SCALE_MODE_DESC", values = SCALE_MODES, combat = true,
      get = function(m) return m:ScaleMode() end, set = function(m, v) m:SetScaleMode(v) end,
      keywords = "ui scale size uiparent pixel perfect crisp 768 custom game" },
    -- custom: Phoenix's own scale, also below the game's 64 % floor
    { type = "range", key = "scale.value", label = "GEN_SCALE_VALUE", desc = "GEN_SCALE_VALUE_DESC", min = 0.4, max = 1.15,
      step = 0.01, percent = true, combat = true, keywords = "ui scale size",
      hidden = function(m) return m:ScaleMode() ~= "custom" end },
    -- the game's own: its UI scale setting (CVar, 64 % to 100 %)
    { type = "range", label = "GEN_UI_SCALE", desc = "GEN_UI_SCALE_DESC", min = 0.64, max = 1, step = 0.01, combat = true,
      get = scaleGet, set = scaleSet, keywords = "ui scale size resolution uiscale",
      hidden = function(m) return m:ScaleMode() ~= "game" end },
    { type = "select", label = "GEN_LAYOUT_SET", desc = "GEN_LAYOUT_SET_DESC", values = LAYOUT_SETS, combat = true,
      get = function(m) return m.db.layoutSet end, set = function(m, v) m:ApplyLayoutSet(v) end,
      keywords = "layout set preset classic wide ultrawide low profile arrangement" },
    { type = "select", label = "GEN_FIT_LAYOUT", desc = "GEN_FIT_LAYOUT_DESC", values = FITS, combat = true,
      get = function(m) return m.db.fit end, set = function(m, v) m:ApplyFit(v) end,
      keywords = "compact layout short screen fit 768 laptop" },
    { type = "header", label = "GEN_GAME_LAYOUT", icon = "editmode", desc = "GEN_GAME_LAYOUT_DESC" },
    { type = "custom", label = "GEN_GAME_LAYOUT_NOW", height = 30, build = screenReadout, keywords = LAYOUT_WORDS,
      get = function() return ns.EditMode:ActiveLayout() end },
    { type = "button", label = "GEN_GAME_LAYOUT_USE", desc = "GEN_GAME_LAYOUT_USE_DESC", button = "GEN_GAME_LAYOUT_USE",
      icon = "editmode", variant = "primary", combat = true, keywords = LAYOUT_WORDS,
      hidden = function() return ns.EditMode:PhoenixLayoutActive() end, func = function() switchGameLayout(true) end },
    { type = "button", label = "GEN_GAME_LAYOUT_BACK", desc = "GEN_GAME_LAYOUT_BACK_DESC", button = "GEN_GAME_LAYOUT_BACK",
      icon = "reset", combat = true, keywords = LAYOUT_WORDS,
      hidden = function() return not ns.EditMode:PhoenixLayoutActive() end, func = function() switchGameLayout(false) end },
    { type = "header", label = "SPECICON_HEADER", icon = "user", desc = "SPECICON_HEADER_DESC",
      descWithout = { feature = "arena", desc = "SPECICON_HEADER_DESC_PLAIN" } },
    { type = "select", key = "specIconStyle", label = "SPECICON_STYLE", desc = "SPECICON_STYLE_DESC",
      values = ns.SpecIcon.Values(false), keywords = "spec icon round hex diamond shield glossy" },
    { type = "custom", label = "SPECICON_SAMPLES", height = 64, build = function(row) return ns.SpecIcon.Strip(row) end },
    { type = "tab", label = "TAB_BEHAVIOUR" },
    { type = "header", label = "GEN_ACCESS", icon = "home" },
    { type = "toggle", label = "GEN_MINIMAP_BUTTON", desc = "GEN_MINIMAP_BUTTON_DESC", keywords = "minimap icon launcher button open",
      get = function() return ns.Launcher:IsShown() end, set = function(_, v) ns.Launcher:SetShown(v) end },
    { type = "toggle", label = "GEN_MENU_ROWS", desc = "GEN_MENU_ROWS_DESC", keywords = "escape game menu reload button",
      get = function() return ns.Launcher:MenuShown() end, set = function(_, v) ns.Launcher:SetMenuShown(v) end },
    { type = "header", label = "GEN_SOUND", icon = "sound" },
    { type = "select", key = "theme.soundChannel", label = "GEN_CHANNEL", desc = "GEN_CHANNEL_DESC", values = CHANNELS,
      keywords = "sound channel master sfx volume" },
    { type = "input", key = "mute", label = "GEN_MUTE", desc = "GEN_MUTE_DESC", wide = true,
      keywords = "mute sound file id silence annoying" },
    { type = "header", label = "ACCESSIBILITY", icon = "user" },
    { type = "toggle", key = "theme.reduceMotion", label = "REDUCE_MOTION", desc = "REDUCE_MOTION_DESC", keywords = "animation" },
    -- T2-15 clean restore: every game setting Phoenix changed back to its value from before Phoenix (EllesmereUI)
    { type = "header", label = "GEN_RESTORE", icon = "reset", desc = "GEN_RESTORE_DESC" },
    { type = "custom", label = "GEN_RESTORE_COUNT", height = 30, keywords = "uninstall remove restore cvar clean game settings",
      get = function() return ns.L.GEN_RESTORE_COUNT_N:format(ns.Combat.ChangedCVars()) end, build = screenReadout },
    { type = "button", label = "GEN_RESTORE_BUTTON", desc = "GEN_RESTORE_BUTTON_DESC", button = "GEN_RESTORE_BUTTON",
      icon = "reset", variant = "danger", combat = true, keywords = "uninstall remove restore cvar clean game settings",
      func = function()
          local n = ns.Combat.RestoreCVars()
          ns:Print(ns.L.GEN_RESTORE_DONE:format(n))
          if ns.Config.RebuildPage then ns.Config:RebuildPage("General") end
      end },
}
-- the setup tools open Behaviour (Config/Presets.lua)
for i, item in ipairs(generalRows) do
    if item.type == "tab" and item.label == "TAB_BEHAVIOUR" then
        for n, row in ipairs(ns.Config and ns.Config.SetupRows or {}) do table.insert(generalRows, i + n, row) end
        break
    end
end
ns:RegisterOptions("General", generalRows)
