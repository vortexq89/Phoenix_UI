# AGENTS.md: working on Vortex UI

Instructions for any AI agent or contributor working in this repository. Read this first, then
`docs/ARCHITECTURE.md` (the contract), `docs/WINDOW_DESIGN.md` and `docs/SCREEN_DESIGN.md` (how it looks).
Scoped rules live in `.cursor/rules/*.mdc`.
Then `docs/BUILD_LOOP.md`: the standing brief for GUI and feature work (mission, the loop to follow each
session, the page checklist, the backlog and the log). Do one turn of that loop and log it.

## 1. Target

| | |
|---|---|
| Game | World of Warcraft **Retail**, Midnight; and **WoW Forever** (same Mainline UI, ARCHITECTURE §17) |
| Patch / TOC | **12.1.7 → `## Interface: 120107`**; Forever **1.60.1 → 16001** (`*_Forever.toc`, generated) |
| Build | **12.1.7.71586** (2026-12-18; over 71319 only `C_BattleNet.IsSelf` is new, unused by Vortex); Forever **1.60.1.71619** (2026-12-22; raid size 20 in Edit Mode, unused by Vortex) |
| Lua | 5.1 (WoW dialect) + 12.x natives (`string.startswith/endswith/split/trim`, `table.contains/count`, `math.clamp/round/lerp` …) |
| Not targeted | Classic (Era, Anniversary, Mists …), PTR (`wowt` — do not use PTR-only API) |

When a new patch ships: update the TOC number, regenerate the std (`tools/audit/README.md`), run luacheck, read the
wiki "Patch X API changes" page, and check every changed name against the code (`python3 tools/check_api.py`).

## 2. How to verify an API (never from memory)

In order of authority:
1. `Blizzard_APIDocumentationGenerated` in Gethe **wow-ui-source `live`** (12.1.7.71586), e.g.
   `rg -n 'Name = "SetTimerDuration"' $VUI_REF/wow-ui-source/Interface/AddOns/Blizzard_APIDocumentationGenerated`.
   The `SecretReturns`, `SecretArguments`, `SecretWhen*` and `HasRestrictions` fields tell you the Midnight behaviour.
2. FrameXML Lua for mixins/utils (`ActionBarActionButtonMixin`, `MenuUtil`, `Settings`, `TooltipDataProcessor`),
   but **only mainline files** (`$VUI_REF/mainline_files.txt`). `Classic/`, `Mists/`, `Cata/` subfolders do not exist on retail.
3. `api_dump.tsv` (`grep -P "\tName\t"`) for quick lookups, and the luacheck std.
4. warcraft.wiki.gg: *API change summaries*, *Patch 12.x.x/API changes*, *Secret values*. wago.tools for builds, CVars and DB2.

Anything only in `Blizzard_Deprecated*` (`.luacheck/deprecated_12.1.7.json`) is **unavailable**.
Never invent an API. If you can't find it in (1)–(3), it does not exist.

## 3. Hard rules (each one is a review blocker)

