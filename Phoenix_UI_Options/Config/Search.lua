local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local Config = ns.Config

--[[ Global search across every page's option schema: modules and built-in pages, with their sidebar group
    and tab in the path, so "unit frames portrait" or "tools profiles" both land. Results overlay the content
    area; clicking a result opens the page (expanding its sidebar group), switches to the row's tab, scrolls it
    into view and flashes it. ]]
local MAX_RESULTS, RESULT_H = 40, 44
local TEXT_LEFT, TEXT_RIGHT, TEXT_EDGE = 54, 208, 6 -- a row's two lines: after its tile, up to its value, from its upper and lower edge
local index

--[[ Words people type for what the options call something else. A query word matches a row when the word or
    any of its synonyms is in the row's text, so "hp", "cd" or "colour" land where they should. Kept in
    English on purpose: these are the abbreviations players use in every client language. ]]
local SYNONYMS = {
    hp = { "health" }, health = { "hp" }, mana = { "power" }, power = { "mana", "energy", "rage" },
    cd = { "cooldown" }, cds = { "cooldown" }, cooldown = { "cd" },
    colour = { "color" }, color = { "colour" }, grey = { "gray" }, gray = { "grey" },
    bg = { "background", "backdrop" }, background = { "backdrop" }, backdrop = { "background" },
    opacity = { "alpha", "transparency" }, alpha = { "opacity" }, transparency = { "opacity", "alpha" },
    scale = { "size" },
    keybind = { "hotkey", "binding" }, hotkey = { "keybind", "binding" }, bind = { "hotkey", "keybind" },
    np = { "nameplate" }, plates = { "nameplate" }, uf = { "unit frame" }, ab = { "action bar" },
    raid = { "group" }, party = { "group" }, mplus = { "mythic" }, ["m+"] = { "mythic" }, key = { "keystone" },
    dbm = { "encounter", "boss" }, bigwigs = { "encounter", "boss" }, timers = { "timer", "bar" },
    edge = { "border" }, typeface = { "font" }, ilvl = { "item level" },
    fps = { "frame rate" }, ping = { "latency" },
}

local function matches(haystack, word)
    if haystack:find(word, 1, true) then return true end
    for _, alt in ipairs(SYNONYMS[word] or {}) do
        if haystack:find(alt, 1, true) then return true end
    end
    return false
end

