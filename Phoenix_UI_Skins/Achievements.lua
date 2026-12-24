local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Skins")

--[[ Achievements, skins plan window 15. In Phoenix's look the parchment, the coloured headers and the gold corners of a row make
    room for a card: what is won has the accent at its left and light words, what is still open rests in grey. Categories are
    plain rows, the points stand on a plate on top of the window. In the game's own frame (title style "Blizzard") the rows keep
    their art and only carry Phoenix's stripe. Icons, shields, tracking and links stay the game's.
    Live both ways with its Skins switch, repainted on theme change (kit rows / cards). ]]

local function on() return M:IsEnabled() and M.db.achievements and true or false end
local function dressed() return on() and M.OwnLook() end

M.ACHIEVEMENT_LISTS = { "AchievementFrameAchievements", "AchievementFrameStats", "AchievementFrameComparison" }
local ROW_ART = { "Background", "BottomLeftTsunami", "BottomRightTsunami", "TopLeftTsunami", "TopRightTsunami", "BottomTsunami1",
    "TopTsunami1", "TitleBar", "Glow", "RewardBackground", "GuildCornerL", "GuildCornerR", "Highlight",
    "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }

-- An achievement: the row itself, the points in the accent.
local seen, bared = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }) -- hooked; its art is faded
function M.AchievementRow(row, isOn)
    local card = isOn and dressed()
    local shield, icon = rawget(row, "Shield"), rawget(row, "Icon")
    if type(shield) ~= "table" then M.KitRow(row, isOn, { alpha = 0.45 }) return end -- (a line of the statistics)
    if card or bared[row] then
        bared[row] = card or nil
        for _, key in ipairs(ROW_ART) do M.KeepHidden(rawget(row, key), card) end
        if type(icon) == "table" then M.KeepHidden(icon.frame, card); M.KeepHidden(icon.bling, card) end
    end
    M.KitRow(row, isOn, { alpha = 0.45, bar = card and row.completed and true or nil })
    local points = rawget(shield, "Points")
    if type(points) == "table" and points.SetTextColor then
        if isOn then Skin:Text(points, "number", "accent.primary") else Skin:Restore(points) end
    end
    if card then
        M.Words(row)
        if row.Label then row.Label:SetTextColor(ns.Theme:Color(row.completed and "text.primary" or "text.secondary")) end
        if row.Description then row.Description:SetTextColor(ns.Theme:Color(row.completed and "text.secondary" or "text.muted")) end
    end
    if not seen[row] and type(row.Init) == "function" then
        seen[row] = true
        hooksecurefunc(row, "Init", function(self) if on() then M.AchievementRow(self, true) end end) -- (won, picked, scrolled in)
    end
end

-- A category: its brown plate goes, the picked one is lit.
local categories = setmetatable({}, { __mode = "k" })
local function category(row, isOn)
    local b = rawget(row, "Button")
    if type(b) ~= "table" then return end
    if not categories[row] then
        categories[row] = { picked = false }
        local data = type(row.GetElementData) == "function" and row:GetElementData()
        categories[row].picked = type(data) == "table" and data.selected or false
        if type(row.UpdateSelectionState) == "function" then
            hooksecurefunc(row, "UpdateSelectionState", function(self, picked) categories[self].picked = picked; category(self, on()) end)
        end
    end
    local card = isOn and dressed()
    M.KeepHidden(b.Background, card)
    M.KeepHidden(b:GetHighlightTexture(), card)
    M.KitRow(b, isOn, { alpha = 0.5, bare = true, selected = categories[row].picked })
    if card and b.Label then M.Word(b.Label) end
end

-- The points: on a plate that stands on the window's upper edge (their stone frame is gone).
local plates = setmetatable({}, { __mode = "k" }) -- [their header] = our plate
local function pointsPlate(isOn)
    local head = _G.AchievementFrame.Header
    local at = type(head) == "table" and head.PointBorder
    if type(at) ~= "table" then return end
    local plate = plates[head]
    if not isOn then if plate then plate:Hide() end return end
    if not plate then
        plate = CreateFrame("Frame", nil, head)
        plate.isPhoenix = true
        plate:SetPoint("BOTTOM", at, "BOTTOM", 0, 6); plate:SetSize(196, 44)
        plate:SetFrameLevel(math.max(0, head:GetFrameLevel() - 1))
        plates[head] = plate
    end
    plate:Show()
    Skin:Panel(plate, "base", { border = "border.strong" })
end

function M:SkinAchievements()
    if not _G.AchievementFrame then return end
    local isOn = on()
    for _, name in ipairs(self.ACHIEVEMENT_LISTS) do
        local f = _G[name]
        if f then M.KitScrollBox(M.FramePath(f, { "ScrollBox" }), on, M.AchievementRow) end
    end
    if _G.AchievementFrameCategories then
        M.KitScrollBox(M.FramePath(_G.AchievementFrameCategories, { "ScrollBox" }), on, category)
    end
    for _, name in ipairs({ "AchievementFrameSummaryCategoriesStatusBar", "AchievementFrameComparisonSummaryPlayerStatusBar" }) do
        local bar = _G[name]
        if type(bar) == "table" and bar.SetStatusBarTexture then
            if isOn then Skin:StatusBar(bar, { border = "border.subtle" }) else Skin:Restore(bar) end
        end
    end
    pointsPlate(dressed())
    local pane = _G.AchievementFrameAchievements -- (a black wash lay over the parchment behind the rows)
    if pane then M.HideWash(pane, dressed()) end
    M.KitCard(_G.AchievementFrameSummary, isOn, "sunken", false)
end

local achievementsHooked
function M:SetupAchievements()
    self:SkinAchievements()
    local root = _G.AchievementFrame
    if achievementsHooked or not root then return end
    achievementsHooked = true
    root:HookScript("OnShow", function() M:SkinAchievements() end)
end
M.SETUPS[#M.SETUPS + 1] = "SetupAchievements"
M.RESKINS[#M.RESKINS + 1] = "SkinAchievements"
