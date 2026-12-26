local _, ns = ...
local L = ns.L
local W, Skin = ns.Widgets, ns.Skin
local Config = ns.Config
local Page = Config.Page
local text = Page.Text

--[[ A section of a settings page: its title over a hairline, and its rows under it, two to a line where their words fit. A
    click on the title folds it; folded, it shows chips of its current values. Its reset button is there while something in it
    is away from its default. A switch marked gate = true right after the header stands in the title line and turns the
    section's other rows off. ]]
local HEAD, CHIP_MAX = 40, 5
local CHEV, RESET, GATE = -15, -34, -62 -- the title line's right end: fold arrow, reset, the section's switch

---------------------------------------------------------------- the rows of a section
-- Whether a plain row shares its line with the next one (of any kind, if its words fit), and whether it keeps to half of
-- the line: one left over at the end does, so its control lines up with the others.
local function pairWith(row, nextRow, cellW)
    if not (row.compact and row:FitsHalf(cellW)) then return false, false end
    return nextRow ~= nil and not nextRow.isDescription and nextRow:FitsHalf(cellW), true
end

-- a hairline over every line but the first: it guides the eye across a long section without boxes or bands behind the rows
local function rule(row, first)
    if not row.sep then
        row.sep = W:Separator(row)
        row.sep:SetPoint("TOPLEFT", 16, 0); row.sep:SetPoint("TOPRIGHT", -16, 0)
    end
    row.sep:SetVertexColor(1, 1, 1, W.Metrics.row.sepA)
    row.sep:SetShown(not first)
end

local function placeGate(c, row)
    row:Show()
    row:Arrange("gate", 0)
    row:ClearAllPoints()
    row:SetPoint("TOPRIGHT", c, "TOPRIGHT", GATE, -8)
    if c.fold then row:SetFrameLevel(c.fold:GetFrameLevel() + 2) end
end

-- the rows that show now (a small heading only with a row under it); the others are put away
local function visibleRows(c)
    local out = {}
    for _, row in ipairs(c.rows) do
        if row == c.gateRow then
            placeGate(c, row)
        elseif row.hiddenState or c.collapsed then
            row:Hide()
        else
            out[#out + 1] = row
        end
    end
    for i = #out, 1, -1 do
        if out[i].isSubhead and (not out[i + 1] or out[i + 1].isSubhead) then out[i]:Hide(); table.remove(out, i) end
    end
    return out
end

-- Returns the section's height and whether it has anything to show.
local function layoutRows(c, width)
    local R = W.Metrics.row -- two halves of 350 at least, 42 apart, every line 50 high at least
    local cellW = math.floor((width - R.dualGap) / 2)
    local two = width >= 2 * R.dualW + R.dualGap
    c.column = two and Page.ControlWidth(cellW) or nil
    local rows, y, i = visibleRows(c), c.hasHeader and HEAD + 1 or 8, 1
    while i <= #rows do
        local together, half = false, false
        if two then together, half = pairWith(rows[i], rows[i + 1], cellW) end
        local line = together and { rows[i], rows[i + 1] } or { rows[i] }
        local w, h = half and cellW or width, (line[1].item.height or line[1].isDescription) and 0 or R.h
        for j, r in ipairs(line) do
            r:Show()
            r:ClearAllPoints()
            r:SetWidth(w)
            r.paired = together
            r:Arrange("line", w)
            r:Measure()
            -- the right half ends where a whole line does, so every control of a page shares one right edge
            r:SetPoint("TOPLEFT", c, "TOPLEFT", j == 1 and 0 or width - cellW, -y)
            rule(r, i == 1 or rows[i - 1].isSubhead)
            h = math.max(h, r:GetHeight())
        end
        for _, r in ipairs(line) do r:SetHeight(h) end
        y, i = y + h, i + #line
    end
    return y, #rows > 0 or c.gateRow ~= nil or c.collapsed
end

---------------------------------------------------------------- folding
-- where each section's state is kept (per module and title, account-wide like the window)
local function foldStore()
    local ui = ns.DB.sv.global.ui
    if type(ui.folded) ~= "table" then ui.folded = {} end
    return ui.folded
end

function Page.Fold(card, on)
    card.collapsed = on
    foldStore()[card.foldKey] = on or nil
end

-- The current value of a section's first rows ("Bottom", "Scale 1.00", a switch that is on by its name): up to CHIP_MAX.
local function summaryOf(page, m, card)
    local out = {}
    for _, row in ipairs(card.rows) do
        if #out >= CHIP_MAX then break end
        local item = row.item
        if row.compact ~= nil and row ~= card.gateRow and not row.hiddenState and (item.key or item.get) then
            local v, label = Config.GetRowValue(page, m, item), text(item.label)
            if #label > 18 then label = label:sub(1, 17) .. "\226\128\166" end
            if item.type == "toggle" then
                if v then out[#out + 1] = label end
            else
                local d = Page.Describe(item, m, v)
                if d and d ~= "" then out[#out + 1] = item.type == "range" and (label .. " " .. d) or d end
            end
        end
    end
    return out
end

local function chip(card, i)
    card.chips = card.chips or {}
    local c = card.chips[i]
    if c then return c end
    c = CreateFrame("Frame", nil, card)
    c:SetHeight(18)
    c.bg = W.Texture(c, "BACKGROUND", 0)
    Skin:PixelSize(c, nil, 18)
    Skin:RoundFill(c, c.bg, Skin.PILL)
    c.text = W.Text(c, "small", "text.secondary", "CENTER")
    c.text:SetPoint("CENTER")
    Skin:Register(c, function(self) W.Color(self.bg, "bg.sunken"); Skin:Text(self.text, "small", "text.secondary", 11) end)
    card.chips[i] = c
    return c
end

local function showChips(page, m, card)
    for _, c in ipairs(card.chips or {}) do c:Hide() end
    if not card.collapsed then return end
    local x, limit = 30 + card.header:GetStringWidth(), (card:GetWidth() or 300) + GATE - 22
    for i, s in ipairs(summaryOf(page, m, card)) do
        local c = chip(card, i)
        c.text:SetText(s)
        local w = math.floor(c.text:GetStringWidth() + 16)
        if x + w > limit then break end
        c:SetWidth(w)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", card, "TOPLEFT", x, -17)
        c:Show()
        x = x + w + 6
    end
end

---------------------------------------------------------------- the section
local function resetSection(page, m, card)
    for _, row in ipairs(card.rows) do
        if row.item and not row.isDescription then Page.Reset(page, m, row.item) end
    end
    page:Refresh()
    Config:SetStatus(L.RESET_CARD_DONE:format(card.title), "state.success", "reset")
end

local function buildTitle(page, m, card)
    card.reset = W:IconButton(card, "reset", 22, L.RESET_CARD, L.RESET_CARD_DESC)
    card.reset:SetPoint("TOPRIGHT", RESET, -11)
    card.reset:Hide()
    Page.ArmReset(card.reset, L.RESET_CARD_CONFIRM:format(card.title), function() resetSection(page, m, card) end)
    card.chev = W.Icon(card, "chevron-down", 12, "text.muted")
    card.chev:SetPoint("TOPRIGHT", CHEV, -16) -- on the title line, in line with the controls under it
    card.fold = CreateFrame("Button", nil, card) -- the whole title, the arrow too; reset and switch lie over it
    card.fold:SetPoint("TOPLEFT", 0, 0); card.fold:SetPoint("TOPRIGHT", 0, 0); card.fold:SetHeight(HEAD - 2)
    card.fold:SetFrameLevel(card:GetFrameLevel() + 1)
    card.reset:SetFrameLevel(card.fold:GetFrameLevel() + 2)
    card.foldKey = m.key .. "/" .. card.title
    card.collapsed = foldStore()[card.foldKey] == true
    card.fold:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.U_CHAT_SCROLL_BUTTON)
        Page.Fold(card, not card.collapsed)
        page:Layout()
    end)
    card.fold:SetScript("OnEnter", function() W.Color(card.chev, "text.primary") end)
    card.fold:SetScript("OnLeave", function() W.Color(card.chev, "text.muted") end)
    W.AttachTooltip(card.fold, card.title, L.CARD_FOLD_TIP)
end

-- item: the section's header, or the first row of a page that starts without one
function Page.Section(page, m, parent, item, tab)
    local head = item.type == "header"
    local card = W:Card(parent, head and text(item.label) or nil, head and item.icon or nil, true)
    card.rows, card.tab, card.headH = {}, tab or 1, HEAD
    card.title = head and text(item.label) or text(m.label)
    card.hideIf = head and type(item.hidden) == "function" and item.hidden or nil
    -- the title starts at the rows' inset; with Window art its icon does
    local inset = item.icon and head and ns.Art.WindowArt() and 36 or 16
    card.header:ClearAllPoints()
    card.header:SetPoint("BOTTOMLEFT", card, "TOPLEFT", inset, -(HEAD - 8))
    if head then buildTitle(page, m, card) end
    return card
end

-- Returns whether the section has anything to show.
function Page.LayoutSection(page, m, card, width)
    card:SetWidth(width)
    local h, any = layoutRows(card, width)
    -- a glass section (Window art) keeps a little room under its last row, clear of the rounded corners
    local foot = ns.Art.WindowArt() and h > HEAD + 1 and 8 or 0
    card:SetHeight(card.collapsed and HEAD + 1 or h + foot)
    if not card.fold then return any end
    ns.Icons:Apply(card.chev, card.collapsed and "chevron-right" or "chevron-down", 12)
    showChips(page, m, card)
    local modified = false
    for _, row in ipairs(card.rows) do
        if row.IsModified and row:IsModified() then modified = true; break end
    end
    card.reset:SetShown(modified)
    return any
end

-- The section of the part being edited glows and says what it edits ("Editing: Player › Health bar"), so a click on the
-- preview always shows where its settings are. nil: none.
function Page.MarkEditing(page, card)
    local prev = page.editingCard
    if prev and prev ~= card then
        Skin:HideGlow(prev)
        Skin:SetBorderColor(prev, "border.subtle")
        if prev.editingText then prev.editingText:Hide() end
    end
    page.editingCard = card
    if not card then return end
    local r, g, b = ns.Theme:Color("accent.primary")
    Skin:Glow(card, 12, "Soft", r, g, b, 0.35)
    Skin:SetBorderColor(card, r, g, b, 0.7)
    if not card.editingText then
        card.editingText = W.Text(card, "small", "accent.primary", "RIGHT")
        -- right after the section's own title, clear of its switch and fold button on the right
        card.editingText:SetPoint("LEFT", card.header, "RIGHT", 12, 0)
    end
    local who = page.scope and page.scope:Label() or ""
    card.editingText:SetText(who ~= "" and L.EDITING_PART:format(who, card.title) or "")
    card.editingText:Show()
end
