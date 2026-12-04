# Phoenix UI build loop

The standing brief for every working session on Phoenix UI. Read it first, do one turn of the loop, log the result at the bottom. The owner is VortexQ8.

## Mission

Phoenix UI must be the easiest addon in World of Warcraft to make a UI your own, at EllesmereUI's quality and then past it: every EllesmereUI feature plus Phoenix's extras, in Phoenix's own look. A player should be able to change anything they can see by pointing at it. EllesmereUI's code is never copied; its methods are studied and rebuilt in Phoenix's own architecture.

## Rules that never bend

1. AGENTS.md hard rules: no globals, theme tokens only, every string in all ten locales, lint clean, APIs verified for retail (12.1.7) and Forever (1.60.1), secret values never compared, nothing protected touched in combat.
2. Every gate green before a commit: `luacheck .` (both standards), `tools/check_api.py` (both flavours), `check_ids.py`, `check_locales.py`, the smoke harness (full and core alone) and `tools/check_flavors.py`.
3. Git: branch `feat/phoenix-colors`, never `main`, never force. The PC project folder (`C:\Users\Vorte\Phoenix_UI\repo`) is the working copy: edit there first, then commit, push to GitHub, then install to both clients (owner's standing instruction of 4 Dec). Lua 5.1 and luacheck for the PC's Linux shell: `. ../pctools/linux/env.sh`. A call there is limited to three minutes, so the long gates run in the cloud workspace on an exact copy of the PC tree.
4. English first; the other nine locales get the same keys and are polished later.
5. No FPS cost: nothing in the settings window runs when it is closed; no OnUpdate while idle; the frame budget test must hold.
6. Say what was not verified. The offline renderer cannot see the game; anything only the game can show is listed as "needs an in-game look".

## The loop

One turn, in this order:

1. **Pick** the top open item of the backlog below (or what the owner just asked for; an owner message always goes first).
2. **Study** how EllesmereUI solves it: open its files under `_forever_/Interface/AddOns/EllesmereUI*`, read the method (what the player sees and can do), write two or three lines of findings into this file. Never paste its code.
3. **Design** the Phoenix version so it is at least as easy: fewer clicks, the real thing shown, direct manipulation where possible. If Phoenix can do something EllesmereUI cannot (undo, search, drag in preview), use it.
4. **Build** in the module's own code path: previews call the builders that draw the real frames, never a mock.
5. **Check the page end to end** with the page checklist.
6. **Gates**, then commit, push, pull on the PC, install to retail and Forever.
7. **Log** the turn (date, what changed, what needs an in-game look) and re-rank the backlog.

## Page checklist (every page touched in a turn)

- **Preview**: only if the page styles something drawn on screen. One sample of the element picked in the scope bar, centred, real size, drawn by the real builder, every part present, the player's own spells, name and class on it, motion live (casts fill, cooldowns sweep) unless Reduce motion is on. Tabs that change nothing on the sample hide it.
- **Direct editing**: every part of the sample is a hot spot. Click jumps to its settings and flashes the row; dragging an edge sizes it; dragging the body moves it.
- **Lists**: anything that is a list of spells, items, auras or names is shown as rows with the real icon and name, added from a picker of what the player really has, removed with one click, reordered by dragging. Never a box of typed IDs as the only way.
- **Icons**: real game art for spells and items; Phoenix icon set for interface symbols; no placeholder squares.
- **Texts**: short label, one-line description, same word for the same idea on every page (duplicate scan `tools/check_dupes.py`), no jargon, no cut-off or overlapping text (`tools/smoke/layout_lint.py`).
- **Organising**: most used first; at most six tabs; sections fold; one owner per setting, link rows elsewhere; advanced options behind a cog.
- **Feedback**: a change shows on the sample and in the world at once; Undo names it; a module that is off says so.

## What EllesmereUI does (method notes)

- **Preview where it helps**: only on pages styling an on-screen element (action bars, unit frames, raid frames, nameplates, resource and cast bars, cooldown manager, data bars, Mythic+ timer, tooltip). None on chat, bags, minimap, damage meters, quest tracker, friends, group finder. Cleared on tabs it does not serve.
- **A 1:1 replica**: one sample at the real on-screen pixel size, built part by part to mirror the live frame (it keeps a hand-written copy; Phoenix reuses the real builder, which cannot drift).
- **The player's own data**: class, spec, level, name, portrait and spell icons come from the character (spell textures from spells the character knows), so the sample looks like their game.
- **Click navigation**: invisible hit areas over each part scroll to and highlight the matching setting.
- **Direct manipulation in the cooldown manager**: the bar is shown with its real spells; click a slot to open a spell picker (the character's spells with icon and name), drag to reorder, right-click to remove.
- **Sample values re-rolled** when a tab opens, so text formats are seen with varied numbers.

## Backlog (top first)

1. **Phoenix Studio** (owner, 4 Dec): build steps S1 to S6 in `docs/STUDIO.md`.

2. **Names under the tiles** when a spell list is short.
3. **Action Bars preview**: hot spots on the hotkey and count texts (needs a text hot spot that does not start a size drag).
4. **Row flash** exists (`row:Flash()` on every jump); compare its strength with EllesmereUI in game.
5. **Simple view, fine pass**: review which rows count as fine-tuning page by page (`advanced = true / false` on the row overrides the key rule in Renderer.lua).
10. **Other nine locales** reviewed by page.
11. **Audit waves 0 to 4** from `PUI_AUDIT_2026-11-07`.

## Log

- **10 Nov 2026, turn 1**: preview policy applied (13 pages keep a preview, 17 lost it, tabs can opt out with `preview = false`). Nameplate preview is one full plate with a live cast. Needs an in-game look: plate centring.
- **10 Nov 2026, turn 2**: samples wear the character's own spells (icons from the action bars, cast named after the real spell) in every preview and in Test frames. Every part of the nameplate and unit frame samples is a hot spot (name, health text, power text, portrait, marker, auras, cast bar, class resource); edges of a part drag its size where the page has a size row. This file written. Needs an in-game look: real icons appear, hot spots land on the right rows.
- **10 Nov 2026, turn 3**: `ns.Opt.SpellList` (Config/SpellList.lua): lists of spells and items are tiles with real icons, right-click to remove, drag to reorder, a + tile with a spellbook or bag picker and search, the list still editable as text. Applied to six lists (Tracker custom bars, aura glows, wanted auras, aura bars; Action Bars item bar and ring). Needs an in-game look: icons resolve for names and items, drag reorder lands on the right tile, the picker popover position.
- **10 Nov 2026, turns 4 to 6**: pickers on the three single-spell fields (`single`, `store = "name"`, `addSuffix`). Custom Cooldown Manager bars preview their own spells; the preview is a hot spot to the list. Cast Bars preview audited: live casts, hot spots on icon, name and timer. Needs an in-game look: the picker inside the range-fade cog popover, the trigger spell stored by name.
- **10 Nov 2026, turns 7 and 8**: Group Frames and Auras previews audited (hot spots). Tabs: no page over six (Nameplates 9 to 6, Group Frames 8 to 5, Unit Frames 7 to 6), guarded by a harness test. Needs an in-game look: the merged tabs read well and are not too long.
- **10 Nov 2026, turn 9**: search results highlight the typed words; up, down and Enter work from the search box. Needs an in-game look: the edit box passes the arrow keys (OnKeyDown) on both clients.
- **10 Nov 2026, turns 10 and 11**: custom Cooldown Manager bars are edited in the preview (right-click remove, drag reorder, click to the list, with Undo). Previews audit finished for Data texts, Tooltip, Cooldown text, Mythic+ timer (hot spots). Needs an in-game look: drag reorder inside the preview, Undo after a removal.
- **10 Nov 2026, turn 12**: Simple view (footer button, off by default): rows whose key ends in a fine-tuning word hide; a jump from search or the preview reveals the row. Needs an in-game look: the footer still fits at the smallest window width; the choice of hidden rows feels right.
- **10 Nov 2026, turn 13**: full render of 98 views: 0 overlaps, 0 outside the window, 9 one-line header descriptions cut by design (full text in the tooltip). Anchor conflicts (72, then fewer after the description row fix): the remaining ones are a top corner plus RIGHT on regions with an explicit or text height, which the game resolves from the top and the height, so they stay warnings and are not rewritten blind. Range differences between frame families (9) reviewed: they follow the elements' real sizes (a nameplate cast bar is smaller than a unit frame's), left as they are. Spell list texts translated in nine languages.
- **11 Nov 2026, turn 14 (polishing sweep)**: layout matrix of seven sets (two sizes, font x1.3, deDE, frFR, ruRU, esES). Fixed: footer sentence against the scale label (deDE, frFR), slider value box and Size & position button at font x1.3, mixed English spelling, list descriptions that still spoke of typed IDs, item list split on spaces, two long German labels. The Russian overlaps were a measuring fault of the tool (Cyrillic measured as spaces), fixed in `shot_metrics.py` and `shot.lua`; the bundled fonts hold no Cyrillic, so the Russian client draws with its replacement font and its real widths need an in-game look. Left open: header descriptions cut to one line by design; long German and French breadcrumbs cut at the smallest window; the other nine locales still carry the old list descriptions.
- **4 Dec 2026, turn 15 (first in-game data)**: the Forever client ran the 11 Nov build on 20 Nov (game build 1.60.1.70862; the ID snapshot is still 70532). Its saved diagnostic: 0 Lua errors, 27 frames placed, 111 texts checked. Fixed from it: the audit's own failure on a secret boolean from `IsVisible` (DevDiag.lua), `hidden-enabled` lowered to a note. Fixed from the sweep: header height follows the font scale (Glows at x1.3). Open from the diagnostic: `WhoFrame.ScrollBox` was not found on Forever, so the Who list stays unstyled there; it needs `/dump WhoFrame.ScrollBox ~= nil` with the Who tab open, or a look at the Forever interface source. Retail has not run Phoenix UI since 3 Nov (its saved settings date from then). `main` on GitHub was reset on 15 Nov to the 3 Nov state (PR #73) and does not hold the work of 7 to 11 Nov or this turn; this branch stays `feat/phoenix-colors`.
- **4 Dec 2026, turn 16 (game update)**: Retail is on 12.1.7.71263 and Forever on 1.60.1.71139 (read from the install's `.build.info`). References, lint standards and ID snapshots rebuilt from those builds (wow-ui-source `live` and `forever`, BlizzardInterfaceResources, wago.tools); files renamed to `*_12.1.7`; TOCs at 120107. Diff of the API documentation against the old builds: Retail 71 names removed, 323 added, 43 secret flags changed; Forever 1 removed, 10 added, 4 changed; Phoenix uses none of the removed or changed ones except the taxi hover hook. `mainline_files.py` now honours `[ExcludeLoadGameType]`. Who list on Forever skinned in `LFGWhoListFrame`. Rules for 12.1.7 written into `.cursor/rules/midnight-secrets.mdc`. Not regenerated: `deprecated_12.1.7.json` is the 12.1.5 list under a new name (the lint standard already leaves out every `Blizzard_Deprecated*` file). Needs an in-game look: Phoenix UI loads on Retail 12.1.7 without the out-of-date flag; the Who list rows in Forever's group finder.
- **4 Dec 2026, turn 17 (audit wave 0, part 1)**: C2 pingable frames keep their unit in `f.puiUnit` and every reader goes through `UnitFrames.UnitOf(f)` (nameplates and cast bars keep `f.unit`); the hover tooltip is set by Phoenix, not by `UnitFrame_OnEnter`. C1 bag buttons never created or laid out in combat (pool warmed out of combat, repaint only in combat, layout after combat; bank the same), C10 bank window is a retail-only feature, C12 failed migration steps are not stamped and retry, C14 repair and sell junk default off with migration step 10 keeping existing profiles' behaviour (schema 10). Still open in wave 0: C3 (licence line, waits for the owner), C7 (re-verify), C8, C9 (objective tracker size and collapse), C13 (central ticker). Needs an in-game look: ping a Phoenix party or target frame; the unit tooltip on hover; loot in combat with the Phoenix bag window open and closed, then open the bag in combat; the bank on Forever.
- **4 Dec 2026, turn 18 (design v3, step 1, owner)**: owner's verdict: the GUI is not organised and its design is the top priority; design choices left to Claude. Proposal and side-by-side in the design file "Phoenix UI settings redesign". Step 1 built: window art off by default, flat sidebar (fixed rows plus HUD / Interface / Utility / Phoenix headings; groups regrouped: Mythic+ and Combat text to HUD, Data texts, Item level and Social to Interface, Damage meter and Spell history to Utility), page header without tile or breadcrumb, plain section titles, preview as an inset stage, slim footer. Next: row density and two-up rows on every page, the element picker, the Home page, then a page-by-page pass. Needs an in-game look: the whole window.
- **4 Dec 2026, turn 19 (design v3, step 2)**: Home page in the new style (page margins 45, brand without a box, flat tiles, two columns of group cards with text rows and switches, quick actions and the filter row hidden; both kept as objects for callers and tests). Layout button hidden on locked pages. The preview stage's extra space is offline only: in game the stage measures the drawn frame (the harness reports no child geometry). Needs an in-game look: Home at the default and the smallest window.
- **4 Dec 2026, turn 20 (media, owner)**: 16 original bar faces (gen_textures.py: value-noise fbm helper, style `classic`, locale MEDIA_STYLE_CLASSIC in ten languages); existing faces regenerate byte-identical. Pickers show the source addon of LibSharedMedia items (`Media.SourceOf`) and search matches it. Licence review in CREDITS.md: ElvUI all rights reserved (shown at runtime only), SpartanUI MPL 2.0 but nothing worth importing with a clear origin. Needs an in-game look: the new faces on unit frames and nameplates; source names in the picker with ElvUI or SharedMedia installed.
- **4 Dec 2026, turn 21 (Studio S1, owner)**: new page Unit Frames Studio (`Config/Studio.lua`, sidebar under Unit Frames, "Open Studio" button on the Unit Frames header). Player and Target from the real builder side by side on a canvas across the page; a frame picker swaps the pair for Focus, Pet, Boss …; parts listed from the preview hot spots (new: health bar, power bar); a click on the frame or the list outlines the part and opens only its rows, scoped to that frame (`Studio.Schema`, `PrefixesFor`, `Matches`). Smoke test "studio unit frames". Needs an in-game look: the outline on the chosen part, hover from the list showing the part, the canvas height with large frames.
