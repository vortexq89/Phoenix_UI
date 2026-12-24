local _, ns = ...
local M = ns:GetModule("Skins")

--[[ Housing dashboard, skins plan window 22: the dashboard in the Phoenix window look, the neighbourhood's tasks as Phoenix
    rows and the piece of decor you look at on a card. Housing is new and changes often: every part is looked up by path, and a
    path that is not there shows up as skin-missing in the dev self-test. Decor and house art are the game's own; teleport,
    visit and place stay Blizzard's clicks. ]]

local function on() return M:IsEnabled() and M.db.housing and true or false end

local TASKS = { "HouseInfoContent", "ContentFrame", "InitiativesFrame", "InitiativeSetFrame", "InitiativeTasks", "TaskList" }
local PREVIEW = { "CatalogContent", "PreviewFrame" }

function M:SkinHousing()
    local hd = _G.HousingDashboardFrame
    if not hd then return end
    M.KitScrollBox(M.FramePath(hd, TASKS), on, function(row, o) M.KitRow(row, o, { alpha = 0.45 }) end)
    M.KitCard(M.FramePath(hd, PREVIEW), on() and M.OwnLook(), "sunken", false)
end

local housingHooked
function M:SetupHousing()
    self:SkinHousing()
    local root = _G.HousingDashboardFrame
    if housingHooked or not root then return end
    housingHooked = true
    root:HookScript("OnShow", function() M:SkinHousing() end)
end
M.SETUPS[#M.SETUPS + 1] = "SetupHousing"
M.RESKINS[#M.RESKINS + 1] = "SkinHousing"
