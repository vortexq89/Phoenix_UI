local _, ns = ...

--[[ General: the theme and typography shared by the config window and every skinned frame.
    Locked (always on). Its db.theme table *is* ns.Theme.settings.
    S16 adds the account-wide extras of Appearance & General: Blizzard's own fonts (font objects, never the
    STANDARD_TEXT_FONT global, which secure code reads) and the sound mute list. The floating damage font is
    the Combat Text page's, the chat font the Chat page's. S17 adds power and dispel colour overrides. ]]
-- false = the game's colour for that class
local CLASS_DEFAULTS = {}
for _, cf in ipairs(ns.Theme.CLASSES) do CLASS_DEFAULTS[cf] = false end
-- false = the game's colour for that power type / dispel type (S17)
local POWER_DEFAULTS, DISPEL_DEFAULTS = {}, {}
for _, p in ipairs(ns.Theme.POWERS) do POWER_DEFAULTS[p] = false end
-- t146: Blizzard's mana is pure blue (0, 0, 1), the harshest bar on screen; Phoenix's default is a softer azure
-- (any power colour can still be picked, and Reset comes back here)
POWER_DEFAULTS.MANA = { r = 0.16, g = 0.50, b = 0.98 }
for _, d in ipairs(ns.Theme.DISPELS) do DISPEL_DEFAULTS[d] = false end

