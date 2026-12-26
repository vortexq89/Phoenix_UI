local _, ns = ...
local L, U = ns.L, ns.Util
local Config = ns.Config

--[[ What a row of a settings page reads and writes: its value (for the element picked on the page), its default, undo, the
    simple view, and the value under the pointer shown in the preview. Every write goes through ns.DB:Set, which fires
    PUI_SETTING_CHANGED, so the game and the preview follow at once.

    Config.Page is what the files of the page builder share, in the order they load: Values, Rows, Elements, PreviewCard,
    PageHeader, Sections, Renderer. ]]
local Page = {}
Config.Page = Page

-- a locale key, or a text as it stands (a key's name, a font)
local function text(key) return key and (ns.LocaleHas(key) and L[key] or key) or "" end
Page.Text = text

-- a key for the element picked in the page's chips ("@" stands for it)
local function pathOf(page, key)
    if page.scope and key and key:find("@", 1, true) then return (key:gsub("@", page.scope.unit)) end
    return key
end
Page.Path = pathOf

local function copyOf(v) return type(v) == "table" and U.DeepCopy(v) or v end
Page.Copy = copyOf

local function getValue(page, m, item)
    if item.get then return item.get(m, page.scope and page.scope.unit) end
    return U.GetPath(m.db, pathOf(page, item.key))
end
Config.GetRowValue = getValue

-- The setting of this page with that key, if it applies now: a row's own, or one in a row's cog.
function Config.ItemFor(page, m, key)
    local unit = page.scope and page.scope.unit
    local function applies(it)
        return (it.key == key or it.keys ~= nil and tContains(it.keys, key)) and not (it.hidden and it.hidden(m, unit))
            and not (it.disabled and it.disabled(m, unit))
    end
    for _, entry in ipairs(page.items) do if applies(entry.item) then return entry.item end end
    for _, entry in ipairs(page.items) do
        for _, sub in ipairs(entry.item.cog or {}) do
            if applies(sub) and not Page.Hides(page, entry) then return sub end
        end
    end
end

-- A row's owner: a row on a global page may belong to another module (module = "General");
-- it then reads, writes, resets and counts on that module, so no saved key moves.
function Config.RowOwner(m, item)
    local o = item.module and ns.modules[item.module]
    return o or m
end

---------------------------------------------------------------- undo
--[[ Every change made in the settings window is recorded with the values it replaced, newest last, up to UNDO_MAX steps.
    A slider drag (or any quick run of changes to the same setting) is one step. Rows with their own setter (item.set) are
    not recorded: their change is not one saved value. ]]
local UNDO_MAX, UNDO_MERGE = 50, 1.5
Config.undo = Config.undo or {}
function Config.RecordUndo(m, path, nowKey)
    local stack, now = Config.undo, GetTime()
    local top = stack[#stack]
    if top and top.key == nowKey and now - top.at < UNDO_MERGE then
        top.at = now
        for _, e in ipairs(top) do if e.m == m and e.path == path then return end end
    else
        top = { key = nowKey, at = now, label = nil }
        stack[#stack + 1] = top
        if #stack > UNDO_MAX then table.remove(stack, 1) end
    end
    top[#top + 1] = { m = m, path = path, old = copyOf(U.GetPath(m.db, path)) }
end

-- names the newest step after its row ("Undo: Bar texture") and refreshes the footer button
local function nameUndo(undoKey, item)
    local top = Config.undo[#Config.undo]
    if top and top.key == undoKey and item.label then top.label = text(item.label) end
    if Config.UpdateUndo then Config:UpdateUndo() end
end

function Config:CanUndo() return #self.undo > 0 end
-- Takes back the last change, or the one at this place in the list (what it changed gets the value it had before it).
function Config:Undo(place)
    local step = table.remove(self.undo, place or #self.undo)
    if not step then return false end
    for i = #step, 1, -1 do
        local e = step[i]
        ns.DB:Set(e.m, e.path, copyOf(e.old))
    end
    local page = self.current and self.pages[self.current]
    if page and page.Refresh then page:Refresh() end
    if page and page.preview then page.preview:Redraw() end
    self:SetStatus(step.label and L.UNDO_DONE_NAMED:format(step.label) or L.UNDO_DONE, "state.success", "reset")
    if self.UpdateUndo then self:UpdateUndo() end
    return true
end

---------------------------------------------------------------- writing
-- One value for one element. item.brings(m, unit, value) -> { [key] = value }: settings that go with it, in the same step
-- of undo (a new look and its usual place).
local function write(m, item, key, unit, value, undoKey)
    local along = item.brings and item.brings(m, unit, value) or {}
    along[key] = value
    for k, v in pairs(along) do
        local path = unit and k:gsub("@", unit) or k
        Config.RecordUndo(m, path, undoKey)
        ns.DB:Set(m, path, copyOf(v))
    end
end

-- a row for the picked elements: each of them takes the value
local function setScoped(page, m, item, value, key, undoKey)
    local scope = page.scope
    -- item.single: a per-element value (a position) that must never be copied onto the other selected elements
    local targets = item.single and { scope.unit } or page:Targets()
    -- item.relative: an offset (a bar's X / Y): the picked element takes the value, the others move by the same
    -- amount, so a selected group keeps its shape instead of stacking on one spot
    local delta = item.relative and tonumber(value) and (value - (tonumber(U.GetPath(m.db, pathOf(page, key))) or value))
    for _, unit in ipairs(targets) do
        local v = value
        if delta and unit ~= scope.unit then v = (tonumber(U.GetPath(m.db, (key:gsub("@", unit)))) or 0) + delta end
        write(m, item, key, unit, v, undoKey)
    end
    if #targets > 1 and scope.bar then scope.bar.units:Flash(targets) end
end

-- The path every control takes.
local function setValue(page, m, item, value, key)
    key = key or item.key
    if page.preview then page.preview.touched = key end -- (some samples dress for what is being changed: Previews.lua)
    local undoKey = m.key .. ":" .. tostring(key)
    if item.set then
        item.set(m, value, page.scope and page.scope.unit)
        ns.Events:Fire("PUI_SETTING_CHANGED", m.key, key or item.label, value)
    elseif page.scope and key:find("@", 1, true) then
        setScoped(page, m, item, value, key, undoKey)
    else
        write(m, item, key, nil, value, undoKey)
    end
    nameUndo(undoKey, item)
    if item.reload then
        m.needsReload = true
        m.reloadKeys = m.reloadKeys or {}
        m.reloadKeys[item] = true
        -- the row's badge turns into a "Reload needed" button: one click reloads
        for _, r in ipairs(page.rows or {}) do
            if r.item == item and r.ArmReload then r:ArmReload() end
        end
    elseif item.combat and InCombatLockdown() then
        Config:SetStatus(L.STATUS_AFTER_COMBAT, "state.warning")
    end
end
Config.SetRowValue = setValue

-- whether these elements hold different values under a key
local function differs(m, key, units)
    if not key:find("@", 1, true) then return false end
    local first = U.GetPath(m.db, (key:gsub("@", units[1])))
    for i = 2, #units do
        if not U.Equal(U.GetPath(m.db, (key:gsub("@", units[i]))), first) then return true end
    end
    return false
end

-- Do the elements being edited (Targets) hold different values for this row? Rows with their own getter,
-- single rows and rows outside the scope are never mixed.
function Config.IsMixed(page, m, item)
    if not (page.scope and page.Targets and not item.get and not item.single and not item.relative) then return false end
    local targets = page:Targets()
    if #targets < 2 or item.type == "button" then return false end
    for _, key in ipairs(Page.Keys(item)) do -- (a colour group is mixed when any of its colours differs)
        if differs(m, key, targets) then return true end
    end
    return false
end

-- Keys a row writes, with "@" still in them (colour groups write several).
function Page.Keys(item)
    if item.type == "colors" then return item.keys or {} end
    return item.key and { item.key } or {}
end

---------------------------------------------------------------- simple view
--[[ Fine-tuning rows are told by the last part of their key (offsets, strata, zoom, text formats …) or by
    `advanced = true / false` on the row. Off by default: every row shows. ]]
local ADVANCED_LEAF = {}
for leaf in ("strata x y point zoom iconZoom smooth reverse gradient gap decimals nameLength wrap hold vertical " ..
    "healAbsorb clickThrough rowDelta keepInPlace oocKeep hSpacing vSpacing spacingX spacingY rangeSpell attach " ..
    "iconGap iconDetached markerPos markerAnchor bgAlpha bgColor timeFormat growth grow order swipe desat " ..
    "nameTag healthTag levelTag infoTag tag customTicks direction separateOwn sort"):gmatch("%S+") do
    ADVANCED_LEAF[leaf] = true
end
function Config.IsAdvanced(item)
    if item.advanced ~= nil then return item.advanced end
    local k = item.key
    if type(k) ~= "string" then return false end
    local parent, leaf = k:match("([^.]+)%.([^.]+)$")
    if parent == "tags" then return true end
    return ADVANCED_LEAF[leaf or k] or false
end

-- a row a search or the preview jumped to stays shown
function Page.SimpleHides(page, item)
    return ns.DB.sv.global.ui.simple and Config.IsAdvanced(item) and not (page.reveal and page.reveal[item]) or false
end

---------------------------------------------------------------- defaults
-- The default of a row comes from the module's defaults at the same path (scope aware). Rows backed by
-- get/set (CVars, profiles) carry item.default when they can be reset; otherwise they are left alone.
local function defaultOf(page, m, item, key)
    if item.get or item.set then return item.default end
    key = key or item.key
    if not key or not m.defaults then return nil end
    local v = U.GetPath(m.defaults, pathOf(page, key))
    if v == nil and page.scope and key:find("@", 1, true) then
        -- per-unit tables may only exist in defaults for the first unit; fall back to its value
        v = U.GetPath(m.defaults, (key:gsub("@", page.scope.values[1].value)))
    end
    return v
end
Page.Default = defaultOf

local function canReset(page, m, item)
    if item.type == "colors" then
        for _, key in ipairs(item.keys) do if defaultOf(page, m, item, key) ~= nil then return true end end
        return false
    end
    if item.type == "button" or item.type == "description" or item.type == "group" then return false end
    if item.type == "custom" and not item.resettable then return false end
    return defaultOf(page, m, item) ~= nil
end
Page.CanReset = canReset

-- Restores one row (and the rows behind its cog). Returns true when something changed.
local function resetRow(page, m, item)
    m = Config.RowOwner(m, item)
    local changed = false
    if item.type == "colors" then
        for _, key in ipairs(item.keys) do
            local d = defaultOf(page, m, item, key)
            if d ~= nil then setValue(page, m, item, U.DeepCopy(d), key); changed = true end
        end
    elseif canReset(page, m, item) then
        setValue(page, m, item, U.DeepCopy(defaultOf(page, m, item)))
        changed = true
    end
    for _, sub in ipairs(item.cog or {}) do
        if resetRow(page, m, sub) then changed = true end
    end
    return changed
end
Page.Reset = resetRow

---------------------------------------------------------------- in words
-- A value as a reader says it ("On", "85%", a choice's name), or nil for one that has no words (a colour).
function Page.Describe(item, m, v)
    local t = item.type
    if t == "toggle" then return v and L.TIP_ON or L.OFF end
    if t == "range" and type(v) == "number" then
        if item.percent then return ("%d%%"):format(math.floor(v * 100 + 0.5)) end
        return (item.step or 1) < 1 and ("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", "") or tostring(v)
    end
    if t == "select" or t == "style" then
        local values = type(item.values) == "function" and item.values(m) or item.values or {}
        for _, e in ipairs(values) do if e.value == v then return text(e.label) end end
    end
    if (t == "font" or t == "texture" or t == "sound") and type(v) == "string" then
        return v == "" and L.DEFAULT or v
    end
    return nil
end

local SETTING = { toggle = true, range = true, select = true, font = true, texture = true, sound = true, style = true,
    color = true, input = true, key = true }

-- Settings a schema offers: every control row and every row behind a cog (colour groups count each swatch).
function Config.CountSettings(schema)
    local n = 0
    local function walk(list)
        for _, item in ipairs(list or {}) do
            if item.type == "colors" then n = n + #(item.keys or {})
            elseif SETTING[item.type] or (item.type == "custom" and item.label and item.label ~= "") then n = n + 1 end
            walk(item.cog)
        end
    end
    walk(type(schema) == "function" and schema() or schema)
    return n
end

---------------------------------------------------------------- under the pointer
--[[ Pointing at an entry of a dropdown or picker shows it in the page's preview before it is chosen: the
    value is written straight into the profile table without firing PUI_SETTING_CHANGED (so the real frames
    are untouched), the preview redraws, and the saved value is put back when the pointer leaves or the list
    closes. Only plain (non get/set) rows on pages with a preview take part. ]]
local hover -- { page, m, path, original }

local function endHover()
    local h = hover
    if not h then return end
    hover = nil
    U.SetPath(h.m.db, h.path, h.original)
    if h.page.preview then h.page.preview:Redraw() end
end
Config.EndHoverPreview = endHover

function Page.Hover(page, m, item, value)
    if value == nil then endHover(); return end
    if not page.preview or item.get or item.set or not item.key then return end
    local path = pathOf(page, item.key)
    if hover and hover.path ~= path then endHover() end
    if not hover then hover = { page = page, m = m, path = path, original = U.GetPath(m.db, path) } end
    U.SetPath(m.db, path, value)
    page.preview:Redraw()
end

---------------------------------------------------------------- before and after
-- As long as a button is held, everything on the screen looks the way it did before the changes this window can take back.
local before -- { { m, db, path, old, now } }, the first change last

local function showBefore()
    local list, seen = {}, {}
    for _, step in ipairs(Config.undo) do
        for _, e in ipairs(step) do
            local id = e.m.key .. ":" .. e.path
            if not seen[id] then -- (its value before the first change to it)
                seen[id] = true
                table.insert(list, 1, { m = e.m, db = e.m.db, path = e.path, old = e.old, now = copyOf(U.GetPath(e.m.db, e.path)) })
            end
        end
    end
    before = list
    for _, e in ipairs(list) do ns.DB:Set(e.m, e.path, copyOf(e.old)) end
end

local function showNow(quiet)
    local list = before
    before = nil
    for _, e in ipairs(list) do
        if quiet or e.m.db ~= e.db then U.SetPath(e.db, e.path, e.now) else ns.DB:Set(e.m, e.path, e.now) end
    end
end

function Config:ShowBefore(on)
    if on == (before ~= nil) or on and (InCombatLockdown() or not self:CanUndo()) then return end
    endHover()
    if on then showBefore() else showNow() end
    local page = self.current and self.pages[self.current]
    if page and page.Refresh then page:Refresh() end
    if on then self:SetStatus(L.BEFORE_SHOWN, "state.info", "preview") else self:UpdateFooter() end
end

-- a logout or reload must never save a value that is only being looked at
function Config:StopLooking()
    endHover()
    if before then showNow(true) end
end
ns.Events:On("PLAYER_LOGOUT", Config, function() Config:StopLooking() end)
ns.Events:On("PLAYER_REGEN_DISABLED", Config.undo, function() if before then Config:ShowBefore(false) end end)
-- the steps belong to the profile they were made in
function Config:ForgetUndo()
    wipe(self.undo)
    if self.UpdateUndo then self:UpdateUndo() end
end
ns.Events:Listen("PUI_PROFILE_CHANGED", Config.undo, function() Config:ForgetUndo() end)
