local _, ns = ...
local L = ns.L
local W, Skin, Media, Theme = ns.Widgets, ns.Skin, ns.Media, ns.Theme
local Config = ns.Config
local U = ns.Util

--[[ Vortex › Appearance: seven complete themes, put on in one click, with Undo for the session. A theme only writes
    settings that already exist (the same values you could pick by hand); it never adds or renames saved keys. It
    also puts every font and texture row that allows it back to Default, so the whole interface follows the theme.
    Resting the mouse on a card shows the theme on this window first (Config/Fade.lua). The setup offers the same cards. ]]
local PRESETS = {
    { key = "vortex", label = "PRESET_VORTEX", desc = "PRESET_VORTEX_DESC",
      general = { preset = "vortex", barTexture = "Light", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 4 } },
    { key = "phoenix", label = "PRESET_PHOENIX", desc = "PRESET_PHOENIX_DESC",
      general = { preset = "phoenix", barTexture = "Light", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 4 } },
    { key = "clean", label = "PRESET_CLEAN", desc = "PRESET_CLEAN_DESC",
      general = { preset = "azure", barTexture = "Flat", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 2 } },
    { key = "vivid", label = "PRESET_VIVID", desc = "PRESET_VIVID_DESC",
      general = { preset = "violet", barTexture = "Smooth", uiFont = "", unitFont = "VortexFontBold",
          borderStyle = "glow", corners = 7 } },
    { key = "grove", label = "PRESET_GROVE", desc = "PRESET_GROVE_DESC",
      general = { preset = "emerald", barTexture = "Soft", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 11 } },
    { key = "crimson", label = "PRESET_CRIMSON", desc = "PRESET_CRIMSON_DESC",
      general = { preset = "crimson", barTexture = "Gradient", uiFont = "", unitFont = "", borderStyle = "ember", corners = 2 } },
    { key = "moonlight", label = "PRESET_MOONLIGHT", desc = "PRESET_MOONLIGHT_DESC",
      general = { preset = "silver", barTexture = "Satin", uiFont = "", unitFont = "", borderStyle = "vortex", corners = 7 } },
}
Config.PRESETS = PRESETS

-- Border rows a theme sets to follow it (module, path); the style itself is General's theme.borderStyle.
local BORDERS = {
    { "Auras", "border.style" }, { "NamePlates", "border.style" }, { "GroupFrames", "border.style" },
    { "CastBars", "bars.player.border.style" }, { "CastBars", "bars.target.border.style" },
    { "CastBars", "bars.focus.border.style" },
    { "Tracker", "viewers.essential.border.style" }, { "Tracker", "viewers.utility.border.style" },
    { "Tracker", "viewers.buffs.border.style" }, { "Tracker", "viewers.bars.border.style" },
}

local undo -- { { m, path, old }, ... } of the last preset applied this session

