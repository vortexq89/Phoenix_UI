local _, private = ...
--[[ Vortex_UI_Options shares Vortex_UI's private namespace. Vortex_UI sets VortexUI_Bridge only for the
    duration of its own C_AddOns.LoadAddOn call (UI/Launcher.lua), so every file here reads and writes the
    main addon's ns through this proxy and nothing stays global. Open the window with /vortex; loading this
    addon any other way is not supported. ]]
local ns = VortexUI_Bridge
assert(type(ns) == "table", "Vortex_UI_Options is loaded by Vortex UI itself: type /vortex")
setmetatable(private, { __index = ns, __newindex = ns })
