# Windows: how they are built

The game screen has its own page, [SCREEN_DESIGN.md](SCREEN_DESIGN.md). This one is about the settings window, the small
windows around it, and the game's own windows. The numbers of the controls live in one table,
`W.Metrics` (`UI/Widgets/Core.lua`), those of the window at the top of `Config/Window.lua`; colours are theme tokens (`Core/Theme.lua`).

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
| Window | 1300 x 946 (from 1100 x 700), sidebar 264, header 92, tab strip 40, footer 56, page padding 45, corners 12 |
| Card | corners 10, title 15 px, rows 50 high, a hairline between rows |
| Two settings in one row | from 350 px each, 42 px between them |
| Button, field, dropdown | 28 high, corners 6 |
| Switch | 38 x 20, a 14 px knob; checkbox 18, corners 5 |
| Slider | 4 px track, 14 px knob, a value box beside it |
| Text | body 14, small 12, titles 15, page title 24; Phoenix Font 2 |

## Menu

1. **Eight entries, one open at a time** (`Config/Groups.lua`): Home, Layout, Frames, Bars and cooldowns, Combat, Windows, Helpers,
   Look and profiles. A click opens an entry and folds the one before. A new page goes into one of the eight; there is no ninth.
2. **The same tabs in the same order on every page that has them**: Size and place, Look, Text, then what only this page has, More last.
   Nameplates sorts by the parts of a plate instead (Plates, Target, Cast bar). Sounds, rarely used switches and rules for when something shows live in More.
3. **Simple first.** A new player sees the settings most people use. A page that leaves some out says how many at its end, and one
   click shows them; the search always finds all of them.
4. **Home starts with what people come for**: the card "What do you want to change?" has six tasks, each one click away.

## Page

Header (module, one line of at most 95 characters, the switch), tabs (six at most), preview, cards. The first card of a page
that starts with "who draws this" is called General. A toggle that is the first row under a header becomes the card's own switch.
Every page opens on something that can be seen: a preview, or for Home the player's own frame.

From top to bottom, and the file in `Phoenix_UI_Options/Config` that draws it. They share one table, `Config.Page`, and load in
the order of the TOC (Values first, Renderer last).

| Part | File | Stays or scrolls |
|---|---|---|
| title, summary, the module's switch, Move on screen, Reset page, number of changes, the tabs along the bottom | `PageHeader.lua` | stays |
| element chips (Player … Arena, Bar 1 …), Edit all, Copy settings from | `Elements.lua` | stays |
| the live sample, its states, Show in world, the controls that open on a part | `PreviewCard.lua`, samples in `Previews/` | stays |
| sections: a title over a hairline, folded they show their values as chips | `Sections.lua` | scrolls |
| rows: label, control, cog, ⇄ for every element, reset arrow; two to a line where their words fit | `Rows.lua` | scrolls |
| what a row reads and writes: value, default, undo, the simple view | `Values.lua` | |
| puts them together from a schema, tabs, finding and lighting up a row | `Renderer.lua` | |

Rules:

1. **A sample stands on the window.** Its holder decides the strata, never the frame in it, and it stays inside its band. What is
   taller than the band is drawn smaller as a whole, never cut. `tools/pages.py` fails on a sample behind the window or outside its band.
2. **A row says what it does in the player's words.** Label first, a description only where the label leaves a question.
   `tools/check_locales.py` fails on words only an addon author knows (taint, CVar, secret, engine …).
3. **A tool that is rarely used is quiet.** ⇄ rests at under half strength until the pointer is on its row; reset arrows are there
   only while something is changed.
4. **Details are looked at up close.** A tab about what sits on a frame (texts, auras, status icons) names a closer look
   (`close = "auras"`): the sample shows a few frames, as large as fits, which between them wear everything the tab is about.
5. **What can be seen can be taken hold of.** A click on a part of the sample (`P.Hot`) opens its settings, also when they are in a
   row's cog (`Config.ItemFor`); the wheel sizes it, dragging moves it at the pointer's pace whatever the sample's scale. A part with
   a place setting (`hot.on`) hangs on the nearest of nine points of its frame, so it stays put when the frame changes size.
6. **A sample is as large as the real frame and follows every setting of its page.** Its own Scale included; only the band makes it
   smaller (`stage:Fit`). A setting the sample cannot show is grey while it has no say, or stands in the list of
   `tools/smoke/follow.lua` with the reason. `tools/follow.py` changes every one of them and looks.
