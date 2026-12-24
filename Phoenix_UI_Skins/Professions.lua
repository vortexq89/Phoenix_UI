local _, ns = ...
local Skin = ns.Skin
local M = ns:GetModule("Skins")

--[[ Professions, skins plan window 11 (window chrome and tabs: shared skin): the recipe list as Phoenix rows
    (headings on a plate, the selected recipe outlined), the recipe on a card with its craft's emblem as a watermark, the craft
    buttons in Phoenix style (Craft primary), and the customer orders list as rows. Reagent and recipe icons
    and quality pips are the game's own; crafting stays Blizzard's click. Live with Skins > Professions. ]]

local function on() return M:IsEnabled() and M.db.professions and true or false end

-- a recipe, or the heading over a group of them (it can be folded)
local function recipeRow(row, isOn)
    if row.CollapseButton then M.KitRow(row, isOn, { alpha = 1 }) else M.KitRow(row, isOn, { alpha = 0, bare = true }) end
end

-- The emblem of the craft behind the recipe: the game paints it brown on brown; here a grey watermark on the window's own card.
local function watermark(art, isOn)
    if not art then return end
    if isOn then
        art:SetDesaturated(true)
        Skin:TintRegion(art, 0.82, 0.88, 1, 0.7)
    else
        art:SetDesaturated(false)
        Skin:Restore(art)
    end
end

-- The professions book (Dress.lua does its page and bars): the brass ring around a craft's picture in the window's grey. (WoW
-- Forever's book has no such ring.)
function M.ProfessionsBook(isOn)
    local book = _G.ProfessionsBookFrame
    local crafts = book and book.ProfessionsContentFrame
    for _, key in ipairs({ "PrimaryProfession1", "PrimaryProfession2" }) do
        local ring = crafts and crafts[key] and crafts[key].IconBorder
        if ring then
            ring:SetDesaturated(isOn)
            if isOn then Skin:TintRegion(ring, ns.Theme:Color("text.secondary")) else Skin:Restore(ring) end
        end
    end
end

function M:SkinProfessions()
    local pf = _G.ProfessionsFrame
    local isOn = on()
    if pf then
        local page = pf.CraftingPage
        if page then
            M.KitScrollBox(M.FramePath(pf, { "CraftingPage", "RecipeList", "ScrollBox" }), on, recipeRow)
            M.KitCard(page.SchematicForm, isOn, "sunken", false)
            local art = isOn and M.OwnLook()
            watermark(page.SchematicForm.Background, art); watermark(page.SchematicForm.MinimalBackground, art)
            M.KitCard(page.SchematicForm.Details, art, "raised", false)
            M.KitCard(page.RankBar, art, "sunken", false)
            M.SkinPopupButton(page.CreateButton, "primary", isOn)
            M.SkinPopupButton(page.CreateAllButton, "secondary", isOn)
        end
        -- specialization tree: the same node rings as talents (accent once a node has points)
        local spec = rawget(pf, "SpecPage")
        local tree = type(spec) == "table" and (rawget(spec, "TreeView") or spec)
        if type(tree) == "table" and type(tree.EnumerateAllTalentButtons) == "function" then
            local n = 0
            for button in tree:EnumerateAllTalentButtons() do
                n = n + 1
                if n > 600 or type(button) ~= "table" then break end
                M.TalentRing(button, isOn)
            end
        elseif spec ~= nil then
            M.FramePath(pf, { "SpecPage", "TreeView" }) -- reported to the dev self-test
        end
        for _, key in ipairs({ "TreeView", "TreePreview" }) do
            watermark(M.FramePath(pf, { "SpecPage", key, "Background" }), isOn and M.OwnLook())
        end
        if pf.OrdersPage then
            M.KitScrollBox(M.FramePath(pf, { "OrdersPage", "BrowseFrame", "OrderList", "ScrollBox" }), on, M.KitRow)
            M.KitCard(M.FramePath(pf, { "OrdersPage", "BrowseFrame", "OrdersRemainingDisplay" }), isOn and M.OwnLook(), "sunken", false)
        end
    end
    M.ProfessionsBook(isOn and M.OwnLook())
    local co = _G.ProfessionsCustomerOrdersFrame
    if co then
        M.KitScrollBox(M.FramePath(co, { "BrowseOrders", "RecipeList", "ScrollBox" }), on, M.KitRow)
    end
end

local profHooked, bookHooked
function M:SetupProfessions()
    self:SkinProfessions()
    local book = _G.ProfessionsBookFrame
    if book and not bookHooked then
        bookHooked = true
        book:HookScript("OnShow", function() M.ProfessionsBook(on() and M.OwnLook()) end)
    end
    local pf = _G.ProfessionsFrame
    if profHooked or not pf then return end
    profHooked = true
    pf:HookScript("OnShow", function() M:SkinProfessions() end)
end
M.SETUPS[#M.SETUPS + 1] = "SetupProfessions"
M.RESKINS[#M.RESKINS + 1] = "SkinProfessions"
