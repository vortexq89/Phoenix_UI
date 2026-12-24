local _, ns = ...
local L, W, Skin = ns.L, ns.Widgets, ns.Skin
local M = ns:GetModule("Bags")

--[[ Item buttons in sections: what the bag window and the bank window share. Sections.lua says where everything goes.

    Safety: item buttons are ours, built from Blizzard's ContainerFrameItemButtonTemplate on frames that carry the bag ID, so
    clicks, drags, tooltips and item use run Blizzard's own item-button code. They are protected: in combat none is made, sized,
    moved, shown or hidden, each only repaints what its own slot holds, and the real layout runs when the fight is over. ]]
local Grid = {}
Grid.__index = Grid
local HEAD_H = 20

-- o: { content (the frame the buttons stand in), again() (lay the window out anew), drop() (optional: takes what the pointer
-- carries when it is let go on a heading; true: done), lines (the least columns of a list, 1), tile(parent) and paint(tile, record)
-- (optional: plain tiles instead of item buttons, for things that lie in no bag of yours) }
function M.NewGrid(o)
    return setmetatable({ o = o, content = o.content, holders = {}, buttons = {}, heads = {} }, Grid)
end

---------------------------------------------------------------- buttons
local function holderFor(self, bag)
    local h = self.holders[bag]
    if h then return h end
    h = CreateFrame("Frame", nil, self.content)
    h:SetAllPoints()
    h:SetID(bag)
    -- ContainerFrameItemButtonMixin:Initialize asks its parent this; ours is never Blizzard's combined frame
    function h.IsCombinedBagContainer() return false end
    self.holders[bag] = h
    return h
end

local function buttonFor(self, bag, slot)
    self.buttons[bag] = self.buttons[bag] or {}
    local b = self.buttons[bag][slot]
    if b then return b end
    if self.o.tile then
        b = self.o.tile(self.content)
    else
        b = CreateFrame("ItemButton", nil, holderFor(self, bag), "ContainerFrameItemButtonTemplate")
        -- 12.1.7 and Forever 1.60.1: Initialize(containerFrame, bag, slot) (the old (bag, slot) set the slot to nil)
        b:Initialize(holderFor(self, bag), bag, slot)
    end
    self.buttons[bag][slot] = b
    return b
end

-- everything a button shows, as one text: a button that shows it already is left alone
local rev = 0 -- (a new look, other gear or other marks: all of them are painted again)
function M.PaintAnew() rev = rev + 1 end
local function signature(rec)
    local i, s, q = rec.info, rec.s, rec.quest or {}
    if not i then return rev .. ":" .. (rec.stands or 0) .. tostring(rec.line) end
    return table.concat({ rev, tostring(rec.line), i.hyperlink or i.itemID or 0, i.iconFileID or 0, i.stackCount or 0, q.questID or 0,
        tostring(i.isLocked), tostring(i.isFiltered), tostring(i.isBound), tostring(s.new), tostring(s.junk), tostring(s.keep),
        tostring(q.isActive), tostring(s.keep and M.AtMerchant()) }, ":")
end

-- Blizzard's item-button refresh for one of our buttons (the body of ContainerFrameMixin:UpdateItems).
local painted = setmetatable({}, { __mode = "k" })
local function updateButton(b, rec)
    local sign = signature(rec)
    if painted[b] == sign then return end
    painted[b] = sign
    local info = rec.info
    local texture = info and info.iconFileID
    b:SetHasItem(texture)
    b:SetItemButtonTexture(texture)
    b:SetItemButtonQuality(info and info.quality, info and info.hyperlink, false, info and info.isBound)
    if b.Count then
        local n = not rec.line and (rec.stands or info and info.stackCount) or 0 -- (a line says it at its end)
        b.Count:SetText(n > 1 and n or "")
        b.Count:SetShown(n > 1)
    end
    if b.icon then b.icon:SetDesaturated(info and info.isLocked or false) end
    b:UpdateExtended()
    local q = rec.quest or {}
    b:UpdateQuestItem(q.isQuestItem, q.questID, q.isActive)
    b:UpdateNewItem(info and info.quality)
    b:UpdateJunkItem(info and info.quality, info and info.hasNoValue)
    b:UpdateItemContextMatching()
    b:UpdateCooldown(texture)
    b:SetReadable(info and info.IsReadable)
    b:SetMatchesSearch(not (info and info.isFiltered))
    local loc = ItemLocation:CreateFromBagAndSlot(rec.bag, rec.slot)
    M.StyleButton(b, loc, rec.line and "line" or "tile")
    local il = ns:Loaded("ItemLevel")
    if il and il.PaintButton then il.PaintButton(b, not (rec.s and rec.s.junk or rec.line) and loc or nil) end -- (the coin is enough)
