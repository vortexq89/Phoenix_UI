local _, ns = ...
local P = ns.Previews

--[[ The unit frame picked in the scope bar, built by UnitFrames itself (M:Build / M:Layout / M:UpdateAll, the code
    that draws the real frames) as a plain, non-secure frame fed with the plain sample data the Test frames use.
    Nothing here reads a unit: the preview is safe in combat. States: low health, out of range, in combat, and
    the detached resource block with the totem bar and the weapon enchants. A setting for another moment (a ready check, a
    dead player …) shows that moment while it is being changed: WEARS.
    Bosses and arena stand in a stack, with their spacing and growth: two bosses, and as many arena enemies as the Test frame
    count, with their sample class icon auras, trinket, racial, DR icons, spec, focus and targeted-by marks.
    Everything is as large as on the screen, its own Scale setting included; the stage makes it smaller where it does not fit. ]]
local MAX_STACK, PAIR_GAP = 5, 48

-- { patterns of the key, what the sample wears for it }
local FULL = { hp = 1, heal = 0.12 } -- (parts of its full health)
local WEARS = {
    { "%.icons%.ready$", { ready = "ready" } }, { "%.icons%.pvp$", { pvp = "horde" } }, { "%.icons%.combat$", { combat = true } },
    { "%.icons%.resting$", { resting = true, combat = false } }, { "%.targetBorder", { isTarget = true } },
    { "%.powerBar%.alt$", { alt = 64 } }, { "%.absorb%.overheal$", FULL }, { "^units%.@%.hideFull$", { hp = 1 } },
    { "^colors%.dead$", { dead = true } }, { "^colors%.offline$", { offline = true } },
    { "^colors%.tapped$", { tapped = true, class = false } }, { "^colors%.important$", { iconAura = "important" } },
    { "^colors%.charged$", { charged = { 2 } } }, { "^colors%.threshold$", { points = true } },
    { "^classPower%.runesSorted$", { points = "Runes" } }, { "^classPower%.stagger$", { points = "Stagger" } },
    { "^classPower%.", { points = true } }, { "^resources%.power%.mana$", { bars = "DRUID" } },
    { "^resources%.", { bars = true } }, { "^totems%.", { bars = true } }, { "^imbues%.", { bars = true } },
    { "%.stealthAlpha$", { stealth = true } },
}
local function wears(key)
    for _, w in ipairs(WEARS) do if key:find(w[1]) then return w[2] end end
end
-- The sample's own data with that on. Class resource: the player's own, and the first there is when the class has none.
local function dress(m, s, worn, unit)
    if not worn then return s end
    for k, v in pairs(worn) do
        if k == "hp" or k == "heal" then s[k] = math.floor((s.hpMax or 1) * v)
        elseif k == "iconAura" then s[k] = s[k] and { icon = m.SAMPLE_ICONS.shout, kind = v, duration = 8, elapsed = 3 } or nil
        elseif k == "points" or k == "charged" then
            if unit == "player" then m.SamplePoints(s, v ~= true and k == "points" and v or nil, true) end
            if k == "charged" then s.charged = v end
        else s[k] = v end
    end
    return s
end

