local _, ns = ...
local W, Skin, Theme, Media = ns.Widgets, ns.Skin, ns.Theme, ns.Media

--[[ ns.Previews — live mock-ups at the top of module option pages.
    A preview is built from plain Frames, Textures, FontStrings and StatusBars (no secure templates, no
    Blizzard frames, no unit queries) filled with fixed sample data, so it is safe in combat and never
    touches a secret value. It is styled by the module's own style methods, the same code that dresses
    the real frames, and redrawn on every VUI_SETTING_CHANGED of its module, on theme changes and when
    the page's unit selector moves.

    ns.Previews:Register(kind, { height = px, width = px?, states = { {key, label, icon} }?,
        build = function(stage, m) -> redraw(stage, unit) })
    width is the room the mock needs; a narrower slot (the preview dock) scales the whole stage down to fit
    instead of clipping it (stage:Fit). ]]
local P = { kinds = {} }
ns.Previews = P

function P:Register(kind, def) self.kinds[kind] = def end

-- Every fit-to-panel scale goes through this: a 0 or not-yet-laid-out panel gives 0 or NaN, which
-- Frame:SetScale rejects. Clamped to [0.05, ...]; anything that is not a usable number becomes 1.
P.MIN_SCALE = 0.05
function P.ClampScale(s)
    if type(s) ~= "number" or s ~= s or s == math.huge then return 1 end
    return math.max(P.MIN_SCALE, s)
end

-- def.states = { { key, label, icon }, ... }: sample states the page can switch on (low health, casting …).
-- The draw function reads them from stage.states[key].
function P:States(kind)
    local def = self.kinds[kind]
    return def and def.states and #def.states > 0 and def.states or nil
end

-- def.wears: what the sample puts on while the setting with this key is being changed (stage.touched), for settings of a
-- moment it is not in: a ready check, a dead player, a pressed button. A list of { pattern of the key, what it wears }, or a
-- function of the key.
function P:Wears(kind, key)
    local wears = self.kinds[kind] and self.kinds[kind].wears
    if not (wears and key) then return nil end
    if type(wears) == "function" then return wears(key) end
    for _, w in ipairs(wears) do if key:find(w[1]) then return w[2] end end
    return nil
end

-- Sample data shared by the previews (spell and item icons are stock game art).
P.SAMPLE = {
    icons = {
        "Interface\\Icons\\Spell_Fire_Fireball02", "Interface\\Icons\\Spell_Fire_FlameBolt",
        "Interface\\Icons\\Spell_Fire_SelfDestruct", "Interface\\Icons\\Spell_Holy_MagicalSentry",
        "Interface\\Icons\\Spell_Frost_IceStorm", "Interface\\Icons\\Ability_Mage_LivingBomb",
        "Interface\\Icons\\Spell_Nature_Lightning", "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
        "Interface\\Icons\\Ability_Warrior_BattleShout", "Interface\\Icons\\Spell_Holy_PowerWordShield",
        "Interface\\Icons\\INV_Misc_PocketWatch_01", "Interface\\Icons\\Spell_Arcane_TeleportDalaran",
    },
}

---------------------------------------------------------------- building blocks
-- A status bar for previews: fixed value, our texture, a background region.
function P.Bar(parent, value, w, h)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetMinMaxValues(0, 1)
    b:SetValue(value or 1)
    b:SetSize(w or 160, h or 14)
    b:SetStatusBarTexture(Media.textures.WHITE)
    return b
end

