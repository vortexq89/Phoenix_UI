local _, ns = ...
local L, Marks = ns.L, ns.Marks
local M = ns:GetModule("Bags")

--[[ What goes where in the Phoenix bag and bank windows: lists and numbers, no frames.
    A slot is a record { id = "bag:slot", bag, slot, order, info, quest, s, cat, quality, level, name }, a section is
    { key, label, slots, count, folded }, and a plan is where the sections stand: bands from top to bottom, each with one or more
    blocks side by side, each block with its cells (the slot drawn there, or false) and what lay in them. Only the display: an item
    stays in its slot. ]]

---------------------------------------------------------------- categories
local BUILT_IN = { "new", "equipment", "consumables", "reagents", "quest", "junk", "other" }
M.CATEGORIES = BUILT_IN
local LABEL = { new = L.BAGS_CAT_NEW, equipment = L.BAGS_CAT_EQUIPMENT, consumables = L.BAGS_CAT_CONSUMABLES,
    reagents = L.BAGS_CAT_REAGENTS, quest = L.BAGS_CAT_QUEST, junk = L.BAGS_CAT_JUNK, other = L.BAGS_CAT_OTHER,
    all = L.BAGS_CAT_ALL, free = L.BAGS_CAT_FREE, reagentBag = L.BAGS_SECTION_REAGENTS }
local KNOWN = {}
for _, key in ipairs(BUILT_IN) do KNOWN[key] = true end

-- The player's own categories, for the whole account: { { key = "own1", name = "Flasks" }, ... }
function M:OwnCategory(key)
    for i, c in ipairs(self.global.own) do if c.key == key then return c, i end end
end
function M:IsCategory(key) return KNOWN[key] or self:OwnCategory(key) ~= nil end
function M:CategoryLabel(key)
    local c = self:OwnCategory(key)
    return c and c.name or LABEL[key]
end

local function keysIn(list) return tostring(list or ""):gmatch("[^,%s]+") end
local function listed(list, key)
    for k in keysIn(list) do if k == key then return true end end
    return false
