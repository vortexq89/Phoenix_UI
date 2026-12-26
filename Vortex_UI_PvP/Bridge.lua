local _, private = ...
--[[ A Vortex UI plugin: shares Vortex_UI's private namespace. Vortex_UI sets VortexUI_Bridge only while
    its plugin loader (Core/Plugins.lua) calls C_AddOns.LoadAddOn, so nothing stays global. Turn the plugin on
    in Vortex > Plugins; loading this folder any other way is not supported. ]]
local ns = VortexUI_Bridge
assert(type(ns) == "table", "Vortex UI plugins are loaded by Vortex UI itself: /vortex > Plugins")
setmetatable(private, { __index = ns, __newindex = ns })
