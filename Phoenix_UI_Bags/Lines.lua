local _, ns = ...
local L, W, Skin, Marks = ns.L, ns.Widgets, ns.Skin, ns.Marks
local M = ns:GetModule("Bags")

--[[ The words beside an item in the list view: its name in the colour of its quality, and at the end how many there are, or its
    item level. The button is the item's own (Grid.lua makes its clickable area as wide as the line), so a click, a drag and the
    tooltip are the same as in the grid; the words are a frame of ours on it, which only shows. ]]
local lines = setmetatable({}, { __mode = "k" }) -- [button] = our frame beside it
M._Lines = lines -- (for the tests)

local function lineOf(btn)
    local l = lines[btn]
    if l then return l end
    l = CreateFrame("Frame", nil, btn)
    l.glow = W.Texture(l, "BACKGROUND", 0)
    l.glow:SetPoint("TOPLEFT", 3, 0); l.glow:SetPoint("BOTTOMRIGHT", 3, 0)
    l.glow:Hide()
    l.info = W.Text(l, "small", "text.secondary", "RIGHT")
    l.info:SetPoint("RIGHT", 0, 0)
    l.name = W.Text(l, "small", "text.primary")
    l.name:SetPoint("LEFT", 8, 0); l.name:SetPoint("RIGHT", l.info, "LEFT", -8, 0)
    l.name:SetWordWrap(false)
    btn:HookScript("OnEnter", function() l.glow:Show() end)
    btn:HookScript("OnLeave", function() l.glow:Hide() end)
    lines[btn] = l
    return l
end

-- what stands at the end of a line
local function tail(rec)
    local info, s = rec.info, rec.s or {}
    if not info then return rec.stands and rec.stands > 1 and tostring(rec.stands) or "" end
    if (info.stackCount or 1) > 1 then return tostring(info.stackCount) end
    local level = Marks.IsGear(info.itemID) and (rec.level or 0) > 1 and tostring(rec.level) or ""
    if M.db.bind and s.bind then level = s.bind .. (level ~= "" and "  " .. level or "") end
    return level
end

local function ink(rec)
    local info = rec.info
    local color = info and not (rec.s and rec.s.junk) and ITEM_QUALITY_COLORS[info.quality or 1]
    if color then return ns.Util.TextColor(color.r, color.g, color.b) end
    return ns.Theme:Color("text.muted")
end

-- m: the measures of the layout (Grid.lua); nothing in a grid
function M.PaintLine(btn, rec, m)
    if not m.list then
        if lines[btn] then lines[btn]:Hide() end
        return
    end
    local l = lineOf(btn)
    l:SetPoint("TOPLEFT", btn, "TOPRIGHT", 0, 0)
    l:SetSize(m.wide - m.gap - m.size, m.size)
    W.Color(l.glow, "bg.hover", 0.9)
    Skin:RoundFill(l, l.glow, 4)
    Skin:Text(l.info, "small", "text.secondary", 11)
    Skin:Text(l.name, "small", "text.primary", 12)
    l.info:SetText(tail(rec))
    l.name:SetText(rec.info and (rec.info.itemName or C_Item.GetItemNameByID(rec.info.itemID)) or L.BAGS_CAT_FREE)
    l.name:SetTextColor(ink(rec))
    l:SetAlpha(rec.info and (rec.info.isFiltered and 0.25 or rec.info.isLocked and 0.5) or 1)
    l:Show()
end