end
M.UpdateItemButton = updateButton

function Grid:EachShown(fn)
    for _, list in pairs(self.buttons) do for _, b in pairs(list) do if b:IsShown() then fn(b) end end end
end

function Grid:Cooldowns()
    self:EachShown(function(b)
        b:UpdateCooldown(b:HasItem())
        if b.Cooldown and not M.db.cooldowns then b.Cooldown:Hide() end
    end)
end

-- In combat: every button that stands somewhere shows what its slot holds now.
function Grid:Repaint(slots)
    for _, rec in ipairs(slots) do
        local b = self.buttons[rec.bag] and self.buttons[rec.bag][rec.slot]
        rec.line = self.m and self.m.list
        if b then updateButton(b, rec); if rec.line then M.PaintLine(b, rec, self.m) end end
    end
end

---------------------------------------------------------------- headings
-- What the pointer carries out of a bag: its item ID.
function M.Carried()
    local kind, id = GetCursorInfo()
    return kind == "item" and id or nil
end

local function drop(h)
    local id = M.Carried()
    if not id then return false end
    if h.grid.o.drop and h.grid.o.drop() then return true end
    ClearCursor()
    local ok, why = M:Place(id, h.key)
    if not ok and why then ns:Print(L[why]) end
    return true
end

local function paintHead(h)
    local hot, carried = h.hover, h.target and h.key ~= "new" and M.Carried() ~= nil
    Skin:Text(h.text, "small", hot and "text.primary" or "text.secondary", 12)
    Skin:Text(h.count, "small", "text.muted", 11)
    W.Color(Skin:Hairline(h.line), carried and "accent.primary" or "border.subtle")
    h.line:SetShown(h:GetWidth() - h.text:GetUnboundedStringWidth() - h.count:GetUnboundedStringWidth() > 50)
    h.sign:SetShown(hot or h.folded)
    ns.Icons:Apply(h.sign, h.folded and "chevron-right" or "chevron-down", 10)
    ns.Icons:Tint(h.sign, "text.muted")
end

local function newHead(self)
    local h = CreateFrame("Button", nil, self.content)
    h.grid = self
    h:SetHeight(HEAD_H - 2)
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h.text = W.Text(h, "small", "text.secondary")
    h.text:SetPoint("LEFT", 0, 0)
    h.count = W.Text(h, "small", "text.muted")
    h.count:SetPoint("LEFT", h.text, "RIGHT", 6, 0)
    h.sign = W.Icon(h, "chevron-down", 10, "text.muted")
    h.sign:SetPoint("LEFT", h.count, "RIGHT", 6, 0)
    h.line = W.Texture(h, "ARTWORK", 0)
    h.line:SetPoint("LEFT", h.sign, "RIGHT", 6, 0); h.line:SetPoint("RIGHT", 0, 0)
    h:SetScript("OnEnter", function(b)
        if not b.target then return end
        b.hover = true
        paintHead(b)
        W.ShowTooltip(b, b.name, L.BAGS_HEAD_TIP)
    end)
    h:SetScript("OnLeave", function(b) b.hover = false; paintHead(b); W.HideTooltip() end)
    h:SetScript("OnReceiveDrag", drop)
    h:SetScript("OnClick", function(b, button)
        if drop(b) or not b.target then return end
        if button == "RightButton" then M.HeadingMenu(b, b.key, self.o.again) else self:Fold(b.key) end
    end)
    Skin:Register(h, paintHead)
    return h
end

-- i: its number on this layout; the free slots and the reagent bag are headings to read only
function Grid:Head(i, block, count, y)
    local h = self.heads[i] or newHead(self)
    self.heads[i] = h
    h.key, h.name, h.folded, h.target = block.key, block.label, M:IsFolded(block.key), M:IsCategory(block.key)
    h.text:SetText(block.label)
    h.count:SetText(count)
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", self.content, "TOPLEFT", block.x, -y)
    h:SetWidth(block.width)
    paintHead(h)
    h:Show()
end

function Grid:PaintHeads()
    for _, h in ipairs(self.heads) do if h:IsShown() then paintHead(h) end end
end

function Grid:Fold(key)
    self.plan = nil
    M:Fold(key, not M:IsFolded(key))
    self.o.again()
