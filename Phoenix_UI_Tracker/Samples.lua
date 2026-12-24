local _, ns = ...
local L, Skin = ns.L, ns.Skin
local M = ns.modules.Tracker

--[[ Sample cooldowns, buffs and bars, for Test in the world and for the settings: laid out by the code of the real ones (M.Grid,
    M.Stack) at their size, dressed the same way (M:StyleIcon, M:StyleBar), and standing still. ]]

local I = "Interface\\Icons\\"
local ICONS = { I .. "Spell_Fire_Fireball02", I .. "Spell_Frost_IceStorm", I .. "Spell_Holy_PowerWordShield",
    I .. "Ability_Warrior_ShieldWall", I .. "Spell_Nature_Lightning", I .. "Ability_Rogue_Sprint",
    I .. "Spell_Arcane_TeleportDalaran", I .. "Ability_Mage_LivingBomb",
    I .. "Ability_Warrior_BattleShout", I .. "INV_Misc_PocketWatch_01" }
local LENGTH = 30 -- of every sample cooldown, in seconds
-- { icon, seconds left (none: ready), stacks, charges, proc }
local COOLDOWNS = { { 1, proc = true }, { 2, 8 }, { 3 }, { 4, 24, charges = 2 }, { 5 }, { 6, 12 }, { 7 },
    { 8, 3, charges = 1 }, { 9 }, { 10, 18 } }
local BUFFS = { { 9, 12, stacks = 3 }, { 3, 6 }, { 1, 18 }, { 8, 3, stacks = 5 }, { 5, 9 } }
local BARS = { { 9, 24, name = "PREVIEW_TRACKER_BUFF_1" }, { 8, 14, stacks = 3, name = "PREVIEW_TRACKER_BUFF_2" },
    { 3, 6, name = "PREVIEW_TRACKER_BUFF_3" } }
local COUNTS = { essential = 10, utility = 8, buffs = 5, bars = 3 }
local TRINKETS = { 13, 14 } -- (inventory slots)

-- What the game does by itself, while the layout is left to Edit Mode.
local GAME = { essential = { size = 50, perRow = 8, spacing = 5, center = true },
    utility = { size = 30, perRow = 12, spacing = 5, center = true },
    buffs = { size = 40, perRow = 12, spacing = 5, center = true }, bars = { width = 220, height = 30, spacing = 5, iconSide = "LEFT" } }
