local _, ns = ...
local L = ns.L
local W, Skin, Media = ns.Widgets, ns.Skin, ns.Media
local Config = ns.Config
local Page = Config.Page
local text = Page.Text

--[[ The live preview of a page: a band under the element chips, across the whole width, that never scrolls away. No card and
    no title: the real frame stands on the window itself, drawn by the module's own code (Previews/), in a pool of light and
    with a hairline under it. A slim row above it holds the states it can show on the left, and size and position, "Show in
    world" and fold on the right. A click on a part jumps to its setting and opens its most used controls right there. ]]
local BAND_PAD, TOOL_ROW_H, SIDE = 20, 26, 16

---------------------------------------------------------------- quick edit
-- The controls a clicked part offers, the most used first (up to QUICK_MAX of them, under each other in a popover on the
-- part): the same settings as the rows below, written the same way, so several elements and live changes hold.
local QUICK_MAX = 8
local QUICK = { name = -1, health = -1, power = -1, info = -1, show = 0, width = 1, height = 2, buttons = 3, rows = 4,
    size = 5, debuffSize = 5.5, spacing = 6, spacingX = 7, spacingY = 8, scale = 9, x = 10, y = 11, anchor = 12, outline = 13,
    buffs = 14, debuffs = 15, buffFilter = 16, debuffFilter = 17, perRow = 18, max = 19,
    portrait = 0, portraitPos = 0.5, portraitSize = 1.5, portraitShape = 1.6, portraitZoom = 1.7, portraitAlpha = 1.8,
    portraitRing = 1.9 }
local QUICK_TYPES = { range = true, toggle = true, select = true }

-- one control under the last one; returns the next y
local function quickControl(content, page, m, it, y, named)
    local c, step
    if it.type == "range" then
        c, step = W:Slider(content, it.min or 0, it.max or 100, it.step or 1, it.percent), 50
        c:SetPoint("TOPLEFT", 12, -(y + 16))
        c:SetPoint("RIGHT", -12, 0)
    elseif it.type == "toggle" then
        c, step = W:Toggle(content), 30
        c:SetPoint("TOPRIGHT", -12, -(y - 2))
    else
        local list = {}
        for n, v in ipairs(type(it.values) == "function" and it.values(m) or it.values or {}) do
            list[n] = { value = v.value, label = text(v.label) }
        end
        c, step = W:Dropdown(content, list, nil, 150), 34
        c:SetPoint("TOPRIGHT", -12, -(y - 4))
    end
    c:SetValue(Config.GetRowValue(page, m, it))
    c.onChange = function(_, v) Config.SetRowValue(page, m, it, v) end
    local label = W.Text(content, "small", "text.secondary")
    label:SetPoint("TOPLEFT", 12, -y)
    -- a label two controls share ("Font size" of the spell name and of the timer) carries its text's name
    label:SetText(named and it.of and (text(it.of) .. " \194\183 " .. text(it.label)) or text(it.label))
    return y + step
end

local function quickPopover(page, m, items, anchor)
    if #items == 0 then return nil end
    local content, uses, y = CreateFrame("Frame"), {}, 4
    for i = 1, math.min(#items, QUICK_MAX) do uses[items[i].label] = (uses[items[i].label] or 0) + 1 end
    for i = 1, math.min(#items, QUICK_MAX) do y = quickControl(content, page, m, items[i], y, uses[items[i].label] > 1) end
    return W:Popover(anchor, L.QUICK_EDIT, content, 300, y), #items
end

-- the settings of the page that `rank` gives a place, in its order: only controls that apply now
local function pickItems(page, m, rank)
    local items, order, seen = {}, {}, {}
    for _, entry in ipairs(page.items) do
        local it = entry.item
        local k = it.key
        local n = k and not seen[k] and QUICK_TYPES[it.type] and rank(it, k)
        if n and Page.Hides(page, entry) then n = nil end
        if n and not (it.disabled and it.disabled(m, page.scope and page.scope.unit)) then
            seen[k] = true
            items[#items + 1], order[it] = it, n
        end
    end
    table.sort(items, function(a, b) return order[a] < order[b] end)
    return items
end

-- the settings a part names itself, wherever they are on the page
local function namedItems(page, m, keys)
    local items = {}
    for _, k in ipairs(keys) do
        local it = Config.ItemFor(page, m, k)
        if it and QUICK_TYPES[it.type] then items[#items + 1] = it end
    end
    return items
end

-- key: the setting the clicked part stands for. A part that names its own list (P.Hot's quick) gets exactly that; on element
-- pages a part brings its own rows (the Studio's mapping); elsewhere the ranges that share the key's prefix.
function Config.QuickEdit(page, m, key, anchor)
    if not (key and anchor and page.items) then return nil end
    if type(anchor.quick) == "table" then return quickPopover(page, m, namedItems(page, m, anchor.quick), anchor) end
    local S = Config.Studio
    local prefixes = S and key:match("^units%.@%.") and S.PrefixesFor(key) or {}
    local prefix = key:match("^(.*%.)[^.]+$")
    return quickPopover(page, m, pickItems(page, m, function(it, k)
        local mine
        if #prefixes > 0 then mine = S.Matches(k, prefixes)
        else mine = it.type == "range" and prefix and k:sub(1, #prefix) == prefix end
        return mine and QUICK[k:match("([^.]+)$")] or nil
    end), anchor)
end

---------------------------------------------------------------- the band
local function previewStore() -- [module key] = false: folded
    local ui = ns.DB.sv.global.ui
    if type(ui.previews) ~= "table" then ui.previews = {} end
    return ui.previews
end

-- The states a kind of sample can be shown in, as chips (nil: it has none). onChange({ [state] = true }).
function Config.StateChips(parent, kind, onChange)
    local states = ns.Previews:States(kind)
    if not states then return nil end
    local values = {}
    for i, st in ipairs(states) do values[i] = { value = st.key, label = text(st.label), icon = st.icon } end
    local chips = W:Chips(parent, values, true)
    chips.onChange = function(_, set) onChange(set) end
    W.AttachTooltip(chips, L.PREVIEW_STATES, L.PREVIEW_STATES_DESC)
    return chips
end

-- What "Show in world" does for a module: its test frames, a sample encounter, or nothing.
local function worldAction(m)
    if not (m.ShowTest or m.Test) then return nil end
    return function()
        if not m:IsEnabled() then Config:SetStatus(L.PREVIEW_WORLD_OFF, "state.warning", "warning"); return end
        if m.ShowTest then
            if not m:ShowTest(not m.testShown) then Config:SetStatus(L.UF_TEST_COMBAT, "state.warning", "warning") end
        elseif m:Test() then
            Config:SetStatus(L.PREVIEW_WORLD_ON, "state.success", "test")
        end
    end
end

-- the page's first width setting: "Size & position" opens it with its neighbours
local function sizeKey(list, depth)
    if type(list) ~= "table" or depth > 6 then return nil end
    if list.type == "range" and type(list.key) == "string" and list.key:match("%.width$") then return list.key end
    for _, v in ipairs(list) do
        local key = sizeKey(v, depth + 1)
        if key then return key end
    end
    return sizeKey(list.items, depth + 1)
end

-- the tools' row; returns where it ends
local function placeTools(card, inner, open)
    local y = 12
    card.fold:ClearAllPoints(); card.fold:SetPoint("TOPRIGHT", -SIDE + 4, -y)
    local anchor = card.fold
    if card.world then
        card.world:SetShown(open)
        card.world:ClearAllPoints(); card.world:SetPoint("RIGHT", anchor, "LEFT", -6, 0)
        if open then anchor = card.world end
    end
    if card.size then card.size:ClearAllPoints(); card.size:SetPoint("RIGHT", anchor, "LEFT", -6, 0) end
    if not card.states then return y + TOOL_ROW_H end
    card.states:SetShown(open)
    card.states:ClearAllPoints(); card.states:SetPoint("TOPLEFT", SIDE, -y)
    card.states:SetWidth(math.max(120, inner - 360))
    return y + math.max(TOOL_ROW_H, open and card.states:GetHeight() or 0)
end

-- the sample, centred, with the light pool and its shadow on the floor under it; returns where it ends
local function placeSample(card, inner, y)
    local pane = card.pane
    local scale = pane:Fit(inner)
    -- how far the drawn sample sits off its stage's centre: the stage moves the other way
    local shift, top = pane.contentShift or 0, -y / scale - (pane.contentRise or 0)
    pane:ClearAllPoints()
    pane:SetPoint("TOPLEFT", card, "TOPLEFT", SIDE / scale - shift, top)
    pane:SetPoint("TOPRIGHT", card, "TOPRIGHT", -SIDE / scale - shift, top)
    -- (what sits in the stage's corner stays in the card's, at its own size, wherever the stage had to go)
    local corner, right = pane.puiGrips, SIDE
    for _, r in ipairs({ corner.size, corner.move, pane.scaleText }) do
        r:SetScale(1 / scale)
        r:ClearAllPoints()
        r:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -right, 10)
        right = right + 24
    end
    local wide = math.min(inner, (pane.contentW or 240) * scale)
    card.pool:SetSize(wide * 1.6, 56)
    card.dropShadow:SetSize(wide * 0.95, 18)
    return y + pane:GetHeight() * scale + BAND_PAD
end

local function apply(card)
    local width = card:GetWidth()
    if not width or width < 50 then width = 360 end
    local inner, open = width - 2 * SIDE, not card.collapsed
    local y = placeTools(card, inner, open)
    card.pane:SetShown(open)
    if open then y = placeSample(card, inner, y + BAND_PAD - 8) end
    card.pool:SetShown(open); card.dropShadow:SetShown(open)
    ns.Icons:Apply(card.fold.icon, open and "hide" or "preview", 11)
    card:SetHeight(open and y or 12 + TOOL_ROW_H + 10)
end

-- a click on a part of the sample
local function partClicked(page, m, key, hot)
    -- a press that became a drag (moving the part) is not also a click
    if hot and hot.suppress then hot.suppress = nil; return end
    -- a part of the dimmed partner frame (Target beside Player) switches the page to that frame first
    if hot and hot.unitKey and page.SelectUnit and page.scope.unit ~= hot.unitKey then page:SelectUnit(hot.unitKey) end
    if page.FocusKey then page:FocusKey(key) end
    Config.QuickEdit(page, m, key, hot)
end

local function buildTools(card, page, m, item)
    card.fold = W:IconButton(card, "hide", 22, L.PREVIEW_FOLD, L.PREVIEW_FOLD_DESC)
    card.collapsed = previewStore()[m.key] == false
    card.fold.onClick = function()
        card.collapsed = not card.collapsed
        previewStore()[m.key] = not card.collapsed and nil or false
        page:Layout()
    end
    local key = sizeKey(type(page.schema) == "function" and page.schema() or page.schema, 0)
    if key then
        card.size = W:Button(card, L.SIZE_POSITION, "secondary", "resize")
        card.size:SetWidth(math.max(150, card.size:GetWidth()))
        card.size:SetHeight(24)
        card.size.onClick = function(b) Config.QuickEdit(page, m, key, b) end
    end
    card.states = Config.StateChips(card, item.kind, function(set)
        card.pane.states, card.pane.touched = set, nil
        card.pane:Redraw()
    end)
    local world = item.world or worldAction(m)
    if world then
        card.world = W:Button(card, L.PREVIEW_WORLD, "ghost", "test")
        card.world:SetHeight(24)
        card.world.onClick = function() world(m, page) end
    end
end

function Page.Preview(page, m, item)
    local card = CreateFrame("Frame", nil, page)
    card:SetFrameLevel(page.scroll:GetFrameLevel() + 10)
    card:EnableMouseWheel(true)
    card:SetScript("OnMouseWheel", function(_, delta) page.scroll:GetScript("OnMouseWheel")(page.scroll, delta) end)
    card.pane = ns.Previews:Create(item.kind, card, m, page)
    card.pane.pairUnits = page.scope and page.scope.pairs
    card.pane.onHot = function(key, hot) partClicked(page, m, key, hot) end
    -- drag the preview to size and place the element (Config/PreviewDrag.lua)
    ns.PreviewDrag:Attach(card.pane, page, m)
    card.pane.attachHot = function(hot) ns.PreviewDrag:AttachHot(hot, page, m) end
    for _, hot in ipairs(card.pane.hots or {}) do card.pane.attachHot(hot) end
    buildTools(card, page, m, item)
    card.pool = W.Texture(card, "BACKGROUND", -5, Media.textures.SOFT_GLOW)
    card.pool:SetBlendMode("ADD")
    card.pool:SetPoint("CENTER", card, "BOTTOM", 0, 26)
    card.dropShadow = W.Texture(card, "BACKGROUND", -4, Media.textures.SOFT_GLOW)
    card.dropShadow:SetPoint("CENTER", card, "BOTTOM", 0, 22)
    card.rule = W.Texture(card, "BORDER", 0)
    card.rule:SetPoint("BOTTOMLEFT"); card.rule:SetPoint("BOTTOMRIGHT")
    Skin:Register(card, function(self)
        local r, g, b = ns.Theme:Color("accent.primary")
        self.pool:SetVertexColor(r, g, b, 0.22)
        self.dropShadow:SetVertexColor(0, 0, 0, 0.7)
        self.rule:SetColorTexture(1, 1, 1, 0.07)
        self.rule:SetHeight(Skin.Pixels(self, 1))
    end)
    card.Apply = apply
    page.preview, page.pinned = card.pane, card
    return card
end
