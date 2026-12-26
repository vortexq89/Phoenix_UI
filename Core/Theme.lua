local _, ns = ...

--[[ ns.Theme — design tokens for the "Vortex Ember" design language (docs/ARCHITECTURE.md §11).
    Modules never hard-code colours, fonts or spacing: they ask the theme. ]]
local T = {}
ns.Theme = T
local hex = ns.Util.HexToRGB

local function c(h, a)
    local r, g, b = hex(h)
    return { r, g, b, a or 1 }
end

-- One base theme: Vortex's own palette. Neutral graphite surfaces, white
-- borders and text at fixed alphas (they adapt to any surface), one accent: Vortex aqua by default.
local function w(a) return { 1, 1, 1, a } end
T.base = {
    ["bg.base"]       = c("101116", 1),              -- panel background
    ["bg.raised"]     = c("191A21", 1),              -- cards
    ["bg.sunken"]     = c("0B0C10", 1),              -- fields, the sidebar
    ["bg.hover"]      = c("1F2028", 1),              -- open lists, hovered rows
    ["bg.control"]    = c("292B35", 1),              -- buttons, one step above hover
    ["bg.overlay"]    = { 0, 0, 0, 0.6 },
    ["border.subtle"] = w(0.07),                     -- the global 1 px border
    ["border.strong"] = w(0.20),                     -- dropdown / emphasised border
    ["border.black"]  = { 0, 0, 0, 1 },              -- game-frame element borders
    ["text.primary"]  = w(1),
    ["text.secondary"] = w(0.53),                    -- dim text
    ["text.disabled"] = w(0.3),                      -- the bar of a dead or offline unit: spent, never brighter than a live one
    ["text.muted"]    = w(0.5),                      -- hints, captions; 0.5 keeps 4.5:1 on every surface (0.48 measured 4.49:1)
    ["state.success"] = c("3DDC97", 1),
    ["state.warning"] = c("FFC24B", 1),
    ["state.danger"]  = c("FF4D5E", 1),
    ["state.info"]    = c("4DA3FF", 1),
}

-- The accent: Vortex aqua over violet (default), six more for the other themes (Config/Presets.lua), the class colour, or one
-- colour you pick. surface leans the graphite of every panel toward the accent's temperature (a factor per channel,
-- about as bright as before); wash does the same to the window's painted stone, which is warm by itself.
T.presets = {
    { key = "vortex",  label = "THEME_VORTEX",  primary = "2FD3F7", secondary = "9DF7EA", glow = "5B3DF5",
      surface = { 0.84, 0.95, 1.38 }, wash = { 0.72, 0.82, 1 } },
    { key = "phoenix", label = "THEME_PHOENIX", primary = "FF7D0A", secondary = "FFB547", glow = "FF5500" },
    { key = "azure",   label = "THEME_AZURE",   primary = "5AAEFF", secondary = "A9D6FF", glow = "1F7BFF",
      surface = { 0.80, 0.97, 1.34 }, wash = { 0.70, 0.84, 1 } },
    { key = "violet",  label = "THEME_VIOLET",  primary = "B78CFF", secondary = "DCC8FF", glow = "7B3DFF",
      surface = { 1.04, 0.88, 1.34 }, wash = { 0.84, 0.76, 1 } },
    { key = "emerald", label = "THEME_EMERALD", primary = "46DB9A", secondary = "A6F2CF", glow = "0FA968",
      surface = { 0.80, 1.10, 1.00 }, wash = { 0.70, 0.96, 0.86 } },
    { key = "crimson", label = "THEME_CRIMSON", primary = "FF6B81", secondary = "FFB3BE", glow = "E0213F",
      surface = { 1.28, 0.90, 0.94 }, wash = { 1, 0.80, 0.82 } },
    { key = "silver",  label = "THEME_SILVER",  primary = "C8D2E4", secondary = "F0F4FC", glow = "8494B4",
      surface = { 0.94, 1.00, 1.12 }, wash = { 0.78, 0.86, 0.98 } },
    { key = "class",   label = "THEME_CLASS" },
    { key = "custom",  label = "THEME_CUSTOM" },
}

-- No role below 12: smaller sizes turn into blurry, blocky glyphs once the UI scale goes under 0.7.
-- ONE family for all Vortex text: Vortex Font (OFL, a tuned Sofia Sans Semi Condensed), or Expressway where the player
-- asks for it and another installed addon has it (Media:ResolveExternal). Weights carry the hierarchy: title 21 Bold,
-- heading 14 Bold, body 15, desc 13. Only the brand wordmark is Cinzel.
T.fontRoles = {
    brand   = { font = "CinzelBold",          size = 20, flags = "" },
    title   = { font = "VortexFontBold",     size = 21, flags = "" },
    heading = { font = "VortexFontBold",     size = 14, flags = "" },
    body    = { font = "VortexFont",         size = 15, flags = "" },
    desc    = { font = "VortexFont",         size = 13, flags = "" },
    number  = { font = "VortexFontSemiBold", size = 14, flags = "" },
    small   = { font = "VortexFont",         size = 13, flags = "" },
    unit    = { font = "VortexFontSemiBold", size = 13, flags = "OUTLINE" },
    combat  = { font = "VortexFontBold",     size = 18, flags = "OUTLINE" },
}

