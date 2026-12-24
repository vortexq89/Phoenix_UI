local _, ns = ...
local L, P = ns.L, ns.Previews

--[[ Phoenix mode: a plate built by NamePlates itself (M:BuildPlate / LayoutPlate / DrawSample, the code that draws the real
    plates) fed a plain sample unit - an elite enemy casting an important spell, or a friendly player - so the cast bar, auras,
    badges and highlights all show. Nothing reads a unit; every part leads to its settings.
    States (eye toggles): low health (execute), target, raid markers, quest mobs, absorbs.
    Blizzard mode: the 2.0 restyle drawn on plain bars. ]]

-- Three sample plates (hostile, neutral, friendly) drawn by NamePlates' own style methods.
local SAMPLES = {
    { sample = "PREVIEW_MOB_HOSTILE", value = 0.72, token = "state.danger", forces = "+4", threat = 3, cast = 0.6,
      auras = { { 3, "8" }, { 7, "14", "2" }, { 11, "" } } },
    { sample = "PREVIEW_MOB_NEUTRAL", value = 1, token = "state.warning", threat = 1, focus = true },
    { sample = "PREVIEW_MOB_FRIENDLY", value = 0.46, token = "state.success" },
}
local PLATE_W, PLATE_H, SCALE, AURA = 150, 12, 1.25, 16