-- Every page (module or built-in) with its schema: modules first in sidebar order, then built-in pages.
local function sources()
    local out = {}
    for _, g in ipairs(Config:Groups()) do
        for _, sec in ipairs(g.sections) do
            local heading = sec.heading and L[sec.heading] or ""
            for _, key in ipairs(sec.entries) do
                local m = ns.modules[key]
                if m then
                    out[#out + 1] = { key = key, object = m, schema = ns.options[key] or {}, group = g, heading = heading }
                else
                    local info = Config.pageInfo[key]
                    if info then
                        out[#out + 1] = { key = key, object = info.object or info, schema = Config:SchemaOf(key) or {},
                            group = g, heading = heading }
                    end
                end
            end
        end
    end
    return out
end

-- Rebuilt on the first query after the window opens, so pages and modules added later are found too.
local function buildIndex()
    index = {}
    for _, src in ipairs(sources()) do
        local m = src.object
        local mLabel = L[m.label] or m.label
        local gLabel = (L[src.group.label] or "") .. " " .. src.heading
        local rail = L[src.group.label] or ""
        local root = (src.group.entries[2] and rail ~= mLabel) and (rail .. "  ›  " .. mLabel) or mLabel
        local mDesc = m.desc and L[m.desc] or ""
        index[#index + 1] = { key = src.key, icon = m.icon, label = mLabel, path = root,
            haystack = (mLabel .. " " .. mDesc .. " " .. gLabel):lower() }
        local section = mLabel
        local tab
        local function add(item, where)
            local label = L[item.label] or item.label
            local hay = table.concat({ label, item.desc and L[item.desc] or "", item.keywords or "", where, mLabel, gLabel }, " ")
            index[#index + 1] = {
                key = src.key, icon = m.icon, item = item, label = label, path = root .. "  ›  " .. where,
                haystack = hay:lower(),
            }
        end
        for _, item in ipairs(src.schema) do
            if item.type == "tab" then
                tab = L[item.label] or item.label
                section = tab
            elseif item.type == "header" then
                section = tab and (tab .. "  ›  " .. (L[item.label] or item.label)) or (L[item.label] or item.label)
            elseif item.label and item.type ~= "scope" and item.type ~= "preview" and item.type ~= "group" then
                add(item, section)
                -- sub-options behind a cog are found too; the result flashes their row
                for _, sub in ipairs(item.cog or {}) do
                    if sub.label then add(sub, section .. "  ›  " .. (L[item.label] or item.label)) end
                end
            end
        end
    end
end

function Config:InvalidateSearch() index = nil end

-- Settings the search reaches (rows, not pages), for the placeholder: "Search 455 settings…".
function Config:SearchCount()
    if not index then buildIndex() end
    local n = 0
    for _, e in ipairs(index) do if e.item then n = n + 1 end end
    return n
end

function Config:UpdateSearchHint()
    local box = self.frame and self.frame.header.search
    if box and box.placeholder then box.placeholder:SetText(L.SEARCH_PLACEHOLDER_N:format(self:SearchCount())) end
end

local function resultRow(parent, i)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(RESULT_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * RESULT_H)
    r:SetPoint("TOPRIGHT", 0, -(i - 1) * RESULT_H)
    r.bg = W.Texture(r, "BACKGROUND")
    r.bg:SetAllPoints()
    r.tile = CreateFrame("Frame", nil, r)
    r.tile:SetSize(28, 28)
    r.tile:SetPoint("LEFT", 14, 0)
    r.iconBg = W.Texture(r.tile, "BACKGROUND", 0)
    ns.Skin:RoundFill(r.tile, r.iconBg, W.Metrics.radius.control)
    r.icon = W.Icon(r.tile, "search", 14)
    r.icon:SetPoint("CENTER")
    -- two lines beside the tile, the name over where it is: each from the row's own edges, so neither leans on the other's height
    r.label = W.Text(r, "body", "text.primary")
    r.label:SetPoint("TOPLEFT", TEXT_LEFT, -TEXT_EDGE)
    r.label:SetWordWrap(false)
    r.path = W.Text(r, "small", "text.muted")
    r.path:SetPoint("BOTTOMLEFT", TEXT_LEFT, TEXT_EDGE)
    r.path:SetPoint("BOTTOMRIGHT", -TEXT_RIGHT, TEXT_EDGE)
    r.path:SetWordWrap(false)
    r.go = W.Icon(r, "chevron-right", 12)
    r.go:SetPoint("RIGHT", -16, 0)
    -- what the setting is now ("On", "Off", "Large", "80%") and a mark when it needs a reload
    r.value = W.Text(r, "body", "text.secondary", "RIGHT")
    r.value:SetPoint("RIGHT", r.go, "LEFT", -12, 0)
    r.value:SetWidth(160)
    r.reload = W:Badge(r, L.RELOAD_NEEDED, "accent.primary", "reload")
    r.reload:SetPoint("RIGHT", r.value, "LEFT", -8, 0)
    local function paint(self)
        W.Color(self.bg, "bg.hover", (self.hover or self.selected) and 0.7 or 0)
        W.TileColor(self.iconBg, self.icon, "accent.soft")
        W.Color(self.icon, "accent.primary")
        W.Color(self.go, self.hover and "accent.primary" or "text.muted")
        Skin:Text(self.label, "body", "text.primary")
        Skin:Text(self.path, "small", "text.muted")
    end
    r.Paint = paint
    Skin:Register(r, paint)
    r:SetScript("OnEnter", function(self) self.hover = true; paint(self) end)
    r:SetScript("OnLeave", function(self) self.hover = false; paint(self) end)
    r:SetScript("OnClick", function(self) Config:OpenResult(self.entry) end)
    return r
end

-- The current value of a search result's setting, as short text with its colour token; nil when it has none to
-- show (pages, buttons, lists, settings kept per element such as one per unit frame).
local OFF_TYPES = { header = true, tab = true, button = true, description = true, custom = true, scope = true }
local function formatValue(item, v, m)
    if item.type == "toggle" then
        if v then return L.ON, "state.success" end
        return L.OFF, "text.muted"
    elseif item.type == "select" then
        local list = type(item.values) == "function" and item.values(m) or item.values
        for _, o in ipairs(type(list) == "table" and list or {}) do
            if type(o) == "table" and o.value == v then return L[o.label] or tostring(o.label), "text.secondary" end
        end
    elseif item.type == "range" and type(v) == "number" then
        if item.percent then return ("%d%%"):format(math.floor(v * 100 + 0.5)), "text.secondary" end
        return (v == math.floor(v)) and tostring(v) or ("%.2f"):format(v), "text.secondary"
    elseif item.type == "key" and type(v) == "string" then
        return W.KeyText(v), "text.secondary"
    elseif item.type == "input" and type(v) == "string" and v ~= "" and #v <= 24 then
        return v, "text.secondary"
    end
    return nil
end
function Config.ResultValue(e)
    local item = e and e.item
    local m = e and ns.modules[e.key]
    if not (item and m and m.db) or OFF_TYPES[item.type] then return nil end
    local v
    if item.get then
        local ok, got = pcall(item.get, m)
        if not ok then return nil end
        v = got
    elseif type(item.key) == "string" and not item.key:find("@", 1, true) then
        v = ns.Util.GetPath(m.db, item.key)
    else
        return nil
    end
    return formatValue(item, v, m)
end

function Config:OpenResult(e)
    if not e then return end
    self.frame.header.search:SetValue("")
    self:Search("")
    local page = self:Show(e.key)
    if e.item and page.Focus then C_Timer.After(0.05, function() page:Focus(e.item) end) end
end

-- The words typed, shown in the accent colour inside a result's label (plain, case-blind match).
local function highlight(label, words)
    local lower, marks = label:lower(), {}
    for _, w in ipairs(words) do
        local from = 1
        while true do
            local a, b = lower:find(w, from, true)
            if not a then break end
            marks[#marks + 1] = { a, b }
            from = b + 1
        end
    end
    if #marks == 0 then return label end
    table.sort(marks, function(x, y) return x[1] < y[1] end)
    local r, g, b = ns.Theme:Color("accent.text")
    local open = ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255)
    local out, at = {}, 1
    for _, m in ipairs(marks) do
        if m[1] >= at then
            out[#out + 1] = label:sub(at, m[1] - 1) .. open .. label:sub(m[1], m[2]) .. "|r"
            at = m[2] + 1
        end
    end
    out[#out + 1] = label:sub(at)
    return table.concat(out)
end
Config.SearchHighlight = highlight

-- Arrow keys move through the results, Enter opens the picked one (the first when none was picked).
function Config:SearchMove(step)
    local f = self.results
    if not (f and f:IsShown()) or (f.count or 0) == 0 then return end
    f.sel = math.max(1, math.min(f.count, (f.sel or 0) + step))
    for i = 1, f.count do
        local row = f.rows[i]
        row.selected = i == f.sel
        row:Paint()
    end
    -- keep the picked row in view
    local top, h = (f.sel - 1) * RESULT_H, f.scroll:GetHeight() or 0
    local at = f.scroll:GetVerticalScroll()
    if top < at then f.scroll:SetVerticalScroll(top)
    elseif h > 0 and top + RESULT_H > at + h then f.scroll:SetVerticalScroll(top + RESULT_H - h) end
    f.scroll:UpdateBar()
end
function Config:SearchEnter()
    local f = self.results
    if not (f and f:IsShown()) or (f.count or 0) == 0 then return false end
    self:OpenResult(f.rows[f.sel or 1].entry)
    return true
end

-- The results stand in for the open page, which is out of sight for as long: its title, its tabs and its sample lie above
-- anything that is put over the page.
local function swap(on)
    local page = Config.pages and Config.pages[Config.current]
    if page then page:SetShown(not on) end
end

local function getResults()
    if Config.results then return Config.results end
    local f = CreateFrame("Frame", nil, Config.frame.content)
    f:SetAllPoints()
    f:SetFrameLevel(Config.frame.content:GetFrameLevel() + 20)
    f:EnableMouse(true)
    Skin:Register(f, function(self) Skin:Panel(self, "base", { border = false }) end)
    f.title = W.Text(f, "heading", "text.muted")
    f.title:SetPoint("TOPLEFT", 24, -20)
    f.scroll = W:Scroll(f)
    f.scroll:SetPoint("TOPLEFT", 16, -44)
    f.scroll:SetPoint("BOTTOMRIGHT", -16, 12)
    f.rows = {}
    f.empty = W.Text(f, "desc", "text.muted", "CENTER")
    f.empty:SetPoint("CENTER")
    Config.results = f
    return f
end

function Config:Search(query)
    query = strtrim(query or ""):lower()
    if #query < 2 then
        if self.results and self.results:IsShown() then
            self.results:Hide()
            swap(false)
        end
        return
    end
    if not index then buildIndex() end
    local words = {}
    for w in query:gmatch("%S+") do words[#words + 1] = w end
    local f = getResults()
    local n = 0
    -- Pages first, then settings rows, so a group name still lists its pages when its rows alone fill the cap.
    local ordered = {}
    for _, e in ipairs(index) do if not e.item then ordered[#ordered + 1] = e end end
    for _, e in ipairs(index) do if e.item then ordered[#ordered + 1] = e end end
    for _, e in ipairs(ordered) do
        if n >= MAX_RESULTS then break end
        local hit = true
        for _, w in ipairs(words) do
            if not matches(e.haystack, w) then hit = false; break end
        end
        if hit then
            n = n + 1
            local row = f.rows[n] or resultRow(f.scroll.child, n)
            f.rows[n] = row
            row.entry = e
            ns.Icons:Apply(row.icon, e.icon or "search", 14)
            row.label:SetText(highlight(e.label, words))
            row.path:SetText(e.path)
            row.selected = false
            row:Paint()
            local text, token = Config.ResultValue(e)
            row.value:SetText(text or "")
            if text then Skin:Text(row.value, "body", token) end
            row.valueText = text
            local reload = e.item ~= nil and e.item.reload == true
            row.reload:SetShown(reload)
            row.label:SetPoint("TOPRIGHT", -TEXT_RIGHT - (reload and row.reload:GetWidth() + 8 or 0), -TEXT_EDGE)
            row:Show()
        end
    end
    f.count, f.sel = n, nil
    for i = n + 1, #f.rows do f.rows[i]:Hide() end
    f.title:SetText(n == 1 and L.SEARCH_RESULT or L.SEARCH_RESULTS:format(n))
    Skin:Text(f.title, "heading", "text.muted")
    f.empty:SetText(n == 0 and L.SEARCH_NONE:format(query) or "")
    f.scroll.child:SetHeight(n * RESULT_H)
    f.scroll:SetVerticalScroll(0)
    f.scroll:UpdateBar()
    f:Show()
    swap(true)
end
