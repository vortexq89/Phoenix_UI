local _, ns = ...
local L, P, Theme = ns.L, ns.Previews, ns.Theme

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
local AURAS = {
    HoTs = { key = "buffs.size", tip = L.UF_BUFFS, quick = { "buffs.mode", "buffs.size", "buffs.max", "buffs.filter" } },
    DebuffRow = { key = "debuffs.size", tip = L.UF_DEBUFFS, quick = { "debuffs.mode", "debuffs.size", "debuffs.max", "debuffs.filter" } },
    Defensive = { key = "defensive.size", tip = L.GF_DEFENSIVE_SHOW, quick = { "defensive.enabled", "defensive.size" } },
}
local CORNERS = { A .. "buffs.mode", A .. "buffs.size", A .. "buffs.places", A .. "buffs.glow", A .. "buffs.flash" }
for _, def in pairs(AURAS) do
    def.key = A .. def.key
    for i, k in ipairs(def.quick) do def.quick[i] = A .. k end
end
local SLOT = { "kind", "style", "point", "size", "length", "x", "y", "glow" }

local function hotIndicator(stage, f, slot, part, first)
    local prefix = "profiles.@.indicators." .. slot .. "."
    local quick = {}
    for i, leaf in ipairs(SLOT) do quick[i] = prefix .. leaf end
    local hot = P.Hot(stage, part, prefix .. "size", L["GF_IND_SLOT_" .. slot], quick)
    hot.on, hot.first, hot.inset = f.Health, first, 1
end

-- Every icon on a sample player leads to its settings; an indicator can be dragged to where it should sit. (A colour of the
-- health bar and an outline have no place of their own: they would lie over everything else.)
local WHOLE = { fill = true, edge = true }
local function hotIcons(stage, f)
    for name, def in pairs(AURAS) do
        for _, b in ipairs(f[name]:IsShown() and f[name].buttons or {}) do
            if b:IsShown() then P.Hot(stage, b, def.key, def.tip, def.quick) end
        end
    end
    local first = {}
    for i, spot in ipairs(f.Spots.spots) do
        local b = f.Spots.buttons[i]
        first[spot.slot or 0] = first[spot.slot or 0] or b
        if b:IsShown() and not WHOLE[spot.style] then
            if spot.slot then hotIndicator(stage, f, spot.slot, b, first[spot.slot])
            else P.Hot(stage, b, A .. "buffs.size", L.UF_BUFFS, CORNERS) end
        end
    end
    for slot, c in ipairs(f.Indicators or {}) do
        for _, b in ipairs(c:IsShown() and c.buttons or {}) do
            if b:IsShown() then hotIndicator(stage, f, slot, b, c.buttons[1]) end
        end
    end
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
-- Texts, auras and status icons are set up on three players side by side, as large as fits: the tank, the healer and somebody
-- with a debuff. Between them they wear everything the tab is about.
local CLOSE, CLOSE_GAP, CLOSE_SCALE, CLOSE_W = { 1, 2, 4 }, 10, 2.2, 880
local WEARS = { texts = { [2] = { offline = true } }, auras = { [2] = { everySpell = true } },
    icons = { [2] = { ready = "ready" }, [4] = { phase = true } } }
local function closeUp(root, p, pool)
    for _, f in ipairs(pool) do f:Hide() end
    for i, n in ipairs(CLOSE) do
        pool[n]:ClearAllPoints()
        pool[n]:SetPoint("TOPLEFT", root, "TOPLEFT", (i - 1) * (p.width + CLOSE_GAP), 0)
        pool[n]:Show()
    end
end

-- (the scale comes first: borders are drawn in whole pixels of it)
local function fitRoot(root, m, key, n, close)
    local p, _, w, h = m:Profile(key), m:SampleSize(key, n)
    local most, wide = 1.4, VIEW_W
    if close then
        w, h, most, wide = #CLOSE * p.width + (#CLOSE - 1) * CLOSE_GAP, p.height, CLOSE_SCALE, CLOSE_W
    end
    root:SetSize(w, h)
    root:SetScale(ns.Previews.ClampScale(math.min(most, (wide - 24) / math.max(1, w), (VIEW_H - 24) / math.max(1, h))))
end

P:Register("groupframe", {
    module = "GroupFrames",
    width = VIEW_W,
    height = VIEW_H,
    states = {
        { key = "range", label = "PREVIEW_STATE_RANGE", icon = "opacity" },
    },
    build = function(stage, m)
        local row
        local root = CreateFrame("Frame", nil, stage)
        root:SetPoint("CENTER")
        local pool = {}
        return function(view, scope)
            if not m:IsPhoenix() then
                root:Hide()
                row = row or blizzardRow(stage)
                row:Show()
                drawBlizzard(row, m)
                return
            end
            if row then row:Hide() end
            local key = m.SIZE_OF[scope] and scope or "party"
            local n = view.close and 5 or m.SIZE_OF[key]
            fitRoot(root, m, key, n, view.close)
            m:DrawSampleGroup(root, key, n, pool, WEARS[view.close])
            if view.close then closeUp(root, m:Profile(key), pool) end
            -- (range fading acts on the real frames; the preview shows it only when asked)
            if not (view.states and view.states.range) then
                for _, f in ipairs(pool) do f:SetAlpha(1) end
            end
            root:Show()
            for i = 1, 5 do
                if pool[i]:IsShown() then
                    if i == 1 or view.close then hotFrame(stage, pool[i]) end
                    hotIcons(stage, pool[i])
                end
            end
        end
    end,
})
