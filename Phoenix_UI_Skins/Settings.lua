local _, ns = ...
local M = ns:GetModule("Skins")

--[[ Settings and Edit Mode, skins plan window 24 (window chrome: shared skin): the settings category rail and
    the settings list as Phoenix rows (Blizzard's controls kept), the Edit Mode manager as a Phoenix dialog, and
    every Edit Mode system frame's selection with a 1 px accent outline of ours (a child frame of the
    selection, shown and hidden with it). Nothing in Edit Mode is moved, saved or called by us, so layouts
    save and revert as Blizzard's. Live with Skins > Settings. ]]

local function on() return M:IsEnabled() and M.db.settings and true or false end

local outlines = setmetatable({}, { __mode = "k" })
function M.EditOutline(system, isOn)
    local sel = type(system) == "table" and rawget(system, "Selection")
    if type(sel) ~= "table" or not sel.GetObjectType then return end
    local o = outlines[sel]
    if not isOn then if o then o:Hide() end; return end
    if not o then
        o = CreateFrame("Frame", nil, sel)
        o:SetAllPoints()
        o:SetFrameLevel(sel:GetFrameLevel() + 1)
        ns.Skin:Border(o, "accent.primary")
        outlines[sel] = o
    end
    ns.Skin:SetBorderColor(o, "accent.primary")
    o:Show()
end

-- A page of the options in the rail: the game marks the open one with a yellow bar in its only picture.
local pagesSeen = setmetatable({}, { __mode = "k" })
function M.SettingsPage(row, isOn)
    local bar = row.Texture
    if not (type(bar) == "table" and bar.GetAtlas and row.Label) then M.KitRow(row, isOn, { alpha = 0, bare = true }) return end
    local dressed = isOn and M.OwnLook()
    local open = bar:IsShown() and (bar:GetAtlas() or ""):lower():find("active", 1, true) ~= nil
    M.KeepHidden(bar, dressed)
    M.KitRow(row, isOn, { alpha = 0, bare = true, selected = dressed and open })
    if dressed then
        M.Word(row.Label)
        row.Label:SetTextColor(ns.Theme:Color(open and "text.primary" or "text.secondary"))
    end
    if not pagesSeen[row] and type(row.UpdateStateInternal) == "function" then
        pagesSeen[row] = true
        hooksecurefunc(row, "UpdateStateInternal", function(self) if on() then M.SettingsPage(self, true) end end)
    end
end

function M:SkinSettings()
    local isOn = on()
    local sp = _G.SettingsPanel
    if sp then
        M.KitScrollBox(M.FramePath(sp, { "CategoryList", "ScrollBox" }), on, M.SettingsPage)
        M.KitScrollBox(M.FramePath(sp, { "Container", "SettingsList", "ScrollBox" }), on,
            function(row, o) M.KitRow(row, o, { alpha = 0.25 }) end)
    end
    local em = _G.EditModeManagerFrame
    if em then
        if isOn then M.SkinWindow(em, true) else M.UnskinWindow(em) end
        local systems = rawget(em, "registeredSystemFrames")
        if type(systems) == "table" then
            for _, sys in ipairs(systems) do M.EditOutline(sys, isOn) end
        else
            M.FramePath(em, { "registeredSystemFrames" })
        end
        M.SkinPopupButton(rawget(em, "SaveChangesButton"), "primary", isOn)
        M.SkinPopupButton(rawget(em, "RevertAllChangesButton"), "secondary", isOn)
    end
end

local settingsHooked
function M:SetupSettings()
    self:SkinSettings()
    local root = _G.SettingsPanel
    if settingsHooked or not root then return end
    settingsHooked = true
    root:HookScript("OnShow", function() M:SkinSettings() end)
end
M.SETUPS[#M.SETUPS + 1] = "SetupSettings"
M.RESKINS[#M.RESKINS + 1] = "SkinSettings"
