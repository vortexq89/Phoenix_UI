# Benchmark of the top WoW UI addons (5 Dec 2026)

Gathered from CurseForge project and file pages, GitHub tags and source headers, warcraft.wiki.gg API notes,
Blizzard news, Wowhead, Icy Veins. CurseForge shows downloads, not ratings. Reddit was unreachable. Items marked
[unverified] could not be confirmed. Method only: no addon code is taken into Phoenix.

## Platform (what Midnight changed)
- Secret values (12.0 on): combat values reach addons as secrets; display APIs accept them, logic cannot. No combat
  log, no addon comms in restricted contexts, unit identity secret in instances. 12.0.5 reopened some aura booleans and
  let formatters take secrets. 12.1.0 rebuilt auras on AuraContainer/AuraButton/AuraGroup (SecureAuraHeaderTemplate
  gone, UNIT_AURA payloads secret, aura buttons forbidden while auras are secret). 12.1.5: damage meter sourceGUID
  and arena specs secret, Cooldown:SetCooldown/Clear blocked on protected frames. 12.1.7: GUID server/spawn parts
  obfuscated per session, no TOC variable expansion. Forever 1.60.1: mainline family, secrets active, FrameStrata
  secret aspect, 12.1 aura containers, launched 4 Nov 2026.
- Died or degraded: WeakAuras Retail, Hekili, GTFO, OmniCD/OmniBar Retail, ElvUI style filters, portraits, cutaway
  bars, tag logic, nameplate alpha fading, chat copy beyond the session.
- Blizzard built-ins to build on: Cooldown Manager (profiles, sounds, target debuffs, externals), Damage Meter
  (server-validated, 3 windows, per-spell breakdown), Encounter Timeline and warnings (three severities; DBM's author
  calls it buggy and uncustomisable), personal resource HUD, important-cast highlight, raid frame defensives.
- How the leaders integrate: BigWigs and DBM read `C_EncounterTimeline` (event state, list, info, time remaining),
  add edit-mode/script events, hide Blizzard warnings (`C_EncounterWarnings.SetWarningsShown`); Details! reads
  `C_DamageMeter` sessions; EllesmereUI and ElvUI hook or skin the Cooldown Manager.

## The addons (version, date, downloads, what matters)
- **EllesmereUI** v10.0.7 (3 Dec), 15.2M, Retail+Forever, near-daily releases, Addon Trials winner. 20 modules,
  each optional. Click to Edit Anything (`/euiedit`), Unlock Mode (snap to elements/screen/grid, anchors, match
  dimensions), six-step setup wizard (writes nothing until Finish, resumes after a crash), four screen-fitted
  Layout Sets, v10 Appearance hub with six themes and live crossfade, relaxed motion (off by default), global fuzzy
  search with breadcrumbs, spec overrides ("Editing as"), profile mirror groups, presets gallery, video guides,
  clean uninstall, panel scale 75-200 %, own Ace replacement, every feature off-cost until on. CDM: icons or bars,
  per-spell glows and sounds, 19 gear slots, potion presets, pandemic glow. Raid frames on 12.1 containers with
  animated borders and a solo preview. Forever Essentials: threat, flight timer, heal/cost prediction, level
  colours, character sheet, pet happiness. Complaints: "too similar to ElvUI", many open issues before it moved to its
  own bug tracker.
- **ElvUI** 16.04 (2 Dec), one TOC for Retail, Forever and classics. Install wizard, plugin installer for layout packs,
  profile distributor (send to players), per-module copy, options search, movers. Lost features above; returned:
  aura highlight, secret-safe class colour, classification colours. WindTools 4.25 (8.2M): item tools, alerts, game
  bar, ~30 addon skins, CVar editor.
- **Plater** v664 (Dec), 106M: 500+ settings, scripts/mods, new Designer, 12.1 aura API. **Platynator** (1 Dec),
  20.2M: visual drag designer, click an element for its settings, styles, mob-type colours, claims best performance.
- **Danders Frames** 5.5.0 (Oct), 4.5M: Aura Designer, Filter Designer, click casting per spec, mover with
  snap/grid and undo/redo, auto layouts by content, pinned frames, `/df test` 1-40 simulated frames with hover to
  settings. **VuhDo** 3.219 (30.1M): 40 click and 16 mouseover bindings, wizard. **Grid2** 4.1.9. **Cell**: Retail
  build frozen (r279-beta, deprecated TOC).
- **Details!** (Oct/Nov), 371.6M: built on `C_DamageMeter`, plugins (encounter details, charts, death logs,
  timeline), Forever TOC. **BigWigs** v429.1, 211M; **DBM** 12.1.26, 638M: timeline re-render, role filters, voice
  packs.