local function drawResources(m, view, built, st, worn)
    local r, icons = m.db.resources, m.SAMPLE_ICONS
    local f = built.resources
    if not f then
        f = m:BuildResources(view, { sample = {} })
        f:EnableMouse(false)
        built.resources = f
        built.totems = {}
        for slot = 1, 4 do built.totems[slot] = m:BuildTotemButton(view, slot, false) end
        built.imbues = CreateFrame("Frame", nil, view)
    end
    local class = worn and type(worn.bars) == "string" and worn.bars or r.previewClass ~= "" and r.previewClass
        or select(2, UnitClass("player"))
    local s = m.ResourceSample(class)
    if st.low then s.hp = math.floor(s.hpMax * 0.16) end
    f.sample, f.activeSig = s, nil
    f:SetScale(P.ClampScale(r.scale)) -- (first: its lines are measured in it)
    m:LayoutResources(f)
    m:UpdateResources(f)
    -- (the four totems lie in a row under the block, in the growth order, and the weapon enchants under them)
    local t = m.db.totems
    local showTotems, showImbues = t.style == "phoenix", m.db.imbues.show
    local slots = m.TotemSlots(4, t.size, t.spacing, t.growth == "LEFT" and "LEFT" or "RIGHT")
    local tw = t.size * 4 + t.spacing * 3
    f:ClearAllPoints()
    f:SetPoint("CENTER")
    f:Show()
    for slot, b in ipairs(built.totems) do
        m:StyleTotemButton(b)
        b.Icon:SetTexture(({ icons.fireball, icons.storm, icons.sentry, icons.bomb })[slot])
        b.Cooldown:SetCooldown(GetTime() - slot * 20, 120)
        b:ClearAllPoints()
        local x0 = t.growth == "LEFT" and (tw / 2 - t.size / 2) or (t.size / 2 - tw / 2)
        b:SetPoint("TOP", f, "BOTTOM", x0 + slots[slot][1], -8)
        b:SetShown(showTotems)
    end
    m:DrawImbues(built.imbues, { { slot = 16, ms = 1500000, charges = 0, icon = icons.flame }, -- (an icon for who carries no weapon)
        { slot = 17, ms = 420000, charges = 5, icon = icons.bolt } })
    built.imbues:ClearAllPoints()
    built.imbues:SetPoint("TOP", f, "BOTTOM", 0, -8 - (showTotems and t.size + 8 or 0))
    built.imbues:SetShown(showImbues)
end

-- The real unit when it exists: its own name, class, level and reaction.
local function applyReal(m, key, s)
    local token = type(m.TOKENS[key]) == "string" and m.TOKENS[key] or key
    local real = P.RealUnit(token)
    if not real then return end
    s.name, s.level = real.name or s.name, real.level or s.level
    if real.class then s.class = real.class end
    if real.reaction then s.reaction = real.reaction end
end

-- The cast bar that hangs on the frame, where Cast Bars puts it, halfway through a cast.
local QUICK_CAST = { "units.@.cast.attach", "units.@.cast.height", "units.@.cast.gap" }
local function castBar(m, view, f, key)
    local cb, anchor, bar = ns.modules.CastBars, f.CastAnchor, f.sampleCast
    local on = anchor.active and cb and cb.BuildBar and cb:IsEnabled() and cb:IsPhoenix() and cb.ATTACHABLE[key]
        and cb:Bar(key).enabled and cb:Bar(key).attach == "frame" or false
    if on and not bar then
        bar = cb:BuildBar(anchor, key, { preview = true })
        bar:EnableMouse(false)
        bar:SetPoint("TOPLEFT")
        f.sampleCast = bar
    end
    if bar then bar:SetShown(on) end
    if not on then return end
    cb:LayoutBar(bar, anchor:GetWidth(), anchor:GetHeight())
    cb:StartSample(bar, { kind = "cast", name = ns.L.PREVIEW_SPELL_CAST, icon = m.SAMPLE_ICONS.fireball, total = 2.5, elapsed = 1.55,
        frozen = true })
    P.Hot(view, bar, "units.@.cast.height", ns.L.UF_CAST, QUICK_CAST)
end

local partHots -- (every part of a frame jumps to its own settings)
local STACKED = { boss = true, arena = true, arenapet = true }
local function stackSize(m, key)
    return key == "boss" and 2 or math.max(1, math.min(MAX_STACK, tonumber(m:Unit("arena").testCount) or 3))
end