1. **No globals.** Only `VortexUIDB`, `VortexUIBugsDB` (error reports, `Core/Errors.lua`; shape fixed by `docs/BUG_REPORTS.md`), `GetMinimapShape` (square minimap convention) and, read once, the settings of the old name (`Core/Inherit.lua`) and the legacy SVs during migration. Every file starts with `local ADDON, ns = ...`. luacheck W111/W112/W121/W122 = fail.
2. **No taint.** Never assign to Blizzard globals or fields of Blizzard frames/tables, never replace Blizzard functions, never `SetScript` on Blizzard frames (use `HookScript`/`hooksecurefunc`). Protected frame changes only out of combat via `ns.Combat:Run`. See `.cursor/rules/taint-combat.mdc`.
3. **Secret-safe.** Treat health, power (non-player), auras, cooldowns, casts, unit names/GUIDs, threat and chat text as possibly secret. Use the display sinks; gate logic with `ns.Secret`. See `.cursor/rules/midnight-secrets.mdc`. Never read an aura to show it: in a fight, an encounter, a Mythic+ run and a PvP match `C_UnitAuras` raises an error or answers nothing (`Secret.AurasClosed()`; `tools/check_api.py` names the few files that may ask). One aura in its place, whole rows with an order, a limit or spells to leave out, bars and glows are shown through `ns.AuraSet` (UI/Auras/Set.lua); a button the game's aura container made is touched only when `Skin.Reachable(button)`, and nothing is anchored to a container or its buttons (the game refuses it unless the frame was made with `DisableUntrustedLayoutScriptsTemplate`, and an empty container is one unit wide). No `HookScript`/`SetScript` on a button of the game's aura container, by any helper: the game shows it by a secret and stops doing so once a script of an addon listens (25 Dec, seen in the game only: `Core/Corners.lua` asks `HasAnyForbiddenAspects` first). A frame the game keeps for itself (`IsForbidden()`, the shop and token windows) is asked nothing else. A page of rich text (`SimpleHTML`) answers `GetFontObject(tag)` with a font of its own that cannot be set on it again: the game's font is `Skin.PageFont(html, tag)`.
4. **Forbidden:** `COMBAT_LOG_EVENT(_UNFILTERED)`, `CombatLogGetCurrentEventInfo`, parsing combat-log chat, addon comms or `SendChatMessage` during lockdown, reading NPC IDs from GUIDs, `collectgarbage`, `EnumerateFrames`, disabling other addons, `loadstring` on user input outside the import path.
5. **No duplication.** Before you write a helper, search `Core/` and `UI/`. A second implementation of anything (event frame, timer wrapper, skin function, option widget, item-level lookup …) is a bug.
6. **Theme only.** No literal colours, font paths, sizes or backdrops in modules. Use `ns.Theme`/`ns.Skin`. See `.cursor/rules/ui-theme.mdc`.
7. **Localize.** User-visible strings use `L.KEY` from `Locales/enUS.lua`.
8. **Lint clean.** `luacheck .` returns 0 warnings for `Core/ UI/ Modules/ Locales/`.
9. **Errors and positions are owned.** Only `Core/Errors.lua` calls `seterrorhandler`, and it always chains to the previous handler (stand down when BugGrabber is present). Only the Movers module repositions Blizzard frames, only frames on its verified list (ARCHITECTURE §16), never an Edit Mode system. The one exception is the ActionBars module in Vortex mode: it parks Blizzard's action bars and holds their buttons in its own `SecureHandlerStateTemplate` headers. Addon code never calls `SetParent`/`SetPoint`/`Show`/`Hide`/`SetAttribute` on a Blizzard button; the layout is written as attributes on our header and applied by a restricted snippet (`SecureHandlerExecute`), out of combat only (ARCHITECTURE §13). Blizzard mode leaves the bars to Edit Mode. The UnitFrames module in Vortex mode is the second exception: it parks Blizzard's player, target, focus and boss frames (and arena frames only when Vortex arena frames are on), re-homes `TotemFrame` (a plain, non-secure frame that Blizzard's managed-frame system puts back on every show, so it is moved back at once, in combat too) and lends Blizzard's target/focus/boss spell bars to its cast anchors, out of combat through `ns.Combat:Run`; it parks only the units it draws, and gives the player cast bar back to UIParent when Edit Mode had locked it to the parked player frame; it never calls methods of Blizzard's unit buttons, and its own frames never compare, add or boolean-test a value that can be secret (ARCHITECTURE §13). The CastBars and Auras modules in Vortex mode are the third: they park `PlayerCastingBarFrame` (and the lent spell bars) and `BuffFrame`/`DebuffFrame` out of combat; auras live on Blizzard's `CustomAuraContainerTemplate` containers, whose buttons are only dressed in `initializeFrame` and later touched through `pcall` (ARCHITECTURE §13). The NamePlates module in Vortex mode only fades Blizzard's nameplate `UnitFrame` (alpha) and parents its own plain plates to non-forbidden base plates; it never writes fields onto Blizzard plate frames and never calls the restricted size APIs in combat (ARCHITECTURE §13). The GroupFrames module in Vortex mode parks `PartyFrame`, `CompactRaidFrameContainer` (and `CompactRaidFrameManager` only on request) out of combat; its buttons come only from its own `SecureGroupHeaderTemplate` headers, are sized in their restricted `initialConfigFunction` and made ahead of time out of combat, and every header attribute, size and place change goes through `ns.Combat:Run` (ARCHITECTURE §13). The Minimap and Chat modules (S13a) only tuck Blizzard's own minimap and chat buttons by reparenting them to a hidden frame and give them back the same way, and Chat re-anchors each chat frame's edit box above its own frame when asked (original points saved and restored); they never move or scale `MinimapCluster` or a chat frame (Edit Mode owns both; Minimap only fades the cluster and its zone text by alpha when the user asks, review 29), and Chat never writes chat globals. The Bags module in its Vortex view (S13b) reparents `ContainerFrameContainer` to a hidden frame (Blizzard view leaves it alone) and builds its own item buttons from `ContainerFrameItemButtonTemplate`; it only post-hooks Blizzard's open/close functions and `BankPanel`, and never moves or calls methods on Blizzard's own bag buttons beyond styling. The Quests module (S14) never moves or reparents `ObjectiveTrackerFrame` (an Edit Mode system): it restyles the tracker's font objects and, from `EndLayout` post-hooks, its title strings and bars; it changes the frame's width or caps its height only when the user set one (0 leaves Edit Mode's size), out of combat; it collapses it with Blizzard's own `SetCollapsed` out of combat and only fades it (alpha) in combat; its map pins are its own frames on the world map canvas and the minimap, added from post-hooks, never a data provider. The GroupFinder module (S15) only post-hooks the premade group list: it dims entries (alpha), adds its own child frames and tooltip lines, and never writes `LFGListFrame` fields, reorders or removes results, or calls `C_LFGList.ApplyToGroup`; real filtering goes through the game's own advanced filter (`C_LFGList.SaveAdvancedFilter`, only when the user changes a game filter); its sign-up helpers are `SecureActionButtonTemplate` click delegates to Blizzard's own buttons, started by the user's click or key, bound out of combat only. The S16 modules only post-hook or add their own frames: Damage Meter dresses entries from `InitEntry` post-hooks and leaves layout to Edit Mode; Combat Text writes `DAMAGE_TEXT_FONT` (General `UNIT_NAME_FONT`) once at load, globals only C reads, and its scroll areas pass amounts only to `SetFormattedText`; Item Level only post-hooks (inspect, flyout, merchant, loot, rolls, paper doll); Movers scales Blizzard's UI panel windows (`SetScale` only, out of combat, never an Edit Mode frame) and binds its unlock key to its own button with `SetOverrideBindingClick` out of combat; Quality of Life hides zone text, boss banners and boss emotes by unregistering those frames' own events (only the ones it removed are registered back, when off or outside its quiet scope) and, for boss fights, turns off only the sound CVars that were on, ledgered so they come back at the end of the fight or at the next login and its markers bar is its own secure macro buttons changed out of combat; Automation acts only from loot, gossip and popup events and `LowHealthFrame` `OnShow` post-hooks. The S18 additions follow it too: UnitFrames re-parents only the `SpellDiminishStatusTray` and `CcRemoverFrame` of Blizzard's arena member frames into its own frames (out of combat, never their methods beyond post-hooks, no fields written) and fades `TotemFrame` by alpha. The S17 additions follow the same rule: Quests' NPC pins are its own frames, its collector only reads (never parses a GUID); Minimap scales the windowed `WorldMapFrame` only, out of combat; Item Level and Skins fade Blizzard art (alpha) on the stats pane and toasts and add their own textures or child frames. Each game CVar has one owner page; other pages link to it. The Tracker (Cooldown Manager) module is the last: it never moves, sizes or reparents Blizzard's cooldown viewers (Edit Mode systems); it only re-anchors and sizes their plain item frames onto its own anchors from post-hooks, sets viewer alpha, and reads item fields such as `isOnGCD` only when they are plain (ARCHITECTURE §13).
10. **Game IDs are verified, never remembered.** Prefer runtime lookups (`C_Spell.GetSpellTexture`, `C_ChallengeMode.GetMapUIInfo`, `C_Texture.GetAtlasInfo`, `GetClassAtlas`) to literals. Any literal icon path, atlas, spell ID (tag the line `-- spellIDs: Name, Name`), `SOUNDKIT` key or enum fallback must pass `tools/check_ids.py`; after adding one, run `tools/ids/refresh.py` (wago.tools DB2 for the live build) and commit the snapshot.