local function set(changes, m, path, value)
    if not (m and m.db) then return end
    local old = U.GetPath(m.db, path)
    if old == nil or U.Equal(old, value) then return end
    changes[#changes + 1] = { m, path, U.DeepCopy(old) }
    ns.DB:Set(m, path, value)
end

-- Every font/texture row that can follow the theme, as (module, path) pairs.
local function followRows()
    local out = {}
    if not Config.MirrorCollect then return out end
    for _, kind in ipairs({ "font", "texture" }) do
        for _, e in ipairs(Config.MirrorCollect(kind)) do
            if e.item.allowDefault then
                if e.units then
                    for _, u in ipairs(e.units) do out[#out + 1] = { e.m, (e.item.key:gsub("@", u)) } end
                else
                    out[#out + 1] = { e.m, e.item.key }
                end
            end
        end
    end
    return out
end

function Config:ApplyPreset(key)
    local p
    for _, it in ipairs(PRESETS) do if it.key == key then p = it end end
    if not p then return 0 end
    local changes = {}
    local general = ns.modules.General
    Theme:Hold() -- everything repaints once, at the end
    for k, v in pairs(p.general) do set(changes, general, "theme." .. k, v) end
    for _, b in ipairs(BORDERS) do
        local m = ns.modules[b[1]]
        if m and U.GetPath(m.defaults, b[2]) ~= nil then set(changes, m, b[2], "theme") end
    end
    for _, r in ipairs(followRows()) do set(changes, r[1], r[2], "") end
    if #changes > 0 then undo = changes end
    Theme:Release()
    return #changes
end

--[[ Somebody's look (Config/Look.lua) over yours, undone like a theme. values: { { m, path, value }, ... }.
    Returns how many settings changed. ]]
function Config:ApplyLookValues(values)
    local changes = {}
    Theme:Hold()
    for _, v in ipairs(values) do set(changes, v[1], v[2], v[3]) end
    if #changes > 0 then undo = changes end
    Theme:Release()
    return #changes
end

-- The theme in use: the one whose colours, bars, fonts and borders are all as it sets them (nil: a look of your own).
function Config:CurrentTheme()
    for _, p in ipairs(PRESETS) do
        local all = true
        for k, v in pairs(p.general) do if Theme.settings[k] ~= v then all = false end end
        if all then return p.key end
    end
end

function Config:UndoPreset()
    if not undo then return 0 end
    local n = #undo
    Theme:Hold()
    for i = n, 1, -1 do
        local c = undo[i]
        ns.DB:Set(c[1], c[2], c[3])
    end
    undo = nil
    Theme:Release()
    return n
end

function Config:CanUndoPreset() return undo ~= nil end

---------------------------------------------------------------- the theme card
-- One theme, drawn in its own colours, texture, fonts and border whatever the window wears. The whole card is the
-- button; resting on it shows the theme on the window. small: no description (the setup's narrow column).
-- A theme without a key (somebody's look, Config/ShareWindow.lua: title, custom) is only a picture.
local function lookCard(parent, p, width, onApply, small)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(width, small and 88 or 146)
    c.theme = p
    c.accent = W.Texture(c, "ARTWORK", 2)
    c.accent:SetPoint("TOPLEFT", 12, 0); c.accent:SetPoint("TOPRIGHT", -12, 0)
    c.accent:SetHeight(2)
    c.title = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.title:SetPoint("TOPLEFT", 14, -13); c.title:SetPoint("TOPRIGHT", -34, -13)
    c.title:SetJustifyH("LEFT"); c.title:SetWordWrap(false)
    c.check = W.Icon(c, "check", 14, "accent.primary")
    c.check:SetPoint("TOPRIGHT", -12, -13)
    if not small then
        c.desc = W.Text(c, "small", "text.secondary", "LEFT")
        c.desc:SetPoint("TOPLEFT", 14, -36); c.desc:SetPoint("TOPRIGHT", -14, -36)
        c.desc:SetWordWrap(true)
        c.desc:SetMaxLines(3) -- the full text is the card's tooltip
    end
    c.bars = {}
    for i, v in ipairs({ 0.86, 0.6, 0.34 }) do
        local b = CreateFrame("StatusBar", nil, c)
        b:SetMinMaxValues(0, 1); b:SetValue(v)
        b:SetHeight(i == 1 and 16 or 8)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.edge = CreateFrame("Frame", nil, b)
        b.edge:SetAllPoints()
        Skin:Clip(b.edge, b.bg, true)
        c.bars[i] = b
    end
    c.bars[1]:SetPoint("BOTTOMLEFT", 14, 40); c.bars[1]:SetPoint("BOTTOMRIGHT", -14, 40)
    c.bars[2]:SetPoint("BOTTOMLEFT", 14, 26); c.bars[2]:SetPoint("BOTTOMRIGHT", -14, 26)
    c.bars[3]:SetPoint("BOTTOMLEFT", 14, 13); c.bars[3]:SetPoint("BOTTOMRIGHT", -14, 13)
    c.name = c.bars[1]:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.name:SetPoint("LEFT", 6, 0)
    local function draw(self)
        local g = p.general
        local pr, pg, pb = Theme:Color("accent.primary")
        local lit = self.inUse or self.hover
        Skin:Panel(self, self.hover and "hover" or "raised",
            { border = lit and "accent.primary" or "border.subtle", round = W.Metrics.radius.card })
        self.accent:SetColorTexture(pr, pg, pb, 1)
        self.title:SetFont(g.uiFont ~= "" and Media:Font(g.uiFont) or Theme:Font("body"), 15, "")
        self.title:SetTextColor(Theme:Color("text.primary"))
        self.title:SetText(p.title or L[p.label])
        if self.desc then self.desc:SetText(L[p.desc]) end
        local tex = Media:Bar(g.barTexture)
        local fills = { { pr, pg, pb }, { Theme:Color("accent.secondary") }, { Theme:Color("accent.glow") } }
        for i, b in ipairs(self.bars) do
            b:SetStatusBarTexture(tex)
            Skin:Clip(b.edge, b:GetStatusBarTexture())
            b:SetStatusBarColor(fills[i][1], fills[i][2], fills[i][3])
            b.bg:SetTexture(tex)
            W.Color(b.bg, "bg.sunken", 0.85)
            Skin:BorderSpec(b.edge, { style = g.borderStyle, size = 1, color = false,
                round = math.min(g.corners or 4, b:GetHeight() / 2) }, "border.black")
        end
        self.name:SetFont(g.unitFont ~= "" and Media:Font(g.unitFont) or Theme:Font("unit"), 11, "OUTLINE")
        self.name:SetText(L.PREVIEW_UNIT_PLAYER)
    end
    function c:Paint()
        self.inUse = p.key ~= nil and Config:CurrentTheme() == p.key
        self.check:SetShown(self.inUse)
        Theme:With(Theme:TokensFor(p.general.preset, p.custom), draw, self)
    end
    Skin:Register(c, c.Paint)
    if not p.key then c:EnableMouse(false) return c end
    W.AttachTooltip(c, function(self) return self.inUse and L.THEME_IN_USE:format(L[p.label]) or L[p.label] end,
        function(self) return L[p.desc] .. (self.inUse and "" or "\n" .. L.THEME_CARD_TIP) end)
    c:HookScript("OnEnter", function(self) self.hover = true; self:Paint(); Config.Fade:Look(p.general.preset) end)
    c:HookScript("OnLeave", function(self) self.hover = false; self:Paint(); Config.Fade:Look(nil) end)
    c:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        onApply(p)
    end)
    return c
end

Config.LookCard = lookCard

---------------------------------------------------------------- page
local function refreshPage()
    local pg = Config.pages and Config.pages[Config.current]
    if pg and pg.Refresh then pg:Refresh() end
end

Config.RefreshPage = refreshPage

local function applied(p)
    local n = Config:ApplyPreset(p.key)
    Config:SetStatus(L.PRESET_APPLIED:format(L[p.label], n), "state.success", "presets")
    refreshPage()
end

local COLUMNS, CARD_GAP, CARD_H = 4, 12, 146 -- the first card, the addon's own look, takes two places
local function cardsRow(row)
    local holder = CreateFrame("Frame", nil, row)
    holder:SetHeight(2 * CARD_H + CARD_GAP)
    holder.natural = true
    holder.cards = {}
    local function layout()
        local w = holder:GetWidth()
        if not w or w <= 0 then return end
        local cw = math.floor((w - (COLUMNS - 1) * CARD_GAP) / COLUMNS)
        for i, c in ipairs(holder.cards) do
            local at = i == 1 and 0 or i
            c:SetWidth(i == 1 and 2 * cw + CARD_GAP or cw)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", (at % COLUMNS) * (cw + CARD_GAP), -math.floor(at / COLUMNS) * (CARD_H + CARD_GAP))
        end
    end
    for i, p in ipairs(PRESETS) do holder.cards[i] = lookCard(holder, p, 220, applied) end
    holder:SetScript("OnSizeChanged", layout)
    layout()
    return holder
end

local schema = {
    { type = "header", label = "APPEARANCE_THEMES", icon = "presets" },
    { type = "description", text = "PRESETS_INTRO" },
    { type = "custom", label = "", fullWidth = true, build = cardsRow,
      keywords = "theme look preset ember clean vivid grove crimson moonlight blue violet green red silver" },
    { type = "button", label = "PRESETS_UNDO", desc = "PRESETS_UNDO_DESC", button = "PRESETS_UNDO_BUTTON", icon = "reset",
      disabled = function() return not Config:CanUndoPreset() end,
      func = function()
          local n = Config:UndoPreset()
          Config:SetStatus(n > 0 and L.PRESET_UNDONE:format(n) or L.PRESET_NOTHING, n > 0 and "state.success" or nil, "reset")
          refreshPage()
      end },
}
Config.ThemeRows = schema

-- General › Behaviour: the setup again, and the module chooser (Options/General.lua adds these rows).
Config.SetupRows = {
    { type = "header", label = "SETUP_HEADER", icon = "presets" },
    { type = "button", label = "SETUP_WIZARD", desc = "SETUP_WIZARD_DESC", button = "SETUP_WIZARD_BUTTON", icon = "presets",
      keywords = "first install setup wizard start welcome", func = function() Config:RunSetupWizard() end },
    { type = "button", label = "MODPICK_OPEN", desc = "MODPICK_OPEN_DESC", button = "MODPICK_OPEN_BUTTON", icon = "addon",
      keywords = "modules choose enable disable first install", func = function() Config:ShowModulePicker(true) end },
}

function Config:ShowLooks() return self:Show("appearance") end

---------------------------------------------------------------- first-install module picker
--[[ The second step of a first install: every optional module with its icon, name and one-line description,
    switched on or off before anything is applied. Nothing changes until Apply; modules that only take effect
    after a reload turn the button into "Apply and reload". Reopen it any time from General > Behaviour. ]]
local modPicker
local COLS, ROW_H, COL_W = 2, 44, 362

local function pickable()
    local out = {}
    for _, m in ipairs(ns.moduleList) do
        if not m.locked and not m.hidden and m.db then out[#out + 1] = m end
    end
    return out
end

local function modRow(parent, m, onToggle)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(COL_W, ROW_H - 4)
    r.icon = W.Icon(r, m.icon, 16, "accent.primary")
    r.icon:SetPoint("LEFT", 10, 0)
    r.label = W.Text(r, "body", "text.primary")
    r.label:SetPoint("TOPLEFT", 36, -5)
    r.label:SetPoint("TOPRIGHT", -56, -5)
    r.label:SetText(L[m.label] or m.label)
    r.desc = W.Text(r, "small", "text.muted")
    r.desc:SetPoint("TOPLEFT", r.label, "BOTTOMLEFT", 0, -2)
    r.desc:SetPoint("RIGHT", -56, 0)
    r.desc:SetText(L[m.desc] or "")
    r.toggle = W:Toggle(r)
    r.toggle:SetPoint("RIGHT", -10, 0)
    r.toggle.onChange = function(_, v) onToggle(m, v) end
    Skin:Register(r, function(self)
        Skin:Panel(self, "raised", { border = "border.subtle", round = W.Metrics.radius.card })
        Skin:Text(self.label, "body", "text.primary")
        Skin:Text(self.desc, "small", "text.muted")
    end)
    return r
end

local pending = {} -- module -> chosen state, applied together

local function needsReload()
    for m, v in pairs(pending) do
        if m.reloadOnToggle and v ~= m.db.enabled then return true end
    end
    return false
end

local function refreshApply()
    modPicker.apply:SetText(needsReload() and L.MODPICK_APPLY_RELOAD or L.MODPICK_APPLY)
end

function Config:ShowModulePicker(force)
    local ui = ns.DB.sv.global.ui
    if not force and (ui.modulesPicked or not ns.DB.fresh) then return end
    if InCombatLockdown() then return end
    wipe(pending)
    if not modPicker then
        local mods = pickable()
        local rows = math.ceil(#mods / COLS)
        modPicker = W:Popup(L.MODPICK_TITLE, COLS * (COL_W + 10) + 26, 130 + rows * ROW_H, "addon")
        modPicker.intro = W.Text(modPicker, "body", "text.secondary", "LEFT")
        modPicker.intro:SetPoint("TOPLEFT", 18, -44)
        modPicker.intro:SetPoint("TOPRIGHT", -18, -44)
        modPicker.intro:SetWordWrap(true)
        modPicker.intro:SetText(L.MODPICK_INTRO)
        modPicker.rows = {}
        for i, m in ipairs(mods) do
            local r = modRow(modPicker, m, function(mod, v) pending[mod] = v; refreshApply() end)
            local col, line = (i - 1) % COLS, math.floor((i - 1) / COLS)
            r:SetPoint("TOPLEFT", 18 + col * (COL_W + 10), -78 - line * ROW_H)
            r.module = m
            modPicker.rows[i] = r
        end
        modPicker.apply = W:Button(modPicker, L.MODPICK_APPLY, "primary", "check", 180)
        modPicker.apply:SetPoint("BOTTOMRIGHT", -18, 14)
        modPicker.keep = W:Button(modPicker, L.MODPICK_KEEP, "secondary", nil, 160)
        modPicker.keep:SetPoint("RIGHT", modPicker.apply, "LEFT", -10, 0)
    end
    for _, r in ipairs(modPicker.rows) do r.toggle:SetValue(r.module.db.enabled) end
    modPicker.keep.onClick = function() ui.modulesPicked = true; modPicker:Hide(); Config:ShowSetupFinish(Config.wizardForce) end
    modPicker.close.onClick = modPicker.keep.onClick
    modPicker.apply.onClick = function()
        local reload = needsReload()
        local n = 0
        for m, v in pairs(pending) do
            if v ~= m.db.enabled then ns:SetModuleEnabled(m.key, v); n = n + 1 end
        end
        ui.modulesPicked = true
        modPicker:Hide()
        if reload then W:AskReload() return end -- the last step opens after the reload (UI/Launcher.lua)
        Config:SetStatus(L.MODPICK_DONE:format(n), "state.success", "addon")
        refreshPage()
        Config:ShowSetupFinish(Config.wizardForce)
    end
    refreshApply()
    modPicker:Show()
    return modPicker
end

---------------------------------------------------------------- first-install last step: scale and layout
--[[ Third and last step of the setup wizard (style -> modules -> this): pick the UI scale (pixel-perfect for
    this screen, or keep the game's), then finish or go straight to Layout mode to arrange the frames. Opens by
    itself once after the module step (also after its reload); rerun the whole setup from General > Behaviour. ]]
local finish
function Config:ShowSetupFinish(force)
    local ui = ns.DB.sv.global.ui
    if not force and (ui.setupDone or not ui.setupStarted) then return end
    if InCombatLockdown() then return end
    Config.wizardForce = nil
    local gen = ns.modules.General
    if not finish then
        finish = W:Popup(L.SETUP_FINISH_TITLE, 560, 230, "layout")
        finish.intro = W.Text(finish, "body", "text.secondary", "LEFT")
        finish.intro:SetPoint("TOPLEFT", 18, -44)
        finish.intro:SetPoint("TOPRIGHT", -18, -44)
        finish.intro:SetWordWrap(true)
        finish.intro:SetText(L.SETUP_FINISH_INTRO)
        finish.scaleLabel = W.Text(finish, "heading", "text.muted")
        finish.scaleLabel:SetPoint("TOPLEFT", 18, -96)
        finish.scaleLabel:SetText(L.SETUP_SCALE)
        finish.scale = W:Chips(finish, { { value = "pixel", label = L.SETUP_SCALE_PIXEL },
            { value = "game", label = L.SETUP_SCALE_GAME } })
        finish.scale:SetPoint("TOPLEFT", 18, -116)
        finish.scale.onChange = function(_, v)
            if gen and gen.db then gen:SetScaleMode(v) end
        end
        finish.arrange = W:Button(finish, L.SETUP_ARRANGE, "primary", "movers", 190)
        finish.arrange:SetPoint("BOTTOMRIGHT", -18, 14)
        finish.done = W:Button(finish, L.SETUP_DONE, "secondary", "check", 140)
        finish.done:SetPoint("RIGHT", finish.arrange, "LEFT", -10, 0)
        local function close()
            ui.setupDone = true
            finish:Hide()
        end
        finish.done.onClick = close
        finish.close.onClick = close
        finish.arrange.onClick = function()
            close()
            Config:OpenLayout()
        end
    end
    finish.scale:SetValue(gen and gen.db and gen:ScaleMode() or "game") -- (a custom scale lights neither chip)
    finish:Show()
    return finish
end