7. **Chips say what they do.** A tab with settings for the picked element has the chips, "Edit all" and "Copy settings from". On a tab
   that counts for all of them, one line says so in place of the two tools, and the chips only choose the sample; without a sample
   they go. A page finds that out by itself: does any key of the tab contain "@"?
8. **A window follows its contents.** A choice that shows or hides rows closes the gap at once, in an open cog too.
9. **The Studio shows one part at a time** (`Studio.lua`): the samples on a canvas, the parts beside it, and an ordinary page without
   header and chips (`BuildSchemaPage(…, plain)`) for the chosen part. It has no rows of its own, so a new setting needs nothing there.
10. **Every change can be looked at from both sides.** Undo takes back the last one, a right-click on it any of the last 15, and
    "Before" shows the screen without them for as long as it is held (`Values.lua`).
11. **What stands in for a page takes it out of sight** (search results, `Config/Search.lua`). A page's title, tabs and sample lie
    twenty and more frame levels above its rows, so anything merely put over the page lets them show through. A list of results has
    two lines to a row, each hung on the row's own edges: the name above, where it is found below.

## Phoenix's versions of the game's windows

Bags, bank, merchant, mail, character, friends and the others share one shell (`UI/Widgets/Window.lua`): `W:WindowHead` (title
band, hairline, close; `M.WindowHead` in `Phoenix_UI_Skins/Replace.lua` adds the way to Blizzard's own window), `W.PaintWindow`,
`W:SearchField`, `W:TabButton`, `W.Ask` (a question or a name), `M.ReplaceList` (one line in the middle of a row, a second line only
where the row is tall enough) and `W.ItemCard`. A box that nobody shaped takes its corners from `Skin:Panel`: a window the
theme's, a card inside it at most 4. A line is `Skin:Hairline`: one pixel of the screen, wherever it falls.

### Bags and bank

- Sections by category, in the player's order; small ones stand side by side where that saves height. A heading is quiet: name, number,
  a hairline. It folds with a click and takes what is dropped on it.
- Nothing moves while the window is open: an item that is used leaves its cell empty, a new one takes an empty cell.
- What is on a slot, by corner: junk coin, quest mark or upgrade arrow at the top left, item level at the top, count at the bottom
  right, the lock of a kept item (on a dark disc) or "BoE" at the bottom left. The border is the item's quality, yellow for a quest.
- While something is dragged, the foot turns into two places to drop it (a new category, keep), and the headings light up.
- The bank has the same head and sections: all of it at once, or one tab slot by slot.

## The game's own windows

About 120 windows and dialogs of the game (character, group finder, map and quest log, mail, bags, bank, trainers …) keep their
places, sizes and clicks and get Phoenix's look, on every page. One switch per window (Skins), three styles: Phoenix, Minimal (no
title band, no portrait) and Blizzard (the game's metal frame in the theme's colour).

| File in `Phoenix_UI_Skins` | What it does |
|---|---|
| `Skins.lua` | the list of windows (`M.WINDOWS`), the shell around each, close button, tabs |
| `Art.lua` | the names: what a picture is (`M.ArtKind`), what kind of control a frame is (`M.ControlOf`), where a frame of ours may live (`M.D.host`) and in which order things lie (`M.D.SUB`) |
| `ArtFiles.lua` | the game's picture files those lists know, generated (`tools/audit/art_files.py`): a file has only an ID in the game |
| `Dress.lua` | one walk over a window: each picture by its kind (`M.WEAR`), words take Phoenix's face, new rows are dressed as the game makes them; `M.Shell` draws frame, title band and the ring around the portrait |
| `Controls.lua` | how each kind of control is drawn (`CONTROLS`): fields, buttons, checkboxes, sliders, dropdowns, tabs, headings, category pictures, scroll bars, insets … |
| `Kit.lua` | rows, cards and plates that a window's own file puts under lists and pages |
| the others | what only one window has (`WorldMap.lua`, `Gossip.lua`, `Achievements.lua` …); `Others.lua` for the small ones |

What happens to a picture (`M.ArtKind`; the lists are in `Art.lua`):

