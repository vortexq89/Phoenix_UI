local _, ns = ...
local W, Skin, L = ns.Widgets, ns.Skin, ns.L

--[[ A list of spells or items shown as what it holds (docs/BUILD_LOOP.md, page checklist "Lists"): one tile per
    entry with the real icon, the name on hover, right-click to take it out, drag to reorder, and a "+" tile that
    opens a picker of the character's own spells (or the items in their bags) with a search box. The stored value
    stays the comma separated text the module already reads, so every typed form (names, item:ID, trinket1,
    conditions such as ?ID or :MAGE, pairs such as 11366=48108) is kept as typed and can still be edited as text
    in the picker.

    ns.Opt.SpellList{ key, label, desc, items = bool, rows = n, … } returns the schema row. single = true keeps one
    entry (a pick replaces it); store = "name" writes the spell's name instead of its ID; addSuffix is appended to
    a picked entry (":4" for spellID:ticks pairs). ]]
local TILE, GAP = 30, 4
local PICK_COLS, PICK_ROWS, PICK_TILE = 10, 4, 30
local UNKNOWN = 134400 -- the question mark icon (file id)

local function api(name, space)
    local t = space and _G[space]
    local fn = (type(t) == "table" and t[name]) or _G[name]
    return type(fn) == "function" and fn or nil
end

