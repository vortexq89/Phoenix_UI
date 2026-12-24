-- Phoenix_UI luacheck config — WoW Retail 12.1.7 (TOC 120107, build 71263)
-- The `wow` std is GENERATED from the 12.1.7 client UI source (C API docs + mainline FrameXML +
-- GlobalStrings, Blizzard_Deprecated* excluded). Regenerate per patch: see tools/audit/README.md.
-- Any "accessing undefined variable" (W113) or "undefined field" (W143) on a Blizzard name means the
-- API does not exist in 12.1.7 -> fix the code, never whitelist it here.
stds.wow = dofile(".luacheck/wow_std_12.1.7.lua")
-- WoW Forever 1.60.1, generated the same way from the forever branch: `luacheck --std lua51+wowf .`
-- (tools/test.py runs every check for both games).
stds.wowf = dofile(".luacheck/wow_std_forever_1.60.1.lua")
std = "lua51+wow"
max_line_length = 140
max_cyclomatic_complexity = 30
codes = true

-- The ONLY globals Phoenix_UI may write: its SavedVariables, plus GetMinimapShape (the minimap-button
-- convention, defined only while the square minimap is on). Everything else lives on the addon namespace.
globals = {
  "GetMinimapShape",
  "PhoenixUIDB",
  "PhoenixUIDevDB", -- developer diagnostics (/pui dev, Core/DevDiag.lua)
  "PhoenixUIBugsDB", -- captured error reports (account-wide; read by the Phoenix Uploader app)
  "Phoenix_UIDB", "Phoenix_UIPerCharDB", -- legacy, read once by the migration then set to nil
  "PhoenixUISimDB", -- sim requests and results (account-wide; read by the Phoenix app)
  "PhoenixUISimResults", -- written by the Phoenix app into Sim/Results.lua; imported and cleared at login
  "PhoenixUI_QuestData", -- the load-on-demand Phoenix_UI_Data addon's tables (Phoenix_UI_Data/Data.lua)
  "PhoenixUI", -- the public plugin API (Core/API.lua, docs/PLUGIN_API.md)
  "PhoenixUI_Bridge", -- set only during Phoenix_UI's LoadAddOn("Phoenix_UI_Options") call (UI/Launcher.lua)
}

read_globals = {
  "LibStub", -- embedded in Libs/ (loaded first by Libs/Libs.xml)
  "BugGrabber", -- optional third-party error catcher (OptionalDeps); read only, see Core/Errors.lua
  -- set by <Script> blocks in Blizzard_Fonts_Shared/Shared/GameFonts.xml (not visible to the Lua-only std generator)
  "STANDARD_TEXT_FONT", "UNIT_NAME_FONT", "DAMAGE_TEXT_FONT", "NAMEPLATE_FONT", "NAMEPLATE_SPELLCAST_FONT",
}

ignore = {
  "212/self",   -- unused self in mixin methods
  "432/self",   -- script handlers named self inside widget constructors
  "212/_.*",    -- unused args prefixed with _
  "211/_.*", "213/_.*",
  "542",        -- empty if branch (explicit no-op)
}

exclude_files = {
  "Libs/**",           -- third-party embeds, linted upstream
  ".luacheck/**", "tools/**",
  "design/**",         -- kept source art, not part of the addon
  "uploader/**",       -- Go companion app; its testdata is a sample SavedVariables dump
}

-- The premade group helpers run on Retail only (feature lfgList): Blizzard's group finder does not load on WoW Forever.
files["Phoenix_UI_GroupFinder"] = { read_globals = { "PVEFrame", "LFGListFrame", "LFGListApplicationDialog",
  "LFGListSearchPanel_EvaluateTutorial" } }
-- Locale files and the changelog (tools/gen_changelog.py) are prose; long string lines are expected there.
files["Locales/*.lua"] = { max_line_length = false }
files["Core/Changelog.lua"] = { max_line_length = false }
-- Generated quest slices (tools/questdata/build_questdata.py): one packed string per map.
files["Phoenix_UI_Data/Quests_*.lua"] = { max_line_length = false }
files["Phoenix_UI_Data/NPCs_*.lua"] = { max_line_length = false }