local function drawStack(m, view, built, key, st, worn)
    local u = m:Unit(key)
    local holder = built["holder:" .. key]
    if not holder then
        holder = CreateFrame("Frame", nil, view)
        holder:SetSize(1, 1)
        holder.puiSpread = true
        built["holder:" .. key] = holder
    end
    local list = built[key]
    if not list then
        list = {}
        for i = 1, key == "boss" and 2 or MAX_STACK do
            local f = m:Build(holder, key, { sample = {} })
            f:EnableMouse(false)
            list[i] = f
        end
        built[key] = list
    end
    local n = stackSize(m, key)
    local pitch = u.height + (u.spacing or 0)
    local total = n * u.height + (n - 1) * (u.spacing or 0)
    holder:SetScale(P.ClampScale(u.scale))
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", view, "CENTER", 0, 0)
    holder:Show()
    if key == "arena" then
        holder.damp = m.BuildDampening(holder, list[1], holder.damp)
        holder.damp.text:SetText(m.DampeningText(15))
        holder.damp:SetShown(u.dampening.show)
    end
    local up = u.growth == "UP"
    for i, f in ipairs(list) do
        if i <= n then
            local s = dress(m, m.SampleData(key, i), i == 1 and worn or nil, key)
            if st.low and i == 1 then s.hp = math.floor((s.hpMax or 1) * 0.16) end
            if st.range and i == 2 then s.far = true end
            s.combat = st.combat or s.combat
            f.sample = s
            m:Layout(f)
            f:ClearAllPoints()
            local y = total / 2 - (i - 1) * pitch
            if up then y = -total / 2 + (i - 1) * pitch + u.height end
            f:SetPoint("TOP", holder, "CENTER", 0, y)
            m:UpdateAll(f)
            if i == 1 then
                P.Hot(view, f, "units.@.width", ns.L.UF_WIDTH)
                partHots(view, f)
            end
            castBar(m, view, f, key)
            if not (st.range and i == 2 or s.stealth) then f:SetAlpha(1) end
            f:Show()
        else
            f:Hide()
        end
    end
end

-- One sample frame at x (stage units) from the centre. dim: the unit it shows when it is not the one being
-- edited (dimmed; its hot spots carry the unit so a click switches the page to it).
local function drawOne(m, view, built, key, st, x, dim, worn)
    local f = built[key]
    if not f then
        f = m:Build(view, key, { sample = {} })
        f:EnableMouse(false)
        built[key] = f
    end
    local s = m.SampleData(key, 1)
    applyReal(m, key, s)
    if st.low then s.hp = math.floor((s.hpMax or 1) * 0.16) end
    if st.range then s.far = true end
    s.combat = st.combat or s.combat
    f.sample = dress(m, s, not dim and worn, key)
    f:SetScale(P.ClampScale(m:Unit(key).scale)) -- (first: its lines are measured in it)
    m:Layout(f)
    f:ClearAllPoints()
    f:SetPoint("CENTER", view, "CENTER", x / f:GetScale(), 0) -- the stage sizes itself to what it holds
    m:UpdateAll(f)
    view.hotUnit = dim
    P.Hot(view, f, "units.@.width", ns.L.UF_WIDTH)
    partHots(view, f)
    castBar(m, view, f, key)
    view.hotUnit = nil
    -- (the fading rows act on the real frames; the preview shows the range fade only when asked)
    if not st.range then f:SetAlpha(dim and 0.5 or 1) end
    f:Show()
end

-- The edited frame and its partner, left and right as in the game (Player left, Target right).
local function drawPair(m, view, built, key, other, st, worn)
    local left, right = key, other
    if key == "target" then left, right = other, key end
    local function wide(k) local u = m:Unit(k); return u.width * P.ClampScale(u.scale) end
    local half = (wide(left) + wide(right) + PAIR_GAP) / 2
    drawOne(m, view, built, left, st, wide(left) / 2 - half, left ~= key and other or nil, worn)
    drawOne(m, view, built, right, st, half - wide(right) / 2, right ~= key and other or nil, worn)
end