end

-- A new order, other categories or a cleaned-up bag: the next layout starts afresh instead of holding places.
function Grid:Forget() self.plan = nil end

---------------------------------------------------------------- layout
local measure -- (a text nobody sees)
local function headWidth(sec)
    measure = measure or W.Text(CreateFrame("Frame"), "small", "text.secondary")
    Skin:Text(measure, "small", "text.secondary", 12)
    measure:SetText(sec.label .. "  " .. (sec.count or 0))
    return math.ceil(measure:GetUnboundedStringWidth()) + 26
end

function M:Metrics(cols, list)
    local db = self.db
    if list then
        local size = math.floor(db.slotSize * 0.6 + 0.5)
        return { list = true, cols = cols, size = size, wide = db.listWidth + 16, step = size + 2, gap = 16, between = 16, head = HEAD_H,
            after = 6, label = headWidth, rows = db.flow and 40 or 0 }
    end
    return { cols = cols, size = db.slotSize, wide = db.slotSize + db.spacing, step = db.slotSize + db.spacing, gap = db.spacing,
        between = 14, head = HEAD_H, after = 6, label = headWidth, rows = db.flow and 8 or 0 }
end

local MAX_COLS, MAX_LINES = 30, 6
-- The plan in so many columns, or in as many more as it takes to stay under a height. lines: the least columns of a list (nil: tiles);
-- what is too much for one screen as a list (a full bank) stands as tiles.
function M:PlanWithin(sections, cols, height, lines)
    local plan, m
    for n = lines or MAX_LINES + 1, MAX_LINES do
        m = self:Metrics(n, true)
        plan = self:Plan(sections, m)
        if M.PlanHeight(plan, m) <= height then return plan, m end
    end
    for n = cols, math.max(cols, MAX_COLS), 2 do
        m = self:Metrics(n)
        plan = self:Plan(sections, m)
        if M.PlanHeight(plan, m) <= height then break end
    end
    return plan, m
end

function Grid:Block(b, by, y, m, used)
    for n, id in ipairs(b.cells) do
        local rec = id and by[id]
        if rec then
            local btn = buttonFor(self, rec.bag, rec.slot)
            used[btn] = true
            btn:SetSize(m.size, m.size)
            btn:SetHitRectInsets(0, m.size + m.gap - m.wide, 0, 0) -- (in a list the whole line is the button)
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", self.content, "TOPLEFT", b.x + ((n - 1) % b.cols) * m.wide, -y - math.floor((n - 1) / b.cols) * m.step)
            btn:Show()
            rec.line = m.list
            local paint = self.o.paint or updateButton
            paint(btn, rec)
            M.PaintLine(btn, rec, m)
        end
    end
end

-- the number a heading says: what lies under it, or in it while it is folded
local function said(b, sec, by)
    if b.key == "free" or not b.cells[1] and b.cells[1] ~= false then return sec and sec.count or 0 end
    local n = 0
    for _, id in ipairs(b.cells) do if id and by[id] and by[id].info then n = n + 1 end end
    return n
end

-- Draws the slots in their sections and returns the size of it all. cols: how many slots wide, height: at most this tall.
-- Out of combat only.
function Grid:Draw(slots, sections, cols, height, hold)
    local by, of, used, y, heads = {}, {}, {}, 0, 0
    local lines = M:IsList() and (self.o.lines or 1) or nil
    if self.plan and hold and self.lines == lines and (self.m.list or self.m.cols >= cols) then
        M:Hold(self.plan, slots, sections, self.m)
    else
        self.plan, self.m = M:PlanWithin(sections, cols, height, lines)
        self.lines = lines
    end
    for _, rec in ipairs(slots) do by[rec.id] = rec end
    for _, sec in ipairs(sections) do of[sec.key] = sec end
    local m = self.m
    for _, band in ipairs(self.plan.bands) do
        local tall, head = M.BandHeight(band, m)
        for _, b in ipairs(band.blocks) do
            if b.label then heads = heads + 1; self:Head(heads, b, said(b, of[b.key], by), y) end
            self:Block(b, by, y + head, m, used)
        end
        y = y + tall
    end
    for i = heads + 1, #self.heads do self.heads[i]:Hide() end
    for _, list in pairs(self.buttons) do for _, b in pairs(list) do if not used[b] then b:Hide() end end end
    local width = m.cols * m.wide - m.gap
    self.content:SetSize(width, math.max(m.step, y))
    return width, y
end
