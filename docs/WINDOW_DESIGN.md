# The settings window: how it is built

The game screen has its own page, [SCREEN_DESIGN.md](SCREEN_DESIGN.md). This one is about the settings window and the small
windows around it. The numbers live in one table, `W.EUI` (`UI/Widgets/Core.lua`); colours are theme tokens (`Core/Theme.lua`).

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

## How it is checked

```bash
PUI_SHOT_OUT=/tmp/p PUI_SHOT_PAGES=ALL lua5.1 tools/smoke/harness.lua . retail       # every page and tab as a scene
PUI_SHOT_OUT=/tmp/w PUI_SHOT_WINDOWS=1 lua5.1 tools/smoke/harness.lua . retail       # Phoenix's versions of the game's windows
python3 tools/screen.py retail --out /tmp/s                                          # the game screen in four situations
python3 tools/smoke/shot_render.py /tmp/p/home.json home.png                         # a scene as a picture
python3 tools/smoke/layout_lint.py /tmp/p --cuts; python3 tools/smoke/design_lint.py /tmp/p
```