local M = ns:NewModule("General", {
    label = "GENERAL", desc = "GENERAL_DESC", category = "system", order = 1, icon = "general", locked = true,
    defaults = {
        theme = {
            preset = "phoenix", custom = { r = 1, g = 0.490, b = 0.039 }, fontScale = 1,
            uiFont = "", unitFont = "", expressway = true, barTexture = "Satin", reduceMotion = false, emblemFX = true, windowArt = true,
            -- the style library defaults every module border set to "Follow Appearance" uses (Core/Style.lua)
            borderStyle = "solid", borderSize = 1, borderColor = false, shadowAlpha = 0.75, glowColor = false,
            surfaceAlpha = 1, outline = "NONE", soundChannel = "Master", classColors = CLASS_DEFAULTS,
            powerColors = POWER_DEFAULTS, dispelColors = DISPEL_DEFAULTS,
        },
        -- (6 Dec: re-fonting ~50 Blizzard font objects changed every menu and cut text: off by default)
        blizzardFonts = false, mute = "",
        artPreset = "phoenix-wings", -- look: "phoenix-wings" (v8.1 game-frame art) or "settings" (v7.1 settings art only)
        artKit = false, -- one theme (t213 #5): the picture art kit is off; flat EllesmereUI-style surfaces
        -- v11 game-frame art (UI/ArtKitHQ_*.lua): version "v11" | "v10.3" | "v8" (the v8.1 pieces only)
        art = { version = "v11", elite = { mode = "auto", classFrames = true }, resource = { style = "auto_power", tint = "preset" } },
        chromeStyle = "flat", -- Phoenix chrome icons: flat line glyphs (the one theme, t213 #5)
        specIconStyle = "zoomed", -- the shared spec icon look (UI/SpecIcon.lua); sites may override it
        -- Phoenix's UI scale (UIParent), below the game's 64 % floor too. Off: the game's own setting rules.
        scale = { enabled = false, auto = true, value = 0.71 },
        -- layout fit (screen fit): "standard" or "compact" (M.COMPACT, for screens under M.SHORT UI units tall)
        fit = "standard",
    },
})

-- Blizzard font objects re-faced by "Replace Blizzard fonts" (size and flags kept). Chat is not here.
M.FONT_OBJECTS = {
    "GameFontNormal", "GameFontHighlight", "GameFontDisable", "GameFontNormalSmall", "GameFontHighlightSmall",
    "GameFontDisableSmall", "GameFontNormalLarge", "GameFontHighlightLarge", "GameFontNormalMed3",
    "GameFontHighlightMedium", "GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall",
    "SystemFont_Shadow_Small", "SystemFont_Shadow_Med1", "SystemFont_Shadow_Med2", "SystemFont_Shadow_Large",
    "SystemFont_Med1", "SystemFont_Med2", "SystemFont_Small", "QuestFont", "NumberFontNormal",
    -- the faces the skinned windows use (Collections, Achievements, Group Finder, Character, Game Menu)
    "GameFontNormalLeft", "GameFontHighlightLeft", "GameFontHighlightSmallLeft", "GameFontNormalSmall2",
    "GameFontHighlightSmall2", "GameFontNormalHuge", "GameFontNormalMed1", "GameFontNormalMed2", "GameFontHighlightMed2",
    "GameFontNormalLarge2", "GameFontDisableLarge", "SystemFont_Large", "SystemFont_Huge1", "SystemFont_Shadow_Med3",
    "QuestFont_Large", "QuestFont_Huge", "Game12Font", "Game13Font", "Game15Font", "Game18Font", "Game20Font",
}

local originals = {}

local function faceFonts(on)
    local path = on and ns.Theme:Font("body")
    for _, name in ipairs(M.FONT_OBJECTS) do
        local obj = _G[name]
        if type(obj) == "table" and obj.GetFont then
            local p, size, flags = obj:GetFont()
            if not originals[name] and p then originals[name] = p end
            if on and size then obj:SetFont(path, size, flags or "")
            elseif originals[name] and size then obj:SetFont(originals[name], size, flags or "") end
        end
    end
    -- world names are drawn by the client from this global (read by C only, at login: "needs relog")
    if on and ns.Theme.settings.unitFont ~= "" then UNIT_NAME_FONT = ns.Media:Font(ns.Theme.settings.unitFont) end -- luacheck: ignore 121
end

-- "123, 456 789": sound file IDs from the mute list.
function M.ParseMute(text)
    local out, seen = {}, {}
    for id in tostring(text or ""):gmatch("%d+") do
        local n = tonumber(id)
        if n and n > 0 and not seen[n] then seen[n] = true; out[#out + 1] = n end
    end
    return out
end

local muted = {}
local function applyMute(list)
    local want = {}
    for _, id in ipairs(list) do want[id] = true end
    for id in pairs(muted) do
        if not want[id] then UnmuteSoundFile(id); muted[id] = nil end
    end
    for id in pairs(want) do
        if not muted[id] then MuteSoundFile(id); muted[id] = true end
    end
end

---------------------------------------------------------------- UI scale
M.SCALE_MIN, M.SCALE_MAX = 0.4, 1.15
local gameScale -- UIParent's scale before Phoenix first changed it (restored when the setting is turned off)

-- 768 / physical screen height: one UI unit per screen pixel.
function M.PixelPerfectScale()
    local _, h = GetPhysicalScreenSize()
    h = tonumber(h)
    if not h or h <= 0 then return nil end
    return 768 / h
end

-- The scale Phoenix wants, or nil when the game's own setting applies.
function M:WantedScale()
    local s = self.db.scale
    if not (s and s.enabled) then return nil end
    local v = s.auto and M.PixelPerfectScale() or tonumber(s.value)
    if not v then return nil end
    return math.max(M.SCALE_MIN, math.min(M.SCALE_MAX, v))
end

-- UIParent is the parent of protected frames: scaled out of combat only (deferred until combat ends).
local function applyScale()
    local v = M:WantedScale()
    if v then
        gameScale = gameScale or UIParent:GetScale()
        if math.abs(UIParent:GetScale() - v) > 0.0005 then UIParent:SetScale(v) end
    elseif gameScale then
        UIParent:SetScale(gameScale)
        gameScale = nil
    end
end
function M:ApplyScale() ns.Combat:Run("general.scale", applyScale) end

-- The UI scale as one choice: "game" (the game's own setting), "pixel" (one UI unit per screen pixel) or "custom".
function M:ScaleMode()
    local s = self.db.scale
    if not s.enabled then return "game" end
    return s.auto and "pixel" or "custom"
end
function M:SetScaleMode(mode)
    if mode ~= "game" then ns.DB:Set(self, "scale.auto", mode == "pixel") end
    ns.DB:Set(self, "scale.enabled", mode ~= "game")
end

---------------------------------------------------------------- screen fit
-- What the screen gives Phoenix: physical pixels, UI units and the scale in use. 1080p at the game's own scale is
-- 1366x768 UI units, too short to hold every boss-fight overlay beside the raid frames, debuffs and boss frames
-- (smoke test "default layout"). The player picks the answer: a smaller scale (pixel perfect or any custom value)
-- for more room, or the compact layout, which keeps the size and makes room in the top right instead.
M.SHORT = 900
M.COMPACT = {
    { module = "Auras", path = "headers.buffs.perRow", value = 7 },       -- buffs and debuffs narrower in the top right
    { module = "Auras", path = "headers.debuffs.perRow", value = 6 },
    { module = "Encounters", path = "warnings.width", value = 340 },      -- the warnings banner at the top centre
    { module = "Encounters", path = "timeline.max", value = 5 },          -- timeline bars above the cooldown rows
    { module = "Encounters", path = "timeline.width", value = 236 },
    { module = "DamageMeter", path = "meter.width", value = 186 },       -- the meter fits between bars and micro menu
    { place = "EncounterWarnings", pos = { point = "TOP", x = 0, y = -12 } },
    { place = "EncounterBars", pos = { point = "BOTTOM", x = 34, y = 500 } },
    { module = "DamageMeter", path = "meter.win1.x", value = 348 },
}

function M.ScreenInfo()
    local pw, ph = GetPhysicalScreenSize()
    local uw, uh = UIParent:GetWidth(), UIParent:GetHeight()
    return tonumber(pw) or 0, tonumber(ph) or 0, math.floor((uw or 0) + 0.5), math.floor((uh or 0) + 0.5),
        UIParent:GetScale() or 1
end
function M.IsShort() local _, _, _, uh = M.ScreenInfo(); return uh > 0 and uh < M.SHORT end

-- Applies the "compact" or "standard" layout fit. only = a module key: just that module's part (it was enabled
-- after the fit was chosen); standard values are the modules' own defaults. A value or place the player set by hand
-- (neither the standard nor the compact one) is left alone.
local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    return a.point == b.point and a.x == b.x and a.y == b.y
end
function M:ApplyFit(name, only)
    local compact = name == "compact"
    for _, e in ipairs(M.COMPACT) do
        if e.module and (not only or only == e.module) then
            local mod = ns.modules[e.module]
            if mod and mod.db and mod.defaults then
                local std, now = ns.Util.GetPath(mod.defaults, e.path), ns.Util.GetPath(mod.db, e.path)
                if same(now, compact and std or e.value) then ns.DB:Set(mod, e.path, compact and e.value or std) end
            end
        elseif e.place and not only then
            local now = ns.EditMode:GetPlace(e.place)
            if now == nil and compact then ns.EditMode:SetPlace(e.place, e.pos)
            elseif not compact and same(now, e.pos) then ns.EditMode:SetPlace(e.place, nil) end
        end
    end
    if not only then ns.DB:Set(self, "fit", name) end
end

function M:OnInitialize()
    ns.Theme:Apply(self.db.theme)
    if self.db.blizzardFonts then faceFonts(true) end
    applyMute(M.ParseMute(self.db.mute))
    -- the client resets UIParent's scale on these; Phoenix's setting is put back each time
    -- a module enabled after the compact fit was chosen takes its part of it
    ns.Events:On("PUI_MODULE_STATE", self, function(_, key, state)
        if state == "enabled" and self.db.fit == "compact" and key ~= self.key then self:ApplyFit("compact", key) end
    end)
    for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        ns.Events:On(ev, self, function() if self.db.scale.enabled then self:ApplyScale() end end)
    end
end

function M:OnSettingChanged(path)
    if path == "specIconStyle" then return ns.Events:Fire("PUI_SPECICON_STYLE") end
    if path == "chromeStyle" or path == "artKit" or path == "artPreset" or tostring(path):find("^art%.") then
        if ns.ChromeBevel then ns.ChromeBevel:Refresh() end
        if ns.EmblemFX then ns.EmblemFX:UpdateAll() end
        return ns.Events:Fire("PUI_THEME_CHANGED")
    end
    self:Refresh()
end

function M:Refresh()
    self:ApplyScale()
    ns.Theme:Apply(self.db.theme)
    if self.db.blizzardFonts or next(originals) then faceFonts(self.db.blizzardFonts) end
    applyMute(M.ParseMute(self.db.mute))
end
