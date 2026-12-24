# Windows: how they are built

The game screen has its own page, [SCREEN_DESIGN.md](SCREEN_DESIGN.md). This one is about the settings window, the small
windows around it, and the game's own windows. The numbers live in one table, `W.EUI` (`UI/Widgets/Core.lua`); colours are theme tokens (`Core/Theme.lua`).

## Principles

1. **Whole pixels.** Every corner, ring, knob and icon is a picture of its exact size on the screen (`Skin:RoundFill`,
   `Skin:Border`, `Skin:Disc`, `Skin:PixelSize`, `ns.Icons`). Nothing round is ever a scaled picture.
2. **One step per level.** Window, card, control: each is one tone lighter than what it lies on. A field that holds a value is
   one tone darker instead.
3. **The accent means "on" or "chosen".** Switches, the open tab, a picked chip, the one main button. Never decoration.
4. **The preview is the module.** It is drawn by the module's own code with sample data, at the size it has in the game.
5. **One right edge.** Controls of a card end on one line, in rows of one and of two.

## Measures

| Part | Value |
|---|---|
| Window | 1300 x 946, sidebar 295, header 138, tab strip 40, footer 82, page padding 45, corners 12 |
| Card | corners 10, title 15 px, rows 50 high, a hairline between rows |
| Two settings in one row | from 350 px each, 42 px between them; three from 180 px |
| Button, field, dropdown | 28 high, corners 6 |
| Switch | 38 x 20, a 14 px knob; checkbox 18, corners 5 |
| Slider | 4 px track, 14 px knob, a value box beside it |
| Text | body 14, small 12, titles 15, page title 24; Phoenix Font 2 |

## Page

Header (module, one line of at most 95 characters, the switch), tabs (six at most), preview, cards. The first card of a page
that starts with "who draws this" is called General. A toggle that is the first row under a header becomes the card's own switch.
Every page opens on something that can be seen: a preview, or for Home the player's own frame.

## Phoenix's versions of the game's windows

Merchant, mail, character, friends and the others share one shell (`Phoenix_UI_Skins/Replace.lua`): `M.WindowHead` (title band,
Blizzard's own window one click away, close), `M.PaintWindow`, `W:TabButton`, `M.ReplaceList` (one line in the middle of a row, a
second line only where the row is tall enough) and `W.ItemCard`. A box that nobody shaped takes its corners from
`Skin:Panel`: a window the theme's, a card inside it at most 4.

## The game's own windows

About 75 windows of the game (character, group finder, map and quest log, mail, trainers, guild bank …) keep their places, sizes and
clicks and get Phoenix's look. One switch per window (Skins), three styles: Phoenix, Minimal (no title band, no portrait) and
Blizzard (the game's metal frame in the theme's colour).

| File in `Phoenix_UI_Skins` | What it does |
|---|---|
| `Skins.lua` | the list of windows (`M.WINDOWS`), the shell around each, close button, tabs |
| `Dress.lua` | one walk over a window: old art fades (`OLD`, `KEEP`), words take Phoenix's face, new rows are dressed as the game makes them; `M.Shell` draws frame, title band and the ring around the portrait |
| `Controls.lua` | what a frame is (`M.ControlOf`) and how it is drawn (`CONTROLS`): fields, buttons, checkboxes, dropdowns, tabs, headings, scroll bars, insets … |
| the others | what only one window has (`WorldMap.lua`, `Gossip.lua`, `Achievements.lua` …) |

Rules:

1. **Art is faded, never moved or written over.** `Skin:KeepHidden` holds it against the game bringing it back, `Skin:Restore` undoes
   whatever was changed on a piece, once, whoever asks first.
2. **By the name of the art, not by window.** A new window needs a line in `M.WINDOWS`; what still looks old after that is one more
   word in `OLD` or one more kind in `Controls.lua`.
3. **Words keep their size and meaning.** The game's yellow becomes the theme's text colour; item quality, quest difficulty, class
   colours and red warnings stay. Dark ink turns light only where its paper went.
4. **Dark quest pages** use the game's own setting (`questTextContrast`), so quests, gossip and books are written light by the game.
5. The Great Vault and the keystone window are pictures from edge to edge: only their x is ours.

## How it is checked

```bash
PUI_SHOT_OUT=/tmp/p PUI_SHOT_PAGES=ALL lua5.1 tools/smoke/harness.lua . retail       # every page and tab as a scene
PUI_SHOT_OUT=/tmp/w PUI_SHOT_WINDOWS=1 lua5.1 tools/smoke/harness.lua . retail       # Phoenix's versions of the game's windows
python3 tools/screen.py retail --out /tmp/s                                          # the game screen in four situations
python3 tools/windows.py retail --out /tmp/b --windows character,worldmap            # Blizzard's windows, built from the game's own XML
python3 tools/windows.py retail --out /tmp/b --check                                 # all of them: old art, unreadable words, tabs, and the way back
python3 tools/smoke/shot_render.py /tmp/p/home.json home.png                         # a scene as a picture
python3 tools/smoke/layout_lint.py /tmp/p --cuts; python3 tools/smoke/design_lint.py /tmp/p
```

`tools/windows.py` needs the reference checkouts (AGENTS.md 2). The windows are filled by hand-written scenes
(`tools/smoke/blizzard_scenes.lua`, `blizzard_map.lua`, `blizzard_camelot.lua` for WoW Forever's own); a window without a scene is drawn as
its XML leaves it. What the pictures cannot show: art the game's code sets while it runs.