local tokens = {}
T.tokens = tokens
local view = tokens -- what Color() reads: the tokens in use, or a set lent for one painting (T:With)
T.settings = {
    preset = "vortex", custom = { r = 1, g = 0.490, b = 0.039 }, fontScale = 1,
    uiFont = "", unitFont = "", expressway = false, barTexture = "Light", reduceMotion = false, emblemFX = true, windowArt = true,
    corners = 4, softColors = true, liveEdge = true, -- the look of every bar and frame
    borderStyle = "vortex", borderSize = 1, borderColor = false, shadowAlpha = 0.75, outline = "NONE",
    soundChannel = "Master", classColors = {},
    powerColors = {}, dispelColors = {},
}

local function lighten(r, g, b, f) return r + (1 - r) * f, g + (1 - g) * f, b + (1 - b) * f end

-- Accent family for a preset key: { primary = {r,g,b}, secondary = {...}, glow = {...} }.
function T:PresetColors(key, custom)
    local preset
    for _, p in ipairs(self.presets) do if p.key == key then preset = p end end
    preset = preset or self.presets[1]
    if preset.primary then
        return { primary = { hex(preset.primary) }, secondary = { hex(preset.secondary) }, glow = { hex(preset.glow) } }
    end
    local r, g, b
    if preset.key == "class" then
        local _, classFile = UnitClass("player")
        r, g, b = ns.Util.ClassColor(classFile)
    else
        local cu = custom or self.settings.custom
        r, g, b = cu.r, cu.g, cu.b
    end
    return { primary = { r, g, b }, secondary = { lighten(r, g, b, 0.45) }, glow = { r * 0.8, g * 0.8, b * 0.8 } }
end

-- Classes for the class colour overrides (General); "class.<FILE>" tokens hold the game's own colour.
T.CLASSES = ns:ClassList({ "WARRIOR", "DEATHKNIGHT", "PALADIN", "MONK", "PRIEST", "SHAMAN", "DRUID", "ROGUE", "MAGE",
    "WARLOCK", "HUNTER", "DEMONHUNTER", "EVOKER" })

-- Power types and dispel types for General's colour overrides; "power.<TOKEN>" / "dispel.<Type>" tokens hold the
-- game's own colour (PowerBarColor / DEBUFF_TYPE_*_COLOR, read only).
T.POWERS = ns:PowerList({ "MANA", "RAGE", "FOCUS", "ENERGY", "RUNIC_POWER", "LUNAR_POWER", "MAELSTROM", "INSANITY", "FURY",
    "PAIN", "COMBO_POINTS", "HOLY_POWER", "CHI", "SOUL_SHARDS", "ARCANE_CHARGES", "ESSENCE" })
T.DISPELS = { "Magic", "Curse", "Disease", "Poison", "Bleed" }

-- A power's name in the game's own words. Some have another name than their token, and some are written for a number in front of
-- them ("Combo |4Point:Points;"): those read as many.
local POWER_NAME = { MAELSTROM = "MAELSTROM_POWER", INSANITY = "INSANITY_POWER", CHI = "CHI_POWER", SOUL_SHARDS = "SOUL_SHARDS_POWER",
    ARCANE_CHARGES = "ARCANE_CHARGES_POWER", COMBO_POINTS = "COMBO_POINTS_POWER", ESSENCE = "POWER_TYPE_ESSENCE" }
function T.PowerName(token)
    local name = rawget(_G, POWER_NAME[token] or token) or rawget(_G, token)
    if type(name) ~= "string" then return token end
    return (name:gsub("|4[^:;]*:([^;]*);", "%1"))
end

-- Every token a theme decides (surfaces, borders, text, accent), written into out.
local WHITE_WASH = { 1, 1, 1, 1 }
local function themed(self, out, key, custom)
    local lean, wash
    for _, p in ipairs(self.presets) do if p.key == key then lean, wash = p.surface, p.wash end end
    for k, v in pairs(self.base) do
        if lean and k:find("^bg%.") and k ~= "bg.overlay" then
            v = { math.min(1, v[1] * lean[1]), math.min(1, v[2] * lean[2]), math.min(1, v[3] * lean[3]), v[4] }
        end
        out[k] = v
    end
    out["art.wash"] = wash and { wash[1], wash[2], wash[3], 1 } or WHITE_WASH
    local p = self:PresetColors(key, custom)
    local r, g, b = p.primary[1], p.primary[2], p.primary[3]
    out["accent.primary"] = { r, g, b, 1 }
    out["accent.secondary"] = { p.secondary[1], p.secondary[2], p.secondary[3], 1 }
    out["accent.glow"] = { p.glow[1], p.glow[2], p.glow[3], 0.35 }
    out["accent.soft"] = { r, g, b, 0.10 }
    local tr, tg, tb = lighten(r, g, b, 0.15)
    out["accent.text"] = { tr, tg, tb, 1 }
    return out
