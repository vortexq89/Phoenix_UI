local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Skins")

--[[ The windows under Skins > Other windows are dressed by the walk (Dress.lua) alone. What a few of them have of their own: the
    guild bank's log and notes lie on a black floor, which becomes a card; the socketing window's text lies on a blue one, which
    goes; the emblem on archaeology's bookmark goes with the book; and in WoW Forever's legacy window the lists and the tree
    stand on cards (one painting lay behind them all), and a challenge is a row like an achievement's (Achievements.lua). Live
    both ways with the switch. ]]

local function on() return M:IsEnabled() and M.db.others and true or false end
local function dressed() return on() and M.OwnLook() end

local floors = setmetatable({}, { __mode = "k" }) -- [their black floor] = our card
local function guildBank()
    local bank, art = _G.GuildBankFrame, dressed()
    local black = bank and bank.BlackBG
    local floor = black and floors[black]
    if not black or not (art or floor) then return end
    if not floor then
        floor = CreateFrame("Frame", nil, bank)
        floor.isPhoenix = true
        floor:SetAllPoints(black)
        floor:SetFrameLevel(bank:GetFrameLevel())
        floors[black] = floor
    end
    M.KeepHidden(black, art)
    floor:SetShown(art)
    if art then Skin:Panel(floor, "sunken", { border = "border.subtle", sub = M.D.SUB.card }) end
end

local function sockets()
    local window = _G.ItemSocketingFrame
    if not window then return end
    M.KeepHidden(window.BackgroundColor, dressed())
    M.SkinPopupButton(M.FramePath(window, { "SocketingContainer", "ApplySocketsButton" }), "primary", on())
end

local function book()
    local window = _G.ArchaeologyFrame
    if window then M.KeepHidden(window.factionIcon, dressed()) end
end

local TOP, LOW, SIDE = -72, 8, 6 -- (under the line with the search field; from the window's lower and right edge)
local function legacy()
    local window = _G.LegacySystemFrame
    local list, tree = window and window.ChallengesPage, window and window.TreePage
    if list then
        M.KitCard(list.CategoryList, dressed(), "sunken", false)
        M.KitScrollBox(M.FramePath(list, { "DetailPane", "ScrollBox" }), on, function(row, o) M.AchievementRow(row, o, on) end)
    end
    if tree then
        M.KitPlate(tree.LegacyTreeSelectionPanel, dressed(), "sunken", function(p)
            p:SetPoint("TOPLEFT", tree, "TOPLEFT", SIDE, TOP); p:SetPoint("BOTTOMRIGHT", tree, "BOTTOMLEFT", 128, LOW)
        end)
        M.KitPlate(tree.LegacyTreeTraitPanel, dressed(), "sunken", function(p)
            p:SetPoint("TOPLEFT", tree, "TOPLEFT", 134, TOP); p:SetPoint("BOTTOMRIGHT", tree, "BOTTOMRIGHT", -SIDE, LOW)
        end)
        M.SkinPopupButton(M.FramePath(tree, { "LegacyTreeTraitPanel", "ApplyButton" }), "primary", on())
    end
end

function M:SkinOthers() guildBank(); sockets(); book(); legacy() end

local hooked = {}
function M:SetupOthers()
    self:SkinOthers()
    for _, name in ipairs({ "GuildBankFrame", "ItemSocketingFrame", "ArchaeologyFrame", "LegacySystemFrame" }) do
        local window = _G[name]
        if window and not hooked[name] then
            hooked[name] = true
            window:HookScript("OnShow", function() M:SkinOthers() end)
        end
    end
end
M.SETUPS[#M.SETUPS + 1] = "SetupOthers"
M.RESKINS[#M.RESKINS + 1] = "SkinOthers"
