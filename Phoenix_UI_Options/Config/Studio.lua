local _, ns = ...
local L, W, Skin = ns.L, ns.Widgets, ns.Skin
local Config = ns.Config
local Page = Config.Page

--[[ Phoenix Studio (docs/STUDIO.md): unit frames, nameplates and group frames as things you change by touching them, on one page
    with a tab for each. The samples are drawn by the real builders on a canvas across the page; Player and Target stand side by
    side as in the game. On the left is a list of the parts, on the right the settings of the chosen part and nothing else: an
    ordinary schema page built from the rows of the full page, for that one element. A part of the sample can be clicked too, and
    keeps an outline while it is chosen. Nothing here writes a setting itself; the rows do, with Undo, as on the full page.

    What a part is: on the Unit Frames page the settings of one part stand in several sections, so there a part is a hot spot of
    the sample with every row whose key belongs to it (PrefixesFor, Matches). The other two pages have a section for each part. ]]
local Studio = {}
Config.Studio = Studio

local PAD, PICK_H, PARTS_W, GAP = Page.PAD, 40, 210, 24
local CANVAS_MIN, CANVAS_MAX, STATES_H = 180, 360, 38
local KINDS = {
    { module = "UnitFrames", preview = "unitframe", pair = { "player", "target" } },
    { module = "NamePlates", preview = "nameplate", sections = true },
    { module = "GroupFrames", preview = "groupframe", sections = true },
}

-- The kind of a module, if this client has it.
local function kindOf(module)
    local m = ns.modules[module]
    if not m or m.placeholder then return nil end
    for _, kind in ipairs(KINDS) do if kind.module == module then return kind, m end end
end
function Studio.Has(module) return kindOf(module) ~= nil end

---------------------------------------------------------------- the rows of a part
-- The frame's own size and place: the part the frame's body stands for.
local FRAME_KEYS = { "width", "height", "scale", "texture", "point", "x", "y", "strata", "spacing" }