local FAR = { 0.64, 0.15, 0.15 } -- (the game's own red for out of range)

---------------------------------------------------------------- one item
local function newItem(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.Icon = f:CreateTexture(nil, "ARTWORK")
    f.Icon:SetAllPoints()
    f.mask = f:CreateMaskTexture()
    f.mask:SetAtlas("UI-HUD-CoolDownManager-Mask")
    f.mask:SetAllPoints(f.Icon)
    f.Cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.Cooldown:SetAllPoints()
    f.Cooldown:SetDrawEdge(false)
    f.Cooldown:SetHideCountdownNumbers(true) -- (they are written below, so that they stand still)
    f.holder = CreateFrame("Frame", nil, f)
    f.holder:SetAllPoints(f.Icon)
    f.holder:SetFrameLevel(f:GetFrameLevel() + 4)
    f.ring = f.holder:CreateTexture(nil, "BACKGROUND")
    f.ring:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
    f.Debuff = CreateFrame("Frame", nil, f.holder)
    f.Debuff:SetAllPoints()
    f.Timer = f.holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.Timer:SetPoint("CENTER")
    f.Count = f.holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.Keybind = f.holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.Bar = false -- (a custom bar shown as bars makes one)
    return f
end

-- Blizzard's round icon with its ring, or the plain square one.
local function shape(f, round, size)
    if round and not f.masked then f.Icon:AddMaskTexture(f.mask) elseif not round and f.masked then f.Icon:RemoveMaskTexture(f.mask) end
    f.masked = round
    f.ring:SetPoint("TOPLEFT", -size * 0.18, size * 0.16)
    f.ring:SetPoint("BOTTOMRIGHT", size * 0.18, -size * 0.16)
    f.ring:SetShown(round)
end

-- The numbers wear this row's font, or the one every cooldown has (Cooldown Text).
local function paintTimer(f, v, size)
    local ct = ns:Loaded("CooldownText")
    if v.style and v.timerSource == "own" then Skin:TextSpec(f.Timer, v.timer, "number", "text.primary")
    elseif ct and ct:IsEnabled() then ct.PaintCountdown(f.Timer, ct:SizeFor(size))
    else Skin:Text(f.Timer, "number", "text.primary", 16, "OUTLINE") end
end

local function glow(key, f, slot, style)
    if style == "none" then return ns.Glow:Hide(f, slot) end
    local r, g, b = M:GlowColor(key, slot .. "Color")
    ns.Glow:Show(f, style == "blizzard" and "button" or style, r, g, b, 1, slot)
end

local function dressItem(key, f, v, size)
    f:SetSize(size, size)
    shape(f, not (v.style and v.square), size)
    if v.style then
        M:StyleIcon(key, f.Icon, f.holder, nil, f.Count, f.Keybind)
        Skin:Place(f.Count, f.holder, v.count)
    else
        Skin:IconZoom(f.Icon, 0)
        Skin:BorderSpec(f.holder, { style = "none" })
        Skin:Text(f.Count, "number", "text.primary", 12, "OUTLINE")
        Skin:Place(f.Count, f.holder, { anchor = "BOTTOMRIGHT", x = -2, y = 2 })
    end
    paintTimer(f, v, size)
    f.Cooldown:SetSwipeColor(0, 0, 0, v.style and v.swipeAlpha or 0.7)
end

local function drawItem(key, f, d, size)
    local v, custom, left = M:Viewer(key), M.IsCustom(key), d[2]
    dressItem(key, f, v, size)
    f.Icon:SetTexture(d.icon or ICONS[d[1]])
    if left then
        f.Cooldown:SetCooldown(GetTime() - (LENGTH - left), LENGTH)
        f.Cooldown:Pause()
    else
        f.Cooldown:Clear()
    end
    f.Icon:SetDesaturated(v.style and v.desaturate and left ~= nil and not d.stacks or false)
    f.Icon:SetVertexColor(unpack(d.far and v.rangeTint and FAR or { 1, 1, 1 }))
    Skin:BorderSpec(f.Debuff, { style = "solid", size = 2, shadow = "none" }, "state.danger")
    f.Debuff:SetShown(d.debuff and not v.hideDebuffBorder or false)
    f.Timer:SetText(left or "")
    f.Count:SetText(d.stacks or (not custom or v.charges) and d.charges or "")
    f.Keybind:SetText(v.keybinds and v.style and d.bind or "")
    glow(key, f, "proc", d.proc and v.procGlow or "none")
    glow(key, f, "ready", d.lit and v.readyGlow or "none")
    -- (a custom bar can leave out what is ready, or what is not)
    f:SetAlpha(custom and (v.show == "cooldown" and not left or v.show == "ready" and left ~= nil) and 0 or 1)
end

---------------------------------------------------------------- a row of them
-- { entries } for a viewer: its samples, or a custom bar's own (given), with a case for the setting that is being changed.
local function entriesOf(key, given, case)
    local v, out = M:Viewer(key), {}
    local list = given or key == "buffs" and BUFFS or COOLDOWNS
    local n = given and #given or COUNTS[key] or 4
    if case.more then n = v.layout.perRow * v.layout.rows + 3 end
    for i = 1, n do
        local d = {}
        for k, val in pairs(list[(i - 1) % #list + 1]) do d[k] = val end
        if given then -- (its icon, on one of the samples)
            for k, val in pairs(COOLDOWNS[(i - 1) % #COOLDOWNS + 1]) do d[k] = d[k] or val end
        end
        d.bind = key ~= "buffs" and "S" .. i or nil
        d.lit = i == 3 and not d[2]
        d.far, d.debuff = case.far and i == 5, case.debuff and i == 1
        out[i] = d
    end
    if M.IsCustom(key) and v.trinkets then
        for i, slot in ipairs(TRINKETS) do
            out[#out + 1] = { 11 - i, i == 1 and 20 or nil, icon = GetInventoryItemTexture("player", slot) or ICONS[11 - i] }
        end
    end
    if case.gone then -- (one that is not on you now)
        if v.layout.keepInPlace then out[3].gone = true else table.remove(out, 3) end
    end
    return out
end

-- How large the row is on the screen: its scale counts where Phoenix places it.
local function scaleOf(key, v)
    return (M.IsCustom(key) or v.position.mode == "mover") and (v.position.scale or 1) or 1
end

local function drawIcons(holder, key, pool, given, case)
    local v = M:Viewer(key)
    local list, own = entriesOf(key, given, case), {}
    local grid, k = v.layout, scaleOf(key, v)
    if not (M.IsCustom(key) or v.style and grid.enabled) then grid = GAME[key] end
    for _, name in ipairs({ "perRow", "rows", "rowDelta", "growth", "wrap", "center", "overflow" }) do own[name] = grid[name] end
    own.size, own.spacing = math.floor(grid.size * k + 0.5), math.floor(grid.spacing * k + 0.5)
    local bars = M.IsCustom(key) and v.display == "bars"
    if M.IsCustom(key) or grid ~= v.layout then own.overflow = "row" end
    if bars then own.perRow, own.growth, own.wrap, own.rowDelta = 1, "RIGHT", own.wrap == "UP" and "UP" or "DOWN", 0 end
    local pos, w, h = M.Grid(#list, own)
    for i = 1, math.max(#list, #pool) do
        local f, p = pool[i], pos[i]
        if p and not f then f = newItem(holder); pool[i] = f end
        if f then f:SetShown(p ~= nil) end
        if p then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", holder, "TOPLEFT", p.x, -p.y)
            drawItem(key, f, list[i], p.size)
            if list[i].gone then f:SetAlpha(0) end
            local bar = bars and M.CustomBarPart(f) or f.Bar
            if bar then bar:SetShown(bars) end
            if bars then
                bar:ClearAllPoints()
                bar:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, 0)
                bar:SetSize(v.barWidth, p.size)
                M:StyleBar(key, bar, bar.name)
                bar:SetValue(1 - (list[i][2] or 0) / LENGTH)
                bar.name:SetText(L["PREVIEW_TRACKER_BUFF_" .. (i - 1) % 3 + 1])
            end
        end
    end
    return w + (bars and v.barWidth + 4 or 0), h, #list
end

local function newBar(holder)
    local f = CreateFrame("Frame", nil, holder)
    f.icon = newItem(f)
    f.Bar = CreateFrame("StatusBar", nil, f)
    f.Bar:SetMinMaxValues(0, LENGTH)
    f.name = f.Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.name:SetPoint("LEFT", 4, 0)
    f.time = f.Bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.time:SetPoint("RIGHT", -4, 0)
    return f
end

local function drawBars(holder, key, pool, case)
    local v = M:Viewer(key)
    local grid, k = v.layout, scaleOf(key, v)
    if not (v.style and grid.enabled) then grid = GAME.bars end
    local w, h = math.floor(grid.width * k + 0.5), math.floor(grid.height * k + 0.5)
    local ys, total = M.Stack(#BARS, { height = h, spacing = grid.spacing, wrap = grid.wrap })
    for i, d in ipairs(BARS) do
        local f, side = pool[i] or newBar(holder), grid.iconSide
        pool[i] = f
        f:Show()
        f:SetSize(w, h)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -ys[i])
        f.icon:ClearAllPoints()
        f.icon:SetPoint(side == "RIGHT" and "RIGHT" or "LEFT")
        drawItem(key, f.icon, { d[1], stacks = d.stacks or "", debuff = case.debuff and i == 1 }, h)
        f.icon:SetShown(side ~= "OFF")
        f.Bar:ClearAllPoints()
        f.Bar:SetPoint("TOPLEFT", side == "LEFT" and h + 2 or 0, 0)
        f.Bar:SetPoint("BOTTOMRIGHT", side == "RIGHT" and -(h + 2) or 0, 0)
        if v.style then
            M:StyleBar(key, f.Bar, f.name, f.time)
        else
            f.Bar:SetStatusBarTexture(ns.Media.textures.WHITE)
            f.Bar:SetStatusBarColor(1, 0.5, 0.25) -- (the game's own)
            Skin:Text(f.name, "number", "text.primary", 12); Skin:Text(f.time, "number", "text.primary", 12)
        end
        f.Bar:SetValue(d[2])
        f.name:SetText(L[d.name])
        f.time:SetText(("%.1f"):format(d[2]))
    end
    return w, total, #BARS
end

--[[ Draws a viewer's or custom bar's samples on a holder, which keeps them in a pool. given: a custom bar's own spells
    ({ { icon = … }, … }). case: what the setting that is being changed is about: more (icons than fit in the rows), far (out of
    range), debuff, gone (a buff that is not there). Returns width, height and how many there are. ]]
function M:DrawSamples(holder, key, pool, given, case)
    if M.IsBars(key) then return drawBars(holder, key, pool, case or {}) end
    return drawIcons(holder, key, pool, given, case or {})
end

---------------------------------------------------------------- Test: samples where everything sits
local holders = {}

function M:DrawTest()
    self:HideTest()
    for _, def in ipairs(M.VIEWERS) do
        local key = def.key
        if not def.custom or self:Viewer(key).enabled then
            local a = self:PlaceAnchor(key)
            local holder = holders[key]
            if not holder then
                holder = CreateFrame("Frame", nil, a)
                holder:SetAllPoints()
                holder.pool = {}
                holders[key] = holder
            end
            holder:Show()
            self:PlaceAnchor(key, self:DrawSamples(holder, key, holder.pool))
        end
    end
    self:DrawReminderTest() -- Reminders.lua
    self:DrawAuraBarTest() -- AuraBars.lua
end

function M:HideTest()
    for _, holder in pairs(holders) do holder:Hide() end
    if self.HideReminderTest then self:HideReminderTest() end
    if self.HideAuraBarTest then self:HideAuraBarTest() end
    if self:IsEnabled() then
        for key in pairs(self.viewerFrames) do self:QueueLayout(key) end
        self:RefreshCustom()
    end
end