## 4. Code style

* 4-space indent, double quotes, `local` everything, early returns, ≤140 columns.
* Names: modules `PascalCase` keys (`"Tooltip"`). Files `PascalCase.lua`. Locals/functions `camelCase`. Methods `PascalCase` (`M:OnEnable`, Blizzard convention). Constants `UPPER_SNAKE` on `ns.C`. Locale keys `MODULE_THING`. Internal messages `VUI_*`. Frame names (only when Blizzard requires one, e.g. `UISpecialFrames`) `VortexUI_<Thing>`.
* Cache hot globals in locals at file top only where profiling shows benefit (no blanket `local _G = _G` blocks).
* One responsibility per file. Module files are listed directly in `Modules/Modules.xml` (`<Module>.lua`, any helper files such as `Viewer.lua`); its options schema is `Vortex_UI_Options/Options/<Module>.lua`, listed in `Vortex_UI_Options/Vortex_UI_Options.toc` (the settings window is a separate load-on-demand addon).
* Comments explain *why* (especially every secret/taint workaround, with the API doc reference), to somebody who reads the file for the first time: no task or plan numbers, no other addon as the model (`tools/check_comments.py`).
* No dead code, no commented-out blocks, no `.bak`, no debug prints (use `ns:Debug()`, compiled out unless `/vortex debug`).