function partHots(view, f)
    local L = ns.L
    P.Hot(view, f.Health, "units.@.bar", L.STUDIO_HEALTH_BAR)
    P.Hot(view, f.Power, "units.@.powerBar", L.STUDIO_POWER_BAR)
    P.Hot(view, f.NameText, "units.@.tags.name", L.UF_TAG_NAME)
    P.Hot(view, f.HealthText, "units.@.tags.health", L.UF_TAG_HEALTH)
    P.Hot(view, f.PowerText, "units.@.tags.power", L.UF_TAG_POWER)
    P.Hot(view, f.InfoText, "units.@.tags.info", L.UF_TAG_INFO)
    P.Hot(view, f.PortraitHolder, "units.@.portrait", L.UF_TAB_PORTRAIT)
    P.Hot(view, f.Marker, "units.@.icons.marker", L.PREVIEW_STATE_MARKER)
    -- the info strip and the class resource are parts too
    if f.Strip then
        P.Hot(view, f.Strip, "units.@.strip.height", L.UF_STRIP, { "units.@.strip.show", "units.@.strip.height",
            "units.@.strip.gap", "units.@.tags.info" })
    end
    if f.ClassPower then
        P.Hot(view, f.ClassPower, "classPower.height", L.UF_TAB_RESOURCES, { "classPower.show", "classPower.height",
            "classPower.spacing", "classPower.shape", "classPower.orientation", "classPower.separators", "classPower.fade" })
    end
    -- every icon leads to the settings of its kind (the quick bar holds their place, size and filter)
    for _, set in ipairs(f.auras) do
        for _, b in ipairs(set.tiles) do
            local buff = b:IsShown() and b.row.kind == "buffs"
            if b:IsShown() then P.Hot(view, b, "units.@.auras." .. (buff and "buffs" or "debuffs"), buff and L.UF_BUFFS or L.UF_DEBUFFS) end
        end
    end
end

-- Player and Target stand side by side as in the game (scope pairs): the one being edited is bright, the other dimmed,
-- and a click on any of its parts switches the page to it. The rest stand alone at true size.
local function drawUnits(m, view, built, key, st, worn)
    local other = view.pairUnits and view.pairUnits[key]
    if other and not m.TOKENS[other] then other = nil end
    if other then drawPair(m, view, built, key, other, st, worn) else drawOne(m, view, built, key, st, 0, nil, worn) end
    if view.portrait then -- Home's picture of the player: the frame alone, without marks and labels
        for _, f in pairs(built) do if type(f) == "table" and f.Marker then f.Marker:Hide() end end
        return
    end
    if not view.scaleText then P.ScaleLabel(view) end
end

P:Register("unitframe", {
    module = "UnitFrames",
    height = 200,
    -- the frame, the texts above it and a row of auras, with the stage's even margin
    estimate = function(m, page)
        local key = page.scope and page.scope.unit or "player"
        local ok, u = pcall(m.Unit, m, key)
        local h = ok and u and tonumber(u.height) or 40
        if STACKED[key] and ok and u then h = stackSize(m, key) * (h + (tonumber(u.spacing) or 8)) end
        return math.floor(h + 44 + 2 * P.MARGIN)
    end,
    states = {
        { key = "low", label = "PREVIEW_STATE_LOW", icon = "warning" },
        { key = "range", label = "PREVIEW_STATE_RANGE", icon = "opacity" },
        { key = "combat", label = "PREVIEW_STATE_COMBAT", icon = "cat-combat" },
        { key = "resources", label = "PREVIEW_STATE_RESOURCES", icon = "speed" },
    },
    wears = wears,
    build = function(_, m)
        local built = {}
        return function(view, unit)
            local st, worn = view.states, P:Wears("unitframe", view.touched)
            local key = m.TOKENS[unit] and unit or "player"
            local show = m.BuildResources and (st.resources or worn and worn.bars) and "resources" or key
            -- hide whatever this view does not show
            for k, f in pairs(built) do
                local paired = view.pairUnits and view.pairUnits[key] == k
                if k ~= show and not paired and k ~= "totems" and k ~= "holder:" .. show then
                    if type(f) == "table" and f.Hide then f:Hide()
                    elseif type(f) == "table" then for _, x in ipairs(f) do x:Hide() end end
                end
            end
            if show == "resources" then
                drawResources(m, view, built, st, worn)
                return
            end
            for _, b in ipairs(built.totems or {}) do b:Hide() end
            if STACKED[key] then drawStack(m, view, built, key, st, worn); return end
            drawUnits(m, view, built, key, st, worn)
        end
    end,
})
