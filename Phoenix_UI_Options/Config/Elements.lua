local _, ns = ...
local L, U = ns.L, ns.Util
local W, Skin = ns.Widgets, ns.Skin
local Config = ns.Config
local Page = Config.Page
local text = Page.Text

--[[ The element chips of a page (Player … Arena, Bar 1 … Pet): rows whose key contains "@" edit the picked element.
    item = { type = "scope", key = "units", values = { { value =, label = }, … } }. Click a chip to edit that element,
    Shift-click more chips to edit several at once; "Edit all" links every element. "Copy settings from…" gives the edited
    elements another one's settings. item.families: a long row of chips (Bars 1-5 / Bars 6-8 / Pet, stance and items) goes
    under a switch of its own; item.groups: the same as the page's tabs.
    One quiet line: the chips on the left, the tools on the right; a narrow page puts the tools under the chips. On a tab whose
    settings are the same for every element the tools give way to a line that says so. ]]
local INSET, TOP, TOOL_GAP, TOOL_H, CHIPS_MIN = 12, 4, 16, 26, 220

-- the elements being edited, the picked one first (Edit all reaches every element, whichever group is open)
local function targets(page)
    local scope, out = page.scope, {}
    if scope.mode == "all" then
        for i, v in ipairs(scope.all) do out[i] = v.value end
        return out
    end
    out[1] = scope.unit
    for _, v in ipairs(scope.mode == "multi" and scope.values or {}) do
        if scope.multi[v.value] and v.value ~= scope.unit then out[#out + 1] = v.value end
    end
    return out
end

-- the hint names what is being edited once more than one element is
local function writeHint(page)
    local scope, picked, names = page.scope, page:Targets(), {}
    if #picked < 2 then scope.bar.hint:SetText(L.CHIPS_SHIFT_HINT); return end
    for _, unit in ipairs(picked) do
        for _, v in ipairs(scope.values) do if v.value == unit then names[#names + 1] = v.label end end
    end
    scope.bar.hint:SetText(L.EDITING_SEVERAL:format(#picked) .. ": " .. table.concat(names, ", "))
end

-- (the first family is picked while the page is still being built: nothing to show yet)
local function show(page)
    writeHint(page)
    if not page.Refresh then return end
    page:Refresh()
    if page.preview then page.preview:Redraw() end
end

local function pick(page, unit, extra)
    local scope = page.scope
    scope.unit, scope.multi = unit, extra or {}
    if page.preview then page.preview.touched = nil end
    if scope.mode ~= "all" then scope.mode = next(scope.multi) and "multi" or "this" end
end

local function arrange(bar, width)
    bar:SetWidth(width)
    local shared = bar.page.TabIsShared and bar.page:TabIsShared() or false
    local several = not shared and #bar.page:Targets() > 1 -- the title line shows only then
    bar.title:SetShown(several); bar.hint:SetShown(several)
    local top = several and 24 or TOP
    if bar.families then
        bar.families:ClearAllPoints(); bar.families:SetPoint("TOPLEFT", INSET, -top)
        bar.families:SetWidth(width - 2 * INSET)
        bar.families:Arrange()
        top = top + bar.families:GetHeight() + 8
    end
    bar.copy:SetShown(not shared); bar.all:SetShown(not shared); bar.allLabel:SetShown(not shared); bar.shared:SetShown(shared)
    local tools = shared and bar.shared:GetStringWidth()
        or bar.copy:GetWidth() + TOOL_GAP + bar.allLabel:GetStringWidth() + 8 + bar.all:GetWidth()
    local room = width - 2 * INSET - tools - 24
    local narrow = room < CHIPS_MIN
    bar.units:ClearAllPoints(); bar.units:SetPoint("TOPLEFT", INSET, -top)
    bar.units:SetWidth(narrow and width - 2 * INSET or room)
    bar.units:Arrange() -- wrap now: OnSizeChanged comes a frame later, after the height below is read
    local h = bar.units:GetHeight()
    local y = narrow and top + h + 8 or top
    bar.all:ClearAllPoints(); bar.all:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -INSET, -y)
    bar.allLabel:ClearAllPoints(); bar.allLabel:SetPoint("RIGHT", bar.all, "LEFT", -8, 0)
    bar.copy:ClearAllPoints(); bar.copy:SetPoint("RIGHT", bar.allLabel, "LEFT", -TOOL_GAP, 0)
    bar.shared:ClearAllPoints(); bar.shared:SetPoint("RIGHT", bar.all, "RIGHT")
    bar:SetHeight(narrow and y + TOOL_H + 4 or top + math.max(h, TOOL_H) + 4)
end

-- Every setting of another element except where it sits (item.keep, or point/x/y): copying a bar's position
-- would stack the bars on top of each other.
local KEEP = { "point", "x", "y", "relativePoint", "relativeTo", "enabled" }
local function copyFrom(page, m, item, src)
    local scope = page.scope
    local all = m.db[scope.root]
    local data = src and all and all[src]
    if type(data) ~= "table" then return end
    for _, unit in ipairs(page:Targets()) do
        if unit ~= src then
            local copy, old = U.DeepCopy(data), all[unit]
            for _, k in ipairs(item.keep or KEEP) do if type(old) == "table" then copy[k] = old[k] end end
            ns.DB:Set(m, scope.root .. "." .. unit, copy)
        end
    end
    local bar = scope.bar
    bar.units:Flash(page:Targets())
    Config:SetStatus(L.COPIED_FROM:format(text(bar.copy.current and bar.copy.current.label or src)), "state.success", "copy")
    bar.copy:SetValue(nil)
    page:Refresh()
end

local function buildFamilies(bar, page, m, families)
    local list = {}
    for i, g in ipairs(families) do list[i] = { value = i, label = text(g.label) } end
    bar.families = W:Chips(bar, list)
    bar.families:SetValue(1)
    bar.families.onChange = function(_, v)
        local ui = ns.DB.sv.global.ui
        if type(ui.lastFamily) ~= "table" then ui.lastFamily = {} end
        ui.lastFamily[m.key] = v
        page:SetScopeGroup(v)
    end
end

local function buildTools(bar, page, m, item)
    local scope = page.scope
    bar.all = W:Toggle(bar)
    bar.allLabel = W.Text(bar, "small", "text.secondary", "RIGHT")
    bar.allLabel:SetText(L.APPLY_ALL)
    W.AttachTooltip(bar.all, L.APPLY_ALL, L.APPLY_ALL_DESC)
    bar.shared = W.Text(bar, "small", "text.muted", "RIGHT")
    bar.shared:SetText(L.SCOPE_SHARED)
    bar.all.onChange = function(_, on)
        scope.mode = on and "all" or (next(scope.multi) and "multi" or "this")
        Config:SetStatus(on and L.APPLY_ALL_ON or L.APPLY_ALL_OFF, on and "state.warning" or nil, "apply-all")
        writeHint(page)
        page:Refresh()
    end
    bar.copy = W:Dropdown(bar, function()
        local out = {}
        for _, v in ipairs(scope.values) do if v.value ~= scope.unit then out[#out + 1] = v end end
        return out
    end, nil, 170)
    bar.copy.placeholder = L.COPY_SETTINGS_FROM -- the dropdown names itself
    bar.copy:SetValue(nil)
    bar.copy:SetWidth(math.max(170, (tonumber(bar.copy.label:GetUnboundedStringWidth()) or 0) + 42))
    bar.copy.onChange = function(_, src) copyFrom(page, m, item, src) end
end

-- Which element a page is about: page.scope. A plain page has no chips to pick another.
function Page.Scope(page, m, item)
    local values, all = {}, {}
    for i, v in ipairs(type(item.values) == "function" and item.values(m) or item.values) do
        all[i] = { value = v.value, label = text(v.label) }
        values[i] = all[i]
    end
    local scope = { unit = values[1].value, mode = "this", multi = {}, root = item.key, values = values, all = all, pairs = item.pairs }
    function scope:Label()
        for _, v in ipairs(self.values) do if v.value == self.unit then return v.label end end
        return ""
    end
    page.scope = scope
    page.Targets = targets
    return scope
end

function Page.Elements(page, m, item)
    local scope = Page.Scope(page, m, item)
    local values, all = scope.values, scope.all
    local bar = CreateFrame("Frame", nil, page)
    scope.bar, bar.page = bar, page
    bar:SetHeight(64)
    bar.title = W.Text(bar, "heading", "text.muted")
    bar.title:SetPoint("TOPLEFT", INSET, -4)
    bar.title:SetText(text(item.label or "EDITING"))
    bar.hint = W.Text(bar, "small", "text.muted")
    bar.hint:SetPoint("LEFT", bar.title, "RIGHT", 10, 0)
    bar.hint:SetText(L.CHIPS_SHIFT_HINT)
    bar.units = W:Chips(bar, values, nil, { segmented = true })
    bar.units:SetValue(scope.unit)
    bar.units.onChange = function(chips, v, shift)
        if shift then pick(page, scope.unit, U.DeepCopy(chips:GetExtra()))
        else pick(page, v); bar.copy:SetValue(nil) end
        show(page)
    end
    W.AttachTooltip(bar.units, text(item.label or "EDITING"), L.CHIPS_SHIFT_HINT)
    if item.families then buildFamilies(bar, page, m, item.families) end
    buildTools(bar, page, m, item)
    bar.Arrange = arrange
    Skin:Register(bar, function(self)
        Skin:Text(self.title, "heading", "text.muted")
        Skin:Text(self.hint, "small", "text.muted")
        Skin:Text(self.allLabel, "small", "text.secondary")
        Skin:Text(self.shared, "small", "text.muted")
    end)

    local groups = item.groups or item.families or {}
    -- a group: the chips (and "Copy settings from…") offer that group's elements; the first is picked
    function page:SetScopeGroup(i)
        local g = groups[i]
        if not g then return end
        if bar.families then bar.families:SetValue(i) end
        local want = {}
        for _, u in ipairs(g.units) do want[u] = true end
        wipe(values)
        for _, v in ipairs(all) do if want[v.value] then values[#values + 1] = v end end
        if #values == 0 then for _, v in ipairs(all) do values[#values + 1] = v end end
        pick(self, values[1].value)
        bar.units:SetItems(values)
        bar.units:SetValue(scope.unit)
        bar.copy:SetValue(nil)
        if self.editingCard then self:MarkEditing(nil) end
        show(self)
    end

    local function offers(u)
        for _, v in ipairs(values) do if v.value == u then return true end end
        return false
    end
    local function familyOf(u)
        for i, g in ipairs(groups) do
            for _, gu in ipairs(g.units) do if gu == u then return i end end
        end
    end
    -- picks an element as a click on its chip does; one of another family, or on another tab, opens that first
    function page:SelectUnit(u)
        local home = not offers(u) and familyOf(u)
        if home then
            if self.scopeGroups then self:SetTab(home) else self:SetScopeGroup(home) end
            if not offers(u) then return false end
        end
        bar.units:SetValue(u)
        bar.units.onChange(bar.units, u, false)
        return true
    end

    if item.families then -- the family last open on this page opens again; never the whole chip row
        local last = type(ns.DB.sv.global.ui.lastFamily) == "table" and ns.DB.sv.global.ui.lastFamily[m.key]
        page:SetScopeGroup(item.families[last] and last or 1)
    end
    return bar
end