local function legacy(stage, m)
    do
        local plates = {}
        for i, sample in ipairs(SAMPLES) do
            local holder = CreateFrame("Frame", nil, stage)
            holder:SetSize(PLATE_W, 40)
            holder:SetScale(ns.Previews.ClampScale(SCALE))
            local bar = P.Bar(holder, sample.value, PLATE_W, PLATE_H)
            bar:SetPoint("BOTTOM", 0, 4)
            local name = P.Text(holder)
            name:SetPoint("BOTTOM", bar, "TOP", 0, 4)
            local health = P.Text(bar)
            local forces = P.Text(bar)
            forces:SetPoint("LEFT", bar, "RIGHT", 4, 0)
            local cast
            if sample.cast then
                cast = P.Bar(holder, sample.cast, PLATE_W, 8)
                cast:SetPoint("TOP", bar, "BOTTOM", 0, -2)
                cast.text = P.Text(cast)
                cast.text:SetPoint("CENTER", 0, -1)
                holder:SetHeight(50)
            end
            local auras
            if sample.auras then
                auras = {}
                for k, def in ipairs(sample.auras) do
                    local a = P.Icon(holder, AURA, def[1])
                    a:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", (k - 1) * (AURA + 2), 20)
                    a.timer = P.Text(a)
                    a.timer:SetPoint("CENTER", 0, 0)
                    a.count = P.Text(a)
                    a.count:SetPoint("BOTTOMRIGHT", 1, 0)
                    a.def = def
                    auras[k] = a
                end
                holder:SetHeight(holder:GetHeight() + AURA)
            end
            plates[i] = { holder = holder, bar = bar, name = name, health = health, forces = forces, sample = sample, cast = cast,
                auras = auras }
        end
        return function(self)
            local w = self:GetWidth() / SCALE
            local db = m.db
            local st = self.states
            for i, p in ipairs(plates) do
                -- "targeted": the hostile plate is selected, the rest dim like unselected plates
                p.holder:SetScale(ns.Previews.ClampScale(st.target and i == 1 and SCALE * 1.12 or SCALE))
                p.holder:SetAlpha(st.target and i ~= 1 and 0.55 or 1)
                p.holder:ClearAllPoints()
                p.holder:SetPoint("CENTER", self, "LEFT", (w * (i - 0.5) / #plates), (p.cast and -9 or -4) / SCALE)
                -- with "Phoenix bar texture" off the real plates keep Blizzard's art; the sample shows a flat fill
                if not db.texture then p.bar:SetStatusBarTexture(ns.Media.textures.WHITE) end
                m:StyleBar(p.bar)
                local s = p.sample
                local r, g, b = m:PlateColor(nil, { target = st.target and i == 1, focus = s.focus, threat = s.threat })
                if r then p.bar:SetStatusBarColor(r, g, b) else p.bar:SetStatusBarColor(P.Token(s.token)) end
                if p.cast then
                    p.cast:SetShown(db.castbar.style)
                    m:StyleCastBar(p.cast, p.cast.text)
                    if type(db.castbar.color) ~= "table" then p.cast:SetStatusBarColor(P.Token("accent.primary")) end
                    p.cast.text:SetText(L.PREVIEW_CAST_SPELL)
                end
                ns.Skin:TextSpec(p.name, db.name.styled and db.name or ns.Style.Text(10), "unit")
                p.name:SetTextColor(P.Token(p.sample.token))
                p.name:SetText(L[p.sample.sample])
                m:StyleHealthText(p.health, p.bar)
                local value = (st.low and i == 1) and 0.16 or p.sample.value
                p.bar:SetValue(value)
                p.health:SetText(("%d%%"):format(value * 100))
                p.health:SetShown(db.healthText)
                for _, a in ipairs(p.auras or {}) do
                    if db.auras.style then
                        m:StyleAuraIcon(a, a.tex, a.count, a.timer)
                    else
                        ns.Skin:IconFrame(a, a.tex, { style = "none" }, 0.08)
                    end
                    a.timer:SetText(a.def[2]); a.count:SetText(a.def[3] or "")
                end
                m:StyleForces(p.forces)
                p.forces:SetText(p.sample.forces or "")
                p.forces:SetShown(db.forces)
            end
        end
    end
end

---------------------------------------------------------------- the parts that can be clicked, dragged and sized
local A = "styles.@.auras."
local function keys(prefix, ...)
    local out = {}
    for i, leaf in ipairs({ ... }) do out[i] = prefix .. leaf end
    return out
end
local DEBUFFS = keys(A, "debuffs", "order", "size", "max", "align", "gap", "glow", "missing")
local BUFFS = keys(A, "buffs", "buffSize", "buffMax")
-- { part, setting, name, the settings of its quick bar }
local PARTS = {
    { "Health", "styles.@.width", L.UF_WIDTH },
    { "Cast", "styles.@.cast.height", L.NP_CASTBAR },
    -- texts: their picker first, then their own font size and place (not the plate's sliders)
    { "Name", "styles.@.nameTag", L.UF_TAG_NAME,
        keys("styles.@.", "nameTag", "name.size", "name.anchor", "name.x", "name.y", "name.outline") },
    { "HealthText", "styles.@.healthTag", L.UF_TAG_HEALTH,
        keys("styles.@.", "healthTag", "health.show", "health.size", "health.anchor", "health.x", "health.y", "health.outline") },
    { "Marker", "styles.@.icons.marker", L.PREVIEW_STATE_MARKER, keys("styles.@.icons.", "marker", "markerSize", "markerPos") },
    { "Elite", "styles.@.icons.elite", L.UF_ICON_ELITE, keys("styles.@.icons.", "elite", "size") },
    { "Quest", "styles.@.icons.quest", L.NP_QUEST_ICON, keys("styles.@.icons.", "quest", "size") },
    { "ClassPower", "target.classPower", L.UF_TAB_RESOURCES },
}
local function hotPlate(stage, plate)
    for _, d in ipairs(PARTS) do P.Hot(stage, plate[d[1]], d[2], d[3], d[4]) end
    local sets = plate.auras[plate.kind]
    if not sets or plate.nameOnly then return end
    local function debuff(b) P.Hot(stage, b, A .. "size", L.UF_DEBUFFS, DEBUFFS) end
    P.HotSpots(stage, sets.main, "styles.@.indicators.", debuff)
    for _, b in ipairs(sets.main.tiles) do if b:IsShown() then debuff(b) end end
    for _, b in ipairs(sets.buffs.tiles) do if b:IsShown() then P.Hot(stage, b, A .. "buffSize", L.UF_BUFFS, BUFFS) end end
end

---------------------------------------------------------------- the scenes
--[[ What the sample shows goes by the tab. Texts and auras: one plate with everything on it, from close. The others: a plate for
    every case the tab is about, with its name under it; a click on it leads to its settings.
    A case = { label = its name, key = the setting it leads to, quick = the settings of its quick bar, who = its unit,
               wear = what the sample plate has (M.Samples), cast = its cast, over = how that ended,
               tank = for a tank only (true) or for everybody else (false),
               cvar = a setting of the game that counts for it, dim = fainter than your target, needs = faint while that is off } ]]
local CLOSE = { texts = true, auras = true, all = true } -- (all: the Studio)
local CLOSE_SCALE, COLUMNS, ROOM, LINE, BAND = 2.2, 4, 36, 14, 920
local CAST = { kind = "cast", total = 2.5, elapsed = 1.5 }
local SIZE = { "styles.@.width", "styles.@.height", "styles.@.color" }
local THREAT = { "threat.enabled", "threatRole" }
local FILL = { "styles.@.cast.height", "styles.@.cast.gap", "styles.@.cast.icon" }
local CLASS = { "styles.@.classColor", "styles.@.color" }
local OVER = { "styles.@.cast.hold", "styles.@.cast.flash" }
local SCENES = {
    enemy = {
        plates = { scale = 1,
            { label = "NP_HOSTILE", key = "colors.hostile", quick = SIZE, main = true },
            { label = "NP_THREAT_SAFE", key = "threat.safe", quick = THREAT, needs = "threat", wear = { threat = 3 }, tank = true },
            { label = "NP_THREAT_WARNING", key = "threat.warning", quick = THREAT, needs = "threat", wear = { threat = 1 } },
            { label = "NP_THREAT_AGGRO", key = "threat.aggro", quick = THREAT, needs = "threat", wear = { threat = 0 }, tank = true },
            { label = "NP_THREAT_AGGRO", key = "threat.aggro", quick = THREAT, needs = "threat", wear = { threat = 3 }, tank = false },
            { label = "PREVIEW_PLATE_OFFTANK", key = "colors.offTank", quick = THREAT,
                needs = "threat", wear = { threat = 0, offTank = true }, tank = true },
            { label = "NP_NEUTRAL", key = "colors.neutral", quick = SIZE, who = "PREVIEW_MOB_NEUTRAL", wear = { reaction = 4 } },
            { label = "UF_TAPPED", key = "colors.tapped", quick = SIZE, wear = { tapped = true } },
            { label = "PREVIEW_STATE_QUEST", key = "quest.color", quick = { "quest.color", "quest.icon" }, wear = { quest = true } },
            { label = "PREVIEW_PLATE_PLAYER", key = "styles.@.classColor", quick = CLASS,
                who = "PREVIEW_PARTY_DPS1", wear = { class = "MAGE" } },
            { label = "NP_MINOR", key = "minor.scale", quick = { "minor.enabled", "minor.scale", "minor.alpha" }, wear = { minor = true } },
        },
        cast = { scale = 1.25,
            { label = "CB_COLOR_CAST", key = "styles.@.cast.colors.cast", quick = FILL, main = true, cast = { target = true } },
            { label = "PREVIEW_PLATE_IMPORTANT", key = "styles.@.cast.importantFill", cast = { important = true },
                quick = { "styles.@.cast.important", "styles.@.cast.importantFill" } },
            { label = "CB_COLOR_CHANNEL", key = "styles.@.cast.colors.channel", quick = FILL, cast = { kind = "channel", ticks = 5 } },
            { label = "CB_COLOR_LOCKED", key = "styles.@.cast.colors.locked", quick = { "styles.@.cast.shield", "styles.@.cast.icon" },
                cast = { locked = true } },
            { label = "CB_COLOR_NOT_READY", key = "styles.@.cast.colors.notReady", quick = { "styles.@.cast.kick" },
                cast = { kick = 0.8 } },
            { label = "CB_COLOR_INTERRUPTED", key = "styles.@.cast.colors.interrupted", quick = OVER,
                cast = { elapsed = 2.5 }, over = "interrupted" },
            { label = "CB_COLOR_SUCCESS", key = "styles.@.cast.colors.success", quick = OVER, cast = { elapsed = 2.5 }, over = "success" },
        },
    },
    friendly = {
        plates = { scale = 1, { label = "UF_COLOR_CLASS", key = "styles.@.classColor", quick = CLASS, main = true },
            { label = "NP_FRIENDLY", key = "colors.friendly", quick = SIZE, who = "PREVIEW_MOB_FRIENDLY", wear = { class = false } } },
        cast = { scale = 1.5, { label = "CB_COLOR_CAST", key = "styles.@.cast.colors.cast", quick = FILL,
            main = true, cast = { target = true } },
            { label = "CB_COLOR_CHANNEL", key = "styles.@.cast.colors.channel", quick = FILL, cast = { kind = "channel" } } },
    },
}
local TARGET = { scale = 1.5,
    { label = "UF_TARGET", key = "target.effect", quick = { "target.effect", "target.arrows", "highlight.target" },
        main = true, wear = { target = true },
        cvar = "nameplateSelectedScale" },
    { label = "UF_FOCUS", key = "focus.marker", quick = { "focus.marker", "highlight.focus" }, wear = { focus = true }, dim = true },
    { label = "PREVIEW_PLATE_HOVER", key = "hover.highlight", quick = { "hover.highlight", "hover.alpha" },
        wear = { hover = true }, dim = true },
    { label = "NP_CV_OCCLUDED", key = "styles.@.width", quick = { "styles.@.width", "styles.@.height" },
        dim = true, cvar = "nameplateOccludedAlphaMult" },
}
SCENES.enemy.target, SCENES.friendly.target = TARGET, TARGET

-- The plate that is set up: your real target's name, and what the states over the sample say.
local function dress(s, samples, st, close, kind)
    local real = kind ~= "friendly" and (P.RealUnit("target") or P.RealUnit("focus"))
    if real then s.name, s.level = real.name or s.name, real.level or s.level end
    s.target = st.target
    local texts = close == "texts" or close == "all"
    s.marker = (st.marker or texts) and 8 or nil
    s.quest = st.quest or texts
    s.absorb = st.absorb and math.floor(s.hpMax * 0.15) or 0
    if st.low then s.hp = math.floor(s.hpMax * 0.14) end
    if close == "auras" or close == "all" then
        s.cc = samples[2].cc
        for i, icon in ipairs(s.buffs and { "sentry", "watch" } or {}) do
            s.buffs[i + 1] = { icon = ns.modules.UnitFrames.SAMPLE_ICONS[icon], duration = 30, elapsed = 9 * i }
        end
    end
    if close and not CLOSE[close] and s.cast then s.cast.target = nil end -- (room for the name of the case)
end
local BARE = { "cast", "debuffs", "others", "cc", "buffs", "forces", "classification", "guild" }
local function unitOf(m, kind, st, close, case)
    local samples = m.Samples()
    local s = kind == "friendly" and samples[3] or samples[1]
    local me = UnitName("player")
    s.target, s.hover, s.threat, s.marker, s.quest, s.absorb, s.tank = nil, nil, nil, nil, nil, 0, m:IsTank()
    if not case or case.main then
        dress(s, samples, st, close, kind)
    else
        for _, key in ipairs(BARE) do s[key] = nil end
        s.hp = math.floor(s.hpMax * 0.7)
        if case.who then s.name = L[case.who] end
    end
    for key, v in pairs(case and case.wear or {}) do s[key] = v end
    if case and case.cast then
        s.cast = { name = L.PREVIEW_SPELL_CAST, icon = ns.modules.UnitFrames.SAMPLE_ICONS.bolt }
        for _, from in ipairs({ CAST, case.cast }) do for key, v in pairs(from) do s.cast[key] = v end end
        s.cast.target = s.cast.target and me or nil
    end
    -- the cast is one of your own spells, named as the game names it ("bolt" is the first real icon)
    if P.real and s.cast then s.cast.name = P.real[1].name end
    s.frozen = case ~= nil or ns.Anim:ReduceMotion() and true or false
    return s
end

local function cvar(name) return tonumber((GetCVar(name))) or 1 end

-- One plate, and with a case what is special about it.
local function drawPlate(stage, m, cell, kind, close, case)
    local plate = cell.plate
    m:DrawSample(plate, unitOf(m, kind, stage.states, close, case))
    hotPlate(stage, plate)
    cell.name:SetShown(case ~= nil)
    if not case then return end
    if case.over and plate.Cast:IsShown() then
        plate.Cast.sample = nil
        ns.modules.CastBars:EndCast(plate.Cast, case.over)
        plate.Cast.hideAt = nil
    end
    if case.needs and not m.db[case.needs].enabled then
        plate:SetAlpha(P.OFF)
    elseif case.dim then
        plate:SetAlpha(cvar("nameplateNotSelectedAlpha") * (case.cvar and cvar(case.cvar) or 1))
    elseif case.cvar then
        plate:SetScale(ns.Previews.ClampScale(cvar(case.cvar)))
    end
    cell.name:SetText(L[case.label])
    P.Hot(stage, plate.nameOnly and plate.Name or close == "cast" and plate.Cast or plate.Health, case.key, L[case.label], case.quick)
end

-- The plates of a scene in rows, each as high as what stands in it, with the names of a row in one line.
local function drawScene(stage, m, cellAt, kind, scene, close)
    local on, style, scale = {}, m:Style(kind), scene.scale
    for _, case in ipairs(scene) do if case.tank == nil or case.tank == m:IsTank() then on[#on + 1] = case end end
    local wide = (style.width + ROOM) * scale
    local columns = math.max(1, math.min(COLUMNS, #on, math.floor(BAND / wide)))
    if #on == 4 and columns == 3 then columns = 2 end
    local at, y = {}, 0
    for first = 1, #on, columns do
        local under = 0
        for i = first, math.min(#on, first + columns - 1) do
            local cell = cellAt(i)
            cell.at:SetScale(scale)
            drawPlate(stage, m, cell, kind, close, on[i])
            if cell.plate.nameOnly then
                under = style.info.size + 4 -- (the guild)
            elseif cell.plate.Cast:IsShown() then
                local target = on[i].cast and on[i].cast.target and style.cast.target.show and style.cast.target.size or 0
                under = math.max(under, style.cast.gap + style.cast.height + target)
            end
            at[i] = { (i - first - (columns - 1) / 2) * wide, y }
        end
        for i = first, math.min(#on, first + columns - 1) do
            cellAt(i).name:SetPoint("TOP", cellAt(i), "CENTER", 0, -(style.height / 2 + under) * scale - 4)
        end
        y = y - (style.height + under + LINE) * scale - LINE - 16
    end
    for i, place in ipairs(at) do cellAt(i):SetPoint("CENTER", stage, "CENTER", place[1], place[2] - y / 2 - 30) end
end

P:Register("nameplate", {
    module = "NamePlates",
    width = 600,
    height = 150,
    states = {
        { key = "low", label = "PREVIEW_STATE_LOW", icon = "deaths" },
        { key = "target", label = "PREVIEW_STATE_TARGET", icon = "nameplates" },
        { key = "marker", label = "PREVIEW_STATE_MARKER", icon = "boss" },
        { key = "quest", label = "PREVIEW_STATE_QUEST", icon = "tracker" },
        { key = "absorb", label = "PREVIEW_STATE_ABSORB", icon = "auras" },
    },
    build = function(stage, m)
        local holder = CreateFrame("Frame", nil, stage)
        holder:SetAllPoints()
        holder.puiSpread = true
        local drawOld = legacy(holder, m)
        local cells = {}
        local function cellAt(i)
            local cell = cells[i]
            if not cell then
                cell = CreateFrame("Frame", nil, stage)
                cell.at = CreateFrame("Frame", nil, cell)
                cell.plate = m:BuildPlate(cell.at, { preview = true, sample = true })
                for _, f in ipairs({ cell, cell.at }) do f:SetSize(1, 1) end
                for _, f in ipairs({ cell, cell.at, cell.plate, cell.plate.Texts }) do f.puiSpread = true end
                cell.at:SetPoint("CENTER")
                cell.plate:SetPoint("CENTER")
                cell.plate:EnableMouse(false)
                cell.name = ns.Widgets.Text(cell, "small", "text.muted", "CENTER")
                cell:Hide()
                cells[i] = cell
            end
            if not cell:IsShown() then
                cell:Show()
                cell:SetPoint("CENTER", stage, "CENTER") -- (somewhere: what stands nowhere has no size to draw a glow around)
                cell.name:ClearAllPoints()
            end
            return cell
        end
        return function(view, kind)
            local phoenix = m.db.mode == "phoenix" and m.BuildPlate ~= nil
            holder:SetShown(not phoenix)
            for _, cell in ipairs(cells) do cell:Hide() end
            if not phoenix then drawOld(view); return end
            -- (a friend without a bar has nothing to light up)
            kind = kind == "friendly" and not (view.close == "target" and m:Style(kind).nameOnly) and kind or "enemy"
            local scene = SCENES[kind][view.close]
            if scene then
                drawScene(view, m, cellAt, kind, scene, view.close)
            else
                local cell = cellAt(1)
                cell.at:SetScale(CLOSE[view.close] and CLOSE_SCALE or 1)
                drawPlate(view, m, cell, kind, view.close)
            end
        end
    end,
})