- **Bartender4** 4.19.2 (82M): paging, state drivers, fading. **Dominos** (22.8M): best in-place config (right-click
  a bar). **MoveAny** (21.8M): move/scale/hide any Blizzard frame, grid, picker, arrow nudge, chat-link profiles.
  **Masque** 12.1.8.
- **Baganator** (39.5M): single or category view, search operators, all characters in tooltips, "just works",
  ~4x faster claim. **BetterBags**, **ArkInventory** (rule categories).
- **Chattynator** (2.2M): persistent history 2,500+ lines, command history, themes. **Prat** (35M): 30+ modules.
- **SexyMap** (37.6M): border presets, gathering HUD. **Leatrix Plus** (83M): all off until enabled, search shows
  what is on, reload markers. **Narcissus**: photo-mode character pane. **Raider.IO**, **PGF**, **sArena Reloaded**
  (Retail; Forever has no arenas), **Questie** (Forever).
- Forever-specific: NaowhForever (journal, BiS, trainer planner, threat/swing timers); BigWigs, DBM, ElvUI, Questie,
  Details!, Leatrix, Baganator ship Forever in their main package.

## Best in class by area
| Area | Best | Why |
|---|---|---|
| Unit frames | ElvUI depth, EllesmereUI UX | tags and options; click-to-edit |
| Raid frames | Danders Frames | designers, test mode, undo/redo mover |
| Nameplates | Plater depth, Platynator UX | 500+ settings; live drag designer |
| Action bars | Bartender4; Dominos config | paging/state drivers; right-click a bar |
| Cast bars | EllesmereUI | interrupt-aware tint shared with plates and frames |
| Auras | Danders Frames | aura/filter designers on 12.1 containers |
| Cooldowns | EllesmereUI CDM | per-spell glows/sounds, gear slots, potions |
| Bags | Baganator | zero config, search, alts in tooltips |
| Chat | Chattynator | persistent history, themes |
| Minimap | SexyMap | borders, HUD |
| Data texts | ElvUI | mature, Forever-specific texts |
| Damage meter | Details! | on server data, more views |
| Boss timeline | BigWigs, DBM | re-render timeline, hide warnings |
| Profiles | EllesmereUI, ElvUI | spec overrides, mirror sync, gallery; distributor |
| Setup | EllesmereUI | commit at Finish, resume, fitted layouts |
| Config UX | EllesmereUI | click-to-edit, unlock mode, search |
| Forever | ElvUI, EllesmereUI | full suites with Forever extras |

## The 25 ideas to adopt or beat (ranked)
1 Click to edit anything. 2 One-key unlock with snapping, nudge, undo/redo. 3 Wizard that commits at Finish and
resumes. 4 Screen-fitted layout sets. 5 One-click themes with live preview. 6 Spec overrides in one profile.
7 Visual designers (plates, auras, cooldowns). 8 Simulated test mode with hover-to-settings. 9 Cooldown Manager
depth. 10 Boss timeline re-render. 11 Damage meter on `C_DamageMeter`. 12 Global search showing what is on.
13 Off by default, zero cost until on. 14 Presets gallery and import strings. 15 Player-to-player and chat-link
sharing. 16 Profile sync groups with exclusions. 17 Clean uninstall/restore. 18 Unified skins on every game,
third-party skins. 19 Modules that work with no setup. 20 Persistent chat and command history. 21 Interrupt-aware
cast bars and important-cast emphasis. 22 Raid tools panel. 23 Forever-native extras. 24 Relaxed optional motion.
25 Public bug tracker, idea voting, video guides, plain release notes, fast updates.

## Sources
warcraft.wiki.gg Patch 12.0.0, 12.0.5, 12.1.0, 12.1.5, 12.1.7 and 1.60.1 API notes; news.blizzard.com articles
24223311, 24246290, 24244638; Wowhead news 382190, 380096, 379952, 379467; Icy Veins (WeakAuras, damage meters,
ElvUI, Forever UI guides); seramate.com DBM timeline article; CurseForge pages of every addon above;
github.com/EllesmereGaming/EllesmereUI, tukui-org/ElvUI, BigWigsMods/BigWigs, DeadlyBossMods/DeadlyBossMods,
Tercioo/Details-Damage-Meter, Tercioo/Plater-Nameplates, Nevcairiel/Bartender4, Questie/Questie, WeakAuras/WeakAuras2,
enderneko/Cell; ellesmereui.com.