end

function T:Rebuild()
    local pbc = rawget(_G, "PowerBarColor")
    for _, p in ipairs(T.POWERS) do
        local col = type(pbc) == "table" and pbc[p]
        tokens["power." .. p] = (type(col) == "table" and col.r) and { col.r, col.g, col.b, 1 } or { 1, 1, 1, 1 }
    end
    for _, d in ipairs(T.DISPELS) do
        local col = rawget(_G, "DEBUFF_TYPE_" .. d:upper() .. "_COLOR")
        tokens["dispel." .. d] = (type(col) == "table" and col.r) and { col.r, col.g, col.b, 1 } or { 0.8, 0.8, 0.8, 1 }
    end
    for _, cf in ipairs(T.CLASSES) do
        local cc = C_ClassColor and C_ClassColor.GetClassColor(cf)
        tokens["class." .. cf] = cc and { cc.r, cc.g, cc.b, 1 } or { 1, 1, 1, 1 }
    end
    themed(self, tokens, self.settings.preset)
end

--[[ Token sets for painting something in another theme without putting that theme on: a theme card, or the settings
    window while themes fade (Config/Fade.lua). A set is lent for one synchronous call, so the game's own frames, which
    repaint whenever they like, never see it. ]]
local FALLBACK = { __index = tokens } -- class, power and dispel colours are the same in every theme
function T:TokensFor(key, custom) return themed(self, setmetatable({}, FALLBACK), key, custom) end
function T:Snapshot()
    local out = setmetatable({}, FALLBACK)
    for k in pairs(self:TokensFor(self.settings.preset)) do out[k] = tokens[k] end
    return out
end
function T:Blend(a, b, t)
    local out = setmetatable({}, FALLBACK)
    for k, x in pairs(a) do
        local y = b[k]
        local xa, ya = x[4] or 1, y[4] or 1
        out[k] = { x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t, x[3] + (y[3] - x[3]) * t, xa + (ya - xa) * t }
    end
    return out
end
function T:With(set, fn, ...)
    local old = view
    view = set or tokens
    ns.SafeCall(fn, ...)
    view = old
end

function T:Color(token)
    local v = view[token] or view["text.primary"]
    return v[1], v[2], v[3], v[4]
end

function T:ColorObj(token)
    return CreateColor(self:Color(token))
end

function T:HexOf(token)
    local r, g, b = self:Color(token)
    return ns.Util.Hex(r, g, b)
end

function T:Wrap(text, token)
    return "|cff" .. self:HexOf(token) .. text .. "|r"
end

-- Returns path, size, flags for a role; sizeOverride lets in-world elements set their own size.
function T:Font(role, sizeOverride)
    local r = self.fontRoles[role] or self.fontRoles.body
    local s = self.settings
    local key = r.font
    if (role == "unit" or role == "combat") and s.unitFont ~= "" then key = s.unitFont end
    if (role == "body" or role == "desc") and s.uiFont ~= "" then key = s.uiFont end
    local size = sizeOverride or math.floor(r.size * (role ~= "unit" and role ~= "combat" and s.fontScale or 1) + 0.5)
    -- the global outline (Appearance & General) applies to every role drawn without one of its own
    local flags = r.flags
    if flags == "" and s.outline and s.outline ~= "NONE" then flags = ns.Skin and ns.Skin.OUTLINES[s.outline] or "" end
    return ns.Media:Font(key, role == "brand"), size, flags
end

function T:Bar() return ns.Media:Bar(self.settings.barTexture) end

-- Several theme settings at once repaint everything once: Hold(), the changes, Release().
local held, dirty = false, false
function T:Hold() held = true end
function T:Release()
    held = false
    if dirty then dirty = false; self:Apply() end
end

local lastPreset
function T:Apply(settings)
    if settings then self.settings = settings end
    if held then dirty = true return end
    local before = lastPreset and lastPreset ~= self.settings.preset and self:Snapshot() or nil
    lastPreset = self.settings.preset
    self:Rebuild()
    ns.Events:Fire("VUI_THEME_CHANGED")
    if before and self.OnNewColors then self.OnNewColors(before) end -- the settings window fades over (Config/Fade.lua)
end

T:Rebuild()