## 5. Module template

`Modules/Example/Example.lua`
```lua
local ADDON, ns = ...
local L = ns.L

local M = ns:NewModule("Example", {
    label    = "EXAMPLE",          -- L.EXAMPLE
    category = "utility",
    order    = 100,
    defaults = {
        enabled = true,
        scale   = 1,
        showText = true,
    },
})

function M:OnInitialize()
    -- one-time setup that needs self.db but creates nothing visible
end

function M:OnEnable()
    self.frame = self.frame or self:CreateFrame()
    ns.Events:On("PLAYER_ENTERING_WORLD", self, self.Refresh)
    ns.EditMode:Register(self.frame, { key = "Example", name = L.EXAMPLE, default = { point = "CENTER", x = 0, y = 0 } })
    self:Refresh()
end

function M:OnDisable()
    -- events are released by the core (ns.Events:OffAll(self)); revert visuals here
    if self.frame then self.frame:Hide() end
end

function M:OnSettingChanged(path, value)
    self:Refresh()
end

function M:CreateFrame()
    local f = CreateFrame("Frame", nil, UIParent)
    ns.Skin:Panel(f, "raised")
    f.text = f:CreateFontString(nil, "OVERLAY")
    ns.Skin:Text(f.text, "body")
    f.text:SetPoint("CENTER")
    return f
end

function M:Refresh()
    if not self.frame then return end
    self.frame:SetScale(self.db.scale)
    self.frame.text:SetShown(self.db.showText)
    self.frame:Show()
end
```

`Vortex_UI_Options/Options/Example.lua`
```lua
local ADDON, ns = ...
ns:RegisterOptions("Example", {
    { type = "header", label = "EXAMPLE_GENERAL" },
    { type = "range",  key = "scale", label = "SCALE", min = 0.5, max = 2, step = 0.05 },
    { type = "toggle", key = "showText", label = "EXAMPLE_SHOW_TEXT", desc = "EXAMPLE_SHOW_TEXT_DESC", keywords = "label" },
})
```

Then add `<Script file="Example\Example.lua"/>` to `Modules/Modules.xml` (in its category block), `Options\Example.lua` to `Vortex_UI_Options/Vortex_UI_Options.toc`, and the locale keys to `Locales/enUS.lua` (and every translation).

## 6. How to add a feature (checklist)

1. Does Blizzard already do it in 12.1.7 (Edit Mode, Cooldown Manager, damage meter, boss timeline, nameplate options)? If so, skin or configure it. Don't rebuild it.
2. Does it need combat data? Check every API's `Secret*` flags. If the feature needs logic on secret data, it can't be built. Say so and stop.
3. Find the owning module (ARCHITECTURE §2.1). Create a new module only if none fits.
4. Add defaults, the options schema and locale keys. No UI code in modules for options.
5. Implement with `ns.Events`, `ns.Combat`, `ns.Secret`, `ns.Skin`. No new frames for events.
6. `luacheck .` must be clean. Then run the in-game checklist (§7).
7. Update `docs/ARCHITECTURE.md` if you changed a contract. Add an entry to `CHANGES.md`.
8. Does it exist on WoW Forever? If not, tag the module or option rows with `feature = "…"` (`ns.FEATURES` in
   `Core/Flavor.lua`) so Forever hides it, and run `python3 tools/test.py`. After any TOC edit run
   `python3 tools/gen_tocs.py`; never edit a `_Forever.toc` by hand.

