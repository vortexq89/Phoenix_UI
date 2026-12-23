# Phoenix UI public plugin API (v1.2)

Third-party addons extend Phoenix through the global, read-only table `PhoenixUI` (Core/API.lua).
Phoenix's internals (`ns`) are private and may change; this API is the stable contract.

## Versioning
- `PhoenixUI.API_MAJOR` / `API_MINOR` — major bumps break compatibility, minor bumps only add.
- `PhoenixUI:GetVersion()` → addonVersion, major, minor.
- `PhoenixUI:Supports(major, minor)` → true when major matches and minor ≤ current. Check it before registering.
- Pass `apiMajor = 1` in your definition to fail loudly on a mismatched Phoenix.

## Setup
TOC: `## Dependencies: Phoenix_UI`, `## Interface: 120107` (retail) plus a `_Forever.toc` at 16001 (or one TOC with
`## Interface: 120107, 16001`). Phoenix does not scan folders: your plugin appears because it calls `RegisterPlugin`. Use a
vendor-prefixed folder such as `MyAddon_Phoenix`; `Phoenix_UI_<Key>` folders are Phoenix's own load-on-demand plugins.

## Registration
`PhoenixUI:RegisterPlugin(key, def)` — key is `Vendor_Name` (`[%w_]+` with an underscore), unique, not starting with
`Phoenix` and not a Phoenix plugin or reserved key (Raid, Cooldowns, Reminders, Toast, Quickdraw, Macros, MythicPlus ...). `def`:
| field | meaning |
|---|---|
| label, desc, category, order, icon | plugin manager entry (category: system/interface/combat/social/utility) |
| defaults | saved settings; `enabled` controls the toggle |
| OnInitialize, OnEnable, OnDisable, Refresh | lifecycle; Refresh is called after every settings change (live, no /reload) |
| apiMajor | required major version |

Returns the module: `module.db`, `module:IsEnabled()`, `module:Refresh()`. Registering after login binds, initializes and enables immediately. `PhoenixUI:GetPlugin(key)` returns a registered plugin.
`Refresh` is only called while the plugin is enabled. `PhoenixUI:GetState(key)` → state ("enabled", "disabled", "errored" …),
reason; `Listen("PUI_MODULE_STATE", ...)` to observe changes. An error in `OnInitialize` leaves the plugin "errored".

## Settings, movers, theme
- `RegisterSettings(key, rows)` — same row schema as Phoenix pages (header, toggle, range, select, color, texture, input, button, description); `key` is a dotted path into `module.db`.
- `RegisterMover(key, frame, label[, store])` — Layout-mode mover; Phoenix saves the position unless you pass a store `{get,set,apply,reset}`. Returns false when the Movers plugin is off.
- `Color(token)`, `Font(role)`, `BarTexture()`, `CreateText(parent, role, token, justify)`, `StylePanel(frame, "base"|"raised"|"sunken")`, `OnTheme(frame, fn)` — Phoenix Font and theme, re-applied on theme change.

## Art kit (retired)
The picture art kit of 1.1 and 1.2 is gone from Phoenix. Its calls (`OverrideArt`, `ArtToken`, `PaintArt`, `PaintIcon`,
`RegisterIcon`, `SetModuleIcon`, `DressArt`, `ArtEnabled`) still exist and do nothing, so an older plugin keeps loading. Use
`StylePanel` for a box: it takes the theme's colours, corners and border.

## Events and combat
- `On(event, owner, fn)` returns false (and keeps nothing) for an event the client does not know, `Off(event, owner)`, `Listen(message, owner, fn)`.
- `AfterCombat(key, fn, ...)` — runs now or after combat lockdown ends (deduplicated by key).
- `IsSecret(v)` — secret values must be passed to widgets (SetValue/SetText), never compared or computed with.
- `OpenSettings(key)`.

## Rules for plugins
No OnUpdate polling (use C_Timer), every setting applies live, and do not reach into `ns`.

## Sample
`docs/samples/Phoenix_UI_Hello/` — a themed movable panel with a settings page.
