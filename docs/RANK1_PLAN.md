# Vortex UI: the Rank 1 plan (5 Dec 2026)

Goal set by the owner: Vortex UI becomes the best-rated all-in-one UI on CurseForge and Wago, above EllesmereUI,
in features, completion, design and ease of use, on Retail (12.1.7) and WoW Forever (1.60.1).

This plan is built from three things: a study of the top addons as they stand today (benchmark below, sources in
`docs/research/BENCHMARK_2026-12.md`), an audit of this repository, and the in-game diagnostics Vortex already
collects. It is the source of the build loop's backlog (`docs/BUILD_LOOP.md`).

## Where the market stands (Dec 2026)

- Midnight's secret values ended whole addon kinds: WeakAuras (no Retail build), Hekili, GTFO, OmniCD/OmniBar
  (no Retail build), ElvUI's style filters, cutaway bars and tag logic. What survived moved onto Blizzard's own
  systems: Cooldown Manager, Damage Meter (`C_DamageMeter`), Encounter Timeline and warnings, 12.1 aura containers.
- EllesmereUI (v10.0.7, 3 Dec; 15.2M downloads; near-daily releases; Addon Trials winner) leads on configuration UX:
  Click-to-Edit Anything, one-key Unlock Mode with snapping, a six-step setup wizard that commits only at Finish,
  four screen-fitted Layout Sets, one-click themes with a live crossfade, spec overrides inside one profile,
  profile mirror groups, a presets gallery, clean uninstall, global fuzzy search, Forever Essentials.
- ElvUI (16.04, 2 Dec) is back with Forever support, the deepest unit frames and data texts, an install wizard and a
  plugin installer for layout packs.
- Best in class elsewhere: Danders Frames and VuhDo (raid frames: aura and filter designers, simulated test mode,
  undo/redo mover), Platynator and Plater (nameplate designers), Baganator (bags that "just work"), Chattynator
  (persistent chat history), Details!/BigWigs/DBM (built on `C_DamageMeter` and `C_EncounterTimeline`), Leatrix Plus
  (everything off until enabled, search shows what is on), MoveAny (move any Blizzard frame, chat-link profiles).

## What Vortex already has that most do not

Click-to-edit previews with quick bars and wheel sizing on Unit Frames; Studio (S1, S2); one window for every module;
Simple view; undo; live previews drawn by the real builders; per-element scope chips with Edit all; Opt.Shows
pickers (no tag typing); Forever gating by feature; built-in error reports and in-game diagnostics; ten locales. Since 24 Dec the
game's own windows, about 110 windows and dialogs with all their pages, in the same look (one walk over shared art instead of a
skin per window).

## The gap, by priority (each item is a backlog entry; *T1* = must have to compete, *T2* = to lead, *T3* = beyond)

### T1: parity where users judge first
1. **Click-to-edit on every family** (Group Frames, Nameplates, Action Bars, Cast Bars, Auras, Cooldown Manager):
   scope groups as tabs, segmented chips, hot spots with quick bars, wheel sizing, the v4 inline text options.
   (Studio S6.) Benchmark: EllesmereUI Click to Edit, Platynator designer.
   *Done 6 Dec (turns 47-48)*: a quick bar for every preview part, families over long chip rows (Action Bars, Cast
   Bars, Cooldown Manager), tabs on Damage Meter and Automation, wheel sizing on every family.
2. **Click to edit in the world**: a key or `/vortex edit` turns the live UI into hot spots; clicking a real frame opens
   its page scoped to it (EllesmereUI `/euiedit`). Vortex has Layout mode and previews; this joins them.
   *Done 6 Dec (turn 51)*: `/vortex edit` opens Layout mode; a double-click on any frame's box opens its page on that
   frame (its element chip or its row).
3. **Unlock mode to EllesmereUI's level**: snap to elements, screen and pixel grid, anchor picker, match dimensions,
   arrow-key nudge, undo/redo (Danders). Audit Movers against this list.
   *Done 6 Dec (turn 52)*: undo/redo, the anchor picker keeps the frame in place, snap to the screen's centre
   and edges; grid, frame snapping, nudge, scale and opacity were there. *Done 22 Dec (turn 62)*: a frame attached to another.
4. **Setup wizard that commits at Finish and resumes after a crash**, with screen-fitted layout sets (Classic centre,
   Healer, Low profile, Wide) and theme step with live preview. Vortex has `Config/Installer.lua`: bring it to this.
   *Done 6 Dec (turn 53)*: commit at Finish with Cancel, resume at the step after a crash or reload, layout sets
   Classic, Wide (spread fitted to the screen width), Healer (turn 57) and Low profile. *Theme step with live
   crossfade done 23 Dec (turn 65).* All of item 4 is done.
