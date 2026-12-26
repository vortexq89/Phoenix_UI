# Vortex UI: architecture

Target: **WoW Retail 12.1.7** (`## Interface: 120107`) and **WoW Forever 1.60.1** (`## Interface: 16001`), which share the same
interface code (§17). No Classic code paths. This page is the contract: if the code and this page disagree, fix one of them in the
same change. How things look is in [WINDOW_DESIGN.md](WINDOW_DESIGN.md) and [SCREEN_DESIGN.md](SCREEN_DESIGN.md).

---

## 1. Headline decisions

1. **One addon, one namespace, zero globals.** Everything hangs off the private addon table `local ADDON, ns = ...`.
   The only globals are the SavedVariables, the `SLASH_*` strings created by Blizzard's `RegisterNewSlashCommand`, and
   `GetMinimapShape` (defined by the Minimap module in square mode; minimap-button libraries read it) and
   `ClickCastFrames` (the click-cast addons' shared table; Group Frames creates it only when no addon has).
2. **No Ace3 / no embedded third-party addons.** Kept libraries: `LibStub`, `CallbackHandler-1.0`, `LibSharedMedia-3.0` (12000005, interop), `LibEditMode` (current, our own movable frames). Everything else is replaced by our small core or by Blizzard APIs (`C_EncodingUtil`, `MenuUtil`, `C_Timer`, `hooksecurefunc`, `Settings`).
3. **Blizzard owns layout, we own looks.** Blizzard frames are positioned/sized by **Edit Mode**. Vortex modules *skin* and *augment* Blizzard frames (textures, fonts, colours, extra text). We do not move or replace protected frames. Our *own* frames (data bar, spell history) are registered with Edit Mode via LibEditMode. **One exception (2.0 S7): action bars.** In Vortex mode (the default) the ActionBars module owns its bars: Blizzard's bars are parked and their buttons live in Vortex secure headers laid out by restricted snippets (§13); Blizzard mode hands the bars back to Edit Mode. **Second exception (2.0 S8): unit frames.** In Vortex mode (the default) the UnitFrames module draws its own secure unit buttons for player, target, target of target, focus, focus target, pet, boss 1–5 and (opt-in) arena 1–5, and parks Blizzard's frames (§13); Blizzard mode keeps the game's frames and only skins them. **Third exception (2.0 S9): cast bars and player auras.** Vortex mode draws plain (non-secure) cast bars and replaces the player's Edit Mode cast bar, and shows the player's buffs, debuffs and weapon enchants on Blizzard's addon aura containers (`CustomAuraContainerTemplate`), parking `BuffFrame`/`DebuffFrame` (§13); Blizzard mode skins the game's frames. **Fourth exception (2.0 S11): group frames.** Vortex mode draws party, raid, main tank/assist and pet frames from its own secure group headers and parks Blizzard's party and compact raid frames (§13); Blizzard mode restyles the game's compact frames. **Nameplates (2.0 S10)** are not an exception: Vortex draws its plates as plain frames parented to the game's (non-forbidden) base plates and only fades Blizzard's `UnitFrame` out; size and click area go through the game's own nameplate size API out of combat (§13).
4. **Display-only combat UI.** Under Midnight secret values we never do maths/comparisons on combat data. We hand possible secrets straight to display sinks (`FontString:SetFormattedText`, `Texture:SetTexture`, `UnitHealthPercent` with `CurveConstants.ScaleTo100`) and never test them.
5. **Declarative options.** Each module declares an options schema once (`Vortex_UI_Options/Options/<Module>.lua`). The same schema drives its config page and the search index. Defaults live on the module.
6. **One theme.** Every pixel goes through `ns.Theme` tokens and `ns.Skin` primitives. No module hard-codes a colour, font path or border.
7. **One SavedVariables owner (`ns.DB`)** with profiles, a schema version, and ordered migrations, including a one-shot import of the legacy `Phoenix_UIDB`.

---

## 2. Folder layout

```
Vortex_UI/                     the main addon: loads at login
├─ Vortex_UI.toc               the file list; order = Libs, Locales, Core, UI, Modules, Core/Init.lua
├─ Vortex_UI_Forever.toc       GENERATED for WoW Forever by tools/gen_tocs.py (§17); so is every other *_Forever.toc
├─ Core/                        namespace, events, combat queue, secrets, saved settings, profiles, theme, skin primitives,
│                               corners, icons, media, error catcher, plugins and the public API
├─ UI/                          widgets (UI/Widgets), animation, glows, portraits, spec icons, the launcher
├─ Modules/                     the five that are always there: General, CombatText, Quality, Bugs, Movers
├─ Locales/                     ten languages, every text in each
├─ Media/                       fonts, bar textures, shapes and masks, icons, window backgrounds, logo
├─ Libs/                        LibStub, CallbackHandler, LibSharedMedia, LibEditMode
├─ Vortex_UI_<System>/         one addon folder per system (action bars, unit frames, chat ...), loaded only while it is on
├─ Vortex_UI_Options/          the settings window, loaded when it is first opened: Config (window, pages, search, Home,
│                               profiles), Options (one list of settings per module), Previews (drawn by the modules' own code)
├─ Vortex_UI_Data/             quest and NPC facts, loaded on demand
├─ tools/                       checks, picture tools, generators; docs/; uploader/ (the Vortex app for Windows)
```

Every `Vortex_UI_<System>` folder starts with `Bridge.lua`, which hands it Vortex's private table; the bridge global lives only
while the folder loads. File names are **case-exact**. Picture files are never edited by hand: each comes from a script in
`tools/media/`.

### 2.1 Modules

| Module (key) | Replaces legacy | What it does |
|---|---|---|
| `General` | Init theme/fonts | Theme preset and accent, fonts, bar texture, reduce motion (locked on) |
| `Skins` | Skins/* | Game menu, popups and ready check, applied lazily |
| `ActionBars` | ActionBars | Vortex-owned secure bars 1–8, pet, stance and an item bar (layout, paging, visibility/fade, Layout-mode positions), button shapes/borders/glows, range/power/unusable tints, hotkey/macro/count text, extra/zone/vehicle-exit, micro and bag menus; Blizzard mode keeps Edit Mode bars (`ActionBars.lua` pure layout + drivers, `Bars.lua` secure engine, `Buttons.lua` styling hooks, `Extras.lua`) |
| `UnitFrames` | UnitFrames (`UnitFrames.lua` core/tags/colours/geometry, `Build.lua` frame parts and layout, `Update.lua` secret-safe updates, `Auras.lua` buffs, debuffs and the arena class icon, `Picks.lua` indicators, `Spawn.lua` secure buttons/events/parking/test, `Blizzard.lua` 1.x skin for Blizzard mode) | Vortex-owned player/target/ToT/focus/focus-target/pet/boss/arena frames; Blizzard-frame skin fallback |
| `GroupFrames` | RaidFrames (`GroupFrames.lua` saved shape/size profiles/pure header-attribute helpers/lifecycle, `Headers.lua` secure group headers/button init/parking/movers/events, `Update.lua` group-only parts (phase, private auras, power by role), `Samples.lua` made-up groups for the test and the settings (sorted, named and filtered like the real ones), `Auras.lua` every aura on a button (debuffs, dispel, defensives, the six indicators), `Spells.lua` your spells in their places, `Blizzard.lua` 1.x skin) | Vortex-owned party/raid/main tank/pet frames on secure group headers; compact-frame skin fallback |
| `CastBars` | CastBars (`CastBars.lua` defaults/helpers/interrupts, `Bar.lua` bar parts and geometry, `Update.lua` secret-safe cast updates and samples, `Spawn.lua` holders/movers/events/parking/test, `Extras.lua` GCD and swing timer, `Blizzard.lua` 1.x skin) | Vortex-owned player/target/focus/pet/boss/arena cast bars; Blizzard-bar skin fallback |
| `Auras` | Buffs (`Auras.lua` defaults and layout helpers, `Containers.lua` aura containers/parking/private anchors/test, `Sounds.lua` a sound when a picked spell comes, stacks or ends, `Blizzard.lua` 1.x skin) | Player buffs/debuffs/weapon enchants on aura containers; BuffFrame/DebuffFrame skin fallback |
| `NamePlates` | NamePlates (`NamePlates.lua` saved shape/colours/pure helpers/CVars/size/contexts, `Plate.lua` plate parts and layout, `Auras.lua` debuffs, buffs and indicators, `Update.lua` secret-safe updates/live plates/samples/test, `Blizzard.lua` 2.0 restyle) | Vortex-drawn enemy/friendly plates (health, cast bar from the CastBars engine, tags, auras, indicators, highlights, execute, threat, per-zone styles), Mythic+ enemy forces per mob (`C_ScenarioInfo.GetUnitCriteriaProgressValues`, shown through `C_StringUtil`); Blizzard-plate restyle fallback |
| `Tooltip` | Tooltip, idTip | Skin, cursor anchor, class/quality borders, target/role/ID lines, Mythic+ rating |
| `Chat` | Chat | Clickable URLs with a copy popup, copy-chat window, typed-line history (arrow keys, kept across reloads in `global.history`), Shift/Ctrl wheel scrolling |
| `Minimap` | Maps | Square mask, zone text, coordinates; LibDBIcon button bin (addon-owned buttons only); shows the Edit Mode size and opens Edit Mode (size is never written by Vortex) |
| `DataTexts` | General/_Stats | Edit Mode movable bar: FPS, latency, speed, durability, gold, clock, bug count, bag space, item level, friends, guild, mail; `order` is a comma list normalised by `M:Order()` |
| `ItemLevel` | _Itemlevel, _BagIlvl | Item level on the character sheet and bags |
| `Bags` | (new) | The bag and the bank window by category (your own too), the look of every item slot, upgrade arrows, marks (below); in the game's own windows post-hooks and weak side tables |
| `Automation` | General automation | Repair, sell junk, invites, duels, resurrections, BG release, DELETE fill, cinematics |
| `AFK` | _AfkCam | AFK screen |
| `MythicPlus` | Mythic+ | Run timer overlay (`Timer.lua`: chest thresholds, forces, boss splits, deaths, personal bests in `global.best`; Edit Mode frame), auto-insert keystone, new-key report |
| `PvP` | Misc PvP | Safe queue, TAB targets players, `/gg` |
| `Tracker` | Auras & Cooldowns (1.x skin; key kept for saved settings) (`Tracker.lua` defaults/pure grid, stack, list and visibility helpers/state/event fan-out/Test, `Viewers.lua` Blizzard viewer items re-laid on Vortex anchors, styling, glows, keybinds, claims, movers, `Custom.lua` three custom bars, `Samples.lua` the samples of Test and of the settings, `Reminders.lua` pre-pull reminders) | Cooldown Manager: Blizzard's Essential/Utility/Buff icon/Buff bar viewers in Vortex style and layout (grid, overflow, keep-in-place, Edit Mode or mover placement), proc and ready glows, desaturation, GCD swipe, keybinds, visibility and spec rules; three secret-safe custom bars for spells, items and trinkets; out-of-combat reminders. Separate from `Auras` (every buff and debuff on you) |
| `CooldownText` | CooldownTracker CooldownText | Vortex font and color on Blizzard countdown numbers; `M:Claim(cooldown, on)` hands a countdown to another module (one owner per number) |
| `SpellHistory` | CooldownTracker SpellTracker | Player-only recent casts strip |
| `Encounters` | (new, 2.0 S1) | `C_EncounterTimeline` events as Vortex bars (`Bars.lua`), `ENCOUNTER_WARNING` as a Vortex banner (`Warnings.lua`), pull (`C_PartyInfo.DoCountdown`) and break (DBM/BigWigs "D5" BT message) timers, countdown voice, BigWigs bar style (`BigWigs.lua`, public `BigWigsAPI:RegisterBarStyle`). Owns `encounterTimelineEnabled`/`encounterWarningsEnabled` while it draws (player's values kept in `global.cvars`, restored on hand-back); stands down when BigWigs or DBM is loaded. Secret event fields only reach SetText/SetTexture |
| `Sim` | (new, 2.0 S2; export format after simc-addon, Unlicense) | SimulationCraft through the Vortex app. `Export.lua` (`ns.SimExport`): profile header (DB2 spec/profession tokens, `C_Traits.GenerateImportString`, omnium system 48) and SimC item options from plain links; item key = itemID + sorted bonus IDs. `Sim.lua`: paperdoll/bag gear, selection, `Prepare` writes one request per character into SV `VortexUISimDB`; the app answers in `Sim\Results.lua` (`VortexUISimResults`, data only), imported on login into SV (last 10 per character). `ItemResult(link)` feeds the Tooltip line and the Bags arrow (`VUI_SIM_RESULTS`). Contract fixtures shared with `uploader/` tests |
| `CombatText` | MSBT | Blizzard floating combat text settings in one page |
| `DamageMeter` | Detail-Skin | Skin for `Blizzard_DamageMeter`, optional one-click Details! style |
| `Quality` | Talkhead, Errors | Talking head, error filter, achievement screenshots, Cooldown Manager toggle |
| `Bugs` | — (BugGrabber/BugSack style) | Error catcher UI: viewer, chat notice, sound, minimap/compartment indicator, upload info (§15) |
| `Movers` | MoveAny (partial) | Move/scale/fade a verified list of Blizzard frames Edit Mode does not manage (§16) |

---

## 3. Core and event bus

```lua
-- Core/Namespace.lua
local ADDON, ns = ...
ns.name, ns.version = ADDON, C_AddOns.GetAddOnMetadata(ADDON, "Version")
ns.L = ns.L or {}          -- filled by Locales
```

`ns.Events` (Core/Events.lua) owns one hidden frame for game events, one frame per owner and unit pair for unit events, and a registry for internal messages:

```lua
ns.Events:On("PLAYER_ENTERING_WORLD", owner, handler)       -- game event, handler(owner, event, ...)
ns.Events:OnUnit("UNIT_HEALTH", owner, handler, "player")   -- RegisterUnitEvent under the hood
ns.Events:Off("PLAYER_ENTERING_WORLD", owner)
ns.Events:OffAll(owner)                                     -- used by Module:Disable()
ns.Events:Fire("VUI_PROFILE_CHANGED", profileKey)           -- internal message (VUI_ prefix)
ns.Events:Listen("VUI_PROFILE_CHANGED", owner, handler)
```

Rules:
* The frame unregisters an event when its last handler leaves.
* `COMBAT_LOG_EVENT*` registrations raise an error (forbidden in 12.x).
* Handlers run through `ns.SafeCall` (`xpcall` with `geterrorhandler()`, so BugSack and BugGrabber see them). One broken handler never stops dispatch.
* Owners added while their event is being dispatched take effect after that dispatch.
* Internal messages: `VUI_PROFILE_CHANGED(name)`, `VUI_SETTING_CHANGED(moduleKey, path, value)`, `VUI_THEME_CHANGED`, `VUI_MODULE_STATE(moduleKey, state)`, `VUI_COMBAT_END`.

`ns.Secret.IsSecret` is `issecretvalue`; every secret check goes through it.
`ns.Combat:Run(key, fn, ...)` runs now if out of combat, else once at `PLAYER_REGEN_ENABLED`, de-duplicated by key. `ns.Combat.CVarAccessors` builds get/set pairs for CVar options whose writes wait for combat to end.

---

## 4. Module registration and enable/disable contract

```lua
local _, ns = ...
local M = ns:NewModule("Tooltip", {
    label    = "TOOLTIP",           -- locale key
    category = "interface",         -- sidebar group
    order    = 40,
    icon     = "tooltip",           -- ns.Icons name (defaults to the lower-cased module key)
    requires = { },                 -- module keys that must be enabled first
    defaults = { enabled = true, anchor = "CURSOR", showIDs = true, … },
    reloadOnToggle = false,         -- true only when disabling cannot be undone (e.g. secure hooks)
    loadWhen = nil,                 -- optional fn() -> bool (e.g. addon loaded, class)
})

function M:OnInitialize() end      -- once, after DB ready. No frames shown, no events.
function M:OnEnable() end          -- create/attach, register events, apply settings
function M:OnDisable() end         -- revert visuals, OffAll events (core does OffAll automatically)
function M:OnSettingChanged(path, value) end  -- live update; default = self:Refresh()
function M:Refresh() end           -- re-apply whole module from self.db
function M:OnProfileChanged() end  -- default = Disable/Enable or Refresh
```

* `self.db` is the module's slice of the active profile; `self.global` the module's account-wide slice.
* The module manager enables modules in dependency/`order` order at `PLAYER_LOGIN`, each inside `xpcall`. A failing module is marked `errored`, shown in the config window with its error, and the others continue.
* Runtime toggle: `ns:SetModuleEnabled(key, bool)`. If `reloadOnToggle` is set, the window shows a "Reload required" badge and offers `C_UI.Reload()`.
* Hooks: `hooksecurefunc` cannot be removed, so every hook body starts with `if not M:IsEnabled() then return end`. Every visual change keeps the original value so `OnDisable` can restore it (`ns.Skin:Restore(frame)`).
* Modules talk to each other only through `ns.Events` messages or a module's documented public API (`ns:GetModule("ItemLevel"):GetItemLevel(link)`); never through each other's locals.

---

## 5. SavedVariables, profiles, migrations

### 5.1 TOC
```
## SavedVariables: VortexUIDB, VortexUIBugsDB, VortexUIDevDB, VortexUISimDB
```
**The old name.** Until 26 Dec 2026 the addon was `Phoenix_UI`, and the client keeps saved settings by the folder's name. The
load-on-demand folder `Phoenix_UI` ships without code and lists the old names (`PhoenixUIDB` … and the 11.x tables `Phoenix_UIDB`,
`Phoenix_UIPerCharDB`). `Core/Inherit.lua` loads it once, when there are no Vortex settings yet, and copies them; migration 13 gives
the names inside them their new form. The value "phoenix" lives on only as a colour theme (`Core/Theme.lua`). `!PUI1!` and `!PUI2!`
strings, the game layout and the macros made under the old name are still recognised.

### 5.2 Shape
```lua
VortexUIDB = {
  schema   = 1,                      -- bumped by migrations
  global   = { modules = { <key> = {…} }, ui = { windowPos, lastPage, … } },
  profiles = { ["Default"] = { modules = { <key> = { enabled = true, … } }, theme = {…} } },
  profileKeys = { ["Name - Realm"] = "Default" },
  specProfiles = { ["Name - Realm"] = { enabled = true, [specIndex] = "Healer" } },
}
```
* **Defaults are not stored.** `ns.DB` applies the module `defaults` via metatables. Only diffs are written, which keeps SavedVariables small and makes default changes ship to users.
* **Never store secret values** (they are saved as `nil`). `ns.DB:Set` asserts `not issecretvalue(v)`.
* Profile ops: `NewProfile` (optionally copying), `RenameProfile`, `DeleteProfile`, `ResetProfile`, `SetProfile`, and a per-specialization auto switch.

### 5.3 Import/export
`ns.Profiles:Export()` → `"!VUI1!" .. EncodeBase64(CompressString(SerializeCBOR(payload)))`, all through `C_EncodingUtil`.
The payload is `{ v, schema, addon, name, profile }`. Import checks the prefix and schema, lists the modules it contains, keeps only known modules, and saves under a free name (`Name (2)` when taken). There is no comms-based sharing (comms are blocked during lockdown).

### 5.4 Migrations
`Core/Migrations.lua` holds an ordered list `{ version = n, run = function(db) … end }`. On `ADDON_LOADED` the core runs every migration with `version > db.schema` inside `xpcall`.

**Legacy importer (migration 1):** if `Phoenix_UIDB` exists, map the known keys (see the table below), copy the profile names, then `Phoenix_UIDB = nil`. Unknown keys are dropped; chat reports how many settings were imported.

| Legacy (Phoenix_UIDB.profiles[*]) | New |
|---|---|
| `general.theme`, theme colour keys | `theme.preset`, `theme.accent` |
| `actionbars.*` (hotkeys, macros, range, flash) | `modules.ActionBars.*` |
| `unitframes.*`, `castbars.*`, `nameplates.*` (cosmetic keys only) | matching modules |
| `tooltip.*` + `idtip.*` | `modules.Tooltip.*` |
| `chat.link`, `chat.copy`, `chat.history.enabled` | `modules.Chat.urls/copyButton/keepHistory` (the switch only: stored received lines are not imported, 2.0 keeps typed lines) |
| `maps.minimap.*` | `modules.Minimap.*` |
| `general.autorepair/autosell/…` | `modules.Automation.*` |
| `mythicplus.enabled/showTimer/showObjectives/deathTracker` | `modules.MythicPlus.enabled/timer/timerForces+timerBosses/timerDeaths` (timer scale, position and colours are Edit Mode and theme now; `enhanceKeystones`, `autoGossip` have no counterpart) |
| MSBT / CooldownTracker PartyCD / MoveAny / PGF / BuffOverlay blobs | **not migrated** (features removed) |

**Migration 2 (style specs):** flat 2.0 keys move into the style specs added in 2.1 (`Mg.MOVES`):
`NamePlates.textSize → health.size`, `ActionBars.fontSize → hotkey.size`, `Auras.durationSize → duration.size`,
`Auras.countSize → count.size`, and (step 3, which re-runs the same idempotent move) `GroupFrames.nameSize → name.size`.
Imported export strings with an older `schema` get the same upgrade (`Migrations:UpgradeProfile`); `ns.C.SCHEMA`
is always the last step's version, and strings from a newer schema are refused. Only values saved in the profile move (defaults are not stored), and the old key is removed.

---

## 6. Localization

* `Locales/enUS.lua` defines the base table: `ns.L = setmetatable({ KEY = "English text", … }, { __index = function(t, k) return k end })`.
* Other locale files return early unless `GetLocale()` matches, and only override keys. Every shipped translation
  defines every enUS key with the same format specifiers, `\n` and colour codes (`check_locales.py`, harness "locales").
  Lua's `format` has no positional arguments, so a translation must keep the `%s`/`%d` order of the English text.
* koKR/zhCN/zhTW: `Media:Font` returns `STANDARD_TEXT_FONT` (bundled fonts have no CJK glyphs); ruRU hides fonts without
  Cyrillic from the pickers and swaps them for Roboto.
* Code uses **keys**, never inline English: `L.TOOLTIP_SHOW_IDS`. Option schema `label`/`desc` fields are locale keys.
* Fonts must support the client locale. `ns.Theme:Font(role)` falls back to Blizzard `STANDARD_TEXT_FONT` / `UNIT_NAME_FONT` on koKR/zhCN/zhTW (the bundled Latin fonts lack CJK glyphs). On ruRU the pickers only list fonts whose subset covers А–я (`cyrillic = true` in `Core/FontData.lua`); Cinzel is only used for the Latin "VORTEX" wordmark.

---

## 7. Theme system (one, shared)

`ns.Theme` holds **tokens**. `ns.Skin` turns tokens into visuals. Modules only call `ns.Skin` and `ns.Theme:Color("token")`.

```lua
ns.Theme:Color("bg.base")        -- returns r,g,b,a
ns.Theme:Font("body")            -- returns path, size, flags (locale-aware)
ns.Skin:Panel(frame, "raised")   -- background + 1px border + optional accent edge
ns.Skin:Button(btn, "primary")
ns.Skin:StatusBar(bar, "health") -- texture + background + border; never reads values
ns.Skin:Icon(tex)                -- crop 0.08–0.92 + border
ns.Skin:Text(fs, "label")        -- font + colour + shadow
ns.Skin:Restore(frame)           -- undo (module disable)
```

### 7.1 Media
`Core/FontData.lua` and `Core/TextureData.lua` are generated (`tools/media/gen_fonts.py`, `gen_textures.py`) and
list every bundled font and statusbar with its saved key, LibSharedMedia name ("Vortex …"), family/weight or style
group. `Core/Media.lua` registers them with LSM when it is present, adds the Roboto/Inter/Cinzel core set and
answers `Media:Font(key)`, `Media:Bar(key)` and `Media:List(kind)` (items carry the path and group heading the
pickers need for live samples). `tools/check_api.py` verifies every file exists, has a licence and that no key or
name is used twice. Licences and sizes: `Media/Fonts/FONTS.md`.

### 7.2 Style specs
`Core/Style.lua` defines the per-module look as plain tables stored in the profile:
`Style.Text(size)` (font, size, outline, shadow, colour, anchor, x, y, show), `Style.Border` (style theme / none /
pixel / solid / thick / inset / shadow / glow / ember, size, colour, shadow auto / none / soft / hard / glow),
`Style.Background` (alpha, colour, style solid / gradient / glass) and `Style.Icons` (size, spacing, zoom, growth).
Style `theme` follows Appearance & General (`theme.borderStyle`, `borderSize`); `theme.borderColor` and
`theme.glowColor` override the `border.black` and `accent.glow` tokens, and `theme.shadowAlpha` sets shadow depth.
`colour = false` means "follow the theme token", so presets keep working. `ns.Opt.Text/Border/Background/Icons`
build the matching option rows (a font row with a cog for size/outline/shadow/colour/position, and so on), and
`ns.Skin:TextSpec/Place/BorderSpec/Backdrop/IconZoom` apply a spec to a frame. Modules style their frames through
these helpers only, which is what lets the previews reuse the same code.

A text that shows players' names wears a font family, so a Russian, Korean or Chinese name is never a row of boxes: the chosen
face for Latin letters, a Vortex face or the game's for Cyrillic, the game's own for the rest. `TextSpec(fs, spec, "unit")`
does it by itself; any other text with names says `ns.Skin:Names(fs)` after every `SetFont` (`Core/Fonts.lua`).

Presets change the accent family over one shared dark surface palette: **Vortex Ember** (default), **Frost**, **Fel**, **Arcane**, **Class** (`C_ClassColor.GetClassColor`) and **Custom** (`theme.custom = { r, g, b }`). Changing a preset fires `VUI_THEME_CHANGED`, and every skinned object re-applies from tokens (registry of weak-keyed skinned objects).

---

## 8. Blizzard Settings registration

* `Settings.RegisterCanvasLayoutCategory(landingFrame, "Vortex UI")` + `Settings.RegisterAddOnCategory(category)` (UI/Launcher.lua). The landing canvas is themed: logo, short text and an **Open Vortex UI** button.
* `/vortex settings` → `Settings.OpenToCategory(category:GetID())`.
* Addon Compartment: `AddonCompartmentFrame:RegisterAddon({ text, icon, notCheckable, func, funcOnEnter, funcOnLeave })` with a themed tooltip. There is no `## AddonCompartmentFunc` global.
* Slash (Core/Init.lua): `RegisterNewSlashCommand(handler, "vui", "vortex")`. Sub-commands: none/`config`, `settings`, `edit`, `profile [name]`, `reset`, `debug`, `<module key>`.
* Opening the config window in combat is allowed (it is not protected). Any setting that touches protected state queues through `ns.Combat:Run` and shows an "out of combat" badge.

---

## 9. The settings window

`Vortex_UI_Options`, frame `VortexUI_Config`, built on first open, closes with Escape. Position, size and scale are saved in
`global.ui` (`/vortex reset` clears them). Look and measures: [WINDOW_DESIGN.md](WINDOW_DESIGN.md).

* **Sidebar** (`Config/Groups.lua`): every module and page sits in exactly one group.
* **Search** (`Config/Search.lua`): indexes every row (label, description, keywords, module, group) and the rows inside cogs, with a
  list of players' words (hp, cd, np, m+, ilvl). A result opens its page and tab, scrolls to the row and lights it.
* **Pages** (`Config/Renderer.lua`): a header that stays put (`PageHeader.lua`), the element chips (`Elements.lua`) and the live
  preview (`PreviewCard.lua`) under it, and one column of sections that scrolls (`Sections.lua`, their rows in `Rows.lua`).
  `Values.lua` is what a row reads and writes: its value, default, undo, the simple view. These files share `Config.Page`.
* **Rows**: a page is a list of rows, no interface code. Types: `tab`, `header`, `group` (a small heading inside a
  section), `preview`, `scope`, `toggle`,
  `range`, `select`, `font`, `texture`, `style`, `color`, `colors`, `chips`, `key`, `input`, `button`, `description`, `custom`.
  Per row: `key` or `get`/`set`, `label`, `desc`, `keywords`, `disabled = fn(m)`, `hidden = fn(m)`, `reload`, `combat` (applies after
  combat), `feature`, `cog = { ... }`. Keys with `@` belong to the element picked in the `scope` row and can be copied to all.
  `gate = true` on the first toggle under a header makes it the card's switch.
* **Live updates:** controls write through `ns.DB:Set(module, path, value)`, which calls `module:OnSettingChanged()` and fires
  `VUI_SETTING_CHANGED`.
* **Previews** (`Previews/*.lua`): `ns.Previews:Register(kind, { module, height, build(stage, m) })`. Plain frames with sample data,
  dressed by the module's own style methods; no secure templates and no unit tokens. `P.Hot` makes a part clickable: it opens the
  settings of that part. `wears = fn(key)` says what the sample puts on while the setting with that key is being changed
  (`stage.touched`): a ready check, a dead player, the resource bars. `tools/follow.py` checks that every setting shows.

## 10. Edit Mode support

* Our movable frames register through `ns.EditMode:Register(frame, { name = L.X, default = { point = "CENTER", x = 0, y = 0 }, settings = { … } })`. This wraps **LibEditMode** (`AddFrame`, `AddFrameSettings`, layout callbacks). Positions are stored **per Edit Mode layout** in `global.layouts[layoutName][frameKey]`, so they follow the user's Blizzard layout switches.
* Blizzard frames: we never call `SetPoint` on frames managed by `EditModeManagerFrame`. Action bars in Vortex mode are the exception: their buttons are re-parented by a restricted snippet into Vortex headers, and the headers are placed by Layout mode (Movers store delegate, `modules.ActionBars.bars.<key>`), not Edit Mode. Edit Mode's own bar settings (e.g. number of buttons shown) can still hide buttons. Size and position settings for Blizzard systems are left to Edit Mode. Our config page links to it with an "Open Edit Mode" button (`ShowUIPanel(EditModeManagerFrame)` out of combat).
* Unit frames in Vortex mode are the second exception: Blizzard's player, target, focus and boss frames are parked (events off, hidden, re-parented to a hidden frame out of combat); the Vortex frames are placed by Layout mode (store delegate saving into `modules.UnitFrames.units.<key>`). Blizzard's target, focus and boss cast bars are lent to each Vortex frame's cast anchor in Blizzard cast bar mode; in Vortex mode (S9) Vortex bars use the anchors and the player's Edit Mode cast bar is parked. Vortex buff/debuff blocks (S9) move in Layout mode, not Edit Mode (`BuffFrame`/`DebuffFrame` are parked).
* LibEditMode's `layout` callback re-applies our positions when the user switches layouts.
* Every frame registered this way is also a Vortex Layout mode box (Movers key `em.<key>`, review 28): the same
  saved place, written from either mode; Layout mode adds the frame's scale and opacity (offsets saved in UIParent
  units, `ui = true`) unless the caller passes `noScale` / `noAlpha` (data text panels have their own). `active()`
  hides the box while the frame's feature is off, `preview(unlocked)` puts up a sample (encounter bars, warnings).

---

## 11. Visual design

See [WINDOW_DESIGN.md](WINDOW_DESIGN.md) (settings window) and [SCREEN_DESIGN.md](SCREEN_DESIGN.md) (game screen). Colours, fonts,
corners and textures are tokens of `Core/Theme.lua`; seven themes set them (`Config/Presets.lua`). Motion runs through `ns.Anim`, one
shared OnUpdate that only runs while something moves; Reduce motion skips it.

---

## 12. Cross-cutting rules (summary; details in `.cursor/rules`)

* **Taint:** never assign to Blizzard globals or fields on Blizzard tables/frames, never replace Blizzard functions, only `hooksecurefunc`/`HookScript`. Protected operations go through `ns.Combat`.
* **Secrets:** treat combat-related API returns as possibly secret. Use the display sinks. Test with `ns.Secret.IsSecret` before any comparison.
* **Performance:** event-driven. OnUpdate only while something is animating or visible and time-dependent, and throttled (the cast timer runs at 20 Hz). No allocation or `SetFont` in per-event paths such as `UNIT_HEALTH`; style once, then update values. No `collectgarbage`. Create frames lazily.
* **Lint:** `luacheck .` must be clean with the generated 12.1.7 std (`.luacheckrc`).

---

## 13. How each system works with the game

* **No `Core/Settings.lua`.** Boot and slash live in `Core/Init.lua` (loaded last from the TOC so every module is registered); the Blizzard landing page and compartment entry live in `UI/Launcher.lua`, which stays in Vortex_UI so they work before the settings addon is loaded.
* **Positions:** Edit Mode owns layout. Vortex-owned frames that belong in Edit Mode (data bar, spell history) register with LibEditMode and are stored per Edit Mode layout. The Movers module (§16) positions only a verified list of Blizzard frames Edit Mode does not manage, plus small Vortex frames such as the bug indicator; it never touches an Edit Mode system.
* **Unit frames (2.0 S8).** `Vortex_UI_UnitFrames/Spawn.lua` creates `SecureUnitButtonTemplate,PingableUnitFrameTemplate`
  buttons (`VortexUI_UF_<unit>`, `unit`, `*type1=target`, `*type2=togglemenu`, `toggleForVehicle` on player/pet,
  `RegisterUnitWatch`, listed in `ClickCastFrames`) inside one holder per unit key, always created and placed through
  `ns.Combat:Run`. Blizzard's frames are parked: `UnregisterAllEvents`, hidden and re-parented to a hidden frame
  (their bars' events too; `BossTargetFrameContainer` stops listening); `CompactArenaFrame` only when Vortex arena
  frames are on. `TotemFrame` is re-homed under the Vortex player frame. Blizzard's target/focus/boss spell bars are
  lent to our `CastAnchor` (the anchor answers `ShouldAnchorSpellBarToAuraContainer`/`powerBarAlt` for their
  `AdjustPosition`, a `hooksecurefunc` puts them back on it); `M:CastBarAnchor(key, index)` is the S9 hook point.
  Secret values: every health/power/absorb number goes straight to `StatusBar:SetValue`/`SetMinMaxValues` or
  `FontString:SetFormattedText` (tags compile to one format string plus getters, `AbbreviateNumbers` with custom
  breakpoints, `BreakUpLargeNumbers`); health colour by health left and "hide at full" use
  `UnitHealthPercent(unit, true, curve)` colour/alpha curves; range uses `SetAlphaFromBoolean`; possibly-secret
  facts (class, leader, role, PvP, threat, AFK, power) are read through `Secret.IsSecret` guards and skipped when
  secret. Buffs and debuffs (`Auras.lua`) are rows on the game's container (Auras in a fight, below): `M:AurasOf(key)` turns the
  settings into one flow of icons per side; on a foe your debuffs come first (`HARMFUL|PLAYER`), others' follow
  (`HARMFUL|!PLAYER`, in grey if you like), on a friend everybody's together, so the side of a unit (`set:SetUnit(unit, who, side)`)
  decides which rows count. An arena frame's class icon carries three spots on top of each other: important buff, big defensive,
  crowd control. Class pips fall back to one bar when the count is secret.
* **Unit Frames II (2.0 S18).** `Vortex_UI_UnitFrames/Arena.lua` owns arena clicks, quick focus and the game's DR and
  trinket parts; `Resources.lua` the detached resource block and the totem bar. Diminishing returns are never computed
  by Vortex: when Blizzard builds `CompactArenaFrame` (`CompactArenaFrame_Generate`, post-hooked) Vortex parks it and,
  out of combat, re-parents each member's `SpellDiminishStatusTray` into the Vortex frame's DR holder and its
  `CcRemoverFrame` into the trinket slot. The tray keeps its own events and secret state; Vortex post-hooks
  `RefreshTrayLayout` and the items' `UpdateState` only to place and style the items and to drive its own immune edge
  with `SetAlphaFromBoolean(state.isImmune)`. Nothing is written into Blizzard tables (Vortex keeps weak lookup
  tables). The CVars `spellDiminishPVPEnemiesEnabled` / `spellDiminishPVPOnlyTriggerableByMe` follow the DR rows.
  Click actions and quick focus are `*typeN` / `*spellN` / `*macrotextN` and `<mod>-type1` attributes on Vortex
  buttons, set through `ns.Combat:Run`. Totem buttons are `SecureActionButtonTemplate` with `type2=destroytotem` and
  `totem-slot`; Blizzard's `TotemFrame` is faded (alpha) when Vortex or no totems are picked. Forever: features
  `arena` and `specBars` are retail-only.
* **Cast bars (2.0 S9).** `Vortex_UI_CastBars` builds plain StatusBars (no secure template: cast bars are never
  clicked) per unit key, on the unit frame's `CastBarAnchor` or a free holder (`Movers:Register`, `cb.<key>`).
  `PlayerCastingBarFrame`, and in Vortex mode the spell bars S8 lent to the anchors, are parked out of combat.
  Secret values: the fill and time come from `UnitCastingDuration`/`UnitChannelDuration` duration objects
  (`StatusBar:SetTimerDuration`, `C_DurationUtil` text bindings); interruptible vs locked colours use
  `SetVertexColorFromBoolean`/`EvaluateColorFromBoolean` on `notInterruptible`; the kick tick is a second
  StatusBar driven by `C_Spell.GetSpellCooldownDuration` of the first known interrupt (per-game ID lists); the
  important-cast glow and the targeted edge use `SetAlphaFromBoolean`. Latency, ticks and empower stages are drawn
  only from plain values (`Secret.IsSecret` guards). Swing timer: `PLAYER_SWING` behind `ns:Supports("swingTimer")`
  (Forever); the GCD bar behind `gcdBar` (retail).
* **Group frames (2.0 S11).** `Vortex_UI_GroupFrames/Headers.lua` owns 12 headers made from Blizzard's
  `SecureGroupHeaderTemplate` (pets: `SecureGroupPetHeaderTemplate`, both present in 12.1.7 and Forever 1.60.1):
  `party`, `g1`…`g8` (sort by group), `raid` (one sorted header for role/class/name/index), `tanks`
  (`roleFilter = "MAINTANK,MAINASSIST"`, `groupBy = "ROLE"`) and `pets`. The pure `M.HeaderAttributes(profile,
  kind, index, groups)` turns a size profile into header attributes (`point`, `xOffset`/`yOffset`,
  `columnAnchorPoint`, `columnSpacing`, `unitsPerColumn`, `maxColumns`, `groupFilter`, `groupBy`/`groupingOrder`,
  `sortMethod`/`sortDir`); `M.ProfileFor(inRaid, count)` picks *party*, *raid* (≤20) or *large*, switched out of
  combat on roster changes. Buttons are `SecureUnitButtonTemplate,PingableUnitFrameTemplate`; the header's
  `initialConfigFunction` (restricted) sizes them from `vortex-width`/`vortex-height`, sets `*type1 = target`,
  `*type2 = togglemenu` and `toggleForVehicle`, then `CallMethod("VortexInit", name)`, where `UnitFrames:Build(nil,
  key, { frame = button })` dresses the button with the S8 parts (tags, bars, indicators, aura buttons, range)
  and adds it to `ClickCastFrames` for click-cast addons. Buttons are precreated out of combat (`startingIndex = 1 -
  n`, then `1`), so the header never makes one under lockdown. A button's `unit` attribute change re-points its
  events through `UnitFrames.WatchUnit(f, unit, extra)` (extra: `UNIT_PHASE`, `UNIT_OTHER_PARTY_CHANGED`,
  `UNIT_IN_RANGE_UPDATE`). Unit Frames exports used: `NewUnitSettings`, `WatchUnit`, the indicators (`Picks.lua`),
  `UNIT_SOURCES["group.<profile>"]` (the tanks/pets keys proxy the raid profile with their own
  size). Secret values: health/absorbs/heals and range as in Unit Frames (`SetValue`, `UnitInRange` through
  `SetAlphaFromBoolean`); `UnitPhaseReason` and roles pass `Secret.IsSecret` first.
  Auras (`Auras.lua`): `M:AurasOf(key, p)` turns the settings into spots and rows (Auras in a fight, below), found by filter words
  (`HELPFUL|PLAYER|RAID_IN_COMBAT`, `HELPFUL|RAID`, `HARMFUL|RAID` (yours to dispel), `HARMFUL|RAID_PLAYER_DISPELLABLE` (the
  group's), `HARMFUL|CROWD_CONTROL`, `HELPFUL|BIG_DEFENSIVE`, `HELPFUL|EXTERNAL_DEFENSIVE`): the debuff row, a line or a wash in the
  colour of the type that can be removed, defensives over the role icon, and the indicators; one with several icons is a flow of its
  own (`b.flows`). Private auras: `C_UnitAuras.AddPrivateAuraAnchor` per slot, removed when the unit changes.
  **Your spells** (`Vortex_UI_GroupFrames/Spells.lua`): `M:SpotsOf(key, p)` turns the settings into spots:
  the game's list of your group buffs (`C_CooldownViewer.GetGroupBuffItems`) in the corners on the right, picked spells where their
  indicator says; what is missing shows in grey on the living who are online. Parking:
  `PartyFrame`, `CompactRaidFrameContainer` (and `CompactRaidFrameManager` on request) are reparented to a hidden
  frame out of combat and re-parked on zone/difficulty changes. Not built: placing yourself first/last (only show or
  hide yourself).
* **Auras in a fight** (`UI/Auras/Set.lua`, `Looks.lua`, `Spells.lua`, `Time.lua`; unit frames, raid frames, nameplates, aura bars
  and glows, spec bars, blessings). In a fight, an encounter, a Mythic+ run and a PvP match auras are closed to addons since 12.1:
  every function of `C_UnitAuras` that lists or names them raises an error (`RequiresUnitAuraAccess`), and a look-up by spell
  answers nothing (`RequiresNonSecretAura`), which reads like "not there". `Secret.AurasClosed()` tells; the few places that still
  ask look first, and `tools/check_api.py` lets nobody else ask. So the game does the looking: `ns.AuraSet.New(owner, health,
  shape)` puts one `CustomAuraContainerTemplate` on a frame. **Spots** are its aura slots, one aura each in a place of its own
  (`includeSpellIDs`): an icon, a square, a bar that runs out, the colour of the health bar, a line around the frame; with a glow
  when a new cast loses nothing (`AddPandemicRegion`), a flash when it lands, and in grey while it is missing (`set:Missing`: the
  grey picture lies right under the button, the button covers it). **Rows** are its aura groups, every aura a filter string lets
  through, in the game's flow layout; `ns.AuraSet.Places` puts a sample's icons where that layout does. `set:Layout(spots, auras,
  rows)` says what to look for and how it looks (the same tables again: nothing to do), `set:SetUnit(unit, who, side)` whose,
  `set:Samples(list, lists)` draws the same without a unit. Spell lists work for helpful auras on friends and harmful ones on
  enemies, to include and to leave out. A spot or a row may bring a look of its own (`look = { Paint, Hook, Fill }`): aura bars,
  spec bars, blessings. The container's own buttons may be touched while they are made (`initializeFrame`, in a fight too) and while
  auras are not secret (`Skin.Reachable`), so a new look waits (`waiting`); a new spell, filter or unit does not. The game makes a
  row's buttons ten at a time and hands them out from the end, so with a limit the first ones never show: they stay bare. A type's
  own edge colour goes through a colour curve (`customDispelColorCurve`), which takes a secret type.
  `Vortex_UI_UnitFrames/Picks.lua` holds what an indicator is (`NewIndicator`, `IndicatorOffset`, `IndicatorSpots`) and keeps
  indicators off each other (`KeepApart`). `ns.SpellAuras` (`Spells.lua`) knows the spells and the auras they leave: the lists of
  the game's Cooldown Manager (`linkedSpellIDs`: Moonfire leaves 164812), every rank on Forever, and what your first cast outside a
  fight showed (kept account-wide). `VUI_AURA_IDS` fires when an answer changed.
  **Sounds** (`Vortex_UI_Auras/Sounds.lua`): the game listens and plays (`C_UnitAuras.AddAuraSound`: one unit, one exact spell ID,
  one of three moments, five seconds at most), in fights too. It takes such an order only while nothing is restricted
  (`Secret.Restricted()`), so a change waits for `ADDON_RESTRICTION_STATE_CHANGED`.
* **Cooldown Manager (2.0 S12).** `Vortex_UI_Tracker` builds on Blizzard's `Blizzard_CooldownViewer` (loaded on
  "standard, camelot", so retail and WoW Forever): the four viewers are `GridLayoutFrame` Edit Mode systems whose
  items come from `itemFramePool`. Vortex never moves, sizes or reparents a viewer (Edit Mode owns it, and the
  managed container also holds the action bars); it post-hooks `OnAcquireItemFrame` (style the item) and `Layout`
  (queue a re-layout for the next frame) and re-anchors the plain item frames onto its own anchor frame
  `VortexUI_CDM_<key>` (pure `M.Grid`/`M.Stack`), which sits on the viewer's edge (*Edit Mode*) or at a Layout-mode
  mover (*Vortex mover*). Essential's overflow can hide or run in front of Utility. Behaviour post-hooks on each
  item: `RefreshIconDesaturation`, `RefreshSpellCooldownInfo` (swipe darkness, GCD swipe off only on a plain
  `isOnGCD`), `RefreshIconColor` (range tint), `OnCooldownDone` (`HookScript`; the ready glow only after a plain
  `isOnActualCooldown`), and `ActionButtonSpellAlertManager` `ShowAlert`/`HideAlert` (proc glow: Blizzard's or a
  Vortex glow). Keybinds come from `C_ActionBar.FindSpellActionButtons` and the bound keys of the buttons showing
  those slots. Countdown numbers: Cooldown Text styles them unless a viewer claims them (`CooldownText:Claim`).
  Custom bars are Vortex frames fed only through sinks: `C_Spell.GetSpellCooldownDuration`/`GetSpellChargeDuration`
  → `SetCooldownFromDurationObject`, `C_Spell.GetSpellDisplayCount` → `SetText`, `duration:IsZero()` →
  `C_CurveUtil.EvaluateColorValueFromBoolean` → `SetDesaturation` and `SetAlphaFromBoolean` (show modes, ready
  glow); items use plain `C_Item.GetItemCooldown`. Visibility (always/combat/target/either/never, mounted, vehicle,
  spec 1-4) and the fade set viewer and anchor alpha only. Aura bars (`AuraBars.lua`) and "glow while an aura is
  on you" are aura sets (Auras in a fight, above). Reminders run out of combat and call nothing missing the game keeps to itself; the aura-ID ones (flask,
  food, rune, raid buff) are behind `ns:Supports("cdmReminders")` (retail); oil, pet, healthstone and ready-check
  mana work on both clients.
* **Chat, Minimap, Tooltips (2.0 S13a).** `Vortex_UI_Chat` is four files: `Chat.lua` (defaults, URLs, copy, history,
  tab colours, the once-guard hooks), `Window.lua` (backdrop frame behind each chat frame, `SetFading`,
  `SetTimeVisible`, `SetMaxLines`, edit box place/skin, side buttons tucked by reparenting to a hidden frame, tab
  alpha through `ChatFrameUtil.SetTabAlphas`, combat hiding by alpha), `Messages.lua` (pure helpers plus one
  `ChatFrameUtil` message event filter and one sender name filter) and `Bar.lua` (chat bar, raid-marker picker).
  Restricted chat: Blizzard only calls addon filters for accessible messages and the filter also checks
  `Secret.IsSecret`; it returns `false, newMsg, author, arg3, shortChannel, ...` (arg4 for numbered channels only)
  and never writes chat globals (`CHAT_*_GET`, `ChatTypeInfo`). Timestamps, class colours and whisper mode are the
  game's CVars through `ns.Combat.CVarAccessors(name, "string")`. `Vortex_UI_Minimap`: shapes are mask textures
  (`Media/Textures/MinimapRect50-90`, generated by `tools/media/gen_textures.py`); `GetMinimapShape` is defined when
  not round; a holder band carries the border and our texts; Blizzard's elements (`M.ELEMENTS` resolvers) are
  tucked by reparenting to a hidden frame and given back the same way; `MinimapCluster` is never moved or scaled
  (Edit Mode). Migration step 5 converts `Minimap.square` to `Minimap.shape` (`Mg.CONVERTS`). `Vortex_UI_Tooltip`:
  `Tooltip.lua` owns the skin, anchoring (`GameTooltip_SetDefaultAnchor` post-hook; MOVER uses the Layout-mode
  anchor `VortexUI_TooltipAnchor`), scale and the `TooltipDataProcessor` post-calls (unit, item, spell, aura,
  currency, quest, achievement, mount); `Extras.lua` builds the lines. Every unit value passes `M.Plain`
  (`Secret.IsSecret`) first; NPC IDs come from `UnitCreatureID`, never a GUID; inspect is throttled (1.5 s), never in
  combat or with the Inspect window open, cached per GUID for 5 minutes, and refreshes the open tooltip with
  `RefreshData` on `INSPECT_READY`.
* **NPC locations and gap rows (2.0 S17).** `Vortex_UI_Quests/NPCs.lua` builds one NPC index (npcID → spots) from
  Vortex_UI_Data's `D.npcs` slices (`NPCs_<Slice>.lua`, AllTheThings facts: quest givers, vendors, profession
  NPCs, rares), `D.collected` (`NPCs_Collected.lua`, maintainer-merged recordings) and this install's own
  recordings; the NPC search, `/way`, quest tooltips and townsfolk / rare pins all read it (no second copy).
  `Vortex_UI_Quests/Collector.lua` is opt-in: on gossip / quest / merchant / trainer / taxi events it stores
  `UnitCreatureID("npc")`, `C_Map.GetBestMapForUnit` and the player position, and vignette IDs with
  `C_VignetteInfo.GetVignettePosition`, only in the open world, out of combat and when no value is secret
  (capped at `M.COLLECT_CAP`); `tools/questdata/merge_collected.py` merges SavedVariables files offline. The gap
  rows only post-hook or add frames: Unit Frames predict cost from `UnitCastingInfo` + `C_Spell.GetSpellPowerCost`
  (secret-checked) and clip heal prediction in their own frame; `Theme` adds `power.*` / `dispel.*` tokens
  (`U.PowerColor`, `U.DispelColor`); Chat colours timestamps through the `showTimestamps` CVar (out of combat) and
  performs emotes with `C_ChatInfo.PerformEmote`; Tooltip item extras come from `C_TooltipInfo` data lines,
  `C_ToyBox` / `C_MountJournal` / `C_PetJournal` / `C_TransmogCollection` and the keystone link; Minimap sets
  `WorldMapFrame` scale (windowed only, `ns.Combat:Run`); Item Level post-hooks `PaperDollFrame_UpdateStats` (row
  art faded, own stripes); Skins post-hooks `AlertFrame:AddAlertFrame` (art faded, own panel child frame).
* **Remaining modules (2.0 S16).** `Vortex_UI_DamageMeter` dresses Blizzard's own meter windows from a
  `hooksecurefunc(window, "InitEntry")` post-hook (recycled entries are styled once and kept themed through
  `Skin:Register`); bar size, class colours, value format and the second window stay in Edit Mode and are linked
  from the page. `Modules/CombatText/Scroll.lua` adds Vortex scroll areas fed by `COMBAT_TEXT_UPDATE` and
  `UNIT_COMBAT` on the target; amounts may be secret and only ever reach `SetFormattedText` (merge counts its own
  lines, never the amount). `DAMAGE_TEXT_FONT` (and General's `UNIT_NAME_FONT`) are the only globals written, at load; only C reads them. Item Level
  post-hooks `InspectPaperDollItemSlotButton_Update`, `EquipmentFlyout_DisplayButton`,
  `MerchantFrame_UpdateMerchantInfo`, `LootFrame.Open`, the group-loot frames' `OnShow` and
  `PaperDollFrame_SetItemLevel`; upgrade track, enchant and socket text come from `C_Item.GetItemUpgradeInfo`,
  `C_TooltipInfo.GetInventoryItem` and `C_Item.GetItemNumSockets`/`GetItemGem`. Movers adds edge snapping
  (`M.SnapToEdges`, pure), arrow-key nudge on the selected mover, an unlock key (`SetOverrideBindingClick` to our
  own button, out of combat) and one scale for Blizzard's UI panel windows (`M.WINDOWS`, `OnShow` post-hook,
  `SetScale` only, out of combat, skipped for frames Edit Mode manages). Quality of Life hides zone text, boss
  banners and boss emotes (`RaidWarningFrame`'s RAID_BOSS_EMOTE / RAID_BOSS_WHISPER only) by unregistering those
  frames' own events (the UIErrorsFrame precedent) and registers back exactly the ones it removed when off or when
  the quiet scope (everywhere / dungeons and raids / raids) no longer applies; its raid markers bar is our own `SecureActionButtonTemplate` macro buttons (`/tm`, `/wm`, `/cwm`) under a
  `[petbattle] hide; [group] show; hide` state driver, changed out of combat only; the cursor ring, combat banner
  and the merchant known-item tint (`C_TooltipInfo.GetMerchantItem`, `ITEM_SPELL_KNOWN`, post-hook) are our own
  textures. Game settings on that page are CVar rows through `ns.Combat.CVarAccessors`; each CVar has one owner
  page (the smoke harness checks it) and other pages link to it. Automation adds `LOOT_READY` fast looting,
  `LOOT_BIND_CONFIRM` (solo only), single gossip options (`C_GossipInfo`), pet-battle duel and guild invite
  declines and a `LowHealthFrame` `OnShow` post-hook sound. General adds class colour overrides
  (`theme.classColors`, read by `ns.Util.ClassColor`/`WrapClass` everywhere), surface opacity, a global outline,
  the sound channel (`ns.Media:PlaySound`) and `MuteSoundFile` lists. The style library's border spec gains
  `shadowSize` (0 = sized from the border), so every border row has a shadow size.
* **Group Finder (2.0 S15).** `Vortex_UI_GroupFinder` (retail; feature `lfgList`, because Blizzard_GroupFinder's TOC
  excludes the Forever game type): `Expression.lua` is our own tokenizer, parser and evaluator for the filter
  language (no `loadstring`, rule 4; unknown or secret fields compare as "unknown" and pass). `GroupFinder.lua`
  turns each result into a plain record (`M:Record`, cached until `LFG_LIST_SEARCH_RESULT_UPDATED`) from
  `C_LFGList.GetSearchResultInfo` / `GetSearchResultMemberCounts` / `GetSearchResultPlayerInfo` /
  `GetSearchResultEncounterInfo` / `GetApplicationInfo` and the saved-instance list; values that are secret read as
  nil. `Filter.lua` holds the checks (each with its reason), the sorts, presets and `M:PushGameFilter`, which copies
  `C_LFGList.GetAdvancedFilter()` and saves it back with our difficulty/role/rating fields only when one of those
  settings changes. `List.lua` decorates from post-hooks only: `LFGListSearchEntry_Update` (alpha, outline,
  score/key text, class strip on our own child frames), `LFGListUtil_SetSearchEntryTooltip` (extra lines) and
  `LFGListApplicationViewer_UpdateApplicantMember` (best key, spec icon, tint). It never writes
  `LFGListFrame.SearchPanel.results` or any Blizzard field, never reorders, removes or selects results and never
  calls `C_LFGList.ApplyToGroup` (undocumented). `Panel.lua` is our own frame anchored to `PVEFrame` (not its
  child), shown from `SearchPanel` OnShow/OnHide hooks. `Helpers.lua` uses `SecureActionButtonTemplate` buttons of
  type `click` (delegate `clickbutton` = Blizzard's Sign Up, the dialog's Sign Up or `LFDRoleCheckPopupAcceptButton`)
  under a `[combat] hide` state-driven holder, bound with `SetOverrideBindingClick` out of combat
  (`ns.Combat:Run`), so every sign-up is a hardware click on Blizzard's own button (docs/GROUP_FINDER.md).
* **Quests and Vortex_UI_Data (2.0 S14).** `Vortex_UI_Quests`: `Quests.lua` loads the data addon on demand
  (`C_AddOns.LoadAddOn("Vortex_UI_Data")`, global `VortexUI_QuestData`, only while a pin or tooltip option is on),
  decodes packed per-map records lazily (`M.Decode`, `M:QuestsOnMap`, `M:Record`, `M:QuestsFromNPC`) and filters
  them with `M:IsAvailable` (completed, in log, side/race/class, level, prerequisites, trivial). `Tracker.lua`
  restyles Blizzard's objective tracker without owning it: `SetFont` on the `ObjectiveTrackerHeaderFont` /
  `ObjectiveTrackerLineFont` font objects, title and bar dressing from `hooksecurefunc(module, "EndLayout")` per
  tracker module, a post-hook on `OnBlockHeaderClick` for focus, width/height only out of combat and only when
  set (0 leaves Edit Mode's size), `SetCollapsed` in instances out of combat and alpha-only fading in combat
  (AGENTS rule 9). `Pins.lua` puts plain buttons on `WorldMapFrame:GetCanvas()` from post-hooks on
  `OnMapChanged` / `OnCanvasScaleChanged` (no data provider is added) and on the minimap by world distance
  (`C_Map.GetWorldPosFromMapPos`, `C_Minimap.GetViewRadius`, rotation from `GetPlayerFacing` when plain).
  `Arrow.lua` targets a clicked pin (also `C_Map.SetUserWaypoint`), the user waypoint or the super-tracked quest.
  `Auto.lua` answers `GOSSIP_SHOW` / `QUEST_GREETING` / `QUEST_DETAIL` / `QUEST_PROGRESS` / `QUEST_COMPLETE` with
  plain quest-dialog calls (Shift pauses; no money quests; `M:PickReward` by vendor value or `Sim:ItemResult`).
  `Vortex_UI_Data/` is generated by `tools/questdata/build_questdata.py` (docs/QUEST_DATA.md); each slice file
  returns early on the other client, so one TOC file list serves both games.
* **Bags and bank.** `Sections.lua` is lists and numbers only: `M:ReadSlots(bags)` makes a record per slot, `M:Categorize` finds its
  category (the player's own come first), `M:Sections` the sections of the view, and the plan says where they stand: `M.Pack` finds
  the bands with the least height that keep the player's order, `M:Plan` turns them into blocks with cells, `M:Hold` keeps every
  item in its cell while the window is open. The view "list" is the same plan with wide cells (`M:Metrics`: `wide` beside, `step`
  under); `Lines.lua` writes the name and the number beside each button, whose hit rect covers the line. A list that is too long
  for the screen (`M:PlanWithin`) stands as tiles. `Grid.lua` draws a plan (`M.NewGrid{ content, again, drop, lines, tile, paint }`;
  `tile` and `paint` for plain tiles instead of item buttons): one button per slot, made
  from the game's `ContainerFrameItemButtonTemplate` on a holder that carries the bag ID (`IsCombinedBagContainer` false), so clicks,
  drags, use and tooltips run the game's code; it is painted again only when what it shows changed (`signature`,
  `M.PaintAnew()`). These buttons are protected: in combat none is made, moved, shown or hidden (`Grid:Repaint` paints what
  the slot holds now), and no scroll frame may hold them, so a screen too low for the bags gets more columns. `Window.lua` (the
  bags) opens and closes with the game's bag frames through post-hooks (`OpenAllBags`, `ToggleBag` …); the frames themselves are
  parented to a hidden frame in the Vortex views only (AGENTS rule 9). `Bank.lua` (both banks, both games) stands in for `BankFrame`
  (`Skin:Tuck`) and speaks `C_Bank` alone; a tab is bought with the button the game makes for addons
  (`BankPanelPurchaseButtonScriptTemplate`). On WoW Forever the tabs from the second on are bags, which lie in the slots of
  `Enum.BagIndex.Characterbanktab` / `Accountbanktab`. `Bags.lua` dresses the slots, in these windows and in the game's own (whose
  frames are the Skins switch "Bags and bank"). The player's categories, and what was put into them, are account-wide
  (`globalDefaults`).
* **What every character has** (`Core/Holdings.lua`, `ns.Holdings`). `VortexUIDB.global.holdings`: per character ("Name - Realm")
  who it is (class, level, last played; the mail window's list of alts comes from here) and what it wears, has in its bags and in
  its bank, and the Warband bank. A place is `{ [itemID] = number, or a list of links }`: things that are not all alike (gear,
  profession tools, a keystone, a caged pet) keep their links. The bags are written two seconds after a change and out of combat, a
  bank while it is open, and only while something shows it: `H:Keep(owner, on)` (the Tooltip's `itemCountAlts`, the Bags' `characters`).
  `H:Characters`, `H:In(key, place)`, `H:Others(itemID)`, `H:Forget(key)`; `VUI_HOLDINGS_CHANGED` tells of news.
  `Vortex_UI_Bags/Characters.lua` is the window (plain tiles, sections as in the bags, one search over everybody).
* **Large numbers** (`Core/Numbers.lua`, `ns.Numbers`): short (12.3K), full (12,345), East Asian. All three are C functions of the game
  that take secret values, so whole numbers work in combat too. Unit frames and the meter write theirs through it.
* **Marks on items** (`Core/Marks.lua`, `ns.Marks`). By item ID, account-wide (`VortexUIDB.global.marks`): "keep" is never sold with
  the junk, sold by a click in the bags (a pane of ours lies over the slot at a merchant), deleted (`DELETE_ITEM_CONFIRM` clears
  the pointer) or offered for disenchanting; "junk" counts as a grey item, and gear cannot have it. Whoever sells, deletes or
  processes items asks `ns.Marks`; `VUI_MARKS_CHANGED` tells of a change. Without marks the game sells its junk itself, with
  marks `Marks:SellJunk` sells stack by stack, six every quarter of a second.
* **Data Texts, Skins (2.0 S13b).** `Vortex_UI_DataTexts`: two panels
  (`order`, `order2`), `TIPS` tooltip builders (hidden in combat when `combatTips` is off), gold saved per
  character in `ns.DB.sv.global.gold`, warband money via `C_Bank.FetchDepositedMoney` under `pcall`; `Bar.lua` is
  the experience/reputation bar (`DataTextsXP` in Edit Mode). `Vortex_UI_Skins`: docs/WINDOW_DESIGN.md; load-on-demand windows are
  dressed on `ADDON_LOADED`. `UI/Widgets/Chips.lua` `W:OrderChips` is the shared drag-to-reorder chip row (data-text panels,
  bag categories; `add` puts a last chip that makes another one). Migration step 6 moves `Bags.countSize` to `Bags.count.size`.
* **Nameplates (2.0 S10).** `Vortex_UI_NamePlates` builds one plain plate per Blizzard base plate (kept in a weak
  side table, nothing written onto Blizzard frames), parented to the base and only for plates
  `C_NamePlate.GetNamePlateForUnit(unit, false)` returns (forbidden plates are never asked for); widget-only plates
  stay Blizzard's. Blizzard's `UnitFrame` is faded to alpha 0 and back on removal. One event owner per
  `nameplateN` token (`ns.Events:OnUnit`). Target, focus and mouseover are found by comparing plate frames, never
  `UnitIsUnit` on a secret answer. The cast bar is a `CastBars:BuildBar` bar with key `plate.<kind>`; CastBars reads
  its settings through `CastBars.SOURCES` (the NamePlates style), Unit Frames' tags/class power through
  `UnitFrames.UNIT_SOURCES` and its exported helpers. Secret values: health and absorbs go to `SetValue`, texts to
  tag format strings, health colour by health left and the execute overlay to `UnitHealthPercent(unit, true,
  curve)` colour/alpha curves; a secret reaction falls back to `SetStatusBarColor(UnitSelectionColor(unit))`;
  threat, role, classification and quest facts pass `Secret.IsSecret` first. Auras (`Auras.lua`) are spots and rows on the game's
  container (Auras in a fight, above): `M:AurasOf(kind)` turns the settings into tables all plates of a kind share, until
  `M.ResetAuras`. A kind has its own containers on a plate, so what turns from friend to foe in a fight wears its own icons at once.
  `M:PlaceBeside` sets indicators, raid marker, badges and an enemy's buffs side by side on the bar's line. Important casts use
  `C_Spell.IsSpellImportant` through `EvaluateColorFromBoolean`. Plate size (`C_NamePlate.SetNamePlateSize`) and
  hit-test insets (`C_NamePlateManager.SetNamePlateHitTestInsets`) are restricted: `ns.Combat:Run`, post-hooked on
  `NamePlateDriverFrame.UpdateNamePlateSize`. Stacking uses `GetCVarBitfield`/`SetCVarBitfield` on
  `nameplateStackingTypes` (`Enum.NamePlateStackType`); per-zone contexts own `nameplateShowFriendlyPlayers` and
  `nameplateShowEnemyMinions` only while enabled. Not built: NPC titles (no plain API), true click-area removal
  for *Hide enemies out of combat* (visuals fade; the game keeps the plate clickable).
* **Player auras (2.0 S9).** Secure aura headers (`SecureAuraHeader.lua`) load with `[AllowLoadGameType classic]`
  only, so on 12.1.7 and Forever 1.60.1 `Vortex_UI_Auras/Containers.lua` uses `CreateFrame("AuraContainer", …,
  "CustomAuraContainerTemplate")` (Blizzard_AuraContainer): one container per block, `AddAuraGroup` with the
  filter, `AuraContainerSortMethod`/`AuraContainerSortDirection`, flow layout, max frame count and
  `AddItemEnchantment` for weapon enchants. Buttons are dressed in `initializeFrame` (icon, duration text with a
  colour curve binding, cooldown, count, dispel-type textures, cancel button, tooltip anchor); after that the game
  restricts access while auras are secret, so every later restyle runs in `pcall`. Cancelling is Blizzard's own
  OnClick (works in combat). Container settings change through `ns.Combat:Run`. Private aura anchors use
  `C_UnitAuras.AddPrivateAuraAnchor`. If the container API is missing, Vortex leaves `BuffFrame`/`DebuffFrame`
  alone and says so in debug.
* **Action bars (2.0 S7).** `Vortex_UI_ActionBars/Bars.lua` creates one `SecureHandlerStateTemplate` header per bar
  (`VortexUI_ActionBar_<key>`) and parks Blizzard's bars under a hidden frame. Addon code never touches a Blizzard
  button: it writes the layout (`"x,y;"` points, size, padding, page, flyout direction, show-empty bit) as header
  attributes, sets frame refs, and runs the `LAYOUT` restricted snippet with `SecureHandlerExecute`, always through
  `ns.Combat:Run`. Bar 1 pages through a state driver (`M.PageDriver`: vehicle/override/possess/temp shapeshift,
  modifier pages, manual pages, skyriding `[bonusbar:5]` behind `ns:Supports("skyriding")`, form bars) and the
  `_onstate-page` snippet sets every button's `actionpage`. Page arrows are `SecureActionButtonTemplate` macros
  (`/changeactionbar` with `[bar:n]`). Visibility is a `RegisterStateDriver` macro; fading is alpha only. Styling
  post-hooks Blizzard's own updates (`UpdateButtonArt`, `UpdateHotkeys`, `UpdateUsable`, the range indicator, the
  spell alert and assisted-combat managers) so Vortex never calls a secure button method. Cooldown colour by time
  left uses `C_DurationUtil` duration text bindings, opt-in and `pcall`-guarded.
* **Removed with no replacement in Vortex:** chat emoji, arena dampening display (aura data is restricted in arenas), a Vortex minimap size slider (Edit Mode owns the size; the Minimap page links to it). Mouseover/out-of-combat bar fading is back with S7 (Vortex bars). Brought back on 12.x APIs: the M+ timer (`MythicPlus/Timer.lua`, non-secret `C_ChallengeMode`/`C_ScenarioInfo` data) and chat history (typed lines only, not received messages). Combat-log features are replaced by Blizzard options exposed as toggles (Cooldown Manager, floating combat text v2, damage meter, countdown numbers).
* **Details!:** optional, never a dependency. The Damage Meter page offers a one-click "Style Details!" button that calls Details' public instance API inside `pcall`; it is never applied automatically because it rewrites Details' own saved settings.
* **Checks:** `luacheck .` (generated 12.1.7 std), `tools/check_api.py` (methods/events/CVars/templates/atlases vs. the 12.1.7 reference, forbidden patterns, TOC/XML completeness and case), `tools/check_ids.py`, `tools/check_locales.py`, and `tools/smoke/harness.lua` (offline load + boot + every settings page). `tools/check_flavors.py` runs them for retail and again for WoW Forever (§17). All run in `.github/workflows/luacheck.yml`.

## 14. Icon system

* **Source:** [Phosphor Icons](https://phosphoricons.com) 2.1.1, bold and duotone weights (MIT, `Media/Icons/LICENSE`). The SVGs
  live in `tools/media/phosphor/`; `tools/media/icon_map.py` maps Vortex names (`home`, `cat-combat`, `delete`, `fps` …)
  to glyphs. The list is append-only so cells stay stable.
* **Build:** `python3 tools/media/gen_icons.py` rasterizes white glyphs with cairosvg into three sheets (uncompressed 32-bit
  TGA, power of two, no edge over 1024 px): `IconsSmall` holds one block of glyphs for every size from 9 to 20 px (bold),
  `IconsMedium` 22 to 32 px and `IconsLarge` 44 and 62 px (duotone). It also writes `Core/IconData.lua`.
* **Why one picture per size:** the game takes one bilinear sample per screen pixel and does not mipmap addon art, so a
  picture drawn smaller than itself loses pixels and breaks into steps. `ns.Icons` converts the size asked for to physical
  pixels (`size × effectiveScale ÷ PixelUtil.GetPixelToUIUnitFactor()`), takes the nearest picture and gives the texture
  exactly that size. Measured again on `UI_SCALE_CHANGED`, `DISPLAY_SIZE_CHANGED` and theme changes.
* **Round shapes** follow the same rule: `tools/media/gen_shapes.py` paints corners (radius 1-32 px), corner strokes (1-3 px
  thick) and discs (2-48 px) at their exact sizes on `Media/Textures/Shapes` (`Core/ShapeData.lua`). `Skin:RoundFill`,
  `Skin:Border` (after `Skin:SetRound`), `Skin:Disc` and `Skin:PixelSize` are the only ways to draw them; the smoke test
  "round shapes are drawn pixel for pixel" holds them to it at three resolutions and five scales.
* **Corners of the game screen** (docs/SCREEN_DESIGN.md): bars, icons and portraits are square pictures the game draws, so
  `Core/Corners.lua` cuts them with a mask: `Media/Textures/Round<r>`, a box with r px corners, sliced by the game
  (`SetTextureSliceMargins`) on a mask scaled to one unit per screen pixel, so the corners keep their pixels at any width.
  `Skin:Clip(frame, tex, outer)` names a texture once; `Skin:BorderSpec` sets the radius (the border's `round`, else
  `theme.corners`), rounds the outline and fits the masks (fills one border inside, backdrops at the edge). A masked picture
  that is still loading stays blank, so `Skin:ArtChanged(icon)` takes the mask off until the game has it.
* **API:** `Icons:Create(parent, name, size, token, layer)`, `Apply`, `Tint(tex, token, alpha)`,
  `SetState(tex, "hover"|"active"|"danger"|"disabled")`, `Markup(name, size, token)` for FontStrings,
  `Brand(tex, "emblem"|"logo", width)` and `Has`. `W.Icon` and `W.Color` route through it, so icons repaint
  with the theme. Unknown names show the `question` glyph and are recorded in `Icons.missing`.
* **Checks:** `tools/check_api.py` rejects unknown literal icon names, unused glyphs, missing atlas/brand files,
  dead files under `Media/` and unused `Media.textures` keys. The smoke harness fails on any unknown icon request
  and asserts the 48/64 px tier choice at 4K and that no atlas edge exceeds 1024 px.

## 15. Error catcher (Bugs)

`Core/Errors.lua` (`ns.Errors`) loads with Core, so it sees errors from the moment Vortex's files run. The
Bugs module (`Modules/Bugs`) is only the UI on top. The stored shape is a contract with the Vortex Uploader and
VQ8S.com; see `docs/BUG_REPORTS.md`.

* **Lua errors.** In 12.x `Blizzard_ScriptErrors` installs `HandleLuaError` with `seterrorhandler`
  (`AddLuaErrorHandler` asserts `issecure()`, so addons cannot use it). We read `geterrorhandler()` first and
  install a wrapper that captures and then always returns `previous(msg, ...)`, so Blizzard's window and any
  other handler still run. A re-entrancy flag and `pcall` keep a fault in the catcher from recursing or from
  swallowing the original error. We never restore or replace the handler later; disabling the module only stops
  recording.
* **Stack level.** Same arithmetic as Blizzard's `GetErrorData`:
  `GetCallstackHeight() - (GetErrorCallstackHeight() - 1)`, falling back to level 4. `debugstack(level)` and
  `debuglocals(level)` are captured there. Locals are skipped while `C_InstanceEncounter.IsEncounterInProgress()`
  is true (cheaper, and secret values are likeliest there).
* **Events.** `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN` (payload addon, function) are recorded as
  `kind = "taint"` with the addon as `source`; `LUA_WARNING` (payload warning text) as `kind = "warning"`.
  All three fire synchronously, so the stack is useful after trimming our own frames.
* **Midnight.** Any message may be a secret value: text goes through `canaccessvalue`/`ns.Secret` before use and
  becomes `"<secret value>"` otherwise. `|K` kstrings are neutralised the way Blizzard does (`gsub("|([kK])", "%1")`).
  Messages, stacks and locals are truncated (2000/6000/6000 chars).
* **Dedupe and floods.** The hash is djb2/×131 over the message and first three stack frames with numbers and
  addresses stripped (16 hex chars), so the same bug on another line or table address counts as one report. A
  repeat in the same session bumps `count`/`lastSeen`. A token bucket (10/s, burst 30) drops floods and counts
  them in `Errors.dropped`.
* **Attribution.** `source` is the first `Interface/AddOns/<name>/` in the message or stack (`Blizzard_*` →
  `"Blizzard"`), else `"Unknown"`.
* **BugGrabber.** `!BugGrabber` is an OptionalDep, so it loads first, installs its handler and replaces
  `seterrorhandler` with a no-op (it also takes over the blocked-action and warning events). When the global
  `BugGrabber` exists we stand down (no handler, no events) and consume its results. BugGrabber 12.x has no
  CallbackHandler: every capture, new or repeat, ends in
  `EventRegistry:TriggerEvent("BugGrabber.BugGrabbed", tostring(errorTable))`, and `BugGrabber:GetErrorByID(id)`
  returns the table. Each announcement counts once (a weak map ties BugGrabber's table to our report). At
  ADDON_LOADED we import this session's entries from `BugGrabber:GetDB()` that were caught before we loaded.
  `LUA_WARNING: ` entries become `warning`, `[ADDON_ACTION_…]` entries `taint`. Older BugGrabber builds with
  `setupCallbacks`/`RegisterCallback` still get the `BugGrabber_BugGrabbed` callback. Without BugSack, Vortex
  triggers `BugGrabber.DisplayRegistered` (as BugSack does) so BugGrabber stops printing its own chat line.
  (2.0 only knew the CallbackHandler event; with BugGrabber 12.x the sack stayed empty.) BugGrabber and BugSack
  are All Rights Reserved: Vortex only uses their public interface, no code is copied.
* **Before we load.** Without BugGrabber, Blizzard's `HandleLuaError` (the handler we chain to) has already put
  earlier errors into `ScriptErrorsFrame.errorData` (or `ScriptErrors.unhandledErrors` before the frame exists);
  they are imported once, just before our handler goes in, with their counts.
* **Scope.** `scope = "all"` (default) or `"vortex"`: only reports whose `source` is `Vortex_UI` are kept.
* **Status.** `Errors:GetMode()` (`buggrabber`/`handler`), `Errors:OwnsHandler()`; `Bugs:CaptureState()` adds
  `lost` when another addon replaced our handler. Shown on the Bugs page and in the viewer footer.
* **Storage.** `VortexUIBugsDB` (account-wide): `schema`, random 16-hex `installId`, `session` incremented once
  per login/reload, `reports` newest last, capped (default 500, 100–500 in settings). Reports captured before
  ADDON_LOADED are buffered and placed on open.
* **UI.** Listeners are notified on the next frame (`C_Timer.After(0)`), never inside someone else's error path.
  The viewer (`VortexUI_Bugs`, closes on Escape) lists reports with a search box, an addon filter and a session
  filter (this/previous/all or any past session with reports), shows a detail pane with a selectable report text
  (Copy selects it for Ctrl+C), delete and mark-as-reported (`reported = true`, dimmed in the list; ignored by
  the uploader), prev/next, clear (the session, or exactly what the filters show) and a link to the upload
  settings. A data-bar segment, a minimap indicator (movable via Movers) and the
  addon-compartment entry (right-click) show the count and pulse on new errors. Optional chat notice with an
  `addon:Vortex_UI:bugs` link and an optional sound (10 s gap).
* **Blizzard popup.** The "Blizzard error window" option is the `scriptErrors` CVar, which
  `ScriptErrorsFrame` already checks (`ShouldHideErrorFrame`). The blocked-action StaticPopup cannot be
  suppressed safely and is left alone.

## 16. Movers

`Modules/Movers` moves, scales and fades frames that Edit Mode does not reach. Every entry was checked against
the 12.1.7 FrameXML (`the pinned Blizzard source`).

| Key | Frame | Notes |
|---|---|---|
| `ZoneText`, `SubZoneText` | `ZoneTextFrame`, `SubZoneTextFrame` | FadingFrame drives alpha → position/scale only |
| `Errors` | `UIErrorsFrame` | Barbershop saves its current point on show and restores it on hide, so ours survives |
| `Alerts` | `AlertFrame` | 10×10 anchor for the alert queue; position only |
| `TopWidgets` | `UIWidgetTopCenterContainerFrame` | Score/objective widgets; deferred in combat |
| `BossBanner` | `BossBanner` | Animated alpha → position/scale only |
| `EventToasts` | `EventToastManagerFrame` | `UpdateAnchor` re-anchors it; re-applied with `hooksecurefunc` |
| `ReadyCheck` | `ReadyCheckFrame` | Calls `SetAlpha(1)` on show → no alpha |
| `BugIndicator` | Vortex minimap bug button | registered with `Movers:Register` |
| `uf.<unit>` | Vortex unit frame holders (player, target, targettarget, focus, focustarget, pet, boss, arena) | store delegate saving into `modules.UnitFrames.units.<key>` (point, x, y, scale); Vortex mode only |
| `cb.<key>`, `cb.swing` | Vortex free cast bars (player, target, focus, pet, boss, arena) and the Forever swing timer | store delegate saving into `modules.CastBars.bars.<key>` / `swing`; Vortex mode only |
| `auras.buffs`, `auras.debuffs`, `auras.enchants`, `auras.private` | Vortex aura blocks | store delegate saving into `modules.Auras.headers.<key>`; Vortex mode only |
| `ab.<bar>`, `ab.vehicle` | Vortex action bar headers, vehicle exit | `Movers:Register(key, frame, label, store)`: the store delegate (`active/get/set/apply/reset`) saves into `modules.ActionBars.bars.<key>`, not `Movers.frames`; Vortex mode only |

**Excluded, and why.** Everything with an Edit Mode system: Blizzard's action bars (Vortex bars are ours, above), unit frames, minimap, buffs/debuffs,
objective tracker, loot, talking head, vehicle seat, vehicle leave button, durability, encounter bar (including
`UIWidgetPowerBarContainerFrame`/`PlayerPowerBarAlt`), extra abilities, loss of control, raid warnings, timer bars
(`MirrorTimerContainer`), archaeology bar, status tracking bars, bags, micro menu, chat, tooltip anchor, damage
meter, cooldown viewer, personal resource display, encounter events. `UIWidgetBelowMinimapContainerFrame` (right
managed: UIParent lays it out every update), `TicketStatusFrame` (placed by the buff-frame status tray),
`GhostFrame` (secure, anchored to the top-center widgets) and full-screen helpers (`AutoFollowStatus`,
`ActionStatus`) are also left out.

* **Guard.** `IsManaged(f)` refuses any frame with `system` or `isManagedFrame`. Positions are applied with
  `ClearAllPoints`/`SetPoint` from outside; we never call `SetMovable`, `StartMoving` or `SetScript` on a Blizzard
  frame and never assign fields on it. Protected frames are deferred through `ns.Combat:Run`.
* **Unlock mode.** `/vortex movers` or the settings page: Vortex-styled overlays (drag on the overlay, wheel scale,
  Shift+wheel alpha, right-click reset, arrow keys nudge while hovered, Escape locks), an optional grid with snap
  and a toolbar (frame cycle, nudge buttons, scale/opacity sliders, reset, done). Keyboard input is enabled only
  while an overlay is hovered (no `SetPropagateKeyboardInput`). Unlocking is refused in combat, combat start and
  Edit Mode entry (`EditMode.Enter`) lock it.
* **Storage.** Per profile in `modules.Movers.frames[key] = { point, x, y, scale, alpha }`. Offsets are UIParent
  units from the nearest screen third, so positions survive UI scale and resolution changes.
* **Per specialization.** `profile.specModules[key]`, `profile.specs[specID][key]` (steps from `U.Diff`) and
  `profile.specKept[key]`: see `Core/DB.lua`. Read settings through `m.db`, never through `profile.modules[key]`.
* **Attached frames** (`Modules/Movers/Links.lua`). `modules.Movers.links[child] = { to = parent, ... }`: the child
  keeps its distance to the parent when that one is moved, scaled or reset in Layout mode, or resized in the settings
  (action bars, unit frames, cast bars). Frames are never `SetPoint` to each other (that would spread protection);
  the child's own saved place is worked out again and stored, so nothing runs while playing.

## 17. Games (flavours): retail and WoW Forever

Vortex is one code base for the two games that share Mainline's UI and secret rules: retail (Midnight 12.1.7,
`Vortex_UI.toc`) and WoW Forever (1.60.1, interface 16001, `Vortex_UI_Forever.toc`). Research and the measured
API differences: `docs/research/wow-forever.md`.

* **TOCs.** The client picks `<Addon>_Forever.toc` on Forever and `<Addon>.toc` elsewhere. Both list the same files
  in the same order; only `## Interface` differs, so `tools/gen_tocs.py` writes the Forever ones and `check_api.py`
  fails when they drift. Never edit a `_Forever.toc` by hand. A plugin whose own `feature` Forever does not have
  (Mythic+, the premade group list, SimulationCraft) gets no Forever TOC, and its folder is not installed there.
* **Detection.** `Core/Flavor.lua` (loaded right after `Namespace.lua`) sets `ns.flavor` from `GetBuildInfo()`'s
  interface number (16000–19999 = Forever) and `ns.gameName` for Diagnostics.
* **Features, not flavours.** Code never asks "is this Forever?"; it asks `ns:Supports(feature)`. `ns.FEATURES`
  maps a feature to the flavours that have it (`mythicplus`, `vault`, `sim`: retail) or to a runtime check
  (`encounterTimeline`/`encounterWarnings`: the game's `IsFeatureAvailable()`; `specSelection`:
  `C_SpecializationInfo.IsSpecSelectionEnabled`, Forever-only). `"!feature"` means "where it is missing".
* **Modules** take `feature = "…"`: without it the module is `unavailable` and `hidden` (never initialized or
  enabled, absent from the sidebar, search, Home, presets and the module picker; `Config:Show` falls back to Home),
  while its saved settings stay so a profile moves between the games unchanged. `descWithout = { feature, desc }`
  swaps the card text.
* **Option rows** take `feature = "…"`; `ns:RegisterOptions` drops them (a `tab` row takes its whole tab), keeping
  row identity when nothing is dropped. Sidebar groups take `without = { feature, label, icon }`.
* **Checks per game.** `.luacheckrc` defines `wow` and `wowf` stds; `VUI_FLAVOR=forever` points `check_api.py` and
  `check_ids.py` at `reference_forever_1.60.1.json` and `tools/ids/snapshot_forever.json`; the harness takes
  `forever` as its second argument and asserts every gate. `tools/check_flavors.py` runs all of it.

