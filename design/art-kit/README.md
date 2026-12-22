# Painted game-frame art (v10 to v11.2): kept here, not installed

Gold, silver and boss portrait frames, painted resource bars, class kits and panels, with the tables and paint
functions that drew them. Since the one-theme decision (t213 #5) no setting can turn this art on, so the addon no
longer ships it: about 185 MB of files and a 1,500-line table read into memory at every login (audit of 22 Dec 2026).

To bring it back: move `Media/*` to `Media/Art/`, the two Lua files to `UI/`, list them after `ArtKit.lua` in
`UI/UI.xml`, and give the player a switch (`General.artKit`). `UI/ArtKit.lua` still calls them when they are present.