5. **Fresh-install quality**: the in-game diagnostics of 5 Dec showed default positions overlapping (cast bars,
   boss and arena frames, bars and cooldown viewers, buffs and minimap). Defaults must lay out cleanly at 1080p,
   1440p and ultrawide on both games; a smoke test runs the default layout through the overlap audit.
   *Done 5 Dec (turn 39)* for 1366x768 up to 2800x1200 on both games, with Blizzard's Cooldown Manager rows
   reserved. Screen fit done (turn 40): one scale choice (game's own, pixel perfect, any custom size) and a compact
   layout fit that makes room for the boss-fight overlays on 768-tall screens, in General and the setup wizard.
6. **Damage meter value text**: on Forever the rate showed as raw decimals ("9.1K (0.0021…)"); find the field and
   the formatter on Forever's `C_DamageMeter` and fix.

### T2: lead
7. **Appearance hub**: every look setting in one page, six themes, live crossfade preview, plus Vortex's
   accent-tinted art (EllesmereUI v10 Appearance, beaten with depth and the colour-following emblem).
   *Done 23 Dec (turn 65).* The whole window redrawn with pixel-exact shapes and one control kit 23 Dec (turn 68). The whole game screen in one design of its own 23 Dec (turn 69, `docs/SCREEN_DESIGN.md`). Home, the game's windows and the small HUD parts brought to the same level 23 Dec (turn 70).
8. **Spec overrides inside one profile** with automatic capture, and profile mirror groups with exclusions. *Mirror groups done 6 Dec (turn 56)* as modules shared by every profile. *Spec overrides done 22 Dec (turn 63).*
9. **Presets gallery and sharing**: import strings, chat-link sharing between players (ElvUI distributor, MoveAny),
   a gallery on vq8s.com/vortex. *Looks and profiles as chat links done 23 Dec (turn 66).* Left: the gallery.
10. **Raid frames designer**: aura and filter designer on the 12.1 containers, simulated test group with hover-to-
    settings, pinned frames, layouts that switch by content (Danders, Cell). *24 Dec (turn 76)*: every spell of yours in its own
    place on the game's aura container, so in fights too; six indicators for spells you pick, as an icon, a square, a bar that runs
    out, the colour of the health bar or an outline, with a glow when a new cast loses nothing and a flash when it lands; set by hand
    on a sample seen up close. Beyond EllesmereUI's buff manager: the last three looks, dragging, and spells found by name in every
    rank on Forever. *Turn 77*: a spell that is missing shows in grey. *Turn 81*: pinned
    players in a group of their own (right-click, `/vortex pin`, or the settings), and every tank instead of the main tanks. Done.
11. **Nameplate designer**: drag widgets on a live plate (Platynator), interrupt-aware cast bars and important-cast
    emphasis shared with unit frames (EllesmereUI). *24 Dec (turn 77)*: debuffs in a fixed order, a glow from the moment a new
    cast loses nothing, a list of spells never shown, each spell you fight with in a place of its own and in grey while it is
    missing (the list comes from the game's Cooldown Manager, no spell IDs to type), and four indicators with the looks of the
    raid frames, the bar's own colour among them. All of it clickable and draggable on a plate seen up close; the Studio
    has whole plates since turn 80. *Turn 78*: every other frame follows its buffs and debuffs in fights the same way (target, focus, boss,
    arena, raid; aura bars, glows on cooldowns, spec bars, blessings), yours first and in a fixed order on every enemy.
12. **Cooldown Manager depth**: per-spell glows and sounds, bars or icons, gear-slot on-use tracking, potion presets
    (EllesmereUI CDM, Coolinator). *Done* (checked 24 Dec): each row as icons or bars, glow, ready colour and sound per row, rows of
    your own with spells, items and trinkets, bars for any aura, reminders. Left: a sound or glow for one single spell.
13. **Boss timeline restyle**: re-render `C_EncounterTimeline` with user bars and colours, hide Blizzard warnings,
    break and pull events (BigWigs, DBM); keep Forever's pull/break timers. *Done* (checked 24 Dec): Encounters draws the timeline
    and the warnings itself, with a choice per boss ability, pull and break timers, a voice countdown and a BigWigs/DBM style.
14. **Global search that also shows what is on**, and a reload marker on options that need one (Leatrix). *Done 6 Dec (turn 54).*
15. **Clean uninstall/restore** of every CVar, Edit Mode value and chat setting Vortex changed (EllesmereUI). *Done 6 Dec (turn 55)* for CVars (Vortex never changes a player's Edit Mode layout; its own one is added only when asked; chat windows restore themselves when Chat is off).
16. **Forever extras**: on-next-swing glow, druid form mana bar, Shaman totem bar, classic talents/spellbook skins,
    pet happiness, flight timer polish (EllesmereUI Forever Essentials, NaowhForever). *Audited 6 Dec (turn 58): all present.*

22. ~~**What EllesmereUI 10.2.3 has and Vortex has not**~~ (read from its settings on the PC, 24 Dec). *Done 24 Dec (turn 73)*: own
    categories, protected items, a junk mark, a bank by category, a window that holds still while items leave it. *Done 24 Dec (turn 74)*:
    the meter at a new instance (keep, anew, ask), whole numbers with separators, "Reload UI" on the game menu, bags, bank and item
    counts of your other characters (with one search over all of them), bags as a list.

### T3: beyond
17. **History scrubber and hold-to-compare** before/after on every page (Studio S5). *Hold "Before" and a list of the last
    changes to take one back done 24 Dec (turn 81).*
18. **Scenes**: casting, shielded, low health, many auras, combat, in every preview (Studio S4).
19. **Motion polish**: relaxed animations off by default, zero cost while off; reduce-motion honoured.
20. **Public bug and idea hub on vq8s.com/vortex** with the reports Vortex already uploads, plain-language
    release notes, short in-game video guides.
21. **Performance proof**: `/vortex dev perf` numbers published per release; the settings window idle under 0.2 ms.

## From the repository audit (`docs/research/AUDIT_2026-12-05.md`), folded into the tiers above
- T1 add: **quick bar for every preview part** and the **missing hot spots** (audit 1, 7); **no more typing**:
  key-capture widget, spell/aura/talent pickers instead of spell list codes, click casting with the spell picker,
  pickers for muted sounds, BiS items and minimap buttons (audit 2-4, 15).
- T1 add: **consistent v4 pages**: family tabs for Action Bars, Cast Bars, Tracker; scopes for Encounters bar groups
  and Data Texts panels; tabs for Damage Meter and Automation; inline borders and backgrounds; Opt.Text everywhere;
  one segmented control; lists and popovers close on scroll (audit 8-14, 18).
- T2 add: **craft**: font sizes follow font scale, literal colours to tokens, 4 px grid, group frames preview at real
  size, Tracker overflow icons hidden properly, fewer frames per page (audit 12, 16, 17, 24, 25).
- Gates add: static checks for secret logic, taint and forbidden patterns; locale length and untranslated report;
  layout and design lint in CI with MIN_PX 12 and the window art; harness runs global hooks and stub comparisons
  raise; Forever core-alone in CI (audit 19-23).
- Docs: rewrite ARCHITECTURE and DESIGN_SYSTEM for v4, retire ROADMAP, bring CHANGES and FEATURE_COVERAGE current
  (audit 29, 30).

## Quality gates (every turn; see the skill `phoenix-ui-master` and `docs/BUILD_LOOP.md`)
- luacheck, check_api (both games), check_ids, check_locales, smoke harness (both games, real settings via VUI_SV),
  layout lint (0 overlaps, 0 outside), **design lint** (`tools/smoke/design_lint.py`: text under 11 px and WCAG
  contrast; ratchet from the 5 Dec baseline of 77 and 923, only ever lowered), check_flavors.
- In-game evidence: `/vortex report full` then `/vortex report`; `tools/vui_reports.py` reads errors and the in-game
  diagnostics of both games.
- Every fixed bug gets a smoke test that fails without the fix.

## Tracking loops
- **Daily watch** (scheduled task "Vortex UI daily watch", 07:22 Kuwait, on the owner's PC):
  `tools/watch/watch.py` reports new WoW builds (wago.tools) against AGENTS.md, new Blizzard UI source commits,
  new releases of the benchmark addons (EllesmereUI, ElvUI, Plater, Details!, BigWigs, DBM, Cell, Bartender4, Masque,
  Baganator, Platynator, Chattynator, Raider.IO, PGF, Questie), and new Vortex errors; it writes
  `bugs/watch_summary.md` with the three most valuable next items. Read-only.
- **Every turn**: read `bugs/watch_summary.md` and `bugs/reports.md` first.
- **On a new build**: the Game update prompt (refresh references, diff the API documentation, fix, regenerate).
- **On a benchmark release**: read its changelog, add what is worth beating to this plan.
