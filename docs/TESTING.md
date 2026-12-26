# Testing in the game

`python3 tools/test.py` proves that every file loads, every page and setting works, every sample follows its settings, nothing
overlaps and the pictures are right. Four things only the game itself can show: secret values in restricted combat, taint,
portraits, and frame rate. This is the list for those, about 20 minutes per game. Do it before a public release.

Before you start: `/console scriptErrors 1`, `/console taintLog 2`, a copy of `WTF\Account\<account>\SavedVariables`.

## 1. In town (5 minutes)

- Log in, `/reload`, log out and in again: no error, positions and settings kept.
- Open the settings, click through every page once. Switch the theme on Home and back.
- Layout mode: move, scale and undo one frame. Enter and leave Blizzard's Edit Mode.
- Bags, merchant (buy, sell junk, repair), mail, map (small and full screen), quest log (list, one quest, search), achievements,
  character, talents and Dungeons & Raids: open and close each one, click through its tabs. One tab is lit, no text on another.
- The small ones: macros, chat settings, guild bank, a trainer, a loadout or equipment set (new, rename), the clock. Nothing gold or
  metal, every button clicks, every field takes text.
- Accept a quest and turn one in, read a book: light writing on a dark page. Skins > Appearance > Window style "Blizzard" and back.
- Whisper yourself: the tab, the timestamp and the link work.

## 2. A training dummy (5 minutes)

- `/console secretCombatRestrictionsForced 1`, fight for a minute, then set it back to 0.
- Health, power, class resource and cast bar move; keybinds, cooldowns, charges and out-of-range colours on the bars are right.
- Buffs and debuffs show time and colour; right-click still removes a buff in combat.
- Target: your debuffs come first and in the same order all through the fight, others' stand after them in grey, and one glows from
  the moment a new cast loses nothing. The same on focus and boss frames.
- Cooldown Manager: a bar for a buff you listed runs down in the fight, and the glow of an aura on its cooldown comes and goes.
- The damage meter counts, and Reset empties it.
- Change stance, form or page while fighting: the bar follows.

## 3. A dungeon or a battleground (10 minutes)

- Party frames: health, range fade, aggro glow, ready check, summon and resurrection icons. In the fight: debuffs appear, one you can
  remove colours the frame, a big defensive has its icon.
- As a healer: each of your heals has its own place on the party frames, in the fight too, and its time runs. A click on such an icon
  heals the player under it. Pick a spell for an indicator (Group Frames > Auras) and try the looks bar, health colour and outline.
- Nameplates: threat colours, casts, target line; no drop in frame rate on a big pull. Your debuffs keep one order, and each
  glows from the moment a new cast loses nothing. In Nameplates > Auras try "Each spell in its own place" with "Missing
  spells in grey", and an indicator that colours the bar.
- Boss frames, boss timers and warnings (Retail), pull timer.
- Mythic+ (Retail): the timer, forces and boss splits.
- Forever: swing timer, threat window, stance and pet bars, the smaller raid layout.

## 4. Afterwards

- `Logs/taint.log` holds no line that blames Vortex.
- `/vortex report full`, then `/vortex report`: the report is saved for the next work session. The Bugs page lists what went wrong.
- One other language (`/console textLocale deDE`): no empty boxes, no cut words.