| Kind | What it is | What it gets |
|---|---|---|
| `old` | metal, stone, wood, parchment, filigree and their shadows | faded out; `PAPER`: dark writing on it turns light |
| `gilt` | gold around something, gold pictures on buttons | the same shape in grey |
| `light` | the light on a row, under the mouse or on the chosen one | the accent |
| `medal` | a role in its gold rim | the rim is cut off, a thin ring instead |
| none | everything that means something: icons, paintings, item borders | nothing |

Rules:

1. **Art is faded, never moved or written over.** `Skin:KeepHidden` holds it against the game bringing it back, `Skin:Restore` undoes
   whatever was changed on a piece, once, whoever asks first.
2. **By the name of the art, not by window.** A new window needs a line in `M.WINDOWS`; what still looks old after that
   (`tools/windows.py <game> --art --windows <name>` lists it) is one more word in a list of `Art.lua` or one more kind in
   `Controls.lua`. A texture made from an atlas tells its name; one made from a file tells its file ID and never the path. So
   `M.D.artName` looks the ID up in `ArtFiles.lua`: run `tools/audit/art_files.py` after every change of a list. The offline game
   answers with IDs as well, and the check names every old file that is missing there.
3. **Words keep their size and meaning.** The game's yellow becomes the theme's text colour; item quality, quest difficulty, class
   colours and red warnings stay. Dark ink turns light only where its paper went.
4. **Dark quest pages** use the game's own setting (`questTextContrast`), so quests, gossip and books are written light by the game.
5. The Great Vault and the keystone window are pictures from edge to edge: only their x is ours.
6. **Nothing of ours on the game's own tables.** No field on its frames, and no frame of ours inside one that sizes itself to its
   children (`ResizeLayoutFrame`): the game's layout code reads marks such as `ignoreInLayout` from every child, and what an addon
   wrote there taints it. `M.D.host(frame)` gives the place to use; the check below looks for both.
7. **Order by sublevel, not by luck.** The parts of a window often share one frame level. In the background layer the window's page
   lies at -8, a card at -6, a row at -5, a control at -4, the accent of the main button at -3 (`M.D.SUB`).
8. **The main button is the window's choice.** Its file says which one has the accent (`M.SkinPopupButton(b, "primary", on)`); the
   walk never changes a button that already has a face.
9. **Left alone on purpose:** Edit Mode's windows (what an addon does to them would follow the game into its action bars), windows
   that size themselves as a whole, the black market and the allied races' pages.

## How it is checked

```bash
python3 tools/pages.py retail                                                        # every settings page and tab: errors, samples out of place, text on text
python3 tools/pages.py retail --out /tmp/p --pages Bags,UnitFrames__tab2             # those two as pictures (--focus KEY, --theme moonlight, --locale deDE)
python3 tools/follow.py retail --pages CastBars --unit boss                          # does the sample follow every setting (all pages without --pages)
PUI_SHOT_OUT=/tmp/w PUI_SHOT_WINDOWS=1 lua5.1 tools/smoke/harness.lua . retail       # Phoenix's versions of the game's windows
python3 tools/screen.py retail --out /tmp/s                                          # the game screen in four situations
python3 tools/windows.py retail --out /tmp/b --windows character,worldmap            # Blizzard's windows, built from the game's own XML
python3 tools/windows.py retail --out /tmp/b --windows character --plain             # the same without Phoenix, to compare
python3 tools/windows.py retail --check                                              # all of them: old art, unreadable words, tabs, marks on the game's frames, another theme, and the way back
python3 tools/windows.py retail --art --windows character                            # the names of the game's pictures still in sight
python3 tools/smoke/shot_render.py /tmp/p/home.json home.png                         # a scene as a picture
python3 tools/smoke/layout_lint.py /tmp/p --cuts; python3 tools/smoke/design_lint.py /tmp/p
```

`tools/windows.py` needs the reference checkouts (AGENTS.md 2). The windows are filled by hand-written scenes
(`tools/smoke/blizzard_scenes.lua`, `blizzard_pages.lua` for the other pages of the large windows, `blizzard_map.lua`,
`blizzard_bags.lua` for bags and bank, the game's and Phoenix's (`--windows bags,bags_drag,bank`), `blizzard_camelot.lua` for WoW
Forever's own); a window without a scene is drawn as its XML leaves it, with every page and every state
at once. `tools/smoke/dress_tests.lua` tests the same code on small stand-ins, without the checkouts. What neither can show: art the
game's code sets while it runs.