-- items = true: a list of item IDs, which older builds also accepted separated by spaces
local function split(list, items)
    local parts = {}
    for part in tostring(list or ""):gmatch(items and "[^,;%s]+" or "[^,;\n]+") do
        local p = part:gsub("^%s+", ""):gsub("%s+$", "")
        if p ~= "" then parts[#parts + 1] = p end
    end
    return parts
end
local function join(parts) return table.concat(parts, ", ") end

-- What an entry is: { kind = "spell" | "item" | "slot" | "name" | "other", id, name }.
local function describe(part, items)
    local lower = part:lower()
    local item = lower:match("^item:(%d+)")
    local slot = lower:match("^trinket([12])")
    local num = part:match("^(%d+)")
    if item then return { kind = "item", id = tonumber(item) } end
    if slot then return { kind = "slot", id = 12 + tonumber(slot) } end
    if lower:match("^macro:") then return { kind = "other", name = part } end
    if num then return { kind = items and "item" or "spell", id = tonumber(num) } end
    -- a name with a condition or count after it ("Pyroblast?12345", "Mind Flay:4"): the name alone is looked up
    local bare = part:gsub("%s*[%?!]%d+%s*$", ""):gsub("%s*[:=]%s*[%w]+%s*$", "")
    return { kind = "name", name = bare ~= "" and bare or part }
end
ns.Opt.SpellListDescribe = describe

local function look(d)
    local icon, name
    if d.kind == "spell" or d.kind == "name" then
        local tex, nm = api("GetSpellTexture", "C_Spell"), api("GetSpellName", "C_Spell")
        local what = d.id or d.name
        icon = tex and tex(what)
        name = nm and nm(what) or d.name
    elseif d.kind == "item" then
        local tex, nm = api("GetItemIconByID", "C_Item"), api("GetItemNameByID", "C_Item")
        icon = tex and tex(d.id)
        name = nm and nm(d.id)
    elseif d.kind == "slot" then
        icon = GetInventoryItemTexture("player", d.id)
        name = d.id == 13 and L.SPELLLIST_TRINKET1 or L.SPELLLIST_TRINKET2
    else
        name = d.name
    end
    return icon or UNKNOWN, name
end

ns.Opt.SpellListLook = function(part, items) return look(describe(part, items)) end
ns.Opt.SpellListSplit = split

-- The items in the bags that can be used, each once: { id, name, icon }.
local function bagItems()
    local out, seen = {}, {}
    local slots, info = api("GetContainerNumSlots", "C_Container"), api("GetContainerItemInfo", "C_Container")
    local spell = api("GetItemSpell", "C_Item")
    if not (slots and info) then return out end
    for bag = 0, 5 do
        for slot = 1, tonumber(slots(bag)) or 0 do
            local it = info(bag, slot)
            local id = type(it) == "table" and it.itemID
            if id and not seen[id] and (not spell or spell(id)) then
                seen[id] = true
                local nm = api("GetItemNameByID", "C_Item")
                out[#out + 1] = { id = id, name = nm and nm(id) or tostring(id), icon = it.iconFileID }
            end
        end
    end
    return out
end

local function tile(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = CreateFrame("Frame", nil, b)
    b.edge:SetAllPoints()
    Skin:Register(b.edge, function(e) Skin:Border(e, b.on and "accent.primary" or "border.subtle") end)
    return b
end

local function gameTip(owner, d, hint)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if d.kind == "spell" and d.id then GameTooltip:SetSpellByID(d.id)
    elseif d.kind == "item" and d.id then GameTooltip:SetHyperlink("item:" .. d.id)
    elseif d.kind == "slot" then GameTooltip:SetInventoryItem("player", d.id)
    else GameTooltip:SetText(d.name or "") end
    if hint then GameTooltip:AddLine(hint, 0.6, 0.6, 0.6, true) end
    GameTooltip:Show()
end

-- is the list entry d the picker cell (a spell or item with .id and .name)?
local function matches(d, cell)
    if d.kind == "slot" then return false end
    if d.id then return d.id == cell.id end
    return d.name and cell.name and d.name:lower() == cell.name:lower() or false
end

---------------------------------------------------------------- entry editor
--[[ Turn 50 (no more typing): what an entry carries besides its spell is set with controls, not codes. A list
    names it with item.extra; a left-click on a tile opens the editor for that entry:
      "talent"  ?ID / !ID   shown only with / without a talent: three chips and a picker of your talents
      "ticks"   :N          a channel's tick count: a slider
      "aura"    =ID         glow while an aura is on you: your current buffs to pick, or the aura's ID
      "rule"    :CLASS/ROLE who the reminder is for: chips for anyone, the three roles and every class
    The stored text is unchanged (the modules parse it as before); the editor only splits and joins it. ]]
local EXTRA = {
    talent = "^(.-)%s*([%?!]%d+)%s*$",
    ticks = "^(.-)%s*[:=]%s*(%d+)%s*$",
    aura = "^(.-)%s*=%s*(%d+)%s*$",
    rule = "^(.-)%s*:%s*(%a+)%s*$",
}
-- An entry as its base and its extra ("11366=48108" -> "11366", "48108"); no extra -> part, nil.
local function splitExtra(part, kind)
    local pat = EXTRA[kind]
    if not pat then return part, nil end
    local base, extra = part:match(pat)
    if base and base ~= "" and not base:lower():match("^item$") then return base, extra end
    return part, nil
end
local function joinExtra(base, kind, extra)
    if not extra or extra == "" then return base end
    if kind == "talent" then return base .. extra end
    if kind == "aura" then return base .. "=" .. extra end
    return base .. ":" .. extra
end
ns.Opt.SpellListSplitExtra, ns.Opt.SpellListJoinExtra = splitExtra, joinExtra

-- The short mark a tile wears for its extra (tick count, talent condition, aura set, class or role).
local function badgeOf(kind, extra)
    if not kind then return "" end
    if not extra then return kind == "aura" and "?" or "" end
    if kind == "talent" then return extra:sub(1, 1) == "?" and "+T" or "-T" end
    if kind == "rule" then return extra:sub(1, 3):upper() end
    if kind == "aura" then return "*" end
    return extra
end

-- Your talents (spells behind the nodes of the active loadout), each once; empty where the game has none.
function ns.Opt.TalentSpells()
    local out, seen = {}, {}
    local CT, T = C_ClassTalents, C_Traits
    if not (CT and T and CT.GetActiveConfigID and T.GetConfigInfo) then return out end
    local okC, config = pcall(CT.GetActiveConfigID)
    if not okC or not config then return out end
    local okI, info = pcall(T.GetConfigInfo, config)
    if not okI or type(info) ~= "table" then return out end
    local name, icon = api("GetSpellName", "C_Spell"), api("GetSpellTexture", "C_Spell")
    for _, tree in ipairs(info.treeIDs or {}) do
        local okN, nodes = pcall(T.GetTreeNodes, tree)
        for _, node in ipairs(okN and nodes or {}) do
            local okD, n = pcall(T.GetNodeInfo, config, node)
            for _, entryID in ipairs(okD and type(n) == "table" and n.entryIDs or {}) do
                local okE, e = pcall(T.GetEntryInfo, config, entryID)
                local def = okE and type(e) == "table" and e.definitionID
                local okF, d = false, nil
                if def then okF, d = pcall(T.GetDefinitionInfo, def) end
                local id = okF and type(d) == "table" and d.spellID
                if id and not seen[id] and name then
                    seen[id] = true
                    local nm = name(id)
                    if type(nm) == "string" then out[#out + 1] = { id = id, name = nm, icon = icon and icon(id) } end
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Your buffs right now (out of combat only: aura data can be secret in a fight).
function ns.Opt.PlayerBuffs()
    local out, seen = {}, {}
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get or InCombatLockdown() then return out end
    local secret = ns.Secret and ns.Secret.IsSecret or function() return false end
    for i = 1, 40 do
        local ok, a = pcall(get, "player", i, "HELPFUL")
        if not ok or type(a) ~= "table" then break end
        local id, nm = a.spellId, a.name
        if not secret(id) and not secret(nm) and type(id) == "number" and not seen[id] then
            seen[id] = true
            out[#out + 1] = { id = id, name = tostring(nm), icon = a.icon }
        end
    end
    return out
end

-- Your collected mounts, favourites first, as picker tiles (id is the mount's spell, so the tooltip shows it).
function ns.Opt.Mounts()
    local out = {}
    local J = C_MountJournal
    if not (J and J.GetMountIDs and J.GetMountInfoByID) then return out end
    local okL, ids = pcall(J.GetMountIDs)
    for _, mountID in ipairs(okL and ids or {}) do
        local ok, name, spellID, icon, _, _, _, fav, _, _, hide, collected = pcall(J.GetMountInfoByID, mountID)
        if ok and collected and not hide and type(name) == "string" then
            out[#out + 1] = { id = spellID, name = name, icon = icon, fav = fav and true or false }
        end
    end
    table.sort(out, function(a, b) if a.fav ~= b.fav then return a.fav end return a.name < b.name end)
    return out
end

local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK",
    "MONK", "DRUID", "DEMONHUNTER", "EVOKER" }
local ROLE_LABEL = { TANK = "DM_FILTER_TANK", HEALER = "DM_FILTER_HEALER", DAMAGER = "DM_FILTER_DAMAGER" }

-- The editor's controls for each extra kind. c = { e (the editor frame), y (next row, grows down), extra (the
-- entry's current extra), save(extra or nil), reopen() } plus the layout helpers grid, hint and chips.
local KINDS = {}
function KINDS.ticks(c)
    local e = c.e
    e.slider = e.slider or W:Slider(e, 1, 30, 1)
    e.slider:ClearAllPoints()
    e.slider:SetPoint("TOPLEFT", 12, c.y)
    e.slider:SetValue(tonumber(c.extra) or 3)
    e.slider.onChange = function(_, v) c.save(tostring(math.floor(v + 0.5)), true) end
    e.slider:Show()
    c.y = c.y - 36
    c.hint(L.SPELLLIST_TICKS_HINT)
end
function KINDS.talent(c)
    local op = c.extra and c.extra:sub(1, 1)
    local want = c.extra and tonumber(c.extra:sub(2))
    local mode = op or c.e.mode
    c.chips({ { value = "", label = L.SPELLLIST_ALWAYS }, { value = "?", label = L.SPELLLIST_WITH_TALENT },
        { value = "!", label = L.SPELLLIST_WITHOUT_TALENT } }, mode or "", function(v)
        c.e.mode = nil
        if v == "" then c.save(nil) elseif want then c.save(v .. want) else c.e.mode = v; c.reopen() end
    end)
    if not mode or mode == "" then return end
    local list = ns.Opt.TalentSpells()
    if #list == 0 then list = ns.Opt.SpellbookSpells() end
    c.hint(L.SPELLLIST_PICK_TALENT)
    c.grid(list, want, function(id) c.e.mode = nil; c.save(mode .. id) end)
end
function KINDS.aura(c)
    local e, want = c.e, tonumber(c.extra)
    c.hint(InCombatLockdown() and L.SPELLLIST_AURA_COMBAT or L.SPELLLIST_PICK_AURA)
    c.grid(ns.Opt.PlayerBuffs(), want, function(id) c.save(tostring(id)) end)
    e.idLabel = e.idLabel or W.Text(e, "small", "text.secondary")
    e.idLabel:ClearAllPoints(); e.idLabel:SetPoint("TOPLEFT", 12, c.y - 10)
    e.idLabel:SetText(L.SPELLLIST_AURA_ID)
    e.idLabel:Show()
    e.idBox = e.idBox or W:Input(e, 120)
    e.idBox:ClearAllPoints(); e.idBox:SetPoint("LEFT", e.idLabel, "RIGHT", 10, 0)
    e.idBox:SetValue(want and tostring(want) or "")
    e.idBox.onChange = function(_, v) local id = tonumber((tostring(v):match("%d+"))); c.save(id and tostring(id) or nil) end
    e.idBox:Show()
    c.y = c.y - 38
end
function KINDS.rule(c)
    local list = { { value = "", label = L.SPELLLIST_ANYONE } }
    for _, r in ipairs({ "TANK", "HEALER", "DAMAGER" }) do list[#list + 1] = { value = r, label = L[ROLE_LABEL[r]] } end
    for _, cl in ipairs(ns:ClassList(CLASS_ORDER)) do
        list[#list + 1] = { value = cl, label = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cl] or cl }
    end
    c.chips(list, c.extra and c.extra:upper() or "", function(v) c.save(v ~= "" and v or nil) end)
end
ns.Opt.SpellListKinds = KINDS

local EDIT_W, GRID_COLS, GRID_ROWS = 360, 10, 3
local function editorFrame(h)
    if h.editor then return h.editor end
    local e = CreateFrame("Frame", nil, h)
    e.icon = tile(e, 36)
    e.icon:SetPoint("TOPLEFT", 12, 0)
    e.name = W.Text(e, "heading", "text.primary")
    e.name:SetPoint("LEFT", e.icon, "RIGHT", 10, 0)
    e.name:SetPoint("RIGHT", e, "RIGHT", -12, 0)
    e.cells = {}
    for i = 1, GRID_COLS * GRID_ROWS do
        local b = tile(e, PICK_TILE)
        b:SetScript("OnEnter", function(self) gameTip(self, { kind = "spell", id = self.id }) end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        e.cells[i] = b
    end
    h.editor = e
    return e
end

-- The layout helpers a kind uses: a grid of spell tiles, a hint line and a chip row, each below the last.
local function helpers(c)
    local e = c.e
    function c.grid(list, picked, onPick)
        local n = 0
        for _, sp in ipairs(list) do
            if n >= #e.cells then break end
            n = n + 1
            local b = e.cells[n]
            b.id, b.on = sp.id, picked == sp.id
            b.icon:SetTexture(sp.icon or UNKNOWN)
            Skin:Border(b.edge, b.on and "accent.primary" or "border.subtle")
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 12 + ((n - 1) % GRID_COLS) * (PICK_TILE + GAP), c.y - math.floor((n - 1) / GRID_COLS) * (PICK_TILE + GAP))
            b:SetScript("OnClick", function(self) onPick(self.id) end)
            b:Show()
        end
        c.y = c.y - math.max(1, math.ceil(n / GRID_COLS)) * (PICK_TILE + GAP)
    end
    function c.hint(textValue)
        e.hint = e.hint or W.Text(e, "small", "text.muted")
        e.hint:ClearAllPoints()
        e.hint:SetPoint("TOPLEFT", 12, c.y)
        e.hint:SetWidth(EDIT_W - 24)
        e.hint:SetText(textValue)
        e.hint:Show()
        c.y = c.y - 18
    end
    function c.chips(list, picked, onPick)
        e.chips = e.chips or W:Chips(e, {}, false)
        e.chips:ClearAllPoints()
        e.chips:SetPoint("TOPLEFT", 12, c.y)
        e.chips:SetWidth(EDIT_W - 24)
        e.chips:SetItems(list)
        e.chips:SetValue(picked)
        e.chips.onChange = function(_, v) onPick(v) end
        e.chips:Show()
        c.y = c.y - e.chips:GetHeight() - 10
    end
end

-- The editor for tile t of h's list (item.extra names what it edits); value() reads the list, store() saves it.
local function openEditor(h, t, item, value, store)
    local kind = item.extra
    local parts = split(value(), item.items)
    local part = parts[t.index]
    if not (part and KINDS[kind]) then return end
    local e = editorFrame(h)
    local base, extra = splitExtra(part, kind)
    local icon, nm = look(describe(base, item.items))
    e.icon.icon:SetTexture(icon)
    e.name:SetText(nm or base)
    for _, k in ipairs({ "chips", "slider", "idBox", "idLabel", "hint" }) do if e[k] then e[k]:Hide() end end
    for _, b in ipairs(e.cells) do b:Hide() end
    local c = { e = e, y = -46, extra = extra }
    -- quiet = true while a slider is dragged (the editor stays as it is); otherwise it redraws with the new value
    function c.save(newExtra, quiet)
        local now = split(value(), item.items)
        if not now[t.index] then return end
        now[t.index] = joinExtra((splitExtra(now[t.index], kind)), kind, newExtra)
        store(now)
        if not quiet then c.reopen() end
    end
    function c.reopen() W.HidePopover(); openEditor(h, t, item, value, store) end
    helpers(c)
    KINDS[kind](c)
    e.height = -c.y + 8
    e.kind, e.extra = kind, extra
    W:Popover(t, L[item.label] or item.label, e, EDIT_W, e.height)
end

local function build(row, m, page, item)
    local h = CreateFrame("Frame", nil, row)
    h:SetHeight((item.rows or 2) * (TILE + GAP))
    h.tiles = {}
    local function value() return tostring(ns.Config.GetRowValue(page, m, item) or "") end
    local function store(parts)
        ns.Config.SetRowValue(page, m, item, join(parts))
        h:SetValue()
        if h.picker and h.picker:IsVisible() then h.picker:Refresh() end
    end
    h.Store = store -- the entry editor and the smoke test save through the same path

    h.empty = W.Text(h, "desc", "text.muted")
    h.empty:SetPoint("LEFT", TILE + 10, 0)
    h.empty:SetText(L.SPELLLIST_EMPTY)

    h.add = tile(h, TILE)
    h.add.plus = W.Text(h.add, "title", "accent.text", "CENTER")
    h.add.plus:SetPoint("CENTER", 0, 1)
    h.add.plus:SetText("+")
    h.add:SetScript("OnEnter", function(self)
        W.ShowTooltip(self, L.SPELLLIST_ADD, item.items and L.SPELLLIST_ADD_ITEMS or L.SPELLLIST_ADD_DESC)
    end)
    h.add:SetScript("OnLeave", W.HideTooltip)

    -- drag a tile onto another to move it there
    local function indexAtCursor()
        local x, y = GetCursorPosition()
        local s = h:GetEffectiveScale()
        x, y = x / s, y / s
        for i, t in ipairs(h.tiles) do
            if t:IsShown() and t:GetLeft() and x >= t:GetLeft() - GAP / 2 and x <= t:GetRight() + GAP / 2
                and y >= t:GetBottom() - GAP / 2 and y <= t:GetTop() + GAP / 2 then return i end
        end
    end
    local function entry(i)
        local t = h.tiles[i]
        if t then return t end
        t = tile(h, TILE)
        t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        t:RegisterForDrag("LeftButton")
        t:SetScript("OnEnter", function(self)
            gameTip(self, self.d, item.extra and L["SPELLLIST_TIP_" .. item.extra:upper()] or L.SPELLLIST_TIP)
        end)
        t:SetScript("OnLeave", function() GameTooltip:Hide() end)
        t.badge = W.Text(t, "small", "accent.text", "RIGHT")
        t.badge:SetPoint("BOTTOMRIGHT", -1, 1)
        t:SetScript("OnClick", function(self, button)
            if button ~= "RightButton" then
                if item.extra then GameTooltip:Hide(); openEditor(h, self, item, value, store) end
                return
            end
            local parts = split(value(), item.items)
            table.remove(parts, self.index)
            GameTooltip:Hide()
            store(parts)
        end)
        t:SetScript("OnDragStart", function(self) self:SetAlpha(0.5); self.dragging = true end)
        t:SetScript("OnDragStop", function(self)
            self:SetAlpha(1)
            if not self.dragging then return end
            self.dragging = nil
            local to = indexAtCursor()
            if not to or to == self.index then return end
            local parts = split(value(), item.items)
            local moved = table.remove(parts, self.index)
            if moved then table.insert(parts, math.min(to, #parts + 1), moved); store(parts) end
        end)
        h.tiles[i] = t
        return t
    end

    function h:SetValue()
        local parts = split(value(), item.items)
        local w = self:GetWidth()
        local cols = math.max(4, math.floor(((w and w > 0) and w or 560) / (TILE + GAP)))
        local room = cols * (item.rows or 2) - 1
        local shown = math.min(#parts, room)
        for i = 1, shown do
            local t = entry(i)
            local base, extra = splitExtra(parts[i], item.extra)
            t.index, t.d = i, describe(base, item.items)
            t.badge:SetText(badgeOf(item.extra, extra))
            t.icon:SetTexture((look(t.d)))
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", ((i - 1) % cols) * (TILE + GAP), -math.floor((i - 1) / cols) * (TILE + GAP))
            t:Show()
        end
        for i = shown + 1, #self.tiles do self.tiles[i]:Hide() end
        self.add:ClearAllPoints()
        self.add:SetPoint("TOPLEFT", (shown % cols) * (TILE + GAP), -math.floor(shown / cols) * (TILE + GAP))
        self.empty:SetShown(#parts == 0)
        self.count = #parts
    end

    -- the picker: search, the character's spells (or bag items) as tiles, and the list as text
    local function picker()
        local p = h.picker
        if p then return p end
        p = CreateFrame("Frame", nil, h)
        p.search = W:Input(p, 220, item.items and L.SPELLLIST_SEARCH_ITEMS or L.TRACKER_PICK_SEARCH)
        p.search:SetPoint("TOPLEFT", 12, 0)
        p.cells = {}
        for i = 1, PICK_COLS * PICK_ROWS do
            local b = tile(p, PICK_TILE)
            b:SetPoint("TOPLEFT", 12 + ((i - 1) % PICK_COLS) * (PICK_TILE + GAP), -34 - math.floor((i - 1) / PICK_COLS) * (PICK_TILE + GAP))
            b:SetScript("OnEnter", function(self) gameTip(self, { kind = item.items and "item" or "spell", id = self.id }) end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            b:SetScript("OnClick", function(self)
                local parts, found = split(value(), item.items), false
                for k = #parts, 1, -1 do
                    if matches(describe(parts[k], item.items), self) then table.remove(parts, k); found = true end
                end
                if item.single then parts = {} end
                if not found then
                    parts[#parts + 1] = (item.store == "name" and self.name or tostring(self.id)) .. (item.addSuffix or "")
                end
                store(parts)
            end)
            p.cells[i] = b
        end
        p.textLabel = W.Text(p, "small", "text.muted")
        p.textLabel:SetPoint("TOPLEFT", 12, -38 - PICK_ROWS * (PICK_TILE + GAP))
        p.textLabel:SetText(L.SPELLLIST_TEXT)
        p.text = W:Input(p, PICK_COLS * (PICK_TILE + GAP) - GAP)
        p.text:SetPoint("TOPLEFT", p.textLabel, "BOTTOMLEFT", 0, -4)
        p.text.onChange = function(_, v) store(split(v, item.items)) end
        function p:Refresh()
            local have = {}
            for _, part in ipairs(split(value(), item.items)) do
                local d = describe(part, item.items)
                if d.id and d.kind ~= "slot" then have[d.id] = true end
                if d.kind == "name" then have[d.name:lower()] = true end
            end
            local q = (self.search:GetText() or ""):lower()
            local n = 0
            local source = item.source and item.source() or item.items and bagItems() or ns.Opt.SpellbookSpells()
            for _, s in ipairs(source) do
                if n >= #self.cells then break end
                if q == "" or tostring(s.name):lower():find(q, 1, true) then
                    n = n + 1
                    local b = self.cells[n]
                    b.id, b.name = s.id, tostring(s.name)
                    b.on = have[s.id] or have[b.name:lower()] or false
                    b.icon:SetTexture(s.icon)
                    Skin:Border(b.edge, b.on and "accent.primary" or "border.subtle")
                    b:Show()
                end
            end
            for i = n + 1, #self.cells do self.cells[i]:Hide() end
            if not self.text:HasFocus() then self.text:SetValue(value()) end
        end
        p.search.onTextChanged = function() p:Refresh() end
        p.height = 38 + PICK_ROWS * (PICK_TILE + GAP) + 16 + 30 + 8
        h.picker = p
        return p
    end
    h.add:SetScript("OnClick", function(self)
        local p = picker()
        W:Popover(self, L[item.label] or L.SPELLLIST_ADD, p, PICK_COLS * (PICK_TILE + GAP) - GAP + 24, p.height)
        if p:IsVisible() then p:Refresh() end
    end)

    function h:SetEnabledState(on)
        self:SetAlpha(on and 1 or 0.4)
        self.add:EnableMouse(on)
        for _, t in ipairs(self.tiles) do t:EnableMouse(on) end
    end
    h:SetScript("OnSizeChanged", function(self) self:SetValue() end)
    h:SetValue()
    return h
end

function ns.Opt.SpellList(item)
    item.type, item.fullWidth, item.resettable = "custom", true, true
    item.height = (item.rows or 2) * (TILE + GAP) + 6
    item.build = function(row, m, page) return build(row, m, page, item) end
    return item
end
