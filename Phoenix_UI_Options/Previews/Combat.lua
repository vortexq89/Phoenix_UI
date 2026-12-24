local _, ns = ...
local L, P = ns.L, ns.Previews
local Skin, Media = ns.Skin, ns.Media

--[[ Previews for the smaller combat modules: cooldown numbers, the spell history strip, the damage meter and
    floating combat text. Fixed sample data, styled by each module's own settings. ]]

-- One action-button sized icon with a partial cooldown shade.
local function button(parent, size, index)
    local b = P.Icon(parent, size, index)
    Skin:Icon(b.tex)
    b.shade = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.shade:SetTexture(Media.textures.WHITE)
    b.shade:SetVertexColor(0, 0, 0, 0.62)
    b.shade:SetPoint("BOTTOMLEFT"); b.shade:SetPoint("BOTTOMRIGHT")
    Skin:ClipIcon(b, b.tex); Skin:Clip(b, b.shade)
    Skin:Register(b, function(self) Skin:BorderSpec(self, { style = "theme" }, "border.black") end)
    return b
end

---------------------------------------------------------------- cooldown numbers
-- { icon, seconds left, of }: one expiring, a few in seconds, one in minutes, one below the decimals line. The fourth is a buff.
local CD = { { 3, 12, 22 }, { 6, 4, 22 }, { 1, 75, 90 }, { 9, 38, 55, aura = true }, { 11, 2.4, 8 } }

-- What Blizzard's countdown would print for `left` seconds with these settings.
local function countdown(db, left)
    if left >= 60 then return ("%dm"):format(math.floor(left / 60 + 0.5)) end
    if db.decimals > 0 and left < db.decimals then return ("%.1f"):format(left) end
    return tostring(math.floor(left + 0.5))
end

P:Register("cooldowntext", {
    module = "CooldownText",
    height = 96,
    build = function(stage, m)
        local buttons = {}
        for i, s in ipairs(CD) do
            local b = button(stage, 44, s[1])
            b.shade:SetHeight(44 * s[2] / s[3])
            b.text = P.Text(b, "OVERLAY")
            b.text:SetPoint("CENTER", 0, 0)
            buttons[i] = b
        end
        return function(self)
            local db, on = m.db, C_CVar.GetCVarBool("countdownForCooldowns")
            for i, b in ipairs(buttons) do
                local left, total = CD[i][2], CD[i][3]
                b:ClearAllPoints()
                b:SetPoint("CENTER", self, "CENTER", (i - (#buttons + 1) / 2) * 62, 0)
                m.PaintCountdown(b.text, m:SizeFor(44))
                if i == 1 then P.Hot(self, b, "size", L.FONT_SIZE) end
                b.text:SetText(countdown(db, left))
                b.text:SetShown(on and total >= db.minDuration and not (db.hideAuras and CD[i].aura))
                if db.byRemaining then
                    local which = (left < db.expiring and "expiring") or (left < 60 and "seconds") or "minutes"
                    b.text:SetTextColor(m:ColorOf(which))
                end
            end
        end
    end,
})

---------------------------------------------------------------- floating combat text
-- The game's own text (the tab "Blizzard text"): every kind it has, in its colours and words, faint where it is off. Left what
-- floats over your target, in the size of the setting, right what floats over yourself.
local OUT = {
    { "floatingCombatTextCombatDamage_v2", "12 846", { 1, 1, 1 }, 1.25 },
    { "floatingCombatTextCombatLogPeriodicSpells_v2", "3 104", { 1, 0.82, 0 }, 0.9 },
    { "floatingCombatTextCombatHealing_v2", "+5 230", { 0.25, 1, 0.3 }, 1 },
    { "floatingCombatTextPetMeleeDamage_v2", "1 418", { 0.85, 0.85, 0.85 }, 0.8 },
}
local RED, GREEN, BLUE = { 1, 0.1, 0.1 }, { 0.1, 1, 0.1 }, { 0.1, 0.1, 1 }
local IN = {
    { "enableFloatingCombatText", "-2 960", RED },
    { "floatingCombatTextDodgeParryMiss_v2", COMBAT_TEXT_DODGE, RED },
    { "floatingCombatTextDamageReduction_v2", COMBAT_TEXT_ABSORB, RED },
    { "floatingCombatTextLowManaHealth_v2", HEALTH_LOW, RED },
    { "floatingCombatTextCombatState_v2", ENTERING_COMBAT, RED },
    { "floatingCombatTextReactives_v2", L.PREVIEW_SPELL_CAST .. "!", { 1, 0.82, 0 } },
    { "floatingCombatTextAuras_v2", "+" .. L.FCT_SAMPLE_AURA, GREEN },
    { "floatingCombatTextEnergyGains_v2", "+40 " .. ENERGY, BLUE },
    { "floatingCombatTextHonorGains_v2", COMBAT_TEXT_HONOR_GAINED:format(12), BLUE },
    { "floatingCombatTextRepChanges_v2", "+75 " .. REPUTATION, BLUE },
}
local FCT_WIDTH, FCT_HEIGHT = 560, 268 -- (of all this; never the stage's own size, which follows what stands on it)

local function blizzardText(stage, m)
    local f = CreateFrame("Frame", nil, stage)
    f:SetSize(420, FCT_HEIGHT)
    f:SetPoint("CENTER")
    local function column(kinds, x, caption)
        local c = { x = x, kinds = kinds, texts = {}, caption = P.Caption(f, caption) }
        c.caption:SetPoint("BOTTOM", x, 0)
        for i = 1, #kinds do c.texts[i] = P.Text(f, "OVERLAY") end
        return c
    end
    local out, own = column(OUT, -110, L.FCT_OUTGOING), column(IN, 110, L.FCT_INCOMING)
    local function draw(c, font, scale, mode, on)
        local room = FCT_HEIGHT - 30
        for i, s in ipairs(c.kinds) do
            local fs, t = c.texts[i], (i - 0.5) / #c.kinds
            fs:SetFont(font, math.floor(15 * (s[4] or 1) * scale + 0.5), "OUTLINE")
            fs:SetTextColor(unpack(s[3]))
            fs:SetText(s[2])
            fs:SetAlpha(on and C_CVar.GetCVarBool(s[1]) and 1 or P.OFF)
            fs:ClearAllPoints()
            local bow = mode == 3 and math.sin(t * math.pi) * 45 or 0
            if mode == 2 then fs:SetPoint("CENTER", f, "TOP", c.x + bow, -t * room)
            else fs:SetPoint("CENTER", f, "BOTTOM", c.x + bow, 24 + t * room) end
        end
    end
    return f, function()
        local on = not (m.db.scroll.enabled and m.db.scroll.hideBlizzard)
        local font = ns.Theme:Font("combat")
        local scale = tonumber((C_CVar.GetCVar("WorldTextScale_v2"))) or 1
        draw(out, m.db.damageFont ~= "" and Media:Font(m.db.damageFont) or font, math.min(scale, 1.8), 1, on)
        draw(own, font, 1, tonumber((C_CVar.GetCVar("floatingCombatTextFloatMode_v2"))) or 1,
            on and C_CVar.GetCVarBool("enableFloatingCombatText"))
    end
end

-- Phoenix scrolling text: the part of the screen where the areas are, each at its real place and size to the others; each plays
-- sample lines along its own animation path (CombatText.Path) in its events' colours and sizes, with spell icons
-- on the side the area says. The area picked in the scope bar can be dragged (P.Hot on the scaled screen, so a
-- drag moves its x / y one to one). Motion runs only while the preview is visible (its own OnUpdate, cleared on hide).
local OWN_CASTS = { target = true, outheal = true, power = true, crits = true } -- (lines that can name the spell you cast)
local ICON_FIRE, ICON_HEAL, ICON_AURA = 135812, 135913, 136243 -- sample icon file IDs (a fire spell, a heal, an aura)
local AREA_SAMPLE = {
    incoming = { { "damage", "-12 846" }, { "spell", "-4 410", true }, { "avoid", "COMBAT_TEXT_DODGE" } },
    heals = { { "heal", "+8 230", true }, { "hot", "+1 904" } },
    target = { { "hit", "31 044", true, ICON_FIRE }, { "hit", "4 112", false, ICON_FIRE, " ×3" } },
    outheal = { { "theal", "+2 950", false, ICON_HEAL } },
    power = { { "p_mana", "+240 MANA" }, { "p_rage", "+12 RAGE" } },
    notify = { { "buff", "+FCT_SAMPLE_AURA", false, ICON_AURA } },
    crits = { { "hit", "58 120", true, ICON_FIRE } },
}

local function sampleText(t)
    local sign, word = t:match("^([%+%-]?)(.*)$")
    local num, power = word:match("^(%d+) (%u[%u_]+)$")
    if num and _G[power] then return sign .. num .. " " .. _G[power] end
    if sign ~= "" and L[word] then return sign .. L[word] end
    return rawget(_G, t) or rawget(L, t) or t
end

-- The part of the screen the shown areas take: its middle, and how much of it there is.
local function roomOf(areas, scopeKey)
    local l, r, b, t = math.huge, -math.huge, math.huge, -math.huge
    for key, a in pairs(areas) do
        if a.show or key == scopeKey then
            l, r = math.min(l, a.x - a.width / 2), math.max(r, a.x + a.width / 2)
            b, t = math.min(b, a.y - a.height / 2), math.max(t, a.y + a.height / 2)
        end
    end
    if l > r then return 0, 0, 1, 1 end
    return (l + r) / 2, (b + t) / 2, r - l, t - b
end

-- Line i of an area, larger than the scaled screen (k) would have it, or nobody could read it.
local function drawLine(m, box, i, a, k)
    local scroll, fs, s = m.db.scroll, box.lines[i], box.sample[i]
    local ev, boost = scroll.events[s[1]], math.min(4, 0.6 / k)
    m:StyleLine(fs, s[3], box.key, ev.scale)
    fs:SetScale(boost)
    local c = a.useColor and a.color or ev.color
    local r, g, b = c.r, c.g, c.b
    if s[3] and scroll.crit == "flash" then r, g, b = ns.Theme:Color("accent.primary") end
    fs:SetTextColor(r, g, b)
    local cast = box.sample ~= AREA_SAMPLE[box.key] or OWN_CASTS[box.key]
    local name = cast and scroll.castNames and " (" .. L.PREVIEW_SPELL_CAST .. ")" or ""
    fs:SetText(sampleText(s[2]) .. (s[5] and scroll.merge and s[5] or "") .. name)
    local icon = (not cast or scroll.castIcons) and s[4] or nil
    if not icon and scroll.glyphIcons then icon = { glyph = m.GLYPH[s[1]] or "speed", color = { r, g, b } } end
    m.PlaceIcon(fs, { iconSide = a.iconSide, iconSize = a.iconSize * boost }, icon)
end

P:Register("combattext", {
    module = "CombatText",
    height = FCT_HEIGHT + 2 * P.MARGIN,
    build = function(stage, m)
        local game, drawGame = blizzardText(stage, m)
        local screen = CreateFrame("Frame", nil, stage)
        screen:SetPoint("CENTER")
        local areas = {}
        local function boxOf(key)
            if areas[key] then return areas[key] end
            local box = CreateFrame("Frame", nil, screen)
            box.key = key
            box.bg = box:CreateTexture(nil, "BACKGROUND")
            box.bg:SetAllPoints()
            box.bg:SetColorTexture(1, 1, 1, 0.04)
            box.sample = AREA_SAMPLE[key] or AREA_SAMPLE.target -- (an area of your own shows hits)
            box.caption = P.Caption(box, "")
            box.caption:SetPoint("TOP", box, "BOTTOM", 0, -2)
            box.lines = {}
            for i = 1, #box.sample do
                local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                fs.icon = box:CreateTexture(nil, "OVERLAY")
                fs.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                box.lines[i] = fs
            end
            areas[key] = box
            return box
        end
        local clock = 0
        local function animate()
            local scroll = m.db.scroll
            for key, box in pairs(areas) do
                local a = scroll.areas[key] or m.defaults.scroll.areas.target
                local dur = math.max(0.5, a.duration or 2.4)
                for i, fs in ipairs(box.lines) do
                    local t = ((clock / dur) + (i - 1) / #box.lines) % 1
                    local x, y = m.Path(a.anim, t, a.height, a.width, i % 2 == 0 and 1 or -1, i - 1, 26)
                    local side = a.align == "LEFT" and "LEFT" or (a.align == "RIGHT" and "RIGHT" or "")
                    local inset = (side == "LEFT" and (a.iconSize + 6)) or (side == "RIGHT" and -(a.iconSize + 6)) or 0
                    local sc = fs:GetScale() or 1
                    fs:ClearAllPoints()
                    if a.dir == "DOWN" then fs:SetPoint("TOP" .. side, box, "TOP" .. side, (x + inset) / sc, -y / sc)
                    else fs:SetPoint("BOTTOM" .. side, box, "BOTTOM" .. side, (x + inset) / sc, y / sc) end
                    local alpha = t > 0.66 and math.max(0, 1 - (t - 0.66) / 0.34) or 1
                    fs:SetAlpha(alpha); fs.icon:SetAlpha(alpha)
                end
            end
        end
        -- the sample numbers move on a C_Timer ticker while the preview shows (no OnUpdate)
        local STEP = 1 / 30
        stage:HookScript("OnShow", function(self)
            if self.anim then self.anim:Cancel() end
            self.anim = C_Timer.NewTicker(STEP, function() clock = clock + STEP; animate() end)
        end)
        stage:HookScript("OnHide", function(self) if self.anim then self.anim:Cancel(); self.anim = nil end end)
        return function(self, scopeKey)
            local scroll = m.db.scroll
            local ours = self.close ~= "blizzard"
            game:SetShown(not ours)
            screen:SetShown(ours)
            if not ours then drawGame(); return end
            local midX, midY, wide, high = roomOf(scroll.areas, scopeKey)
            local k = math.max(0.05, math.min(1, (FCT_HEIGHT - 20) / high, FCT_WIDTH / wide)) -- (20: a name under the lowest one)
            screen:SetAlpha(scroll.enabled and 1 or P.OFF)
            screen:SetSize(wide, high)
            screen:SetScale(k)
            screen.onHot, screen.attachHot = self.onHot, self.attachHot
            for _, box in pairs(areas) do box:Hide() end -- (one of your own may be gone)
            for key, a in pairs(scroll.areas) do
                local box = boxOf(key)
                box:SetShown(a.show or key == scopeKey)
                box:SetAlpha(a.show and 1 or P.OFF)
                box:SetSize(a.width, a.height)
                box:ClearAllPoints()
                box:SetPoint("CENTER", screen, "CENTER", a.x - midX, a.y - midY)
                box.bg:SetColorTexture(1, 1, 1, key == scopeKey and 0.10 or 0.04)
                box.caption:SetText(key == scopeKey and m.AreaName(key):upper() or "") -- (all of them would lie on each other)
                box.caption:SetScale(0.9 / k)
                for i in ipairs(box.lines) do drawLine(m, box, i, a, k) end
                if key == scopeKey then
                    P.Hot(screen, box, "scroll.areas.@.width", L.FCT_UNLOCK)
                elseif box.puiHot then
                    box.puiHot:Hide()
                end
            end
            animate()
        end
    end,
})

---------------------------------------------------------------- PvP queue pop
-- A drawn copy of the ready dialog: Enter centred with "Leave Queue" gone under safe queue, and the countdown;
-- the arena Shadowsight timer under it, 52 seconds into a match.