## 7. Testing

There is no headless WoW client, so testing has two layers:

**Static (agent can run):**
```bash
luacheck .                          # 0 warnings required (generated 12.1.7 std)
python3 tools/check_api.py          # methods/events/CVars/templates/atlases vs 12.1.7, forbidden patterns,
                                    # TOC/XML files exist with exact case, every .lua loaded exactly once
python3 tools/check_ids.py          # every icon path, atlas, spellID, SOUNDKIT and enum fallback vs the pinned 12.1.7 snapshot
python3 tools/check_locales.py      # enUS has every key used, and no unused or duplicate keys
lua5.1 tools/smoke/harness.lua .    # offline load: every file, boot events, every settings page, profiles, slash
python3 tools/journey.py retail     # one made-up player over nine logins (docs/BUILD_LOOP.md, turn 64)
python3 tools/follow.py retail      # does every sample in the settings follow its settings (docs/WINDOW_DESIGN.md)
python3 tools/windows.py retail --out DIR --check   # Blizzard's own windows in Vortex's look (docs/WINDOW_DESIGN.md; needs VUI_REF)
python3 tools/test.py               # all of the above for retail and WoW Forever, side by side (--quick while working)
```
`tools/test.py` is the gate: it runs on this machine, never on GitHub, which only stores the code (owner, 22 Dec 2026).
The harness uses permissive stubs: it proves the
load order and boot path, not in-game behaviour.
A frame with a script for keys (`OnKeyDown`, `OnKeyUp`, `OnChar`) has the keyboard by itself and takes every key while it is
shown: the script is set where the keys are wanted and taken away again with `EnableKeyboard(false)` (the game, 25 Dec 2026; the
offline game does the same, and "nothing takes the keyboard while it only stands there" walks every settings tab and Layout mode).
A check that passes is looked at once for why it passes. The sample check called 43 settings of the action bars followed because a
glow was drawn on one look and not on the next (25 Dec 2026): it now writes a setting back as it is first, and a sample that this
alone draws another way is named restless. A setting with nothing to show on a still sample goes into its `QUIET` list with the reason.

**In the game itself (Claude on the owner's PC since 24 Dec 2026, before every push):** the build is installed, the game reloaded, and
looked at: the data bar says "0 bugs" after login, the target frame shows buffs, the settings open, search, Before and Undo work,
`/vortex report full` then `/vortex report`, and `bugs/reports.md` says critical 0. Whatever the game refuses is first made an error of
the offline game too (the stand-ins under `tools/smoke/`), so the next one is found without the game. On 25 Dec this found, in one
evening, an announced feature that never worked there, seven errors at login and a search page nobody could read.

**In-game (human, before merge to main):** `/console scriptErrors 1`, BugSack optional, then:
* login / `/reload` / logout with all modules on, and again with all modules off → no errors
* toggle the module off and on in the config window → no errors, visuals revert/reapply
* combat: `/console taintLog 2` → `Logs/taint.log` shows no `Vortex_UI` blocked actions after a dungeon/BG
* secrets: `/console secretCombatRestrictionsForced 1` (and `secretEncounterRestrictionsForced`, `secretChallengeModeRestrictionsForced`, `secretPvPMatchRestrictionsForced`, `secretMapRestrictionsForced`, `addonChatRestrictionsForced`). Fight a dummy → no errors. Reset to 0 afterwards.
* Edit Mode: enter/exit, switch layouts, check positions persist
* profile export → import on a fresh profile → identical
* locale: `/console textLocale` (or a deDE/koKR client) → no missing glyphs (fallback fonts)

## 8. Git

* Work on feature branches off `rework` (until 2.0 ships), with small focused commits: `module: imperative summary`.
* Never commit generated noise outside `.luacheck/`.
* Do not push or open PRs unless the user asked for it explicitly.
