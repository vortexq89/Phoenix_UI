local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Skins")

--[[ Transmog and dressing room, skins plan window 17: the transmog window in the Phoenix window look, the list of
    outfits on a card, the button that saves (and the one that applies the situations) in the accent; the dressing
    room's link button and side pages. Appearance icons and the model are the game's own; applying stays Blizzard's click.
    Live both ways with its Skins switch, repainted on theme change (kit rows / cards). ]]

local function on() return M:IsEnabled() and M.db.transmog and true or false end

-- the main step of the window, and of its last tab
local MAIN = { { "OutfitCollection", "SaveOutfitButton" }, { "WardrobeCollection", "TabContent", "SituationsFrame", "ApplyButton" } }

-- What the dressing room opens beside itself (the pieces worn, a set's pieces): a page like the window's own.
local pages = setmetatable({}, { __mode = "k" }) -- [side panel] = our page behind it
local function sidePanel(panel, isOn)
    local black = panel and panel.BlackBackground
    if not black or not (isOn or pages[panel]) then return end
    M.KeepHidden(black, isOn)
    local page = pages[panel]
    if not page then
        page = CreateFrame("Frame", nil, panel)
        page.isPhoenix = true
        page:SetAllPoints(black)
        page:SetFrameLevel(panel:GetFrameLevel())
        pages[panel] = page
    end
    page:SetShown(isOn)
    if isOn then Skin:Panel(page, "base", { border = "border.strong", sub = M.D.SUB.card }) end
end

function M:SkinTransmog()
    local isOn = on()
    local tf = _G.TransmogFrame
    if tf then
        if isOn then M.SkinWindow(tf, false) else M.UnskinWindow(tf) end
        M.KitCard(M.FramePath(tf, { "OutfitCollection" }), isOn, "sunken", false)
        for _, path in ipairs(MAIN) do M.SkinPopupButton(M.FramePath(tf, path), "primary", isOn) end
    end
    local du = _G.DressUpFrame
    if du then
        local beside = M:IsEnabled() and M.db.dressUp and true or false
        M.SkinPopupButton(rawget(du, "LinkButton"), "secondary", beside)
        beside = beside and M.OwnLook()
        sidePanel(rawget(du, "CustomSetDetailsPanel"), beside); sidePanel(rawget(du, "SetSelectionPanel"), beside)
    end
end

local transmogHooked
function M:SetupTransmog()
    self:SkinTransmog()
    local root = _G.TransmogFrame
    if transmogHooked or not root then return end
    transmogHooked = true
    root:HookScript("OnShow", function() M:SkinTransmog() end)
end
M.SETUPS[#M.SETUPS + 1] = "SetupTransmog"
M.RESKINS[#M.RESKINS + 1] = "SkinTransmog"