end
-- the comma list with the key in it, or without
local function with(list, key, on)
    local out = {}
    for k in keysIn(list) do if k ~= key then out[#out + 1] = k end end
    if on then out[#out + 1] = key end
    return table.concat(out, ",")
end

-- The saved order with unknown names dropped and missing ones added (your own come right after "New").
function M:CategoryOrder(list)
    local out, seen = {}, {}
    local function add(key, at)
        if seen[key] then return end
        seen[key] = true
        table.insert(out, at or #out + 1, key)
    end
    for key in keysIn(list or self.db.categories) do if self:IsCategory(key) then add(key) end end
    for _, key in ipairs(BUILT_IN) do add(key) end
    for _, c in ipairs(self.global.own) do
        local at = 1
        for i, key in ipairs(out) do if key == "new" then at = i + 1 end end
        add(c.key, at)
    end
    return out
end

function M:CategoryHidden(key) return key ~= "other" and listed(self.db.hiddenCats, key) end
function M:HideCategory(key, on) ns.DB:Set(self, "hiddenCats", with(self.db.hiddenCats, key, on)) end
function M:IsFolded(key) return listed(self.db.folded, key) end
function M:Fold(key, on) ns.DB:Set(self, "folded", with(self.db.folded, key, on)) end

function M:MoveCategory(key, by)
    local order = self:CategoryOrder()
    for i, k in ipairs(order) do
        local to = i + by
        if k == key and order[to] then
            order[i], order[to] = order[to], key
            ns.DB:Set(self, "categories", table.concat(order, ","))
            return true
        end
    end
    return false
end

local NAME_MAX = 24
local function clip(name) return strtrim((ns.Util.FirstLetters(strtrim((tostring(name or ""):gsub("|", ""))), NAME_MAX))) end

-- A new category of the player's own; nil without a name.
function M:AddCategory(name)
    name = clip(name)
    if name == "" then return nil end
    local g = self.global
    g.ownCount = (g.ownCount or 0) + 1
    local key = "own" .. g.ownCount
    g.own[#g.own + 1] = { key = key, name = name }
    ns.DB:Set(self, "categories", table.concat(self:CategoryOrder(), ","))
    return key
end
function M:RenameCategory(key, name)
    local c = self:OwnCategory(key)
    name = clip(name)
    if not c or name == "" then return false end
    c.name = name
    ns.DB:Set(self, "categories", self.db.categories) -- (whoever shows the names hears of it)
    return true
end
-- Its items go back to where they belong by themselves.
function M:DeleteCategory(key)
    local _, i = self:OwnCategory(key)
    if not i then return false end
    table.remove(self.global.own, i)
    for id, at in pairs(self.global.place) do if at == key then self.global.place[id] = nil end end
    ns.DB:Set(self, "categories", with(self.db.categories, key, false))
    return true
end

---------------------------------------------------------------- an item's category
local REAGENTS = { [Enum.ItemClass.Tradegoods] = true, [Enum.ItemClass.Reagent] = true }

-- by what it is, wherever it lies; bag: its bag, when that tells something (the reagent bag)
local function natural(itemID, bag)
    if Marks.IsGear(itemID) then return "equipment" end
    local classID = select(6, C_Item.GetItemInfoInstant(itemID))
    if classID == Enum.ItemClass.Consumable then return "consumables" end
    if classID == Enum.ItemClass.Questitem then return "quest" end
    if REAGENTS[classID] or bag and bag > NUM_BAG_SLOTS and bag <= NUM_TOTAL_EQUIPPED_BAG_SLOTS then return "reagents" end
    return "other"
end

-- info: C_Container.GetContainerItemInfo, quest: its quest info, s: M.SlotInfo. A hidden category's items are in "other".
function M:Categorize(bag, info, quest, s)
    if not info then return "free" end
    if s.new and not self:CategoryHidden("new") then return "new" end
    local key = s.junk and "junk" or self.global.place[info.itemID]
    if key and not self:IsCategory(key) then key = nil end
    if not key and quest and (quest.isQuestItem or quest.questID) then key = "quest" end
    key = key or natural(info.itemID, bag)
    return self:CategoryHidden(key) and "other" or key
end

-- The player drops an item on a heading: from now on it lives there. On its own heading it goes back to normal; on Junk it is sold
-- with the grey items (gear cannot be), and a grey item taken out of Junk is kept. false and a text key when it cannot be.
function M:Place(itemID, key)
    if type(itemID) ~= "number" or key == "new" or not self:IsCategory(key) then return false end
    local grey = C_Item.GetItemQualityByID(itemID) == Enum.ItemQuality.Poor
    if key == "junk" then
        if not Marks:Set(itemID, not grey and "junk" or nil) then return false, "BAGS_PLACE_GEAR" end
    elseif grey then
        Marks:Set(itemID, "keep")
    elseif Marks:Get(itemID) == "junk" then
        Marks:Set(itemID, nil)
    end
    self.global.place[itemID] = key ~= "junk" and key ~= natural(itemID) and key or nil
    self:Refresh()
    return true
end

---------------------------------------------------------------- slots and sections
local function bagList()
    local out = {}
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do out[#out + 1] = bag end
    return out
end
M.BagList = bagList

function M:ReadSlots(bags)
    local slots, order = {}, 0
    for _, bag in ipairs(bags or bagList()) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            order = order + 1
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
            local s = info and M.SlotInfo(loc) or {}
            local quest = info and C_Container.GetContainerItemQuestInfo(bag, slot)
            local level = info and C_Item.DoesItemExist(loc) and C_Item.GetCurrentItemLevel(loc) or 0
            slots[#slots + 1] = { id = bag .. ":" .. slot, bag = bag, slot = slot, order = order, info = info, quest = quest, s = s,
                cat = self:Categorize(bag, info, quest, s), quality = info and info.quality or -1,
                level = level or 0, name = info and info.itemName or "" }
        end
    end
    return slots
end

-- Order inside a section.
local SORTS = {
    bag = function(a, b) return a.order < b.order end,
    quality = function(a, b)
        if a.quality ~= b.quality then return a.quality > b.quality end
        if a.level ~= b.level then return a.level > b.level end
        return a.order < b.order
    end,
    ilvl = function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.order < b.order
    end,
    name = function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.order < b.order
    end,
}
M.SORTS = SORTS

-- By category, in the player's order; the free slots come last, as one tile with their number or (emptySlots) all of them.
function M:ByCategory(slots)
    local db, out, by, free = self.db, {}, {}, {}
    for _, rec in ipairs(slots) do
        local list = free
        if rec.cat ~= "free" then list = by[rec.cat] or {}; by[rec.cat] = list end
        list[#list + 1] = rec
    end
    for _, key in ipairs(self:CategoryOrder()) do
        if by[key] then
            table.sort(by[key], SORTS[db.catSort] or SORTS.bag)
            out[#out + 1] = { key = key, label = self:CategoryLabel(key), slots = by[key], count = #by[key], folded = self:IsFolded(key) }
        end
    end
    if #free > 0 then
        local count = #free
        if not db.emptySlots then free = { free[1] }; free[1].stands = count end
        out[#out + 1] = { key = "free", label = LABEL.free, slots = free, count = count }
    end
    return out
end

-- The views of the Phoenix window: "combined" (slot by slot), "categories", and "list" (the same categories, an item to a line).
function M:IsList() return self.db.view == "list" end
function M:InCategories() return self.db.view == "categories" or self:IsList() end

-- The sections of the current view, in the order they are drawn.
function M:Sections(slots)
    if self:InCategories() then return self:ByCategory(slots) end
    local main, reagent = {}, {}
    for _, rec in ipairs(slots) do
        if self.db.reagents and rec.bag > NUM_BAG_SLOTS then reagent[#reagent + 1] = rec else main[#main + 1] = rec end
    end
    local out = { { key = "bags", slots = main, count = #main } }
    if #reagent > 0 then out[2] = { key = "reagentBag", label = LABEL.reagentBag, slots = reagent, count = #reagent } end
    return out
end

---------------------------------------------------------------- the plan
-- m: { cols, wide and step (a cell with the gap beside it and under it), gap (the one beside it), between (two sections on one line),
--      head (a heading), after (under a band), label (section -> width of its heading),
--      rows (sections side by side are at most this tall; 0: one under the other) }
local function span(cols, m) return cols * m.wide - m.gap end
local function blockWidth(cols, min, m) return math.max(cols > 0 and span(cols, m) or 0, min) end
-- how many cells wide a block is over so many rows: no narrower than its heading has room for
local function blockCols(b, rows, m)
    return math.min(b.n, m.cols, math.max(math.ceil(b.n / rows), math.floor((b.min + m.gap) / m.wide)))
end

-- The bands with the least height that keep the order: { { from, to, rows } }. blocks: { { n = cells, min = its heading's width } }.
-- best[i] is the best way to set the blocks from i on; a tall and narrow block costs a little, so a natural shape wins a tie.
function M.Pack(blocks, m)
    local width, last = span(m.cols, m), #blocks
    local best = { [last + 1] = { cost = 0 } }
    for i = last, 1, -1 do
        local top = { from = i, to = i, rows = math.ceil(blocks[i].n / m.cols) }
        top.cost = m.head + m.after + top.rows * m.step + best[i + 1].cost
        for rows = 1, m.rows do
            local used, tall, odd = -m.between, 0, 0
            for j = i, last do
                local c = blockCols(blocks[j], rows, m)
                local h = c > 0 and math.ceil(blocks[j].n / c) or 0
                used, tall, odd = used + m.between + blockWidth(c, blocks[j].min, m), math.max(tall, h), odd + math.max(0, h - c)
                if used > width then break end
                local cost = m.head + m.after + tall * m.step + odd * 4 + best[j + 1].cost
                if j > i and cost < top.cost then top = { from = i, to = j, rows = rows, cost = cost } end
            end
        end
        best[i] = top
    end
    local bands, i = {}, 1
    while i <= last do bands[#bands + 1] = best[i]; i = best[i].to + 1 end
    return bands
end

-- a cell for a slot: an empty one, else a new one at the end
local function seat(b, rec)
    local at = #b.cells + 1
    for n, cell in ipairs(b.cells) do if not cell then at = n break end end
    b.cells[at], b.was[at] = rec.id, rec.info and rec.info.itemID or nil
end
local function block(sec, x, cols, width)
    local b = { key = sec.key, label = sec.label, x = x, cols = math.max(1, cols), width = width, cells = {}, was = {} }
    if not sec.folded then
        for n, rec in ipairs(sec.slots) do b.cells[n], b.was[n] = rec.id, rec.info and rec.info.itemID or nil end
    end
    return b
end

function M:Plan(sections, m)
    local blocks, plan = {}, { bands = {} }
    for i, sec in ipairs(sections) do blocks[i] = { n = sec.folded and 0 or #sec.slots, min = sec.label and m.label(sec) or 0 } end
    local full = span(m.cols, m)
    for _, b in ipairs(M.Pack(blocks, m)) do
        local band, x = { blocks = {} }, 0
        for i = b.from, b.to do
            local cols = b.from == b.to and m.cols or blockCols(blocks[i], b.rows, m)
            local width = i == b.to and full - x or blockWidth(cols, blocks[i].min, m) -- (the last heading runs to the edge)
            band.blocks[#band.blocks + 1] = block(sections[i], x, cols, width)
            x = x + width + m.between
        end
        plan.bands[#plan.bands + 1] = band
    end
    return plan
end

local function eachBlock(plan, fn)
    for _, band in ipairs(plan.bands) do for _, b in ipairs(band.blocks) do fn(b) end end
end

-- The height of a band: its headings and its tallest block.
function M.BandHeight(band, m)
    local head, rows = 0, 0
    for _, b in ipairs(band.blocks) do
        if b.label then head = m.head end
        rows = math.max(rows, math.ceil(#b.cells / b.cols))
    end
    return head + rows * m.step + m.after, head
end
function M.PlanHeight(plan, m)
    local h = 0
    for _, band in ipairs(plan.bands) do h = h + M.BandHeight(band, m) end
    return h
end

-- While the window is open nothing moves under the pointer: an item stays where it is even when it belongs elsewhere now ("New"),
-- one that is gone leaves its cell (the free slot itself, or nothing once another item lies in it), one that is new takes an
-- empty cell of its section or one at the end, and a new section comes last.
function M:Hold(plan, slots, sections, m)
    local by, sat, blocks = {}, {}, {}
    for _, rec in ipairs(slots) do by[rec.id] = rec end
    eachBlock(plan, function(b)
        blocks[b.key] = b
        if b.key == "free" then return end
        for n, id in ipairs(b.cells) do
            local rec = id and by[id]
            local item = rec and rec.info and rec.info.itemID
            if rec and (not item or item == b.was[n] or rec.cat == b.key) then
                sat[id], b.was[n] = true, item or b.was[n]
            else
                b.cells[n] = false
            end
        end
    end)
    for _, sec in ipairs(sections) do
        local b = blocks[sec.key]
        if sec.key == "free" then
            self:HoldFree(plan, b, slots, sat, m)
        elseif not b then
            table.insert(plan.bands, { blocks = { block(sec, 0, m.cols, span(m.cols, m)) } })
        elseif not sec.folded then
            for _, rec in ipairs(sec.slots) do if not sat[rec.id] then seat(b, rec) end end
        end
    end
    return plan
end

-- The free slots: those that stand in for a gone item are not shown twice.
function M:HoldFree(plan, b, slots, sat, m)
    local free, stands = {}, 0
    for _, rec in ipairs(slots) do
        if rec.cat == "free" then
            stands, rec.stands = stands + 1, nil
            if not sat[rec.id] then free[#free + 1] = rec end
        end
    end
    if not self.db.emptySlots then free = { free[1] }; if free[1] then free[1].stands = stands end end
    if not b then
        if #free == 0 then return end
        b = block({ key = "free", label = LABEL.free, slots = {} }, 0, m.cols, span(m.cols, m))
        table.insert(plan.bands, { blocks = { b } })
    end
    local still = {}
    for _, rec in ipairs(free) do still[rec.id] = true end
    for n, id in ipairs(b.cells) do if still[id] then still[id] = nil else b.cells[n] = false end end
    for _, rec in ipairs(free) do if still[rec.id] then seat(b, rec) end end
end