function P.Text(parent, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlight")
    fs:SetWordWrap(false)
    return fs
end

function P.Icon(parent, size, index)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size or 32, size or 32)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.tex:SetTexture(P.SAMPLE.icons[((index or 1) - 1) % #P.SAMPLE.icons + 1])
    return f
end

-- Small caption under a sample ("Target", "Focus", …).
function P.Caption(parent, text)
    local fs = W.Text(parent, "small", "text.muted", "CENTER")
    fs:SetText(text:upper())
    return fs
end

---------------------------------------------------------------- stage
-- 1 = real size, never zoomed up: the frame exactly as it is in the world.
-- Bigger samples still scale down to fit.
P.MAX_ZOOM = 1
P.MAX_HEIGHT = 320 -- tallest a preview gets on the page; bigger content scales down
P.MARGIN = 6 -- even space above and below the sample
P.OFF = 0.35 -- how strong a part is drawn that is switched off

-- Shows the hot spots whose part can be seen: the part and every frame it sits in.
local function showHots(stage)
    for _, hot in ipairs(stage.hots or {}) do
        local o, seen = hot.part, true
        while seen and o and o ~= stage do o, seen = o:GetParent(), o:IsShown() end
        hot:SetShown(seen)
    end
end

function P:Create(kind, parent, m, page)
    local def = self.kinds[kind]
    local stage = CreateFrame("Frame", nil, parent)
    stage:SetHeight(def and def.height or 120)
    -- No box of its own and no clipping: the real sample is drawn straight onto the
    -- preview card and the stage is sized to what it holds, so nothing is squeezed or cut and no empty band is left.
    stage:SetClipsChildren(false)
    stage.states = {}
    stage.kind = kind
    stage.portrait = page and page.portrait
    stage.close = page and page.close
    stage.isSample = true -- the real frames at the player's own sizes (the design lint leaves their text size alone)
    -- every stage built, for the developer diagnostics' "preview fit" check (Core/DevDiag.lua)
    self.stages = self.stages or {}
    self.stages[#self.stages + 1] = stage
    stage.designWidth = def and def.width or 0
    -- Scales the stage so its design width fits `width`; returns the scale (1 when it already fits).
    -- The preview keeps one footprint on the page (its design height) whatever the settings do: content
    -- that grows wider or taller scales the stage down instead of pushing the page (and the rows) around.
    -- Scales the stage so its content fits `width` and sets its height to the content (innerH, measured after
    -- each draw) with a small even margin. Small samples could be zoomed up to MAX_ZOOM (1: real size).
    function stage:Fit(width)
        local scale = 1
        if self.designWidth > 0 and width and width > 0 and width < self.designWidth then scale = width / self.designWidth end
        local cw, ch = self.contentW, self.contentH
        if scale == 1 and cw and ch and cw > 0 and ch > 0 and width and width > 0 then
            local zoom = math.min(P.MAX_ZOOM, (width * 0.85) / cw, P.MAX_HEIGHT / ch)
            if zoom > 1.05 then scale = zoom end
        end
        -- before the first measure (and in the offline renderer, which has no child geometry) a preview can say
        -- how tall its sample will be, so the band does not open at its full design height
        local est
        if not self.innerH and def and def.estimate then
            local ok, v = pcall(def.estimate, m, page)
            est = ok and tonumber(v) or nil
        end
        local inner = self.innerH or est or self.baseHeight or 120
        if inner * scale > P.MAX_HEIGHT then scale = P.MAX_HEIGHT / inner end
        scale = ns.Previews.ClampScale(scale)
        if self.scaleText then self.scaleText:Set(scale) end
        if math.abs((self:GetScale() or 1) - scale) > 0.001 then
            self:SetScale(scale)
            ns.Skin:Reapply(self) -- 1px borders inside the stage are re-measured at the new scale
        end
        self:SetHeight(inner)
        return scale
    end
    ns.SafeCall(P.UseRealIcons)
    local draw = def and def.build(stage, m)
    local baseWidth, baseHeight = stage.designWidth, def and def.height or 120
    stage.baseHeight = baseHeight
    local measureQueued = false
    -- Fit to content: settings can make a sample bigger than the room it was designed for (a 400 px wide
    -- frame, a 40 px font). After each redraw the stage measures what it holds; wider content raises the
    -- design width (the whole stage scales down), taller content raises the height. Nothing is clipped.
    local function measure()
        measureQueued = false
        local l0, r0, t0, b0 = stage:GetLeft(), stage:GetRight(), stage:GetTop(), stage:GetBottom()
        if not (l0 and r0 and t0 and b0) then return end
        local l, r, t, b
        local function grow(obj)
            if obj.vuiGrip or obj.vuiNoMeasure or not obj:IsShown() then return end
            if obj.vuiSpread then -- a holder that says nothing about the size: what hangs on it counts
                for _, c in ipairs({ obj:GetChildren() }) do grow(c) end
                for _, g in ipairs({ obj:GetRegions() }) do grow(g) end
                return
            end
            local ol, or_, ot, ob = obj:GetLeft(), obj:GetRight(), obj:GetTop(), obj:GetBottom()
            if not (ol and or_ and ot and ob) or or_ - ol <= 0 then return end
            local s = (obj.GetEffectiveScale and obj:GetEffectiveScale() or stage:GetEffectiveScale()) / stage:GetEffectiveScale()
            ol, or_, ot, ob = ol * s, or_ * s, ot * s, ob * s
            l, r = math.min(l or ol, ol), math.max(r or or_, or_)
            t, b = math.max(t or ot, ot), math.min(b or ob, ob)
        end
        for _, c in ipairs({ stage:GetChildren() }) do grow(c) end
        for _, g in ipairs({ stage:GetRegions() }) do if g:GetObjectType() == "FontString" and g ~= stage.emptyHint then grow(g) end end
        -- nothing drew (the sample failed or the module has nothing to show): say so instead of an empty panel,
        -- and note it for Bugs › Diagnostics
        if not l then
            stage.empty = true
            if not stage.emptyHint then
                stage.emptyHint = W.Text(stage, "desc", "text.muted", "CENTER")
                stage.emptyHint:SetPoint("CENTER")
                stage.emptyHint:SetWidth(math.max(160, baseWidth - 40))
                stage.emptyHint:SetText(ns.L.PREVIEW_EMPTY)
            end
            stage.emptyHint:Show()
            ns:Debug("preview empty: %s", tostring(m.key))
            return
        end
        stage.empty = false
        if stage.emptyHint then stage.emptyHint:Hide() end
        local pad, mid = 8, (l0 + r0) / 2
        local needW = math.max(r - mid, mid - l) * 2 + pad
        local cw, ch = needW, t - b
        -- how far the drawn sample sits off the stage's centre, to the right and up: the preview band shifts the stage by it,
        -- so every sample shows centred, however its preview lays it out
        local shift, rise = (l + r) / 2 - mid, (t + b - t0 - b0) / 2
        local inner = math.max(24, math.ceil(ch + P.MARGIN * 2))
        local changed = not stage.contentW or math.abs(cw - stage.contentW) > 2 or math.abs(ch - stage.contentH) > 2
            or math.abs(inner - (stage.innerH or 0)) > 1 or math.abs(rise - (stage.contentRise or 0)) > 1
        stage.contentShift, stage.contentRise = shift, rise
        stage.contentW, stage.contentH, stage.innerH = cw, ch, inner
        local width = math.max(baseWidth, math.ceil(needW))
        stage.needHeight = inner
        if width ~= stage.designWidth then stage.designWidth = width; changed = true end
        if changed and page.Layout then
            page:Layout()
            -- the new height moves centred content: measure once more until it settles
            stage.settle = (stage.settle or 0) + 1
            if stage.settle < 4 and not measureQueued then
                measureQueued = true
                C_Timer.After(0, function() ns.SafeCall(measure) end)
            end
        else
            stage.settle = 0
        end
    end
    local retry, tries = false, 0
    function stage:Redraw()
        -- not laid out yet (0 width or height): try again on the next frames, then wait for a size (OnSizeChanged)
        local w, h = tonumber((self:GetWidth())) or 0, tonumber((self:GetHeight())) or 0
        if not (w > 0 and h > 0) then
            if not retry and tries < 5 and self:IsVisible() then
                retry, tries = true, tries + 1
                C_Timer.After(0, function() retry = false; if stage:IsVisible() then stage:Redraw() end end)
            end
            self.unsized = true
            return
        end
        tries, self.unsized = 0, nil
        -- third argument: every element being edited (multi-select / Edit all), the picked one first
        if draw then ns.SafeCall(draw, self, page.scope and page.scope.unit, page.Targets and page:Targets() or nil) end
        showHots(self)
        if self.vuiGrips then self.vuiGrips:Sync() end
        if not measureQueued and self:IsVisible() then
            measureQueued = true
            C_Timer.After(0, function() ns.SafeCall(measure) end)
        end
    end
    stage.MeasureContent = measure
    local function onChange(_, _, moduleKey)
        if stage:IsVisible() and (moduleKey == m.key or moduleKey == "General") then stage:Redraw() end
    end
    ns.Events:Listen("VUI_SETTING_CHANGED", stage, onChange)
    ns.Events:Listen("VUI_THEME_CHANGED", stage, function() if stage:IsVisible() then stage:Redraw() end end)
    stage:SetScript("OnShow", function(self) tries = 0; self:Redraw() end)
    stage:HookScript("OnSizeChanged", function(self) if self.unsized then self:Redraw() end end)
    stage:Redraw()
    return stage
end

-- The colour a sample bar would get from the theme (healthy friendly unit, hostile mob, …).
function P.Token(token) return Theme:Color(token) end

---------------------------------------------------------------- real data for the previews
--[[ The previews show the player's own things where the game has them: the spells on the main action bar, the
    real name, class and level of a unit that exists. Looked up by name so both flavors run the same code; values
    are only handed to widgets (never compared), and nothing is read in combat. ]]
local function api(name, space)
    local t = space and _G[space]
    local fn = (type(t) == "table" and t[name]) or _G[name]
    return type(fn) == "function" and fn or nil
end
P.API = api

-- Up to n { name, icon } of the player's own spells, in action bar order (every bar page), each spell once.
function P.RealSpells(n)
    local out = {}
    if InCombatLockdown() then return out end
    local info, tex = api("GetActionInfo", "C_ActionBar"), api("GetActionTexture", "C_ActionBar")
    local spellName = api("GetSpellName", "C_Spell")
    if not (info and tex) then return out end
    local seen = {}
    for slot = 1, 120 do
        local kind, id = info(slot)
        if kind == "spell" and id and not seen[id] then
            seen[id] = true
            local name = spellName and spellName(id)
            local icon = tex(slot)
            if name and icon then out[#out + 1] = { name = name, icon = icon } end
        end
        if #out >= n then break end
    end
    return out
end

--[[ The samples wear the player's own spells: the stock sample icons (the shared set here and the named set the
    unit frame, nameplate and cast bar samples use) are swapped for the icons of the spells on the player's bars,
    so a preview and the Test frames look like the player's own game. Out of combat only; with fewer than four
    spells on the bars the stock art stays. ]]
local STOCK
function P.UseRealIcons()
    local UF = ns.modules.UnitFrames
    local named = UF and UF.SAMPLE_ICONS
    if not STOCK then
        STOCK = { list = {}, named = {} }
        for i, v in ipairs(P.SAMPLE.icons) do STOCK.list[i] = v end
        for k, v in pairs(named or {}) do STOCK.named[k] = v end
    end
    local real = P.RealSpells(12)
    P.real = #real >= 4 and real or nil
    for i in ipairs(STOCK.list) do
        P.SAMPLE.icons[i] = P.real and real[(i - 1) % #real + 1].icon or STOCK.list[i]
    end
    if named then
        local i = 0
        for _, k in ipairs({ "bolt", "pain", "flame", "bomb", "fireball", "storm", "sentry", "shield", "shout", "watch" }) do
            if STOCK.named[k] then
                i = i + 1
                named[k] = P.real and real[(i - 1) % #real + 1].icon or STOCK.named[k]
            end
        end
    end
end

-- name, class token, level and reaction of a unit that exists (out of combat), else nil.
function P.RealUnit(token)
    if InCombatLockdown() or not UnitExists(token) then return nil end
    local _, class = UnitClass(token)
    return { name = UnitName(token), class = UnitIsPlayer(token) and class or nil, level = UnitLevel(token),
        reaction = UnitReaction(token, "player") }
end

-- A small "1:1" / "64%" label in a stage corner telling how much the preview is scaled down to fit (stage:Fit writes it).
function P.ScaleLabel(stage)
    local fs = W.Text(stage, "small", "text.muted", "RIGHT")
    fs.vuiNoMeasure = true -- a corner note, not the sample: the stage height follows the sample only
    fs:SetPoint("BOTTOMRIGHT", -60, 4) -- left of the two grips in that corner (PreviewDrag)
    function fs:Set(scale)
        self:SetText(scale < 0.995 and string.format("%d%%", math.floor(scale * 100 + 0.5)) or "1:1")
    end
    fs:Set(1)
    stage.scaleText = fs
    return fs
end

-- Click-to-setting: a transparent button over a preview part; hovering outlines it in the accent and a click
-- asks the page to jump to and flash the setting `key` (stage.onHot, set by the renderer). One per part, reused.
-- quick: the rows (option keys, "@" kept) the part's quick-edit bar shows, in that order; without it the bar takes
-- the sliders that share the key's prefix (Config.QuickEdit)
function P.Hot(stage, part, key, tip, quick)
    if not (stage and part) then return end
    local hot = part.vuiHot
    if not hot then
        hot = CreateFrame("Button", nil, stage)
        hot:RegisterForClicks("LeftButtonUp")
        hot.edge = CreateFrame("Frame", nil, hot)
        hot.edge:SetAllPoints()
        hot.edge:Hide()
        hot:SetScript("OnEnter", function(self)
            self.edge:Show()
            if self.tip then W.ShowTooltip(self, self.tip, ns.L.PREVIEW_PART_HINT) end
        end)
        hot:SetScript("OnLeave", function(self) self.edge:Hide(); W.HideTooltip() end)
        hot:SetScript("OnClick", function(self) if stage.onHot then stage.onHot(self.key, self) end end)
        Skin:Register(hot.edge, function(e) Skin:Border(e, "accent.primary") end)
        part.vuiHot = hot
        -- a hidden part takes its hot spot with it (an invisible spot over nothing could still be clicked)
        if part.HookScript then
            part:HookScript("OnShow", function() hot:Show() end)
            part:HookScript("OnHide", function() hot:Hide() end)
        end
        stage.hots = stage.hots or {}
        stage.hots[#stage.hots + 1] = hot
        if stage.attachHot then stage.attachHot(hot) end
    end
    hot.key, hot.tip, hot.quick, hot.part = key, tip, quick, part
    hot.on, hot.first, hot.inset = nil, nil, nil -- (P.HotIndicator)
    hot.unitKey = stage.hotUnit -- a part of the dimmed partner frame: a click switches the page to that unit
    hot:ClearAllPoints()
    hot:SetAllPoints(part)
    -- a text or texture part sits on its parent frame's level, one above so it wins over a hot spot on that frame
    local host = part.GetFrameLevel and part or part:GetParent()
    hot:SetFrameLevel((host and host:GetFrameLevel() or 1) + (host == part and 20 or 21))
    hot:SetShown(part:IsShown())
    return hot
end

-- An icon of an indicator (Unit Frames' Picks.lua) leads to the settings of its slot, "<prefix><slot>.", and can be dragged to
-- where it should sit on the health bar. first: the first icon, when the indicator has several in a line.
local INDICATOR = { "kind", "style", "point", "size", "length", "x", "y", "glow" }
function P.HotIndicator(stage, health, prefix, slot, part, first)
    prefix = prefix .. slot .. "."
    local quick = {}
    for i, leaf in ipairs(INDICATOR) do quick[i] = prefix .. leaf end
    local hot = P.Hot(stage, part, prefix .. "size", ns.L["GF_IND_SLOT_" .. slot], quick)
    hot.on, hot.first, hot.inset = health, first, 1
end

-- The spots of a sample (UI/Auras/Set.lua): those of an indicator, and every other one where rest(button, spot) leads.
-- (A colour of the health bar and an outline have no place of their own: they would lie over everything else.)
function P.HotSpots(stage, set, prefix, rest)
    local first, placeless = {}, ns.AuraLooks.WHOLE
    for i, spot in ipairs(set.spots) do
        local b, slot = set.buttons[i], spot.slot
        if slot then first[slot] = first[slot] or b end
        if b:IsShown() and not placeless[spot.style] then
            if slot then P.HotIndicator(stage, set.health, prefix, slot, b, first[slot]) else rest(b, spot) end
        end
    end
end
