local _, ns = ...

--[[ Until 26 Dec 2026 this addon was called Phoenix UI, and the game keeps an addon's settings under its folder's name.
    The small Phoenix_UI folder that comes along has no code, only the names of those settings: the game reads them when
    it is loaded, which happens once, at the first login with no Vortex settings. They are copied, so the old file stays
    as it was. What is called "phoenix" inside them gets its new name in Core/Migrations.lua. ]]
local OLD = "Phoenix_UI"

-- true: settings came along. Runs before anything reads or makes its saved table.
function ns.InheritSettings()
    if VortexUIDB ~= nil or not C_AddOns.DoesAddOnExist(OLD) then return false end
    C_AddOns.EnableAddOn(OLD) -- (a character may have had the old addon switched off)
    if not C_AddOns.LoadAddOn(OLD) or type(PhoenixUIDB) ~= "table" then return false end
    local copy = ns.Util.DeepCopy
    VortexUIDB = copy(PhoenixUIDB)
    VortexUIBugsDB = copy(PhoenixUIBugsDB)
    VortexUISimDB = copy(PhoenixUISimDB)
    VortexUIDevDB = copy(PhoenixUIDevDB)
    return true
end