-- The setting keys (under units.@.) a part's hot spot key stands for.
function Studio.PrefixesFor(key)
    local leaf = type(key) == "string" and key:match("^units%.@%.(.+)$")
    if not leaf then return {} end
    if leaf == "width" then return FRAME_KEYS end
    local head = leaf:match("^([^.]+)")
    -- one text: what it shows (tags.health) and its font, size and place (health, exact name: "power" must not
    -- take the power bar's rows)
    if head == "tags" then return { leaf, "=" .. leaf:sub(6) } end
    if head == "bar" then return { "bar", "absorb" } end -- the health bar and the shield drawn on it
    return { head }
end

-- true when a row's key belongs to one of the prefixes: the prefix itself, a field under it (bar.texture) or a
-- longer name made from it (portrait → portraitSize).
function Studio.Matches(itemKey, prefixes)
    local leaf = type(itemKey) == "string" and itemKey:match("^units%.@%.(.+)$")
    if not leaf then return false end
    for _, p in ipairs(prefixes) do
        local exact = p:sub(1, 1) == "="
        if exact then p = p:sub(2) end
        if leaf:sub(1, #p) == p then
            local nextChar = leaf:sub(#p + 1, #p + 1)
            if nextChar == "" or nextChar == "." or (not exact and nextChar:match("%u")) then return true end
        end
    end
    return false
end

local schemas = {} -- [module] = its rows (a page's schema stays as it is once it is made)
local function schemaOf(module)
    if not schemas[module] then
        local src = ns.options[module]
        if type(src) == "function" then src = src() end
        schemas[module] = src or {}
    end
    return schemas[module]
end

local function holds(item, key)
    if item.key == key or (item.keys and tContains(item.keys, key)) then return true end
    for _, sub in ipairs(item.cog or {}) do if holds(sub, key) then return true end end
    return false
end

-- The sections of a page in their order: { header, tab = its tab's name, rows, own = whether it sets up the element }.
local sections = {}
local function sectionsOf(module)
    if sections[module] then return sections[module] end
    local out, tab, section = {}, nil, nil
    for _, item in ipairs(schemaOf(module)) do
        if item.type == "tab" then
            tab, section = item.label, nil
        elseif item.type == "header" then
            section = { header = item, tab = tab, rows = {} }
            out[#out + 1] = section
        elseif section then
            section.rows[#section.rows + 1] = item
            section.own = section.own or type(item.key) == "string" and item.key:find("@", 1, true) ~= nil
        end
    end
    sections[module] = out
    return out
end

-- The section a setting stands in, by its header's name (false: in none).
local found = {}
function Studio.SectionOf(module, key)
    local id = module .. "." .. key
    if found[id] == nil then
        found[id] = false
        for _, section in ipairs(sectionsOf(module)) do
            for _, item in ipairs(section.rows) do
                if found[id] == false and holds(item, key) then found[id] = section.header.label end
            end
        end
    end
    return found[id]
end

-- The rows of one part (id: a hot spot's key, or a section's name), after the scope row the "@" rows need. Tabs and the
-- page's own sample are left out.
function Studio.Schema(module, id)
    local out, prefixes, header = {}, Studio.PrefixesFor(id), nil
    for _, item in ipairs(schemaOf(module)) do
        local t = item.type
        if t == "scope" then
            out[1] = item
        elseif t == "header" then
            header = item
        elseif t ~= "tab" and t ~= "preview" and Studio.Matches(item.key, prefixes) then
            if header then out[#out + 1] = header; header = nil end
            out[#out + 1] = item
        end
    end
    if #out > 1 then return out end
    local name = kindOf(module).sections and id or Studio.SectionOf(module, id)
    for _, section in ipairs(sectionsOf(module)) do
        if section.header.label == name then
            out[#out + 1] = section.header
            for _, item in ipairs(section.rows) do out[#out + 1] = item end
        end
    end
    return out
end

---------------------------------------------------------------- what the canvas shows
local function elementsOf(module, m)
    for _, item in ipairs(schemaOf(module)) do
        if item.type == "scope" then return (type(item.values) == "function" and item.values(m) or item.values) or {} end
    end
    return {}
end

local function labelOf(module, m, unit)
    for _, v in ipairs(elementsOf(module, m)) do if v.value == unit then return L[v.label] or v.label end end
    return unit
end

-- { value, label, units }: the frames that can stand on the canvas together.
local function viewsOf(kind, m)
    local out, paired = {}, {}
    for _, unit in ipairs(kind.pair or {}) do paired[unit] = true end
    if kind.pair then out[1] = { value = "pair", label = L.STUDIO_PAIR, units = kind.pair } end
    for _, v in ipairs(elementsOf(kind.module, m)) do
        if not paired[v.value] then out[#out + 1] = { value = v.value, label = L[v.label] or v.label, units = { v.value } } end
    end
    return out
end

local function hotName(hot)
    if hot.key == "units.@.width" then return L.STUDIO_FRAME end
    return hot.tip or hot.key:match("[^.]+$")
end

-- The parts to choose from: { heading } or { id, unit, label, hot = where it is on the sample }.
local function partsOf(set)
    local out, kind = {}, set.kind
    if kind.sections then
        local unit, tab = set.view.units[1], nil
        local stage = set.stages[unit]
        for _, section in ipairs(sectionsOf(kind.module)) do
            if section.own and section.tab ~= tab then
                tab = section.tab
                out[#out + 1] = { heading = L[tab] or tab }
            end
            local part = { id = section.header.label, unit = unit, label = L[section.header.label] or section.header.label }
            for _, hot in ipairs(stage and stage.hots or {}) do
                if hot:IsShown() and hot.key and Studio.SectionOf(kind.module, hot.key) == part.id then part.hot = hot; break end
            end
            if section.own then out[#out + 1] = part end
        end
        return out
    end
    for _, unit in ipairs(set.view.units) do
        local seen = {}
        out[#out + 1] = { heading = labelOf(kind.module, set.m, unit) }
        for _, hot in ipairs(set.stages[unit] and set.stages[unit].hots or {}) do
            if hot:IsShown() and hot.key and not seen[hot.key] then
                seen[hot.key] = true
                out[#out + 1] = { id = hot.key, unit = unit, label = hotName(hot), hot = hot }
            end
        end
    end
    return out
end

---------------------------------------------------------------- the canvas
local function idOf(set, hot) return set.kind.sections and Studio.SectionOf(set.kind.module, hot.key) or hot.key end

-- The settings of a part on the canvas for dragging it and for the wheel (Config/PreviewDrag.lua): the page of the part, which is
-- chosen by touching it.
local function partPage(page, set, unit, hot)
    local function real()
        local id, now = idOf(set, hot), set.current
        if not (now and now.unit == unit and now.id == id) then Studio.Select(page, unit, id, hot) end
        return set.pages[id]
    end
    return setmetatable({}, { __index = function(_, k) return real()[k] end, __newindex = function(_, k, v) real()[k] = v end })
end

-- The sample of one frame, drawn by the real builder in a slot of its own on the canvas.
local function stageFor(page, set, unit)
    local s = set.stages[unit]
    if s then return s end
    local slot = CreateFrame("Frame", nil, page.canvas)
    set.slots[unit] = slot
    s = ns.Previews:Create(set.kind.preview, slot, set.m, {
        close = "all",
        scope = { unit = unit },
        Targets = function() return { unit } end,
        Layout = function() page:Layout() end, -- the sample measured new content: fit it again
    })
    s.states = set.states and set.states:GetValue() or s.states
    s.onHot = function(_, hot)
        if hot.suppress then hot.suppress = nil; return end -- (it was dragged)
        Studio.Select(page, unit, idOf(set, hot), hot)
    end
    s.attachHot = function(hot) ns.PreviewDrag:AttachHot(hot, partPage(page, set, unit, hot), set.m) end
    for _, hot in ipairs(s.hots or {}) do s.attachHot(hot) end
    -- the parts follow the settings: a part switched off leaves the list, one switched on joins it
    local redraw = s.Redraw
    function s:Redraw(...)
        redraw(self, ...)
        if page:IsVisible() and page.set == set then page:BuildParts() end
    end
    set.stages[unit] = s
    return s
end

-- The samples side by side; one shrinks only when it would not fit. Returns how high the canvas has to be.
local function placeStages(page, set, width)
    local units, shown = set.view.units, {}
    for _, unit in ipairs(units) do shown[unit] = true end
    for _, other in pairs(page.sets) do
        for unit, slot in pairs(other.slots) do slot:SetShown(other == set and shown[unit] or false) end
    end
    if set.states then set.states:SetWidth(width - GAP) end
    local slotW, tallest = math.floor((width - GAP * (#units + 1)) / #units), 0
    for i, unit in ipairs(units) do
        local s = stageFor(page, set, unit)
        local slot = set.slots[unit]
        slot:ClearAllPoints()
        slot:SetPoint("TOPLEFT", page.canvas, "TOPLEFT", GAP + (i - 1) * (slotW + GAP), 0)
        slot:SetPoint("BOTTOM", page.canvas, "BOTTOM", 0, STATES_H)
        slot:SetWidth(slotW)
        slot:Show()
        local scale = s:Fit(slotW) or 1
        s:SetWidth(slotW / scale)
        s:ClearAllPoints() -- (alone in the middle; two stand on one line, whatever hangs on either)
        s:SetPoint("CENTER", slot, "CENTER", -(units[2] and 0 or s.contentShift or 0), -(units[2] and 0 or s.contentRise or 0))
        tallest = math.max(tallest, (s:GetHeight() or 0) * scale)
    end
    return math.max(CANVAS_MIN, math.min(CANVAS_MAX, math.ceil(tallest + 44 + STATES_H)))
end

---------------------------------------------------------------- the list of parts
local PartRow = {}

function PartRow:Paint()
    local now = self.page.set.current
    local on = not self.part.heading and now ~= nil and now.unit == self.part.unit and now.id == self.part.id
    self.bg:SetColorTexture(1, 1, 1, on and 0.06 or self.hover and 0.04 or 0)
    self.bar:SetShown(on)
    W.Color(self.bar, "accent.primary", 1)
    if self.part.heading then Skin:Text(self.text, "heading", "text.muted", 11)
    else Skin:Text(self.text, "body", on and "text.primary" or "text.secondary") end
end

function PartRow:Hover(on)
    self.hover = on and not self.part.heading
    local hot = self.part.hot
    if hot then hot.edge:SetShown(self.hover) end -- where the part is
    self:Paint()
end

function PartRow:Click()
    if self.part.heading then return end
    PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
    Studio.Select(self.page, self.part.unit, self.part.id, self.part.hot)
end

local function partRow(page, i)
    local r = page.rowPool[i]
    if r then return r end
    r = CreateFrame("Button", nil, page.parts.child)
    for name, method in pairs(PartRow) do r[name] = method end
    r.page = page
    r.bg = W.Texture(r, "BACKGROUND", 0)
    r.bg:SetAllPoints()
    r.bar = W.Texture(r, "ARTWORK", 1)
    r.bar:SetWidth(2)
    r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT")
    r.text = W.Text(r, "body", "text.secondary")
    r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
    r:SetScript("OnEnter", function(self) self:Hover(true) end)
    r:SetScript("OnLeave", function(self) self:Hover(false) end)
    r:SetScript("OnClick", r.Click)
    page.rowPool[i] = r
    return r
end

local function buildParts(page)
    local c, y, parts = page.parts.child, 0, partsOf(page.set)
    c:SetWidth(PARTS_W)
    for i, part in ipairs(parts) do
        if part.heading and i > 1 then y = y + 8 end
        local r, side = partRow(page, i), part.heading and "BOTTOM" or ""
        r.part, r.hover = part, false
        r:SetHeight(part.heading and 30 or 28)
        r.text:ClearAllPoints()
        r.text:SetPoint(side .. "LEFT", part.heading and 2 or 14, part.heading and 6 or 0)
        r.text:SetPoint(side .. "RIGHT", -8, part.heading and 6 or 0)
        r.text:SetText(part.heading or part.label)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
        r:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -y)
        r:Show()
        y = y + r:GetHeight()
    end
    for i = #parts + 1, #page.rowPool do page.rowPool[i]:Hide() end
    for i = 1, #parts do page.rowPool[i]:Paint() end
    c:SetHeight(math.max(1, y))
    page.parts:UpdateBar()
    return parts
end

---------------------------------------------------------------- choosing a part
-- The outline that stays on the chosen part (a hot spot's own edge shows only under the mouse).
local function outline(page, hot)
    local sel = page.sel
    sel:SetShown(hot ~= nil and hot:IsShown())
    if not sel:IsShown() then return end
    sel:SetParent(hot:GetParent())
    sel:ClearAllPoints()
    sel:SetPoint("TOPLEFT", hot, "TOPLEFT", -3, 3)
    sel:SetPoint("BOTTOMRIGHT", hot, "BOTTOMRIGHT", 3, -3)
    sel:SetFrameLevel(hot:GetFrameLevel() + 2)
    Skin:Reapply(sel)
end

-- The settings of the chosen part as a schema page of their own; the same page for every frame that has this part.
local function inspect(page, set, name)
    local box, now = page.inspect, set.current
    for _, other in pairs(page.sets) do for _, p in pairs(other.pages) do p:Hide() end end
    box.title:SetText(labelOf(set.kind.module, set.m, now.unit) .. "  \226\128\186  " .. name)
    local p = set.pages[now.id]
    if not p then
        p = Config.BuildSchemaPage(box, set.m, Studio.Schema(set.kind.module, now.id), true)
        p:SetPoint("TOPLEFT", box, "TOPLEFT", 4 - PAD, -30) -- (the rows of a page keep a margin: in line with the title)
        p:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
        set.pages[now.id] = p
    end
    p.scope.unit = now.unit
    p.preview = set.stages[now.unit] -- (it dresses for the setting that is being changed)
    p:Show()
    p:Refresh()
    p:Layout()
end

function Studio.Select(page, unit, id, hot)
    if not id then return end
    local set = page.set
    local name = set.kind.sections and L[id] or id
    set.current = { unit = unit, id = id }
    for _, part in ipairs(partsOf(set)) do
        if part.id == id and part.unit == unit then name, hot = part.label, hot or part.hot end
    end
    outline(page, hot)
    for _, r in ipairs(page.rowPool) do if r:IsShown() then r:Paint() end end
    inspect(page, set, name)
end

---------------------------------------------------------------- the page
local Methods = {}

function Methods:BuildParts() return buildParts(self) end

function Methods:Layout()
    local set, width = self.set, self.canvas:GetWidth() or 0
    if not set or width <= 0 or self.placing then return end
    self.placing = true -- (a sample that is made asks for a new layout)
    local high = placeStages(self, set, width)
    self.placing = false
    if math.abs((self.canvas:GetHeight() or 0) - high) > 1 then self.canvas:SetHeight(high) end
    local parts, now = self:BuildParts(), set.current
    if now then
        local p = set.pages[now.id]
        if p and p:IsShown() then p:Layout() end
        return
    end
    -- the first part is open from the start: an empty half of a page says nothing
    for _, part in ipairs(parts) do
        if part.id then return Studio.Select(self, part.unit, part.id, part.hot) end
    end
end

function Methods:Refresh() self:Layout() end

-- One kind of frame, and which of them stand on the canvas (view: nil keeps the last one).
function Methods:Pick(module, view)
    local set = self.sets[module]
    self.set = set
    for _, other in pairs(self.sets) do
        other.picker:SetShown(other == set)
        if other.states then other.states:SetShown(other == set) end
    end
    self.tabs:SetValue(set.tab)
    local was = set.view
    for _, v in ipairs(set.views) do
        if v.value == (view or was and was.value or set.views[1].value) then set.view = v end
        for _, unit in ipairs(v.units) do if unit == view and v.value ~= view then set.view = v end end
    end
    if set.view ~= was then set.current = nil end
    set.picker:SetValue(set.view.value)
    self.sel:Hide()
    for _, other in pairs(self.sets) do for _, p in pairs(other.pages) do p:Hide() end end
    self:Layout()
    local now = set.current
    if now then Studio.Select(self, now.unit, now.id) end
end

local function buildCanvas(page)
    local c = CreateFrame("Frame", nil, page)
    c.isSample = true -- the real frames at the player's own sizes (design lint)
    c:SetPoint("TOPLEFT", PAD, -(page.headerH + 12 + PICK_H))
    c:SetPoint("TOPRIGHT", -PAD, -(page.headerH + 12 + PICK_H))
    c:SetHeight(200)
    Skin:Register(c, function(self) Skin:Panel(self, "sunken", { border = "border.subtle", round = W.Metrics.radius.card }) end)
    c:HookScript("OnSizeChanged", function() if page:IsVisible() then page:Layout() end end)
    page.canvas = c
    -- what the samples can be shown in: low health, casting, … (as over the sample of the full page)
    for _, set in pairs(page.sets) do
        set.states = Config.StateChips(c, set.kind.preview, function(states)
            for _, s in pairs(set.stages) do s.states = states; s:Redraw() end
        end)
        if set.states then set.states:SetPoint("BOTTOMLEFT", 12, 10) end
    end
    page.sel = CreateFrame("Frame", nil, c)
    page.sel:Hide()
    Skin:Register(page.sel, function(self) Skin:Border(self, "accent.primary", 2) end)
end

-- Under the canvas: the parts on the left, the chosen part's settings on the right.
local function buildLists(page)
    page.parts, page.rowPool = W:Scroll(page), {}
    page.parts:SetPoint("TOPLEFT", page.canvas, "BOTTOMLEFT", 0, -16)
    page.parts:SetPoint("BOTTOM", 0, 8)
    page.parts:SetWidth(PARTS_W)
    local box = CreateFrame("Frame", nil, page)
    box:SetPoint("TOPLEFT", page.canvas, "BOTTOMLEFT", PARTS_W + GAP, -16)
    box:SetPoint("BOTTOMRIGHT", 0, 0)
    box.edge = W.Texture(box, "BORDER")
    Skin:Hairline(box.edge, true)
    box.edge:SetPoint("TOPLEFT", -GAP / 2, 0); box.edge:SetPoint("BOTTOMLEFT", -GAP / 2, 8)
    box.title = W.Text(box, "heading", "text.primary")
    box.title:SetPoint("TOPLEFT", 4, -4)
    Skin:Register(box, function(self)
        W.Color(self.edge, "border.subtle")
        Skin:Text(self.title, "heading", "text.primary", 16)
    end)
    page.inspect = box
end

-- A tab for each kind of frame (page.tabs, page.tabList: as on a schema page), and under it which of them to see.
local function buildSets(page)
    page.sets, page.tabList = {}, {}
    local items = {}
    for _, kind in ipairs(KINDS) do
        local _, m = kindOf(kind.module)
        if m then
            local i = #items + 1
            items[i], page.tabList[i] = { value = i, label = Page.Text(m.label) }, kind
            page.sets[kind.module] = { kind = kind, m = m, tab = i, views = viewsOf(kind, m), stages = {}, slots = {}, pages = {} }
        end
    end
    page.tabs = Page.TabBar(page, items)
    page.tabs.onChange = function(_, i) W.HidePopover(); page:Pick(page.tabList[i].module) end
    for module, set in pairs(page.sets) do
        set.picker = W:Chips(page, set.views, nil, { segmented = true })
        set.picker:SetPoint("TOPLEFT", PAD, -(page.headerH + 12))
        set.picker.onChange = function(_, v) page:Pick(module, v) end
    end
end

local INFO = { label = "STUDIO", desc = "STUDIO_DESC", icon = "editmode", locked = true }
local function build(parent)
    local page = CreateFrame("Frame", nil, parent)
    for name, method in pairs(Methods) do page[name] = method end
    page.header = Page.Header(page, { label = INFO.label, desc = INFO.desc, locked = true,
        action = { label = "STUDIO_ALL", icon = "cog", run = function()
            local full = Config:Show(page.set.kind.module)
            if full and full.SelectUnit then full:SelectUnit(page.set.view.units[1]) end
        end } })
    page.header:SetPoint("TOPLEFT"); page.header:SetPoint("TOPRIGHT")
    buildSets(page)
    buildCanvas(page)
    buildLists(page)
    page:SetScript("OnShow", function(self) if self.set then self:Pick(self.set.kind.module) end end)
    page:HookScript("OnHide", function() W.HidePopover(); Config.EndHoverPreview() end)
    if page.tabList[1] then page:Pick(page.tabList[1].module) end
    return page
end

-- Opens the Studio at a module's frames, with this one on the canvas.
function Studio.Open(module, unit)
    local page = Config:Show("studio")
    if page and page.sets[module] then page:Pick(module, unit) end
    return page
end

Config:RegisterPage("studio", build, INFO)
