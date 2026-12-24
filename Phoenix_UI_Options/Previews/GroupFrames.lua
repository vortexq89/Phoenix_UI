local _, ns = ...
local L, U, P, Theme = ns.L, ns.Util, ns.Previews, ns.Theme

--[[ Phoenix mode: the profile picked in the scope bar drawn by GroupFrames itself (DrawSampleGroup: Unit Frames'
    build code with the group parts, the code behind the real buttons and the Test frames) as a fake party of 5,
    raid of 20 or raid of 40, scaled to fit. Nothing here reads a unit: the preview is safe in combat.
    Blizzard mode: a party of five as Blizzard's compact frames draw it, dressed by GroupFrames:StyleFrame. ]]
local PARTY = {
    { sample = "PREVIEW_PARTY_TANK", class = "WARRIOR", health = 0.92, power = 0.35 },
    { sample = "PREVIEW_PARTY_HEALER", class = "PRIEST", health = 0.78, power = 0.81 },
    { sample = "PREVIEW_UNIT_PLAYER", class = "MAGE", health = 0.55, power = 0.64 },
    { sample = "PREVIEW_PARTY_DPS1", class = "HUNTER", health = 0.31, power = 0.9 },
    { sample = "PREVIEW_PARTY_DPS2", class = "ROGUE", health = 0, power = 0, status = "PREVIEW_PARTY_DEAD" },
}
local W_, H_, POWER_H, GAP, SCALE = 84, 40, 6, 6, 1.3
local VIEW_W, VIEW_H = 600, 250

local function blizzardRow(stage)
    local row = CreateFrame("Frame", nil, stage)
    row:SetSize(#PARTY * W_ + (#PARTY - 1) * GAP, H_)
    row:SetScale(ns.Previews.ClampScale(SCALE))
    row:SetPoint("CENTER")
    row.frames = {}
    for i in ipairs(PARTY) do
        local f = CreateFrame("Frame", nil, row)
        f:SetSize(W_, H_)
        f:SetPoint("LEFT", (i - 1) * (W_ + GAP), 0)
        f.health = P.Bar(f, PARTY[i].health, W_, H_ - POWER_H)
        f.health:SetPoint("TOPLEFT")
        f.power = P.Bar(f, PARTY[i].power, W_, POWER_H)
        f.power:SetPoint("TOPLEFT", f.health, "BOTTOMLEFT")
        f.name = P.Text(f.health)
        f.name:SetPoint("TOPLEFT", 3, -3)
        f.name:SetPoint("TOPRIGHT", -3, -3)
        f.name:SetJustifyH("LEFT")
        f.status = P.Text(f.health)
        f.status:SetPoint("CENTER", 0, -4)
        row.frames[i] = f
    end
    return row
end

local function drawBlizzard(row, m)
    for i, f in ipairs(row.frames) do
        local s = PARTY[i]
        if not m.db.texture then
            f.health:SetStatusBarTexture(ns.Media.textures.WHITE)
            f.power:SetStatusBarTexture(ns.Media.textures.WHITE)
        end
        m:StyleFrame(f, f.health, f.power, f.name, f.status)
        f.health:SetStatusBarColor(ns.Util.ClassColor(s.class))
        f.power:SetStatusBarColor(Theme:Color(s.class == "WARRIOR" and "state.danger" or "state.info"))
        if not m.db.fonts then
            ns.Skin:Text(f.name, "unit", nil, 11); ns.Skin:Text(f.status, "number", nil, 10)
        end
        f.name:SetText(L[s.sample])
        f.name:SetTextColor(1, 1, 1)
        f.status:SetText(s.status and L[s.status] or "")
        f.status:SetTextColor(Theme:Color("text.muted"))
    end
end

---------------------------------------------------------------- the parts that can be clicked, dragged and sized
local A = "profiles.@.groupAuras."
local AURAS = { -- by the part they stand for (Group Frames' Auras.lua)
    spells = { key = "buffs.size", tip = L.UF_BUFFS, quick = { "buffs.mode", "buffs.size", "buffs.places", "buffs.glow", "buffs.flash" } },
    buffs = { key = "buffs.size", tip = L.UF_BUFFS, quick = { "buffs.mode", "buffs.size", "buffs.max", "buffs.filter" } },
    debuffs = { key = "debuffs.size", tip = L.UF_DEBUFFS, quick = { "debuffs.mode", "debuffs.size", "debuffs.max", "debuffs.filter" } },
    defensive = { key = "defensive.size", tip = L.GF_DEFENSIVE_SHOW, quick = { "defensive.enabled", "defensive.size" } },
}
for _, def in pairs(AURAS) do
    def.key = A .. def.key
    for i, k in ipairs(def.quick) do def.quick[i] = A .. k end
end
local INDICATORS = "profiles.@.indicators."

-- Every icon on a sample player leads to its settings; an indicator can be dragged to where it should sit.
local function hotRow(stage, f, set)
    local slot, def = set.rows.slot, AURAS[set.rows.part]
    for _, b in ipairs(set.tiles) do
        if b:IsShown() then
            if slot then P.HotIndicator(stage, f.Health, INDICATORS, slot, b, set.tiles[1])
            else P.Hot(stage, b, def.key, def.tip, def.quick) end
        end
    end
end
local function hotIcons(stage, f)
    P.HotSpots(stage, f.Spots, INDICATORS, function(b, spot)
        local def = AURAS[spot.part or "spells"]
        P.Hot(stage, b, def.key, def.tip, def.quick)
    end)
    hotRow(stage, f, f.Spots)
    for _, set in ipairs(f.flows) do hotRow(stage, f, set) end
end

-- { part, setting, name, the settings of its quick bar }
local PARTS = {
    { "NameText", "tags.name", L.UF_TAG_NAME, { "tags.name", "name.size", "name.anchor", "name.x", "name.y", "name.outline" } },
    { "HealthText", "tags.health", L.UF_TAG_HEALTH,
        { "tags.health", "health.show", "health.size", "health.anchor", "health.x", "health.y" } },
    { "Power", "powerBar.height", L.UF_POWER_BAR,
        { "powerBar.show", "powerBar.height", "powerBar.position", "powerBar.gap", "powerBar.smooth" } },
    { "Marker", "icons.marker", L.PREVIEW_STATE_MARKER, { "icons.marker", "icons.markerSize", "icons.markerAnchor" } },
    { "Leader", "icons.leader", L.UF_ICON_LEADER, { "icons.leader", "icons.size" } },
    { "Role", "icons.role", L.UF_ICON_ROLE, { "icons.role", "roleCombat", "icons.size" } },
    { "Ready", "icons.ready", L.UF_ICON_READY, { "icons.ready", "icons.size" } },
    { "Phase", "icons.phase", L.GF_PHASE, { "icons.phase", "icons.size" } },
}
for _, d in ipairs(PARTS) do
    d[2] = "profiles.@." .. d[2]
    for i, k in ipairs(d[4]) do d[4][i] = "profiles.@." .. k end
end
local function hotFrame(stage, f)
    P.Hot(stage, f, "profiles.@.width", L.UF_WIDTH)
    for _, d in ipairs(PARTS) do P.Hot(stage, f[d[1]], d[2], d[3], d[4]) end
end

---------------------------------------------------------------- the closer look
-- Bars, texts, auras and status icons are set up on three players side by side, as large as fits: the tank, the healer and somebody
-- with a debuff. Between them they wear everything the tab is about.
local CLOSE, CLOSE_GAP, CLOSE_SCALE, CLOSE_W = { [1] = 1, [2] = 2, [4] = 3 }, 10, 2.2, 880 -- (which player stands where)
local WEARS = { health = {}, texts = { [2] = { offline = true } }, icons = { [2] = { ready = "ready" }, [4] = { phase = true } } }
-- Whether the tab asks for the closer look, and what the players wear for it and for the states switched on over the sample.
local function wears(m, view)
    local all = m.SAMPLE_DEBUFFS
    WEARS.auras = WEARS.auras or { { private = true, debuffs = { all[2] }, dispel = all[2].dispel }, { spells = "all" },
        [4] = { spells = "none", debuffs = all } }
    WEARS.all = WEARS.all or { WEARS.auras[1], { spells = "all", ready = "ready" }, -- (the Studio)
        [4] = { spells = "none", debuffs = all, phase = true } }
    local out = {}
    for i in pairs(CLOSE) do out[i] = U.DeepCopy(WEARS[view.close] and WEARS[view.close][i] or {}) end
    out[2].isTarget, out[4].far = view.states.target, view.states.range
    return WEARS[view.close] ~= nil, out
end
local function closeUp(root, p, pool)
    for _, f in ipairs(pool) do
        local at = f:IsShown() and CLOSE[f.sample.index]
        f:SetShown(at ~= nil and at ~= false)
        if at then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", root, "TOPLEFT", (at - 1) * (p.width + CLOSE_GAP), 0)
        end
    end
    for _, name in ipairs(root.labels or {}) do name:Hide() end
end

-- (the scale comes first: borders are drawn in whole pixels of it)
local function fitRoot(root, m, key, n, close)
    local p, _, w, h = m:Profile(key), m:SampleSize(key, n)
    local scale = p.scale
    if close then
        w, h = 3 * p.width + 2 * CLOSE_GAP, p.height
        scale = math.min(CLOSE_SCALE, (CLOSE_W - 24) / math.max(1, w), (VIEW_H - 24) / math.max(1, h))
    end
    root:SetSize(w, h)
    root:SetScale(P.ClampScale(scale))
end

---------------------------------------------------------------- the small groups
-- Main tanks, pinned players and pets have a size and a place of their own: they stand under the group on the tab that sets them up.
local SMALL = { { "tanks", "GF_TANKS", "tanks.width" }, { "pinned", "GF_PINNED", "pinned.width" }, { "pets", "GF_PETS", "pets.width" } }
local function smallGroups(stage, m, root)
    local made = {}
    return function(show, height)
        local x = 0
        for _, def in ipairs(SMALL) do
            local key, db = def[1], m.db[def[1]]
            local on = show and db.enabled
            local g = made[key]
            if on and not g then
                g = CreateFrame("Frame", nil, root)
                g.pool, g.caption = {}, P.Caption(g, L[def[2]])
                g.caption:SetPoint("BOTTOMLEFT", g, "TOPLEFT", 0, 4)
                made[key] = g
            end
            if g then g:SetShown(on) end
            if on then
                local n = (key == "pets" or db.assist) and 3 or 2
                local _, w, h = m:SampleSize(key, n)
                local scale = P.ClampScale(db.scale / root:GetScale())
                g:SetScale(scale)
                g:SetSize(w, h)
                g:ClearAllPoints()
                g:SetPoint("TOPLEFT", root, "TOPLEFT", x / scale, -(height + 30) / scale)
                m:DrawSampleGroup(g, key, n, g.pool)
                P.Hot(stage, g, def[3], L[def[2]], { key .. ".width", key .. ".height", key .. ".spacing", key .. ".scale" })
                x = x + math.max(w, g.caption:GetStringWidth()) * scale + 24
            end
        end
    end
end

P:Register("groupframe", {
    module = "GroupFrames",
    width = VIEW_W,
    height = VIEW_H,
    states = {
        { key = "range", label = "PREVIEW_STATE_RANGE", icon = "opacity" },
        { key = "target", label = "PREVIEW_STATE_TARGET", icon = "nameplates" },
    },
    build = function(stage, m)
        local row
        local root = CreateFrame("Frame", nil, stage)
        root:SetPoint("CENTER")
        root.puiSpread = true -- (names over the groups, and the small groups under them, count too)
        local pool = {}
        local drawSmall = smallGroups(stage, m, root)
        local markers, drawMarkers
        return function(view, scope)
            root:SetShown(m:IsPhoenix())
            if row then row:SetShown(not m:IsPhoenix()) end
            if not m:IsPhoenix() then
                row = row or blizzardRow(stage)
                drawBlizzard(row, m)
                return
            end
            local key = m.SIZE_OF[scope] and scope or "party"
            local close, more = wears(m, view)
            local n = close and 5 or m.SIZE_OF[key]
            fitRoot(root, m, key, n, close)
            m:DrawSampleGroup(root, key, n, pool, more)
            if close then closeUp(root, m:Profile(key), pool) end
            drawSmall(view.close == "layout", root:GetHeight())
            -- (range fading acts on the real frames; the preview shows it only when asked)
            if not view.states.range then for _, f in ipairs(pool) do f:SetAlpha(1) end end
            local bar = view.close == "icons" and m.db.markers.show
            if bar and not markers then markers, drawMarkers = m:BuildMarkerPreview(stage) end
            if markers then markers:SetShown(bar) end
            if bar then
                drawMarkers()
                markers:ClearAllPoints()
                markers:SetPoint("TOP", root, "BOTTOM", 0, -16)
                P.Hot(stage, markers, "markers.size", L.GF_MARKERS, { "markers.size", "markers.spacing", "markers.vertical" })
            end
            local first = true
            for _, f in ipairs(pool) do
                if f:IsShown() and f.sample.index <= 5 then
                    if first or close then hotFrame(stage, f) end
                    first = false
                    hotIcons(stage, f)
                end
            end
        end
    end,
})
