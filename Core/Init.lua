local ADDON, ns = ...
local L = ns.L

--[[ Boot sequence (ARCHITECTURE §3):
    ADDON_LOADED  -> DB:Init (migrations), theme, module OnInitialize
    PLAYER_LOGIN  -> enable modules, Blizzard integration, one-time migration notice ]]
local Init = {}
-- Fixed English text (not localised) so reports are easy to find and delete on the dashboard.
ns.TEST_ERROR = "VORTEX TEST ERROR - safe to delete (/vortex testerror)"

-- Actions the slash shortcuts share with their settings controls (no feature needs a typed command).
-- A harmless, clearly labelled Lua error to try the bug catcher and the uploader end to end; raised on the next
-- frame so it reaches the global error handler like any real addon error.
function ns.RaiseTestError()
    ns:Print(L.SLASH_TEST_ERROR)
    C_Timer.After(0, function() error(ns.TEST_ERROR, 0) end)
end

function ns.SetDebug(on)
    ns.debug = on and true or false
    ns:Print(L.SLASH_DEBUG, ns.debug and L.ENABLED or L.DISABLED)
end

--[[ /vortex report: the game writes the error log (VortexUIBugsDB) to disk only on a reload, logout or exit, so this
    reloads (tools/vui_reports.py and the Vortex Uploader read it then). /vortex report full first opens and measures
    every settings page in the game itself (text cuts, overlaps, off-screen parts; Core/DevDiag.lua). ]]
function Init.Report(full)
    if InCombatLockdown() then ns:Print(L.SLASH_REPORT_COMBAT) return end
    if full then
        ns.DevDiag:SetEnabled(true)
        ns:Print(L.SLASH_REPORT_FULL_START)
        ns.DevDiag:AuditPages(function() ns:Print(L.SLASH_REPORT_FULL_DONE) end)
        return
    end
    ns:Print(L.SLASH_REPORT_SAVING)
    C_UI.Reload()
end

-- Vortex's Layout mode: a box on every frame; drag to move, double-click to open its settings. Without
-- the Movers module (or in combat) Blizzard's Edit Mode opens instead.
function ns.OpenLayoutMode()
    local movers = ns:GetModule("Movers")
    if movers and movers.SetUnlocked and movers:IsEnabled() and not InCombatLockdown() then
        movers:SetUnlocked(true)
    else
        ns.EditMode:Open()
    end
end

-- /vortex <command> …; the page of a module opens by the module's own name.
local COMMANDS = {
    config = function() ns.Config:Toggle() end,
    settings = function() ns.Config:OpenBlizzardSettings() end,
    edit = function() ns.OpenLayoutMode() end,
    editmode = function() ns.EditMode:Open() end,
    profile = function(name)
        if name == "" then
            ns:Print(L.SLASH_PROFILE_CURRENT, ns.DB:GetProfileName())
        elseif ns.DB.sv.profiles[name] then
            ns.DB:SetProfile(name)
            ns:Print(L.SLASH_PROFILE_SET, name)
        else
            ns:Print(L.SLASH_PROFILE_MISSING, name)
        end
    end,
    reset = function()
        ns.Config:ResetPosition()
        ns:Print(L.SLASH_RESET_DONE)
    end,
    pin = function() -- (Vortex_UI_GroupFrames/Pinned.lua)
        local groups = ns:GetModule("GroupFrames")
        if groups and groups.PinTarget and groups:IsEnabled() then groups:PinTarget() else ns.Config:Show("GroupFrames") end
    end,
    testerror = function() ns.RaiseTestError() end,
    report = function(what) Init.Report(what:lower() == "full") end,
    install = function() ns.Config:RunSetupWizard() end,
    whatsnew = function() ns.ShowWhatsNew() end,
    diag = function() ns.Diag:Run(false) end,
    dev = function(rest) ns.DevDiag:Slash(rest) end, -- developer diagnostics (opt-in), see Core/DevDiag.lua
    debug = function() ns.SetDebug(not ns.debug) end,
    help = function()
        for line in (L.SLASH_HELP_TEXT .. "\n" .. L.SLASH_HELP_MORE):gmatch("[^\n]+") do ns:Print(line) end
        ns:Print(L.SLASH_HELP_REPORT)
        ns:Print(L.SLASH_HELP_REPORT_FULL)
    end,
}
for other, command in pairs({ [""] = "config", options = "config", move = "edit", layout = "edit", setup = "install", ["?"] = "help" }) do
    COMMANDS[other] = COMMANDS[command]
end

local function slash(msg)
    local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if COMMANDS[cmd] then return COMMANDS[cmd](rest) end
    for _, m in ipairs(ns.moduleList) do
        if m.key:lower() == cmd then
            if m.OnSlash and m:IsEnabled() then return m:OnSlash(rest:lower()) end
            return ns.Config:Show(m.key)
        end
    end
    ns:Print(L.SLASH_UNKNOWN:format(cmd))
    ns:Print(L.SLASH_HELP)
end

ns.TestSlash = slash -- the smoke harness drives sub-commands through this

ns.Events:On("ADDON_LOADED", Init, function(_, _, name)
    if name ~= ADDON then return end
    ns.Events:Off("ADDON_LOADED", Init)
    local inherited = ns.InheritSettings()
    ns.DB:Init()
    ns.Plugins:Boot()
    ns:InitializeModules()
    RegisterNewSlashCommand(slash, "vortex", "vui")
    RegisterNewSlashCommand(slash, "pui", "phoenix") -- (the old name's commands)
    Init.inherited = inherited
end)

ns.Events:On("PLAYER_LOGIN", Init, function()
    ns:EnableModules()
    ns.SafeCall(ns.Config.RegisterBlizzard, ns.Config)
    if Init.inherited then ns:Print(L.INHERITED) end
    local report = ns.Migrations.legacyReport
    if report then
        ns:Print(L.MIGRATION_DONE, report.imported)
        ns.Migrations.legacyReport = nil
    end
    if ns.WhatsNewDue(ns.DB.sv.global) then
        C_Timer.After(4, function() ns.Combat:Run("whatsnew", ns.ShowWhatsNew) end)
    end
end)
